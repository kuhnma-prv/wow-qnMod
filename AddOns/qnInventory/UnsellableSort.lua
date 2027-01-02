-- qnInventory: "Clean Up Bags" puts items marked as unsellable (Unsellable.lua) first.
-- The game sorts in the client (C_Container.SortBags) without a setting for the order, and with locked
-- items it does not sort reliably (seen in game). Two ways:
--   Own sorting (Blizzard's button): the final layout is calculated from the game's order
--     (SortOrder.lua, marked items first, junk from the last slot backwards), partial stacks are
--     merged, then the items swap to their final slots. An addon can only swap single items and some
--     need a stop on the way; the bags therefore show the final layout from the start (SortPreview.lua).
--   Correction (bag menu, other addons, or if the own sorting is not possible): the game sorts
--     everything, the marked items swap to the front afterwards.
-- Every cycle of the permutation is split into two rounds of swaps that do not overlap, so two rounds
-- are enough for any number of items. Bags excluded from cleanup are left alone. Not in combat.
-- Without marked items only the game sorts.
-- Merchant: the marked items are locked there (Unsellable.lua) and neither the game nor an addon can
-- move locked items. While a sorting runs, the locks in the sorted bags are suspended
-- (ns.SuspendLocks); own buttons over the slots keep clicks away meanwhile (SortPreview.lua: the
-- final layout or an invisible shield), so that no marked item can be sold. If the game's sorting
-- was started with locked items (bag menu), it is started again once they are unlocked.

local _, ns = ...

local INTERVAL = 0.1      -- seconds between two checks
local QUIET_GAME = 0.6    -- the game's sorting counts as finished after this time without changes
local QUIET_MOVES = 0.2   -- the same for a round of our own moves
local TIMEOUT = 20
local MAX_ROUNDS = 15     -- normally two; more if the server refused swaps or for special bags
local MAX_MERGES = 5      -- rounds of merging stacks

local EMPTY = ""
-- Assigned item types of a bag: how the game distributes the items then is unknown
local TYPE_FLAGS = { "ClassEquipment", "ClassConsumables", "ClassProfessionGoods", "ClassJunk", "ClassQuestItems", "ClassReagents", "ExpansionCurrent", "ExpansionLegacy" }

-- nil (idle), "merge" and "own" (own sorting), "game" and "moves" (correction), "check";
-- merchant: "resort" (waits for the unlocked items, then the game sorts) and "plain" (waits for the
-- game's sorting, without correction)
local phase
local ticker, target
local lastChange, started, rounds = 0, 0, 0
local sortingAgain = false   -- our own call of SortBags (phase "resort")

---------------------------------------------------------------------------
-- Slots
---------------------------------------------------------------------------

-- Family of a special bag (quiver, profession bag), "reagent" or nil (normal bag)
local function Special(bag)
	if bag == Enum.BagIndex.ReagentBag then return "reagent" end
	if bag == Enum.BagIndex.Backpack then return end
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	return (family or 0) ~= 0 and family or nil
end

local function Excluded(bag)
	if bag == Enum.BagIndex.Backpack then
		return C_Container.GetBackpackAutosortDisabled()
	end
	return C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.DisableAutoSort)
end

-- All sorted slots in order: { { bag, slot, special, key, id, link, count }, ... } and true if an item
-- is still being moved. Items with the same key are interchangeable. all = with special bags
local function Slots(all)
	local list, busy = {}, false
	for bag = Enum.BagIndex.Backpack, all and Enum.BagIndex.ReagentBag or Constants.InventoryConstants.NumBagSlots do
		local special = Special(bag)
		if not Excluded(bag) and (all or not special) then
			for slot = 1, C_Container.GetContainerNumSlots(bag) do
				local entry = { bag = bag, slot = slot, special = special, key = EMPTY }
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and info.itemID then
					entry.id, entry.count = info.itemID, info.stackCount or 1
					entry.link = info.hyperlink or "item:" .. info.itemID
					entry.key = entry.link .. "#" .. entry.count
					busy = busy or info.isLocked
				end
				list[#list + 1] = entry
			end
		end
	end
	return list, busy
end

-- Bags whose locks are suspended while sorting: all that are sorted
local function Sorted(bag)
	return not Excluded(bag)
end

local function HasMarked(list)
	for _, entry in ipairs(list) do
		if entry.id and ns.IsUnsellable(entry.id) then return true end
	end
	return false
end

local function Fits(special, entry)
	if not special or not entry.id then return true end
	if special == "reagent" then return entry.data ~= nil and entry.data.reagent == true end
	return bit.band(C_Item.GetItemFamily(entry.id) or 0, special) ~= 0
end

-- Adds the sort data to all entries; false if the client has not loaded all of them
local function AddData(list)
	for _, entry in ipairs(list) do
		if entry.id then
			entry.data = ns.SortData(entry.id, entry.link)
			if not entry.data then return false end
		end
	end
	return true
end

---------------------------------------------------------------------------
-- Layouts: { [index in Slots()] = key }, nil = slot does not take part
---------------------------------------------------------------------------

-- Correction: the same slots, first the marked items, then all others in the order of the game
local function TargetAfterGame(list)
	local keys, wanted = {}, {}
	for _, marked in ipairs({ true, false }) do
		for _, entry in ipairs(list) do
			if entry.id and ns.IsUnsellable(entry.id) == marked then
				keys[#keys + 1] = entry.key
			end
		end
	end
	local n = 0
	for i, entry in ipairs(list) do
		if entry.id then
			n = n + 1
			wanted[i] = keys[n]
		end
	end
	return wanted
end

-- Own sorting (entries with data): special bags take the first items that fit, the normal bags the
-- rest without gaps, junk from the last slot backwards (marked junk counts as marked). Second return:
-- the same with the entries instead of the keys (nil = empty)
local function TargetOwn(list, ignoreMarks)
	local items = {}
	for _, entry in ipairs(list) do
		if entry.id then
			entry.marked = not ignoreMarks and ns.IsUnsellable(entry.id)
			entry.junk = entry.data.junk and not entry.marked
			items[#items + 1] = entry
		end
	end
	table.sort(items, function(a, b)
		if a.marked ~= b.marked then return a.marked end
		if a.junk ~= b.junk then return b.junk end
		return ns.SortsBefore(a, b)
	end)
	local wanted, entries = {}, {}
	local normal = {}   -- indices of the slots in normal bags
	for i, slot in ipairs(list) do
		wanted[i] = EMPTY
		if slot.special then
			for n, entry in ipairs(items) do
				if Fits(slot.special, entry) then
					wanted[i], entries[i] = entry.key, entry
					table.remove(items, n)
					break
				end
			end
		else
			normal[#normal + 1] = i
		end
	end
	local first, last = 1, #normal
	for _, entry in ipairs(items) do
		local i
		if entry.junk then
			i, last = normal[last], last - 1
		else
			i, first = normal[first], first + 1
		end
		wanted[i], entries[i] = entry.key, entry
	end
	return wanted, entries
end

---------------------------------------------------------------------------
-- Moves
---------------------------------------------------------------------------

-- Swaps { { a, b }, ... } (indices in list) of the next round, no slot occurs twice.
-- Empty: layout reached; nil: the content has changed in the meantime.
local function Swaps(list, wanted)
	local sources = {}   -- [key] = indices that hold this item but should hold another one
	for i = 1, #list do
		local key = list[i].key
		if wanted[i] and key ~= wanted[i] then
			sources[key] = sources[key] or {}
			table.insert(sources[key], i)
		end
	end
	local to = {}        -- [index] = index its item has to go to
	local served = {}
	-- first pairs that swap directly: of several equal items (or empty slots) the one whose slot needs
	-- the item from here; otherwise the pairs of the second round would be torn apart
	for i = 1, #list do
		if wanted[i] and list[i].key ~= wanted[i] and not served[i] then
			for n, from in ipairs(sources[wanted[i]] or {}) do
				if wanted[from] == list[i].key and not served[from] and not to[from] then
					table.remove(sources[wanted[i]], n)
					for k, index in ipairs(sources[list[i].key]) do
						if index == i then
							table.remove(sources[list[i].key], k)
							break
						end
					end
					to[from], to[i] = i, from
					served[i], served[from] = true, true
					break
				end
			end
		end
	end
	for i = 1, #list do
		if wanted[i] and list[i].key ~= wanted[i] and not served[i] then
			local from = sources[wanted[i]] and table.remove(sources[wanted[i]], 1)
			if not from then return end
			to[from] = i
		end
	end

	local function Valid(a, b)
		return Fits(list[a].special, list[b]) and Fits(list[b].special, list[a])
	end
	local swaps, done = {}, {}
	for start = 1, #list do
		if to[start] and not done[start] then
			local cycle = {}
			local i = start
			repeat
				done[i] = true
				cycle[#cycle + 1] = i
				i = to[i]
			until i == start
			-- Moving on by one place = two reflections. The first one swaps place t with -t; what is
			-- left are pairs, which the next round swaps directly.
			local m = #cycle
			local pairsOfCycle, valid = {}, true
			if m == 2 then
				pairsOfCycle[1] = { cycle[1], cycle[2] }
			else
				for t = 1, math.floor((m - 1) / 2) do
					pairsOfCycle[t] = { cycle[t + 1], cycle[m - t + 1] }
				end
			end
			for _, pair in ipairs(pairsOfCycle) do
				valid = valid and Valid(pair[1], pair[2])
			end
			if not valid then
				-- A special bag would get an item that does not fit: only swaps that bring an item to its
				-- final slot, special bags first
				pairsOfCycle = {}
				local used = {}
				for _, special in ipairs({ true, false }) do
					for _, from in ipairs(cycle) do
						local dest = to[from]
						if (list[dest].special ~= nil) == special and not used[from] and not used[dest] and Valid(from, dest) then
							used[from], used[dest] = true, true
							pairsOfCycle[#pairsOfCycle + 1] = { from, dest }
						end
					end
				end
			end
			for _, pair in ipairs(pairsOfCycle) do
				-- two empty slots: nothing to do
				if list[pair[1]].key ~= list[pair[2]].key then
					swaps[#swaps + 1] = pair
				end
			end
		end
	end
	return swaps
end

-- Moves { { from, to }, ... } that merge partial stacks of the same item, no slot occurs twice
local function Merges(list)
	local partial, merges = {}, {}   -- partial[link] = partial stacks
	for i, entry in ipairs(list) do
		if entry.id and entry.count < (entry.data.maxStack or 1) then
			partial[entry.link] = partial[entry.link] or {}
			table.insert(partial[entry.link], i)
		end
	end
	for _, stacks in pairs(partial) do
		table.sort(stacks, function(a, b)
			if list[a].count ~= list[b].count then return list[a].count > list[b].count end
			return a < b
		end)
		for n = 1, math.floor(#stacks / 2) do
			merges[#merges + 1] = { stacks[#stacks - n + 1], stacks[n] }
		end
	end
	return merges
end

-- Shows the result of the own sorting in the open bags (list is changed)
local function Preview(list)
	for _ = 1, MAX_MERGES do
		for _, merge in ipairs(Merges(list)) do
			local from, to = list[merge[1]], list[merge[2]]
			local n = math.min(to.data.maxStack - to.count, from.count)
			to.count, from.count = to.count + n, from.count - n
			to.key = to.link .. "#" .. to.count
			from.key = from.link .. "#" .. from.count
			if from.count == 0 then
				from.id, from.key = nil, EMPTY
			end
		end
	end
	local _, entries = TargetOwn(list)
	local layout = {}
	for i, slot in ipairs(list) do
		layout[slot.bag] = layout[slot.bag] or {}
		layout[slot.bag][slot.slot] = entries[i] and { entries[i].link, entries[i].count } or false
	end
	ns.ShowSortPreview(layout)
end

-- Merchant, while the game sorts: invisible buttons over all sorted slots keep clicks away from the
-- unlocked items
local function Shield()
	local list = Slots(true)
	if not HasMarked(list) then return end
	local layout = {}
	for _, slot in ipairs(list) do
		layout[slot.bag] = layout[slot.bag] or {}
		layout[slot.bag][slot.slot] = false
	end
	ns.ShowSortPreview(layout, true)
end

local function Move(a, b)
	-- from an empty slot nothing can be picked up; same item in different stack sizes: the larger stack
	-- onto the smaller one fills it up, which has the same result as swapping
	if not a.id or (a.id == b.id and a.count < b.count) then
		a, b = b, a
	end
	C_Container.PickupContainerItem(a.bag, a.slot)
	C_Container.PickupContainerItem(b.bag, b.slot)
	ClearCursor()
end

---------------------------------------------------------------------------
-- Sequence
---------------------------------------------------------------------------

-- Also locks the marked items again at the merchant
local function Finish()
	phase, target = nil, nil
	ns.HideSortPreview()
	ns.SuspendLocks(nil)
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

local function Blocked()
	return InCombatLockdown() or GetCursorInfo() ~= nil
end

local CheckResult

local function Tick()
	local now = GetTime()
	if Blocked() or (phase == "check" and ns.IsMerchantOpen()) or now - started > TIMEOUT then
		if phase == "check" then
			ns.Print("sortcheck: stopped (combat, merchant, item on the cursor or item data not loaded)")   -- do not translate
		end
		Finish()
		return
	end
	local quiet = (phase == "game" or phase == "check" or phase == "plain") and QUIET_GAME or QUIET_MOVES
	if now - lastChange < quiet then return end
	local own = phase == "merge" or phase == "own" or phase == "check"
	local list, busy = Slots(phase ~= "game" and phase ~= "moves")
	if busy then return end
	if own and not AddData(list) then
		-- the check waits until the client has loaded the item data
		if phase ~= "check" then Finish() end
		return
	end

	local moves
	if phase == "check" then
		Finish()
		CheckResult(list)
		return
	elseif phase == "plain" then
		Finish()
		return
	elseif phase == "resort" then
		-- the marked items are unlocked now: the game sorts
		phase = ns.options.unsellableFirst and "game" or "plain"
		lastChange = now
		sortingAgain = true
		C_Container.SortBags()
		sortingAgain = false
		return
	elseif phase == "game" then
		phase, target = "moves", TargetAfterGame(list)
	elseif phase == "merge" then
		moves = rounds < MAX_MERGES and Merges(list) or {}
		if #moves == 0 then
			phase, target, rounds, moves = "own", TargetOwn(list), 0, nil
		end
	end
	moves = moves or Swaps(list, target)
	if not moves or #moves == 0 or rounds >= MAX_ROUNDS then
		Finish()
		return
	end
	rounds = rounds + 1
	lastChange = now
	for _, move in ipairs(moves) do
		Move(list[move[1]], list[move[2]])
	end
end

-- again while running: start over
local function Start(newPhase)
	ns.HideSortPreview()
	ns.SuspendLocks(Sorted)
	if ns.IsMerchantOpen() then
		Shield()
	end
	phase, target = newPhase, nil
	started, rounds = GetTime(), 0
	lastChange = newPhase == "merge" and 0 or started   -- the own sorting begins at once
	ticker = ticker or C_Timer.NewTicker(INTERVAL, Tick)
end

-- Merchant: true while marked items in the sorted bags are still locked (the game cannot sort then)
local function LockedAtMerchant()
	if not ns.IsMerchantOpen() then return false end
	local list, busy = Slots(true)
	return busy and HasMarked(list)
end

-- After every start of the game's sorting
local function OnSortBags()
	if sortingAgain or phase == "check" or Blocked() then return end
	if LockedAtMerchant() then
		-- started with locked items (bag menu, other addons): again once they are unlocked
		Start("resort")
	elseif ns.options.unsellableFirst then
		Start("game")
	end
end

-- The merchant opens while a sorting runs: the items stay unlocked until it has finished
local function OnMerchantShow()
	if phase and phase ~= "merge" and phase ~= "own" then
		Shield()
	end
end

-- Slots with data if the own sorting is possible, otherwise nil: the game sorts
local function CanSortOwn()
	if not ns.options.unsellableFirst or Blocked() then return end
	for bag = Enum.BagIndex.Backpack + 1, Constants.InventoryConstants.NumBagSlots do
		for _, name in ipairs(TYPE_FLAGS) do
			if C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags[name]) then return end
		end
	end
	local list = Slots(true)
	return HasMarked(list) and AddData(list) and list or nil
end

---------------------------------------------------------------------------
-- Check of the order (developer): the game sorts, the result is compared with SortOrder.lua
---------------------------------------------------------------------------

function CheckResult(list)
	local wanted = TargetOwn(list, true)
	local result, wrong = {}, 0
	for i, entry in ipairs(list) do
		if wanted[i] ~= entry.key then wrong = wrong + 1 end
		result[i] = ("%d:%d %s | %s"):format(entry.bag, entry.slot, entry.key, wanted[i])
	end
	-- game | own order per character, read from the SavedVariables
	qnInventoryDB.sortChecks = qnInventoryDB.sortChecks or {}
	qnInventoryDB.sortChecks[UnitGUID("player") or "?"] = result
	ns.Print(("sortcheck: %d of %d slots differ, details in qnInventoryDB.sortChecks"):format(wrong, #list))   -- do not translate
end

function ns.SortCheck()
	if Blocked() or ns.IsMerchantOpen() then
		ns.Print("sortcheck: not in combat and not at a merchant")   -- do not translate
		return
	end
	ns.Print("sortcheck: started, wait for the result before /reload")   -- do not translate
	Start("check")
	C_Container.SortBags()
end

function ns.InitUnsellableSort()
	ns.events.Register("BAG_UPDATE", function()
		lastChange = GetTime()
	end)
	ns.events.Register("MERCHANT_SHOW", OnMerchantShow)
	hooksecurefunc(C_Container, "SortBags", OnSortBags)

	-- The click has to be replaced: a hook could not keep the game from sorting. Blizzard's handler
	-- only plays the sound and calls SortBags (both not protected).
	local button = BagItemAutoSortButton
	local blizzardClick = button:GetScript("OnClick")
	button:SetScript("OnClick", function(...)
		local list = CanSortOwn()
		if list then
			PlaySound(SOUNDKIT.UI_BAG_SORTING_01)
			Start("merge")
			Preview(list)
		elseif not Blocked() and LockedAtMerchant() then
			-- the game sorts, but only once the marked items are unlocked
			PlaySound(SOUNDKIT.UI_BAG_SORTING_01)
			Start("resort")
		else
			blizzardClick(...)
		end
	end)
end
