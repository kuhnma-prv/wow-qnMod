-- qnInventory: "Clean Up Bags" puts items marked as unsellable (Unsellable.lua) first.
-- The game sorts in the client (C_Container.SortBags): neither its algorithm nor a setting for the
-- order is accessible, and with locked items it does not sort reliably (seen in game). So:
--   1. The game sorts everything as usual, without locks.
--   2. The wanted layout is read from the result: the same slots, first the marked items, then all
--      others in the order of the game.
--   3. The items swap places until the layout is reached. Every cycle of the permutation is split
--      into two rounds of swaps that do not overlap, so two rounds are enough for any number of items.
-- Bags excluded from cleanup, profession bags and the reagent bag are left alone. Not in combat and
-- not at a merchant (there the marked items are locked).

local _, ns = ...

local INTERVAL = 0.1      -- seconds between two checks
local QUIET_GAME = 0.6    -- the game's sorting counts as finished after this time without changes
local QUIET_MOVES = 0.2   -- the same for a round of our own swaps
local TIMEOUT = 20
local MAX_ROUNDS = 10     -- normally two; more only if the server refused swaps
local MERCHANT_MUTE = 2   -- seconds without the messages about locked items after a click at the merchant

local phase               -- nil (idle), "game" (step 1), "moves" (step 3)
local ticker, target
local lastChange, started, rounds = 0, 0, 0

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

local function Excluded(bag)
	if bag == Enum.BagIndex.Backpack then
		return C_Container.GetBackpackAutosortDisabled()
	end
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	return (family or 0) ~= 0 or C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.DisableAutoSort)
end

-- All sorted slots in order: { { bag, slot, key, id, count }, ... } (key = nil: empty) and true if an
-- item is still being moved. Items with the same key are interchangeable.
local function Slots()
	local list, busy = {}, false
	for bag = Enum.BagIndex.Backpack, Constants.InventoryConstants.NumBagSlots do
		if not Excluded(bag) then
			for slot = 1, C_Container.GetContainerNumSlots(bag) do
				local entry = { bag = bag, slot = slot }
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and info.itemID then
					entry.id, entry.count = info.itemID, info.stackCount or 1
					entry.key = (info.hyperlink or info.itemID) .. "#" .. entry.count
					busy = busy or info.isLocked
				end
				list[#list + 1] = entry
			end
		end
	end
	return list, busy
end

-- Wanted layout { [index in Slots()] = key } for the occupied slots
local function Target(list)
	local keys, wanted = {}, {}
	for _, marked in ipairs({ true, false }) do
		for _, entry in ipairs(list) do
			if entry.key and ns.IsUnsellable(entry.id) == marked then
				keys[#keys + 1] = entry.key
			end
		end
	end
	local n = 0
	for i, entry in ipairs(list) do
		if entry.key then
			n = n + 1
			wanted[i] = keys[n]
		end
	end
	return wanted
end

-- Swaps { { a, b }, ... } (indices in list) of the next round, no slot occurs twice.
-- Empty: layout reached; nil: the content has changed in the meantime.
local function Swaps(list, wanted)
	local sources = {}   -- [key] = indices that hold this item but should hold another one
	for i = 1, #list do
		local key = list[i].key
		if wanted[i] and key ~= wanted[i] then
			if not key then return end
			sources[key] = sources[key] or {}
			table.insert(sources[key], i)
		end
	end
	local to = {}        -- [index] = index its item has to go to
	for i = 1, #list do
		if wanted[i] and list[i].key ~= wanted[i] then
			local from = sources[wanted[i]] and table.remove(sources[wanted[i]], 1)
			if not from then return end
			to[from] = i
		end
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
			if m == 2 then
				swaps[#swaps + 1] = { cycle[1], cycle[2] }
			else
				for t = 1, math.floor((m - 1) / 2) do
					swaps[#swaps + 1] = { cycle[t + 1], cycle[m - t + 1] }
				end
			end
		end
	end
	return swaps
end

local function Swap(a, b)
	-- same item in different stack sizes: the larger stack onto the smaller one fills it up, which
	-- has the same result as swapping
	if a.id == b.id and a.count < b.count then
		a, b = b, a
	end
	C_Container.PickupContainerItem(a.bag, a.slot)
	C_Container.PickupContainerItem(b.bag, b.slot)
	ClearCursor()
end

---------------------------------------------------------------------------
-- Sequence
---------------------------------------------------------------------------

local function Finish()
	phase, target = nil, nil
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

local function Blocked()
	return InCombatLockdown() or ns.IsMerchantOpen() or GetCursorInfo() ~= nil
end

local function Tick()
	local now = GetTime()
	if Blocked() or now - started > TIMEOUT then
		Finish()
		return
	end
	if now - lastChange < (phase == "game" and QUIET_GAME or QUIET_MOVES) then return end
	local list, busy = Slots()
	if busy then return end
	if phase == "game" then
		phase, target = "moves", Target(list)
	end
	local swaps = Swaps(list, target)
	if not swaps or #swaps == 0 or rounds >= MAX_ROUNDS then
		Finish()
		return
	end
	rounds = rounds + 1
	lastChange = now
	for _, swap in ipairs(swaps) do
		Swap(list[swap[1]], list[swap[2]])
	end
end

-- After every start of the game's sorting (button, bag menu, other addons); again while running:
-- start over
local function OnSortBags()
	if not ns.options.unsellableFirst or Blocked() then return end
	phase, target = "game", nil
	started, rounds = GetTime(), 0
	lastChange = started
	ticker = ticker or C_Timer.NewTicker(INTERVAL, Tick)
end

---------------------------------------------------------------------------
-- Merchant: the marked items are locked there and the client reports every one of them while sorting
-- ("Item is locked."). Only these messages are hidden, all others are passed on.
---------------------------------------------------------------------------

local LOCKED_TEXTS = { [ERR_ITEM_LOCKED] = true, [ERR_USE_LOCKED] = true }
local muted = false   -- UIErrorsFrame does not receive the messages itself

local function Unmute()
	if muted then
		muted = false
		UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	end
end

local function BeforeClick()
	if ns.IsMerchantOpen() and not muted and UIErrorsFrame:IsEventRegistered("UI_ERROR_MESSAGE") then
		muted = true
		UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
		C_Timer.After(MERCHANT_MUTE, Unmute)
	end
end

local function OnErrorMessage(_, messageType, message)
	if muted and not LOCKED_TEXTS[ns.Plain(message, "")] then
		UIErrorsFrame:TryDisplayMessage(messageType, message, RED_FONT_COLOR:GetRGB())
	end
end

function ns.InitUnsellableSort()
	ns.events.Register("BAG_UPDATE", function()
		lastChange = GetTime()
	end)
	ns.events.Register("UI_ERROR_MESSAGE", OnErrorMessage)
	BagItemAutoSortButton:HookScript("PreClick", BeforeClick)
	hooksecurefunc(C_Container, "SortBags", OnSortBags)
end
