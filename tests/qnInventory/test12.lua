-- Scenario 12: qnInventory 0.5.2 - "Clean Up Bags" at the merchant with the own sorting: the marked items
-- are locked there. While the sorting runs, the locks in the sorted bags are suspended and own buttons
-- over the slots keep clicks away; afterwards the items are locked again. Marked equipment and bags
-- excluded from cleanup stay locked all the time.

Enum.ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Tradegoods = 7 }

-- class, subclass, inventory type, level, quality, price, stack, reagent (real data, see scenario 10)
local DATA = {
	[6948] = { 15, 0, 0, 1, 1, 0, 1, false },
	[2454] = { 0, 2, 0, 5, 1, 20, 20, false },
	[4306] = { 7, 5, 0, 30, 1, 150, 20, true },
	[2997] = { 7, 5, 0, 25, 1, 100, 20, true },
	[2592] = { 7, 5, 0, 15, 1, 33, 20, true },
	[6256] = { 2, 20, 17, 1, 1, 4, 1, false },
}
C_Item.GetItemInfo = function(link)
	local id = tonumber(tostring(link):match("(%d+)$"))
	local d = DATA[id]
	if d then return "Item" .. id, link, d[5], d[4], 0, "", "", d[7], "", 0, d[6], d[1], d[2], 0, 0, nil, d[8] end
end
C_Item.GetItemInventoryTypeByID = function(id) return DATA[id][3] end
C_Item.GetItemFamily = function() return 0 end

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { settingsVersion = "1.1", realms = {}, options = {},
	unsellable = { [2997] = true, [6948] = true, [6256] = true } }

-- bags 0 and 1 are sorted, bag 2 is excluded from cleanup
local SIZE, EXCLUDED = 4, 2
local guid = 0
local function Put(key, id)
	guid = guid + 1
	QN_ITEMS_AT[key] = { id = id, count = 1, guid = "G" .. guid }
end
local function Fill(...)
	wipe(QN_ITEMS_AT)
	wipe(QN_LOCKS)
	for i = 1, select("#", ...) do
		local id = select(i, ...)
		if id then Put(math.floor((i - 1) / SIZE) .. ":" .. ((i - 1) % SIZE + 1), id) end
	end
	Put(EXCLUDED .. ":1", 2997)   -- marked, in the excluded bag
	Put("equip:16", 6256)         -- marked, equipped
end
local function Order()
	local t = {}
	for i = 1, 2 * SIZE do
		local it = QN_ITEMS_AT[math.floor((i - 1) / SIZE) .. ":" .. ((i - 1) % SIZE + 1)]
		t[i] = it and tostring(it.id) or "-"
	end
	return (table.concat(t, " "):gsub("[ %-]+$", ""))
end
-- "bag:slot" or "equip:slot" of every locked item
local function Locked()
	local t = {}
	for key, it in pairs(QN_ITEMS_AT) do
		if QN_LOCKS[it.guid] then t[#t + 1] = key .. "=" .. it.id end
	end
	table.sort(t)
	return table.concat(t, " ")
end

C_Container.GetContainerNumSlots = function(bag) return bag <= EXCLUDED and SIZE or 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = QN_ITEMS_AT[bag .. ":" .. slot]
	return it and { itemID = it.id, stackCount = it.count, hyperlink = "item:" .. it.id, isLocked = QN_LOCKS[it.guid] or false }
end
C_Container.GetBagSlotFlag = function(bag, flag) return flag == Enum.BagSlotFlags.DisableAutoSort and bag == EXCLUDED end

local held, bad = nil, 0
local swapped = {}   -- [guid] = true: locked by a swap until the server confirms it
C_Container.PickupContainerItem = function(bag, slot)
	local key = bag .. ":" .. slot
	local it = QN_ITEMS_AT[key]
	if it and QN_LOCKS[it.guid] then bad = bad + 1 end   -- locked items cannot be moved
	if not held then
		if not it then bad = bad + 1 else held = key end
		return
	end
	local src = QN_ITEMS_AT[held]
	QN_ITEMS_AT[held], QN_ITEMS_AT[key] = it, src
	for _, moved in pairs({ it, src }) do
		QN_LOCKS[moved.guid], swapped[moved.guid] = true, true
	end
	held = nil
	FireEvent("BAG_UPDATE", bag)
end
ClearCursor = function() held = nil end

local sorts = 0
C_Container.SortBags = function() sorts = sorts + 1 end
local button = BagItemAutoSortButton
button:SetScript("OnClick", function() C_Container.SortBags() end)

-- the open bags: Blizzard's slots of bag 0
local slots = {}
for slot = 1, SIZE do
	local b = CreateFrame("Button")
	b.GetBagID = function() return 0 end
	b:SetID(slot)
	slots[slot] = b
end
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs(slots) end
ContainerFrameCombinedBags:Show()
local function Covers()
	local shown, alpha = 0, nil
	for _, c in ipairs(inv.sortCovers) do
		if c:IsShown() then shown, alpha = shown + 1, c:GetAlpha() end
	end
	return shown, alpha
end

FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)

local function Step()
	AdvanceTime(0.1)
	RunTickers()
	AdvanceTime(0.01)
	for g in pairs(swapped) do QN_LOCKS[g] = nil end
	wipe(swapped)
end
local function Wait()
	for _ = 1, 60 do Step() end
	RunTimers()
end

local ALWAYS = "2:1=2997 equip:16=6256"   -- excluded bag and equipment

---------------------------------------------------------------------------
-- Own sorting at the merchant
---------------------------------------------------------------------------
Fill(2592, 2997, 4306, 6948, 2454)
FireEvent("MERCHANT_SHOW")
Check(Locked() == "0:2=2997 0:4=6948 " .. ALWAYS, "merchant: all marked items locked: " .. Locked())

LAST_ERROR = nil
sorts, bad = 0, 0
button:GetScript("OnClick")(button)
Check(Locked() == ALWAYS, "while sorting: only the excluded bag and the equipment stay locked: " .. Locked())
local shown, alpha = Covers()
Check(shown == SIZE and alpha == 1 and slots[1]:GetAlpha() == 0, "while sorting: the final layout covers the slots")
Check(inv.sortCovers[1].link == "item:6948", "preview shows the final layout: " .. tostring(inv.sortCovers[1].link))
Step()
Check(Locked():find(ALWAYS, 1, true) ~= nil, "while sorting: the excluded bag and the equipment are still locked")
Wait()
Check(Order() == "6948 2997 2454 4306 2592", "merchant: marked first, the rest in the game's order: " .. Order())
Check(sorts == 0 and bad == 0, "merchant: own sorting, no locked item moved: " .. sorts .. "/" .. bad)
Check(Locked() == "0:1=6948 0:2=2997 " .. ALWAYS, "merchant: locked again at the new slots: " .. Locked())
Check(Covers() == 0 and slots[1]:GetAlpha() == 1, "merchant: covers gone after sorting")
Check(LAST_ERROR == nil, "merchant: no message for the moves of the sorting")

-- afterwards the protection works as before
C_Container.UseContainerItem(0, 1)
Check(LAST_ERROR ~= nil, "merchant: message for a marked item after sorting")

---------------------------------------------------------------------------
-- The game sorts at the merchant (item data missing): invisible shield over the slots
---------------------------------------------------------------------------
local sortData = inv.SortData
inv.SortData = function() end
Fill(2592, 2997, 4306, 6948, 2454)
FireEvent("BAG_UPDATE_DELAYED")
RunTimers()
sorts, bad = 0, 0
button:GetScript("OnClick")(button)
Check(sorts == 0, "shield: the game does not sort while the items are locked")
Check(Locked() == ALWAYS, "shield: bags unlocked at once: " .. Locked())
shown, alpha = Covers()
Check(shown == SIZE and alpha == 0 and slots[1]:GetAlpha() == 1, "shield: invisible buttons over the slots, Blizzard's stay visible")
Wait()
Check(sorts == 1, "shield: the game sorts once: " .. sorts)
-- the emulated game does not move anything; the correction puts the marked items first
Check(Order() == "2997 6948 2592 4306 2454" and bad == 0, "shield: marked items first, no locked item moved: " .. Order())
Check(Locked() == "0:1=2997 0:2=6948 " .. ALWAYS, "shield: locked again afterwards: " .. Locked())
Check(Covers() == 0, "shield: gone after sorting")
inv.SortData = sortData

---------------------------------------------------------------------------
-- The sorting stops (item on the cursor): locked again at once
---------------------------------------------------------------------------
Fill(2592, 2997, 4306, 6948, 2454)
FireEvent("BAG_UPDATE_DELAYED")
RunTimers()
button:GetScript("OnClick")(button)
Check(Locked() == ALWAYS, "stop: unlocked while sorting")
QN_CURSOR = { type = "item", id = 4306 }
Step()
QN_CURSOR = nil
Check(Locked():find("=6948", 1, true) ~= nil and Covers() == 0, "stop: locked again, covers gone: " .. Locked())

---------------------------------------------------------------------------
-- The merchant closes while sorting, then opens again: nothing stays unlocked
---------------------------------------------------------------------------
FireEvent("MERCHANT_CLOSED")
Check(Locked() == "", "merchant closed: nothing locked")
Wait()
FireEvent("MERCHANT_SHOW")
Check(Locked():find("=6948", 1, true) ~= nil and Locked():find(ALWAYS, 1, true) ~= nil, "merchant again: marked items locked: " .. Locked())

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
