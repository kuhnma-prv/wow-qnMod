-- qnInventory: the order in which the game sorts the bags. The algorithm itself runs in the client and
-- is not accessible; these rules were derived from bags sorted by the game and the item data of the
-- build ("/qninv sortcheck" compares them with the game's sorting):
--   Hearthstone, then item classes ascending, within a class
--     consumables:       subclass descending, sell price, quality
--     trade goods:       subclass descending, item level, quality
--     weapons and armor: inventory type ascending, item level, quality (only few examples)
--     all others:        item level, quality
--   (price, level and quality descending), then item ID descending, larger stacks first.
--   Junk (poor quality) is kept apart: it fills the bags from the last slot backwards as in the
--   game's sorting (the order of the junk items among themselves is not verified).

local _, ns = ...

local HEARTHSTONE = 6948
local CLASS = Enum.ItemClass

-- Sort data of an item: { rank..., } with the additional fields reagent, maxStack and junk; nil: the
-- client has not loaded the item data yet
local cache = {}   -- [link] = data

function ns.SortData(id, link)
	local data = cache[link]
	if data then return data end
	local name, _, quality, level, _, _, _, maxStack, _, _, price, class, subclass, _, _, _, reagent = C_Item.GetItemInfo(link)
	if not name then return end
	if id == HEARTHSTONE then
		data = { -1, 0, 0, 0, 0 }
	elseif class == CLASS.Consumable then
		data = { class, -subclass, -price, -quality, 0 }
	elseif class == CLASS.Tradegoods then
		data = { class, -subclass, -level, -quality, 0 }
	elseif class == CLASS.Weapon or class == CLASS.Armor then
		data = { class, C_Item.GetItemInventoryTypeByID(id) or 0, -level, -quality, 0 }
	else
		data = { class, 0, -level, -quality, 0 }
	end
	data[5] = -id
	data.reagent, data.maxStack = reagent, maxStack
	data.junk = quality == Enum.ItemQuality.Poor
	cache[link] = data
	return data
end

-- a, b = entries with data, link and count
function ns.SortsBefore(a, b)
	for i = 1, 5 do
		if a.data[i] ~= b.data[i] then return a.data[i] < b.data[i] end
	end
	if a.link ~= b.link then return a.link < b.link end
	return a.count > b.count
end
