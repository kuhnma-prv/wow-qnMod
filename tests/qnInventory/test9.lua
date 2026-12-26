-- Scenario 9: qnInventory 0.5.0 - "Clean Up Bags" puts items marked as unsellable first.
-- The emulated SortBags sorts by item ID and leaves locked items where they are; like the game it does
-- not sort at all if an item was locked in the same moment.

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { settingsVersion = "1.1", realms = {}, options = {}, unsellable = { [500] = true, [900] = true } }

local BAGS, SIZE = 4, 4
local guid = 0
local function Fill(...)
	wipe(QN_ITEMS_AT)
	wipe(QN_LOCKS)
	for i = 1, select("#", ...) do
		local id = select(i, ...)
		if id then
			guid = guid + 1
			QN_ITEMS_AT[math.floor((i - 1) / SIZE) .. ":" .. ((i - 1) % SIZE + 1)] = { id = id, guid = "G" .. guid }
		end
	end
end
local function Order(n)
	local t = {}
	for i = 0, n - 1 do
		local it = QN_ITEMS_AT[math.floor(i / SIZE) .. ":" .. (i % SIZE + 1)]
		t[#t + 1] = it and it.id or "-"
	end
	return table.concat(t, " ")
end

C_Container.GetContainerNumSlots = function(bag) return bag <= BAGS and SIZE or 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = QN_ITEMS_AT[bag .. ":" .. slot]
	return it and { itemID = it.id, stackCount = 1, hyperlink = "item:" .. it.id, isLocked = QN_LOCKS[it.guid] or false }
end
local ignored = {}
C_Container.GetBagSlotFlag = function(bag, flag) return flag == Enum.BagSlotFlags.DisableAutoSort and ignored[bag] or false end
local held
local moved = 0
C_Container.PickupContainerItem = function(bag, slot)
	local key = bag .. ":" .. slot
	if held then
		QN_ITEMS_AT[held], QN_ITEMS_AT[key] = QN_ITEMS_AT[key], QN_ITEMS_AT[held]
		held = nil
		moved = moved + 1
		FireEvent("BAG_UPDATE", bag)
	else
		held = key
	end
end
local sorts = 0
local lockedAt
local lockItem = C_Item.LockItem
C_Item.LockItem = function(location)
	lockedAt = GetTime()
	lockItem(location)
end
C_Container.SortBags = function()
	sorts = sorts + 1
	if lockedAt == GetTime() then return end
	local free, list = {}, {}
	for bag = 0, BAGS do
		if not ignored[bag] then
			for slot = 1, SIZE do
				local key = bag .. ":" .. slot
				local it = QN_ITEMS_AT[key]
				if not (it and QN_LOCKS[it.guid]) then
					free[#free + 1] = key
					list[#list + 1] = it
				end
			end
		end
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	for i, key in ipairs(free) do QN_ITEMS_AT[key] = list[i] end
	FireEvent("BAG_UPDATE", 0)
end
-- the client reports locked items while sorting; ERRORS = what the player sees
local ERRORS = {}
UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
function UIErrorsFrame:TryDisplayMessage(_, message) ERRORS[#ERRORS + 1] = message end
UIErrorsFrame:SetScript("OnEvent", function(self, _, messageType, message) self:TryDisplayMessage(messageType, message) end)
local gameSort = C_Container.SortBags
C_Container.SortBags = function()
	if next(QN_LOCKS) then
		FireEvent("UI_ERROR_MESSAGE", 1, ERR_USE_LOCKED)
		FireEvent("UI_ERROR_MESSAGE", 2, "other")
	end
	gameSort()
end
local function Seen(what)
	local seen = table.concat(ERRORS, ",")
	wipe(ERRORS)
	Check(seen == "other", what .. ": only the other message is shown, once: " .. seen)
end
local button = BagItemAutoSortButton
button:SetScript("OnClick", function() C_Container.SortBags() end)

FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
Check(inv.options.unsellableFirst == true, "option on by default for existing data")

local function Wait(n)
	for _ = 1, n or 40 do
		AdvanceTime(0.1)
		RunTickers()
	end
	RunTimers()
end
local function Click()
	sorts, moved = 0, 0
	button:GetScript("PreClick")(button)
	button:GetScript("OnClick")(button)
	Wait()
end

Fill(300, 900, 100, 500, 200)
Click()
Check(Order(6) == "500 900 100 200 300 -", "marked items first, the others sorted: " .. Order(6))
Check(sorts == 2 and moved == 2, "sorted twice, two swaps")
Seen("two passes")
Check(next(QN_LOCKS) == nil, "locks released")

QN_ITEMS_AT["0:3"], QN_ITEMS_AT["1:1"] = QN_ITEMS_AT["1:1"], QN_ITEMS_AT["0:3"]
Click()
Check(Order(6) == "500 900 100 200 300 -", "sorted again: " .. Order(6))
Check(sorts == 2 and moved == 2, "marked items at the front already: same steps")
Seen("already at the front")
FireEvent("UI_ERROR_MESSAGE", 1, ERR_USE_LOCKED)
Check(#ERRORS == 1, "message shown again after sorting")
wipe(ERRORS)
Check(next(QN_LOCKS) == nil, "locks released again")

-- bag menu: SortBags without the button
Fill(300, 900, 100, 500, 200)
C_Container.SortBags()
Wait()
Check(Order(6) == "500 900 100 200 300 -", "bag menu: marked items first")

-- excluded bag
Fill(300, 900, 100, 200, 700, 500)
ignored[1] = true
Click()
Check(Order(6) == "900 100 200 300 700 500", "excluded bag untouched: " .. Order(6))
ignored[1] = nil

-- only the game sorts: option off, combat, merchant, nothing marked in the bags
local function GameOnly(what)
	Fill(300, 900, 100, 500, 200)
	Click()
	Check(sorts == 1 and moved == 0, what .. ": only the game sorts")
end
inv.options.unsellableFirst = false
GameOnly("option off")
Check(Order(5) == "100 200 300 500 900", "option off: order of the game")
inv.options.unsellableFirst = true
QN_COMBAT = true
GameOnly("combat")
QN_COMBAT = false
Fill(300, 900, 100, 500, 200)
wipe(ERRORS)   -- messages of the steps before
FireEvent("MERCHANT_SHOW")
AdvanceTime(1)
Click()
Check(sorts == 1 and moved == 0 and Order(5) == "100 900 200 500 300", "merchant: marked items stay where they are: " .. Order(5))
Seen("merchant")
FireEvent("MERCHANT_CLOSED")
Check(next(QN_LOCKS) == nil, "merchant closed: locks released")
Fill(300, 100, 200)
Click()
Check(sorts == 1 and Order(3) == "100 200 300", "nothing marked: only the game sorts")

-- combat begins while sorting: stops without locks left behind
Fill(300, 900, 100, 500, 200)
C_Container.SortBags()
Wait(8)
QN_COMBAT = true
Wait()
Check(next(QN_LOCKS) == nil, "combat while sorting: locks released")
QN_COMBAT = false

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
