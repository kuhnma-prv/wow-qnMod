-- Scenario 10: qnInventory 0.5.0 - own sorting with the order of the game (SortOrder.lua): the items move
-- directly to their final slots, the game does not sort. Item data and orders are real (bags sorted by
-- the game, item tables of build 1.60.1.71619).

Enum.ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Tradegoods = 7 }
SOUNDKIT = SOUNDKIT or {}

-- class, subclass, inventory type, level, quality, price, stack, reagent
local DATA = {
	[6948] = { 15, 0, 0, 1, 1, 0, 1, false },
	[255663] = { 0, 8, 0, 1, 1, 4, 50, false },
	[263509] = { 0, 5, 0, 15, 1, 100, 20, false },
	[6888] = { 0, 5, 0, 10, 1, 10, 20, false },
	[275067] = { 0, 4, 0, 15, 2, 75, 5, false },
	[274947] = { 0, 4, 0, 15, 2, 75, 5, false },
	[275069] = { 0, 4, 0, 15, 1, 75, 5, false },
	[213564] = { 0, 4, 0, 15, 1, 37, 5, false },
	[3013] = { 0, 4, 0, 10, 1, 25, 5, false },
	[1181] = { 0, 4, 0, 10, 1, 25, 5, false },
	[211854] = { 0, 4, 0, 20, 1, 15, 1, false },
	[2454] = { 0, 2, 0, 5, 1, 20, 20, false },
	[6256] = { 2, 20, 17, 1, 1, 4, 1, false },
	[6218] = { 7, 12, 0, 5, 1, 24, 1, false },
	[4306] = { 7, 5, 0, 30, 1, 150, 20, true },
	[2997] = { 7, 5, 0, 25, 1, 100, 20, true },
	[2321] = { 7, 5, 0, 20, 1, 25, 20, true },
	[2592] = { 7, 5, 0, 15, 1, 33, 20, true },
	[2996] = { 7, 5, 0, 10, 1, 40, 20, true },
	[263511] = { 9, 5, 0, 15, 1, 50, 1, false },
	[257941] = { 12, 0, 0, 1, 1, 0, 20, false },
	[254584] = { 12, 0, 0, 1, 1, 0, 1, false },
	[6530] = { 0, 8, 0, 20, 1, 25, 20, false },
	[279978] = { 0, 8, 0, 4, 1, 0, 20, false },
	[2581] = { 0, 7, 0, 1, 1, 20, 20, false },
	[4265] = { 0, 6, 0, 30, 1, 650, 10, false },
	[252437] = { 0, 6, 0, 15, 2, 0, 10, false },
	[3665] = { 0, 5, 0, 25, 1, 150, 20, false },
	[1017] = { 0, 5, 0, 25, 1, 100, 20, false },
	[5480] = { 0, 5, 0, 25, 1, 95, 20, false },
	[1708] = { 0, 5, 0, 35, 1, 50, 20, false },
	[1205] = { 0, 5, 0, 25, 1, 25, 20, false },
	[954] = { 0, 4, 0, 20, 1, 50, 5, false },
	[929] = { 0, 1, 0, 22, 1, 75, 5, false },
	[7005] = { 2, 14, 13, 4, 1, 2, 1, false },
	[12225] = { 2, 20, 17, 10, 1, 187, 1, false },
	[209849] = { 5, 0, 0, 25, 1, 0, 1, false },
	[209848] = { 5, 0, 0, 25, 1, 0, 1, false },
	[279996] = { 12, 0, 0, 1, 1, 0, 1, false },
	[5731] = { 12, 0, 0, 1, 1, 0, 1, false },
	[5505] = { 12, 0, 0, 1, 1, 0, 1, false },
	[2712] = { 12, 0, 0, 1, 1, 0, 1, false },
	[2250] = { 12, 0, 0, 1, 1, 0, 1, false },
	[2162] = { 12, 0, 0, 1, 1, 0, 1, false },
	[11135] = { 7, 12, 0, 35, 2, 1, 20, true },
	[11137] = { 7, 12, 0, 35, 1, 1, 20, true },
	[11134] = { 7, 12, 0, 30, 2, 1, 20, true },
	[11084] = { 7, 12, 0, 25, 3, 1, 20, true },
	[11082] = { 7, 12, 0, 25, 2, 1, 20, true },
	[11083] = { 7, 12, 0, 25, 1, 1, 20, true },
	[10978] = { 7, 12, 0, 20, 3, 1, 20, true },
	[10998] = { 7, 12, 0, 20, 2, 1, 20, true },
	[3030] = { 6, 2, 24, 30, 1, 0, 200, false },
}
C_Item.GetItemInfo = function(link)
	local id = tonumber(tostring(link):match("(%d+)$"))
	local d = DATA[id]
	if d then return "Item" .. id, link, d[5], d[4], 0, "", "", d[7], "", 0, d[6], d[1], d[2], 0, 0, nil, d[8] end
end
C_Item.GetItemInventoryTypeByID = function(id) return DATA[id][3] end
C_Item.GetItemFamily = function(id) return id == 3030 and 1 or 0 end

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { settingsVersion = "1.1", realms = {}, options = {}, unsellable = { [2997] = true, [6948] = true } }

local BAGS = {}      -- [bag] = { size, [slot] = { id, count } }
local QUIVER = 4
local locks = {}
local flags = {}
C_Container.GetContainerNumSlots = function(bag) return BAGS[bag] and BAGS[bag].size or 0 end
C_Container.GetContainerNumFreeSlots = function(bag) return 0, bag == QUIVER and 1 or 0 end
C_Container.GetBagSlotFlag = function(bag, flag) return flags[bag] == flag end
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = BAGS[bag] and BAGS[bag][slot]
	return it and { itemID = it[1], stackCount = it[2], hyperlink = "item:" .. it[1], isLocked = locks[it] or false }
end
local function Allowed(bag, it)
	if not it then return true end
	if bag == 5 then return DATA[it[1]][8] end
	return bag ~= QUIVER or it[1] == 3030
end
local held, rounds, lastRound, bad = nil, 0, nil, 0
C_Container.PickupContainerItem = function(bag, slot)
	local it = BAGS[bag][slot]
	if it and locks[it] then bad = bad + 1 end
	if not held then
		if not it then bad = bad + 1 else held = { bag, slot } end
		return
	end
	local src = BAGS[held[1]][held[2]]
	local max = DATA[src[1]][7]
	if not Allowed(bag, src) or not Allowed(held[1], it) then
		bad = bad + 1
	elseif it and it[1] == src[1] and it[2] < max then
		local n = math.min(max - it[2], src[2])
		it[2], src[2] = it[2] + n, src[2] - n
		if src[2] == 0 then BAGS[held[1]][held[2]] = nil end
	else
		BAGS[held[1]][held[2]], BAGS[bag][slot] = it, src
	end
	if it then locks[it] = true end
	locks[src] = true
	held = nil
	if lastRound ~= GetTime() then rounds, lastRound = rounds + 1, GetTime() end
	FireEvent("BAG_UPDATE", bag)
end
ClearCursor = function() held = nil end

local sorts = 0
C_Container.SortBags = function() sorts = sorts + 1 end
local button = BagItemAutoSortButton
button:SetScript("OnClick", function() C_Container.SortBags() end)
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)

local function Wait()
	for _ = 1, 60 do
		AdvanceTime(0.1)
		RunTickers()
		AdvanceTime(0.01)
		wipe(locks)
	end
end
local function Click()
	sorts, rounds, bad = 0, 0, 0
	button:GetScript("PreClick")(button)
	button:GetScript("OnClick")(button)
	Wait()
end
local seed = 7
local function Random(n)
	seed = (seed * 1103 + 12345) % 65536
	return seed % n + 1
end
-- Puts the stacks shuffled into the given bags
local function Shuffle(bags, stacks)
	local slots = {}
	for _, bag in ipairs(bags) do
		for slot = 1, BAGS[bag].size do slots[#slots + 1] = { bag, slot } end
	end
	for _, stack in ipairs(stacks) do
		local s = table.remove(slots, Random(#slots))
		BAGS[s[1]][s[2]] = { stack[1], stack[2] }
	end
end
local function Stacks(ids)
	local t = {}
	for i, id in ipairs(ids) do t[i] = { id, 1 } end
	return t
end
local function Order(...)
	local t = {}
	for i = 1, select("#", ...) do
		local bag = select(i, ...)
		for slot = 1, BAGS[bag].size do
			local it = BAGS[bag][slot]
			t[#t + 1] = it and (it[2] > 1 and it[1] .. "x" .. it[2] or tostring(it[1])) or "-"
		end
	end
	return (table.concat(t, " "):gsub("[ %-]+$", ""))
end
local function Bags(...)
	wipe(BAGS)
	for i = 1, select("#", ...) do BAGS[i - 1] = { size = (select(i, ...)) } end
end

-- real orders of the game
local MAGE = { 6948, 255663, 263509, 6888, 275067, 274947, 275069, 213564, 3013, 1181, 211854, 2454, 6256, 6218, 4306, 2997, 2321, 2592, 2996, 263511, 257941, 254584 }
local HUNTER = { 6948, 6530, 279978, 2581, 4265, 252437, 3665, 1017, 5480, 1708, 1205, 954, 929, 7005, 12225, 209849, 209848, 279996, 5731, 5505, 2712, 2250, 2162 }
inv.options.unsellableFirst = true
Bags(16, 10)
Shuffle({ 0, 1 }, Stacks(MAGE))
Click()
local want = { 6948, 2997 }
for _, id in ipairs(MAGE) do
	if id ~= 6948 and id ~= 2997 then want[#want + 1] = id end
end
Check(Order(0, 1) == table.concat(want, " "), "mage: marked first, the rest in the game's order: " .. Order(0, 1))
Check(sorts == 0, "the game does not sort")
Check(rounds <= 2 and bad == 0, "two rounds, no refused move: " .. rounds .. "/" .. bad)
Click()
Check(rounds == 0 and sorts == 0, "sorted already: nothing moves")

Bags(#HUNTER)
Shuffle({ 0 }, Stacks(HUNTER))
Click()
Check(Order(0) == table.concat(HUNTER, " "), "hunter, full bag: " .. Order(0))
Check(rounds <= 2 and bad == 0, "full bag: two rounds: " .. rounds)

-- partial stacks are merged, larger stacks first
Bags(12)
Shuffle({ 0 }, { { 4306, 13 }, { 4306, 20 }, { 4306, 9 }, { 4306, 3 }, { 6948, 1 }, { 2592, 4 }, { 2592, 5 } })
Click()
Check(Order(0) == "6948 4306x20 4306x20 4306x5 2592x9", "stacks merged: " .. Order(0))
Check(bad == 0, "stacks: no refused move")

-- open bag: shows the final layout from the click on, Blizzard's slots are restored afterwards
Bags(4)
BAGS[0][1], BAGS[0][2], BAGS[0][3] = { 4306, 13 }, { 4306, 9 }, { 6948, 1 }
local buttons = {}
for slot = 1, 4 do
	local b = CreateFrame("Button")
	b.GetBagID = function() return 0 end
	b:SetID(slot)
	b:SetAlpha(slot == 2 and 0.5 or 1)
	buttons[slot] = b
end
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs(buttons) end
ContainerFrameCombinedBags:Show()
local function Covers()
	local t = {}
	for i, c in ipairs(inv.sortCovers) do t[i] = c:IsShown() and (c.link or "-") or "hidden" end
	return table.concat(t, " ")
end
button:GetScript("OnClick")(button)
Check(Covers() == "item:6948 item:4306 item:4306 -", "preview: final layout at once: " .. Covers())
Check(buttons[1]:GetAlpha() == 0 and buttons[4]:GetAlpha() == 0, "preview: Blizzard's slots transparent")
Wait()
Check(Order(0) == "6948 4306x20 4306x2", "preview: the bags reach the shown layout: " .. Order(0))
Check(Covers() == "hidden hidden hidden hidden", "preview: gone after sorting")
Check(buttons[1]:GetAlpha() == 1 and buttons[2]:GetAlpha() == 0.5, "preview: Blizzard's slots restored")
BAGS[0][1], BAGS[0][3] = BAGS[0][3], BAGS[0][1]
button:GetScript("OnClick")(button)
Check(buttons[1]:GetAlpha() == 0, "preview: shown again")
QN_COMBAT = true
Wait()
QN_COMBAT = false
Check(buttons[1]:GetAlpha() == 1 and Covers() == "hidden hidden hidden hidden", "preview: gone when combat begins")
ContainerFrameCombinedBags:Hide()

-- reagent bag and quiver, all bags full: reagents and arrows move there, nothing else
Bags(14, 6, 0, 0, 4, 8)
local reagents = { 11135, 11137, 11134, 11084, 11082, 11083, 10978, 10998 }
local stacks = Stacks(reagents)
for _, id in ipairs({ 6948, 255663, 263509, 6888, 275067, 274947, 275069, 213564, 3013, 1181, 211854, 2454, 6256, 6218, 4306 }) do stacks[#stacks + 1] = { id, 1 } end
stacks[#stacks + 1] = { 3030, 200 }
stacks[#stacks + 1] = { 3030, 150 }
BAGS[5][1], BAGS[5][2] = { 4306, 20 }, { 2592, 1 }
BAGS[4][3] = { 3030, 60 }
BAGS[0][1] = { 2321, 1 }
for i = 1, 6 do
	BAGS[5][i + 2] = { table.remove(stacks, 1)[1], 1 }
end
Shuffle({ 1 }, { table.remove(stacks), table.remove(stacks), table.remove(stacks), table.remove(stacks), table.remove(stacks), table.remove(stacks) })
for slot = 2, 14 do BAGS[0][slot] = table.remove(stacks) end
Click()
Check(Order(5) == table.concat(reagents, " "), "reagent bag: the first reagents: " .. Order(5))
Check(Order(4) == "3030x200 3030x200 3030x10", "quiver: arrows: " .. Order(4))
Check(Order(0, 1):find("^6948 255663 ") and Order(0, 1):find(" 4306x20 4306 2321 2592$"), "normal bags: the rest: " .. Order(0, 1))
Check(bad == 0, "special bags: no refused move: " .. bad)

-- the game sorts itself: nothing marked, assigned item type, option off, data not loaded, combat
local function GameSorts(what)
	Bags(8)
	Shuffle({ 0 }, Stacks({ 6948, 4306, 2592, 1017 }))
	Click()
	Check(sorts == 1, what .. ": the game sorts")
	Check(bad == 0, what .. ": no refused move")
end
flags[1] = Enum.BagSlotFlags.ClassConsumables
GameSorts("assigned item type")
flags[1] = nil
inv.options.unsellableFirst = false
GameSorts("option off")
inv.options.unsellableFirst = true
QN_COMBAT = true
GameSorts("combat")
QN_COMBAT = false
local saved = DATA[1205]
DATA[1205] = nil
Bags(8)
Shuffle({ 0 }, Stacks({ 6948, 1205 }))
inv.SortData = (function(old) return function(id, link) if id ~= 1205 then return old(id, link) end end end)(inv.SortData)
Click()
Check(sorts == 1, "item data not loaded: the game sorts")
DATA[1205] = saved
Bags(8)
Shuffle({ 0 }, Stacks({ 4306, 2592, 1017 }))
Click()
Check(sorts == 1 and rounds == 0, "nothing marked: only the game sorts")

-- developer check: compares with the game's result, marks ignored
Bags(5)
BAGS[0][1], BAGS[0][2], BAGS[0][3] = { 6948, 1 }, { 1017, 1 }, { 2997, 1 }
sorts, rounds = 0, 0
SlashCmdList.QNINVENTORY("sortcheck")
Wait()
Check(sorts == 1 and rounds == 0, "sortcheck: the game sorts, nothing is moved")
local function Result() return qnInventoryDB.sortChecks and qnInventoryDB.sortChecks[UnitGUID("player") or "?"] end
Check(#Result() == 5 and Result()[2] == "0:2 item:1017#1 | item:1017#1", "sortcheck: result stored per character: " .. tostring(Result()[2]))

-- item data arrive late: the check waits; combat: it says that it stopped
local sortData, printed = inv.SortData, {}
inv.Print = function(text) printed[#printed + 1] = text end
qnInventoryDB.sortChecks = nil
inv.SortData = function() end
SlashCmdList.QNINVENTORY("sortcheck")
Wait()
Check(Result() == nil, "sortcheck: waits for the item data")
inv.SortData = sortData
Wait()
Check(Result() ~= nil, "sortcheck: result after the item data arrived")
wipe(printed)
SlashCmdList.QNINVENTORY("sortcheck")
QN_COMBAT = true
Wait()
QN_COMBAT = false
Check(#printed == 2 and printed[2]:find("stopped"), "sortcheck: says that it stopped")

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
