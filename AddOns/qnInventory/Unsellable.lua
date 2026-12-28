-- qnInventory: items marked as "unsellable" cannot be sold to a merchant.
--   * Marking: Alt-right-click on an item in the bags, the bank or the equipment opens a context menu
--     (a plain right-click uses or sells the item). The mark applies per item ID and account-wide
--     (qnInventoryDB.unsellable).
--   * Protection: while a merchant is open, marked items are locked with C_Item.LockItem, as Blizzard
--     does with items in the auction house. The client then refuses to sell or pick them up
--     (confirmed in game). Nothing of Blizzard's click handling is replaced (taint). While the bags
--     are being sorted the locks in the bags are suspended (ns.SuspendLocks): locked items cannot be moved.
--   * "Sell all junk" runs entirely in the client; it is cancelled if it would include a marked item.
-- Options page with the list of marked items: UnsellablePage.lua; sign on the items: UnsellableSign.lua;
-- sorting: UnsellableSort.lua

local _, ns = ...
local L = ns.L

local merchantOpen = false
local locked = {}   -- [item GUID] = true: locked by this file
local unlocked      -- function(bag): true = the items of this bag stay unlocked for now (ns.SuspendLocks)

function ns.IsUnsellable(itemID)
	return itemID ~= nil and ns.unsellable[itemID] == true
end

---------------------------------------------------------------------------
-- Locking
---------------------------------------------------------------------------

-- Calls fn(location, bag) for every item in the bags and in the equipment (bag = nil)
local function ForEachItem(fn)
	local function Visit(location, bag)
		if C_Item.DoesItemExist(location) then
			fn(location, bag)
		end
	end
	for bag = Enum.BagIndex.Backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			Visit(ItemLocation:CreateFromBagAndSlot(bag, slot), bag)
		end
	end
	for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
		Visit(ItemLocation:CreateFromEquipmentSlot(slot))
	end
end

-- Locks the marked items while a merchant is open and releases all others locked here.
-- Items that are already locked (e.g. on the cursor) are left alone; ITEM_UNLOCKED follows.
-- Bags that are being sorted stay unlocked meanwhile (ns.SuspendLocks), the equipment never.
local function Sync()
	if not merchantOpen and not next(locked) then return end
	ForEachItem(function(location, bag)
		local guid = C_Item.GetItemGUID(location)
		local free = bag ~= nil and unlocked ~= nil and unlocked(bag)
		if merchantOpen and not free and ns.IsUnsellable(C_Item.GetItemID(location)) then
			if not C_Item.IsLocked(location) then
				C_Item.LockItem(location)
				locked[guid] = true
			end
		elseif locked[guid] then
			locked[guid] = nil
			C_Item.UnlockItem(location)
		end
	end)
	if not merchantOpen then
		wipe(locked)
	end
end

local function OnMerchantShow()
	merchantOpen = true
	-- an item already on the cursor could still be dropped on the merchant
	local cursor = C_Cursor.GetCursorItem()
	if cursor and C_Item.DoesItemExist(cursor) and ns.IsUnsellable(C_Item.GetItemID(cursor)) then
		ClearCursor()
	end
	Sync()
end

local function OnMerchantClosed()
	merchantOpen = false
	Sync()
end

function ns.IsMerchantOpen()
	return merchantOpen
end

-- Sorting (UnsellableSort.lua): neither the game nor an addon can move locked items. While it runs,
-- the marked items in the bags with filter(bag) = true are not locked; nil locks them again.
function ns.SuspendLocks(filter)
	if unlocked == filter then return end
	unlocked = filter
	Sync()
end

function ns.SetUnsellable(itemID, on)
	ns.unsellable[itemID] = on and true or nil
	Sync()
	ns.DataChanged("unsellable")
end

---------------------------------------------------------------------------
-- Messages and "Sell all junk"
---------------------------------------------------------------------------

local function ItemText(itemID)
	local name, link = C_Item.GetItemInfo(itemID)
	return link or name or ("item:" .. itemID)
end
ns.ItemText = ItemText

-- After an attempt to sell or pick up a marked item at the merchant (not for the moves of the sorting)
local function Explain(itemID)
	if merchantOpen and not unlocked and ns.IsUnsellable(itemID) then
		UIErrorsFrame:AddExternalErrorMessage(L["%s is marked as unsellable."]:format(ItemText(itemID)))
	end
end

local function OnContainerItem(bag, slot)
	local info = C_Container.GetContainerItemInfo(bag, slot)
	Explain(info and info.itemID)
end

local function JunkSaleExcluded(bag)
	if bag == Enum.BagIndex.Backpack then
		return C_Container.GetBackpackSellJunkDisabled()
	end
	return C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.ExcludeJunkSell)
end

-- First marked item that "Sell all junk" would sell
local function MarkedJunk()
	for bag = Enum.BagIndex.Backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		if not JunkSaleExcluded(bag) then
			for slot = 1, C_Container.GetContainerNumSlots(bag) do
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and info.quality == Enum.ItemQuality.Poor and ns.IsUnsellable(info.itemID) then
					return info.itemID
				end
			end
		end
	end
end

-- Blizzard's button has just opened its confirmation
local function OnSellAllJunk()
	local itemID = MarkedJunk()
	if itemID then
		StaticPopup_Hide("GENERIC_CONFIRMATION")
		ns.Print(L["Selling all junk was cancelled: %s is marked as unsellable. Sell the other items individually or exclude its bag from selling junk (bag menu)."],
			ItemText(itemID))
	end
end

---------------------------------------------------------------------------
-- Context menu
---------------------------------------------------------------------------

local function ShowMenu(itemID)
	local marked = ns.IsUnsellable(itemID)
	MenuUtil.CreateContextMenu(UIParent, function(_, root)
		root:CreateTitle(ItemText(itemID))
		root:CreateButton(marked and L["Remove unsellable mark"] or L["Mark as unsellable"], function()
			ns.SetUnsellable(itemID, not marked)
		end)
	end)
end

-- Blizzard's slots of the bags, the bank and the equipment pass their location for clicks with a
-- modifier key; item links and other windows do not.
local function OnModifiedItemClick(_, location)
	if location and IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()
		and GetMouseButtonClicked() == "RightButton" and C_Item.DoesItemExist(location) then
		ShowMenu(C_Item.GetItemID(location))
	end
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------

function ns.InitUnsellable()
	ns.InitUnsellableSign()
	ns.InitUnsellableSort()
	local events = ns.events
	events.Register("MERCHANT_SHOW", OnMerchantShow)
	events.Register("MERCHANT_CLOSED", OnMerchantClosed)
	events.Register("PLAYER_LOGOUT", OnMerchantClosed)   -- also /reload: leave no locks behind
	-- new or moved items, items that were on the cursor
	local later = qnCore.Debounce(Sync)
	events.Register("BAG_UPDATE_DELAYED", later)
	events.Register("PLAYER_EQUIPMENT_CHANGED", later)
	events.Register("ITEM_UNLOCKED", later)

	hooksecurefunc("HandleModifiedItemClick", OnModifiedItemClick)
	hooksecurefunc("MerchantFrame_OnSellAllJunkButtonClicked", OnSellAllJunk)
	hooksecurefunc(C_Container, "UseContainerItem", OnContainerItem)
	hooksecurefunc(C_Container, "PickupContainerItem", OnContainerItem)
	hooksecurefunc("PickupInventoryItem", function(slot)
		Explain(GetInventoryItemID("player", slot))
	end)
end
