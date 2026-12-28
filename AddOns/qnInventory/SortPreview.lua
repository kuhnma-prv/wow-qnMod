-- qnInventory: while the own sorting (UnsellableSort.lua) swaps the items, the open bags already show the
-- final layout, so that it looks like one pass as with the game's sorting.
-- An own button lies over every slot; Blizzard's button below is only made transparent (raw widget
-- method) and restored afterwards. The own buttons also keep clicks away from items on the move;
-- at the merchant that is their only purpose while the game sorts (shield).

local _, ns = ...

local covers = {}     -- own buttons, reused
local hidden = {}     -- [Blizzard's button] = its alpha before
ns.sortCovers, ns.sortHidden = covers, hidden   -- for tests

function ns.HideSortPreview()
	for _, cover in ipairs(covers) do
		cover:Hide()
	end
	for button, alpha in pairs(hidden) do
		button:SetAlpha(alpha)
	end
	wipe(hidden)
end

-- layout[bag][slot] = { link, count } or false (empty); slots that are missing stay as they are.
-- shield: the own buttons are invisible and Blizzard's stay visible; they only keep clicks away
-- (merchant, while the game sorts unlocked items, UnsellableSort.lua)
function ns.ShowSortPreview(layout, shield)
	ns.HideSortPreview()
	local n = 0
	local function Cover(frame)
		if not frame or not frame:IsShown() then return end
		for _, button in frame:EnumerateValidItems() do
			local bag = layout[button:GetBagID()]
			local entry = bag and bag[button:GetID()]
			if entry ~= nil then
				n = n + 1
				local cover = covers[n]
				if not cover then
					cover = ns.CreateItemButton(frame)
					cover.emptyBackgroundAtlas = "bags-item-slot64"
					covers[n] = cover
				end
				cover:SetParent(frame)
				cover:ClearAllPoints()
				cover:SetPoint("CENTER", button, "CENTER")
				cover:SetFrameLevel(button:GetFrameLevel() + 5)
				ns.SetItem(cover, entry or nil)
				cover:SetAlpha(shield and 0 or 1)
				cover:Show()
				if not shield then
					hidden[button] = button:GetAlpha()
					button:SetAlpha(0)
				end
			end
		end
	end
	Cover(ContainerFrameCombinedBags)
	for i = 1, NUM_CONTAINER_FRAMES do
		Cover(_G["ContainerFrame" .. i])
	end
end
