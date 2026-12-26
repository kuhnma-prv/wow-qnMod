-- qnInventory: options page "Unsellable Items" - list of the items marked as unsellable
-- (Unsellable.lua) with a button to remove the mark.

local _, ns = ...
local L = ns.L
local UI = qnCore.UI

local ROW_HEIGHT, ICON_SIZE = 30, 24

local page, empty
local rows = {}
ns.unsellableRows = rows   -- for tests

local function SortedItems()
	local list = {}
	for itemID in pairs(ns.unsellable) do
		list[#list + 1] = { id = itemID, name = C_Item.GetItemInfo(itemID) or "" }
	end
	table.sort(list, function(a, b)
		local order = strcmputf8i(a.name, b.name)
		if order == 0 then
			return a.id < b.id
		end
		return order < 0
	end)
	return list
end

local function CreateRow(i)
	local row = CreateFrame("Frame", nil, page.content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", rows[i - 1] or page.top, "BOTTOMLEFT", 0, i == 1 and -14 or 0)
	row:SetPoint("RIGHT", page.content, "RIGHT", -16, 0)
	UI.Stripe(row, i)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON_SIZE, ICON_SIZE)
	row.icon:SetPoint("LEFT", 6, 0)
	row.remove = UI.Button(row, L["Remove"], 110, function()
		ns.SetUnsellable(row.itemID, false)
	end)
	row.remove:SetHeight(22)
	row.remove:SetPoint("RIGHT", -6, 0)
	row.label = UI.Text(row, "GameFontHighlight")
	row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.label:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
	row.label:SetWordWrap(false)

	row:EnableMouse(true)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_CURSOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	rows[i] = row
	return row
end

local function Fill()
	local list = SortedItems()
	for i, item in ipairs(list) do
		local row = rows[i] or CreateRow(i)
		row.itemID = item.id
		row.icon:SetTexture(C_Item.GetItemIconByID(item.id))
		row.label:SetText(ns.ItemText(item.id))
		row:Show()
		if item.name == "" then
			-- name not loaded yet: fill again once it is available
			Item:CreateFromItemID(item.id):ContinueOnItemLoad(page.RefreshLater)
		end
	end
	for i = #list + 1, #rows do
		rows[i]:Hide()
	end
	empty:SetShown(#list == 0)
	page.Fit()
end

function ns.CreateUnsellablePage(category)
	page = UI.Page(L["Unsellable Items"], { desc =
		L["Marked items cannot be sold: they are locked while a merchant is open. Alt-right-click an item in your bags or equipment to mark it or to remove the mark. A mark applies to all items of the same kind on all characters."],
		refresh = Fill, parent = category })
	page.RefreshLater = qnCore.Debounce(page.Refresh)
	ns.unsellablePage = page

	empty = UI.Text(page.content, "GameFontDisable", L["No items are marked as unsellable."])
	empty:SetPoint("TOPLEFT", page.top, "BOTTOMLEFT", 0, -20)

	ns.OnDataChanged(function(kind)
		if kind == "unsellable" then
			page.Refresh()
		end
	end)
end
