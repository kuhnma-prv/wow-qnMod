-- qnInventory: "no stopping" sign in the top right corner of items marked as unsellable (Unsellable.lua),
-- on Blizzard's bag, bank and equipment slots and in the views of qnInventory.
-- Own texture per button, kept in a table of this file; nothing is written into Blizzard's buttons.
-- Blizzard's slots are followed with hooksecurefunc on their update functions.

local ADDON, ns = ...

local TEXTURE = "Interface\\AddOns\\" .. ADDON .. "\\Media\\NoSale"
local SIZE = 16
local INSET = 3   -- distance to the edges of the slot

local signs = setmetatable({}, { __mode = "k" })   -- [button] = texture
local items = setmetatable({}, { __mode = "k" })   -- [button] = item ID last shown there
ns.unsellableSigns = signs   -- for tests

local function Update(button)
	local on = ns.IsUnsellable(items[button])
	local sign = signs[button]
	if on and not sign then
		sign = button:CreateTexture(nil, "OVERLAY", nil, 6)   -- above quality border and junk coin
		sign:SetTexture(TEXTURE)
		sign:SetSize(SIZE, SIZE)
		sign:SetPoint("TOPRIGHT", -INSET, -INSET)
		signs[button] = sign
	end
	if sign then
		sign:SetShown(on)
	end
end

-- itemID = nil: empty slot
function ns.UpdateUnsellableSign(button, itemID)
	items[button] = itemID
	Update(button)
end

local function ContainerItemID(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	return info and info.itemID
end

local function OnBagUpdate(frame)
	for _, button in frame:EnumerateValidItems() do
		ns.UpdateUnsellableSign(button, ContainerItemID(button:GetBagID(), button:GetID()))
	end
end

local function OnBankSlotRefresh(button)
	ns.UpdateUnsellableSign(button, ContainerItemID(button:GetBankTabID(), button:GetContainerSlotID()))
end

-- also called for the bag slots of the character window: only equipment
local function OnEquipmentUpdate(button)
	local slot = button:GetID()
	if slot >= INVSLOT_FIRST_EQUIPPED and slot <= INVSLOT_LAST_EQUIPPED then
		ns.UpdateUnsellableSign(button, GetInventoryItemID("player", slot))
	end
end

function ns.InitUnsellableSign()
	-- the bags exist already and carry their own copy of the mixin's functions
	hooksecurefunc(ContainerFrameCombinedBags, "UpdateItems", OnBagUpdate)
	for i = 1, NUM_CONTAINER_FRAMES do
		local frame = _G["ContainerFrame" .. i]
		if frame then
			hooksecurefunc(frame, "UpdateItems", OnBagUpdate)
		end
	end
	-- Forever's bank slots call this function through the mixin (CamelotBankPanelItemButtonMixin:Refresh)
	hooksecurefunc(BankPanelItemButtonMixin, "Refresh", OnBankSlotRefresh)
	hooksecurefunc("PaperDollItemSlotButton_Update", OnEquipmentUpdate)

	ns.OnDataChanged(function(kind)
		if kind == "unsellable" then
			for button in pairs(items) do
				Update(button)
			end
		end
	end)
end
