-- Scenario 9: qnInventory 0.5.0 - "Clean Up Bags" puts items marked as unsellable first: the game sorts
-- everything, then the items swap into the wanted layout.
-- The emulated SortBags sorts by item ID and does nothing while items are locked. Swapped items stay
-- locked until the next step, as in the game.

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { settingsVersion = "1.1", realms = {}, options = {}, unsellable = { [500] = true, [900] = true } }

local BAGS, SIZE = 4, 4
local function Key(i) return math.floor((i - 1) / SIZE) .. ":" .. ((i - 1) % SIZE + 1) end
local guid = 0
-- arguments: item ID, { item ID, count } or false (empty)
local function Fill(...)
	wipe(QN_ITEMS_AT)
	wipe(QN_LOCKS)
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if v then
			guid = guid + 1
			local id, count = v, 1
			if type(v) == "table" then id, count = v[1], v[2] end
			QN_ITEMS_AT[Key(i)] = { id = id, count = count, guid = "G" .. guid }
		end
	end
end
local function Order(n)
	local t = {}
	for i = 1, n do
		local it = QN_ITEMS_AT[Key(i)]
		t[i] = it and (it.count > 1 and it.id .. "x" .. it.count or tostring(it.id)) or "-"
	end
	return table.concat(t, " ")
end

C_Container.GetContainerNumSlots = function(bag) return bag <= BAGS and SIZE or 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = QN_ITEMS_AT[bag .. ":" .. slot]
	return it and { itemID = it.id, stackCount = it.count, hyperlink = "item:" .. it.id, isLocked = QN_LOCKS[it.guid] or false }
end
local ignored = {}
C_Container.GetBagSlotFlag = function(bag, flag) return flag == Enum.BagSlotFlags.DisableAutoSort and ignored[bag] or false end

local MAX_STACK = 20
local held, moved, rounds, lastRound = nil, 0, 0, nil
local swapped = {}   -- [guid] = true: locked by a swap until the server confirms it
local refuse = 0   -- number of swaps the server refuses
C_Container.PickupContainerItem = function(bag, slot)
	local key = bag .. ":" .. slot
	local it = QN_ITEMS_AT[key]
	if not held then
		Check(it and not QN_LOCKS[it.guid], "only free items are picked up")
		held = key
		return
	end
	local src = QN_ITEMS_AT[held]
	Check(it and not QN_LOCKS[it.guid], "only free items are swapped")
	if refuse > 0 then
		refuse = refuse - 1
	elseif it.id == src.id and it.count < MAX_STACK then
		local n = math.min(MAX_STACK - it.count, src.count)
		it.count, src.count = it.count + n, src.count - n
		if src.count == 0 then QN_ITEMS_AT[held] = nil end
	else
		QN_ITEMS_AT[held], QN_ITEMS_AT[key] = it, src
	end
	QN_LOCKS[it.guid], QN_LOCKS[src.guid] = true, true
	swapped[it.guid], swapped[src.guid] = true, true
	held = nil
	moved = moved + 1
	if lastRound ~= GetTime() then rounds, lastRound = rounds + 1, GetTime() end
	FireEvent("BAG_UPDATE", bag)
end

local sorts = 0
C_Container.SortBags = function()
	sorts = sorts + 1
	if next(QN_LOCKS) then
		FireEvent("UI_ERROR_MESSAGE", 1, ERR_USE_LOCKED)
		FireEvent("UI_ERROR_MESSAGE", 2, "other")
		return
	end
	local free, list = {}, {}
	for i = 1, (BAGS + 1) * SIZE do
		if not ignored[math.floor((i - 1) / SIZE)] then
			free[#free + 1] = Key(i)
			list[#list + 1] = QN_ITEMS_AT[Key(i)]
		end
	end
	table.sort(list, function(a, b)
		if a.id ~= b.id then return a.id < b.id end
		return a.count > b.count
	end)
	for i, key in ipairs(free) do QN_ITEMS_AT[key] = list[i] end
	FireEvent("BAG_UPDATE", 0)
end

-- what the player sees of the error messages
local ERRORS = {}
UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
function UIErrorsFrame:TryDisplayMessage(_, message) ERRORS[#ERRORS + 1] = message end
UIErrorsFrame:SetScript("OnEvent", function(self, _, messageType, message) self:TryDisplayMessage(messageType, message) end)

local button = BagItemAutoSortButton
button:SetScript("OnClick", function() C_Container.SortBags() end)

FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
Check(inv.options.unsellableFirst == true, "option on by default for existing data")

local function Wait(n)
	for _ = 1, n or 40 do
		AdvanceTime(0.1)
		RunTickers()
		-- the server confirms the swaps (the locks of the merchant stay)
		AdvanceTime(0.01)
		for g in pairs(swapped) do QN_LOCKS[g] = nil end
		wipe(swapped)
	end
	RunTimers()
end
local function Click()
	sorts, moved, rounds = 0, 0, 0
	button:GetScript("OnClick")(button)
	Wait()
end

Fill(300, 900, 100, 500, 200)
Click()
Check(Order(6) == "500 900 100 200 300 -", "random positions: marked items first, the others sorted: " .. Order(6))
Check(sorts == 1 and rounds <= 2, "the game sorts once, at most two rounds of swaps: " .. rounds)

-- the case that failed in the game: marked items at the front already, the rest mixed up
Fill(500, 900, 300, 100, 200)
Click()
Check(Order(6) == "500 900 100 200 300 -", "marked items at the front already: the others sorted: " .. Order(6))

-- bag menu: SortBags without the button
Fill(300, 900, 100, 500, 200)
C_Container.SortBags()
Wait()
Check(Order(6) == "500 900 100 200 300 -", "bag menu: marked items first")

-- full bags: two rounds are enough
local ids = {}
for i = 1, 20 do ids[i] = (i * 7 % 20 + 1) * 50 end   -- 50 ... 1000 mixed up, 500 and 900 included
Fill(unpack(ids))
Click()
local want = { "500", "900" }
for id = 50, 1000, 50 do
	if id ~= 500 and id ~= 900 then want[#want + 1] = tostring(id) end
end
Check(Order(20) == table.concat(want, " "), "full bags: " .. Order(20))
Check(rounds == 2, "full bags: two rounds: " .. rounds)

-- stacks of the same item: the swap of a full and a partial stack
Fill({ 500, 5 }, { 100, 20 }, { 100, 20 }, { 500, 20 }, { 100, 3 }, 200)
Click()
Check(Order(6) == "500x20 500x5 100x20 100x20 100x3 200", "stacks: " .. Order(6))

-- the server refuses some swaps: further rounds
Fill(300, 900, 100, 500, 200)
refuse = 2
Click()
Check(Order(6) == "500 900 100 200 300 -", "refused swaps are repeated: " .. Order(6))

-- excluded bag
Fill(300, 900, 100, 200, 700, 500)
ignored[1] = true
Click()
Check(Order(6) == "900 100 200 300 700 500", "excluded bag untouched: " .. Order(6))
ignored[1] = nil

-- a second click while the items are being moved starts over
Fill(300, 900, 100, 500, 200)
C_Container.SortBags()
Wait(7)
C_Container.SortBags()
Wait()
Check(Order(6) == "500 900 100 200 300 -", "second click while sorting: " .. Order(6))

-- only the game sorts: option off, combat, nothing marked in the bags
local function GameOnly(what)
	Fill(300, 900, 100, 500, 200)
	Click()
	Check(sorts == 1 and moved == 0 and Order(5) == "100 200 300 500 900", what .. ": only the game sorts")
end
inv.options.unsellableFirst = false
GameOnly("option off")
inv.options.unsellableFirst = true
QN_COMBAT = true
GameOnly("combat")
QN_COMBAT = false
Fill(300, 100, 200)
Click()
Check(moved == 0 and Order(3) == "100 200 300", "nothing marked: only the game sorts")
Check(#ERRORS == 0, "no messages")

-- merchant (0.5.2): the marked items are locked there; they are unlocked while sorting and locked
-- again afterwards
local function Locked()
	local t = {}
	for i = 1, 20 do
		local it = QN_ITEMS_AT[Key(i)]
		if it and QN_LOCKS[it.guid] then t[#t + 1] = it.id end
	end
	table.sort(t)
	return table.concat(t, " ")
end
local function FillAtMerchant(...)
	Fill(...)
	FireEvent("BAG_UPDATE_DELAYED")
	RunTimers()
	Check(Locked() == "500 900", "merchant: marked items locked: " .. Locked())
end
Fill(300, 900, 100, 500, 200)
FireEvent("MERCHANT_SHOW")
Check(Locked() == "500 900", "merchant: marked items locked on opening: " .. Locked())
Click()
Check(Order(6) == "500 900 100 200 300 -", "merchant: marked items first: " .. Order(6))
Check(sorts == 1, "merchant: the game sorts once, after the items were unlocked: " .. sorts)
Check(Locked() == "500 900", "merchant: locked again afterwards: " .. Locked())
Check(#ERRORS == 0, "merchant: no messages about locked items: " .. table.concat(ERRORS, ","))

-- bag menu at the merchant: the game has started with locked items, it sorts again
FillAtMerchant(300, 900, 100, 500, 200)
sorts, moved = 0, 0
C_Container.SortBags()
Wait()
Check(Order(6) == "500 900 100 200 300 -", "merchant, bag menu: marked items first: " .. Order(6))
Check(sorts == 2, "merchant, bag menu: the game sorts again once the items are unlocked: " .. sorts)
Check(Locked() == "500 900", "merchant, bag menu: locked again afterwards: " .. Locked())
wipe(ERRORS)

-- option off at the merchant: only the game sorts, but it needs the unlocked items too
inv.options.unsellableFirst = false
FillAtMerchant(300, 900, 100, 500, 200)
Click()
Check(sorts == 1 and moved == 0 and Order(5) == "100 200 300 500 900", "merchant, option off: only the game sorts: " .. Order(5))
Check(Locked() == "500 900", "merchant, option off: locked again afterwards: " .. Locked())
inv.options.unsellableFirst = true

-- nothing marked in the bags at the merchant: as everywhere
Fill(300, 100, 200)
Click()
Check(sorts == 1 and moved == 0 and Order(3) == "100 200 300", "merchant, nothing marked: only the game sorts")
Check(#ERRORS == 0, "merchant: no messages")
FireEvent("MERCHANT_CLOSED")
Check(Locked() == "", "merchant closed: nothing locked")

-- combat begins while sorting: stops
Fill(300, 900, 100, 500, 200)
moved = 0
C_Container.SortBags()
Wait(3)
QN_COMBAT = true
Wait()
QN_COMBAT = false
Wait()
Check(moved == 0, "combat while sorting: stopped for good")

-- options page
Item = { CreateFromItemID = function() return { ContinueOnItemLoad = nop } end }
local panel = inv.unsellablePage.panel
panel:Show()
panel:GetScript("OnShow")(panel)
local cb = inv.unsellableFirstCheckbox
Check(cb:GetChecked() == true, "checkbox shows the option")
cb:SetChecked(false)
cb:GetScript("OnClick")(cb)
Check(qnInventoryDB.options.unsellableFirst == false, "checkbox switches the option off")

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
