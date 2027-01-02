-- Scenario 13: qnInventory 0.6.0 - own sorting: junk (poor quality) fills the bags from the last slot of
-- the last normal bag backwards, the free slots stay between the other items and the junk.

Enum.ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Tradegoods = 7 }

-- class, subclass, inventory type, level, quality, price, stack
local DATA = {
	[6948] = { 15, 0, 0, 1, 1, 0, 1 },
	[2454] = { 0, 2, 0, 5, 1, 20, 20 },
	[4306] = { 7, 5, 0, 30, 1, 150, 20 },
	[3995] = { 4, 1, 16, 50, 0, 900, 1 },
	[11411] = { 0, 0, 0, 1, 0, 800, 1 },
	[4584] = { 15, 0, 0, 1, 0, 400, 5 },
	[3030] = { 6, 2, 24, 30, 1, 0, 200 },
}
C_Item.GetItemInfo = function(link)
	local id = tonumber(tostring(link):match("(%d+)$"))
	local d = DATA[id]
	if d then return "Item" .. id, link, d[5], d[4], 0, "", "", d[7], "", 0, d[6], d[1], d[2], 0, 0, nil, false end
end
C_Item.GetItemInventoryTypeByID = function(id) return DATA[id][3] end
C_Item.GetItemFamily = function(id) return id == 3030 and 1 or 0 end

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { settingsVersion = "1.1", realms = {}, options = {}, unsellable = { [6948] = true } }

-- bags 0-2 normal, bag 3 a quiver
local SIZE, QUIVER = 4, 3
local bags, excluded = {}, nil
C_Container.GetContainerNumSlots = function(bag) return bag <= QUIVER and SIZE or 0 end
C_Container.GetContainerNumFreeSlots = function(bag) return 0, bag == QUIVER and 1 or 0 end
C_Container.GetBagSlotFlag = function(bag, flag) return flag == Enum.BagSlotFlags.DisableAutoSort and bag == excluded end
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = bags[bag * SIZE + slot]
	return it and { itemID = it[1], stackCount = it[2], hyperlink = "item:" .. it[1], isLocked = false }
end
local held, moves, bad = nil, 0, 0
C_Container.PickupContainerItem = function(bag, slot)
	local i = bag * SIZE + slot
	if not held then
		if bags[i] then held = i else bad = bad + 1 end
		return
	end
	local src, it = bags[held], bags[i]
	moves = moves + 1
	if it and it[1] == src[1] and it[2] < DATA[it[1]][7] then
		local n = math.min(DATA[it[1]][7] - it[2], src[2])
		it[2], src[2] = it[2] + n, src[2] - n
		if src[2] == 0 then bags[held] = nil end
	else
		bags[held], bags[i] = it, src
	end
	held = nil
	FireEvent("BAG_UPDATE", bag)
end
ClearCursor = function() held = nil end
local sorts = 0
C_Container.SortBags = function() sorts = sorts + 1 end
local button = BagItemAutoSortButton
button:SetScript("OnClick", function() C_Container.SortBags() end)
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
inv.options.unsellableFirst = true

-- items = { [position] = id or { id, count } }; sorts them and returns the slots, bags separated by "|"
local function Sort(items)
	wipe(bags)
	for i, it in pairs(items) do bags[i] = type(it) == "table" and it or { it, 1 } end
	moves, bad, sorts = 0, 0, 0
	button:GetScript("OnClick")(button)
	for _ = 1, 60 do
		AdvanceTime(0.1)
		RunTickers()
	end
	local t = {}
	for i = 1, SIZE * (QUIVER + 1) do
		local it = bags[i]
		t[#t + 1] = (it and it[1] .. (it[2] > 1 and "x" .. it[2] or "") or "-") .. (i % SIZE == 0 and i < SIZE * (QUIVER + 1) and " |" or "")
	end
	return table.concat(t, " ")
end

local MIXED = { [1] = 11411, [2] = 4306, [4] = 3995, [5] = 6948, [6] = 4584, [9] = 2454, [10] = 3030 }
local got = Sort(MIXED)
Check(got == "6948 2454 4306 - | - - - - | - 4584 3995 11411 | 3030 - - -", "junk at the end, free slots before it: " .. got)
Check(sorts == 0 and bad == 0, "own sorting, no refused move")
local again = {}
for i, it in pairs(bags) do again[i] = it end
Sort(again)
Check(moves == 0, "sorted already: nothing moves")

got = Sort({ [1] = { 4584, 3 }, [2] = 6948, [3] = { 4584, 4 } })
Check(got == "6948 - - - | - - - - | - - 4584x2 4584x5 | - - - -", "junk stacks are merged: " .. got)

-- full bags
local full = { 11411, 4306, 3995, 2454, 11411, 6948, 2454, 3995, 11411, 4306, 11411, 3995 }
for i = 1, #full do full[i] = { full[i], DATA[full[i]][7] } end
got = Sort(full)
Check(got == "6948 2454x20 2454x20 4306x20 | 4306x20 3995 3995 3995 | 11411 11411 11411 11411 | - - - -", "full bags: " .. got)
Check(bad == 0, "full bags: no refused move")

-- marked junk counts as marked
qnInventoryDB.unsellable[4584] = true
got = Sort(MIXED)
Check(got:find("^6948 4584 2454 4306 |") and got:find("| %- %- 3995 11411 |"), "marked junk stays at the front: " .. got)
qnInventoryDB.unsellable[4584] = nil

-- last bag excluded from cleanup: junk goes to the end of the last sorted bag
excluded = 2
got = Sort({ [1] = 11411, [2] = 6948, [3] = 2454, [9] = 3995 })
Check(got == "6948 2454 - - | - - - 11411 | 3995 - - - | - - - -", "excluded bag untouched: " .. got)

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
