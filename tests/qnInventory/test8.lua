-- Scenario 8: qnInventory 0.4.0 - items marked as unsellable: context menu, locks while a merchant is
-- open, "Sell all junk", options page with the list

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
local L = inv.L
qnInventoryDB = { settingsVersion = "1.0", realms = {} }

local function Put(key, id, guid, quality) QN_ITEMS_AT[key] = { id = id, guid = guid, quality = quality or 1 } end
Put("0:1", 100, "A1")
Put("0:2", 100, "A2")
Put("0:3", 200, "B1")
Put("equip:16", 300, "C1")
C_Container.GetContainerItemInfo = function(bag, slot)
	local it = QN_ITEMS_AT[bag .. ":" .. slot]
	return it and { itemID = it.id, quality = it.quality, stackCount = 1, hyperlink = "item:" .. it.id }
end
Item = { CreateFromItemID = function() return { ContinueOnItemLoad = nop } end }

FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
Check(type(qnInventoryDB.unsellable) == "table" and next(qnInventoryDB.unsellable) == nil, "empty list for existing data")

-- Context menu: only Alt-right-click on a slot
local alt = false
function IsAltKeyDown() return alt end
local function Click(location, button)
	MENU_LOG, QN_MOUSE_BUTTON = {}, button
	HandleModifiedItemClick("item", location)
	return #MENU_LOG > 0
end
local slot1, weapon = ItemLocation:CreateFromBagAndSlot(0, 1), ItemLocation:CreateFromEquipmentSlot(16)
Check(not Click(slot1, "RightButton"), "no menu without Alt")
alt = true
Check(not Click(slot1, "LeftButton"), "no menu for Alt-left-click")
Check(not Click(nil, "RightButton"), "no menu for an item link")
Check(not Click(ItemLocation:CreateFromBagAndSlot(0, 9), "RightButton"), "no menu for an empty slot")
Check(Click(slot1, "RightButton") and MENU_LOG[2][2] == L["Mark as unsellable"], "menu offers the mark")
MENU_LOG[2][3]()
Check(qnInventoryDB.unsellable[100] == true, "mark stored account-wide by item ID")
Check(Click(slot1, "RightButton") and MENU_LOG[2][2] == L["Remove unsellable mark"], "menu offers to remove the mark")
Check(Click(weapon, "RightButton"), "menu on the equipment")
MENU_LOG[2][3]()
Check(inv.IsUnsellable(300), "equipped item marked")
Check(next(QN_LOCKS) == nil, "nothing locked without a merchant")

-- Merchant
QN_CURSOR, QN_CURSOR_ITEM = "item", slot1
QN_LOCKS.A1 = true   -- on the cursor: locked by the client
FireEvent("MERCHANT_SHOW")
Check(QN_CURSOR == nil, "marked item taken off the cursor")
Check(QN_LOCKS.A2 and QN_LOCKS.C1 and not QN_LOCKS.B1, "marked items locked, others not")
QN_CURSOR_ITEM, QN_LOCKS.A1 = nil, nil
FireEvent("ITEM_UNLOCKED", 0, 1)
RunTimers()
Check(QN_LOCKS.A1, "item from the cursor locked afterwards")
Put("1:4", 100, "A3")
FireEvent("BAG_UPDATE_DELAYED")
RunTimers()
Check(QN_LOCKS.A3, "new item locked")

LAST_ERROR = nil
C_Container.UseContainerItem(0, 3)
Check(LAST_ERROR == nil, "no message for an unmarked item")
C_Container.UseContainerItem(0, 1)
Check(LAST_ERROR ~= nil, "message for a marked item")

inv.SetUnsellable(300, false)
Check(not QN_LOCKS.C1 and QN_LOCKS.A1, "removing the mark releases the item at once")
inv.SetUnsellable(200, true)
Check(QN_LOCKS.B1, "marking at the merchant locks at once")

-- Sell all junk
MerchantFrame_OnSellAllJunkButtonClicked()
Check(LAST_POPUP and LAST_POPUP.which == "GENERIC_CONFIRMATION", "junk sale allowed without marked junk")
QN_ITEMS_AT["0:3"].quality = 0
MerchantFrame_OnSellAllJunkButtonClicked()
Check(LAST_POPUP == nil, "junk sale cancelled with marked junk")
C_Container.GetBackpackSellJunkDisabled = function() return true end
MerchantFrame_OnSellAllJunkButtonClicked()
Check(LAST_POPUP ~= nil, "junk sale allowed if the bag is excluded")

QN_LOCKS.X = true   -- foreign lock
FireEvent("MERCHANT_CLOSED")
Check(not (QN_LOCKS.A1 or QN_LOCKS.A2 or QN_LOCKS.A3 or QN_LOCKS.B1), "own locks released on closing")
Check(QN_LOCKS.X, "foreign lock kept")
LAST_ERROR = nil
C_Container.UseContainerItem(0, 1)
Check(LAST_ERROR == nil, "no message away from the merchant")

-- Options page: 100 and 200 are marked, sorted by name
local names = { [100] = "Zeta", [200] = "Alpha" }
C_Item.GetItemInfo = function(id) return names[id] end
local panel = inv.unsellablePage.panel
panel:Show()
panel:GetScript("OnShow")(panel)
local rows = inv.unsellableRows
Check(#rows == 2 and rows[1].itemID == 200 and rows[2].itemID == 100, "list sorted by name")
rows[1].remove:GetScript("OnClick")(rows[1].remove)
Check(qnInventoryDB.unsellable[200] == nil and rows[1].itemID == 100 and not rows[2]:IsShown(), "Remove takes the item off the list")
rows[1].remove:GetScript("OnClick")(rows[1].remove)
Check(next(qnInventoryDB.unsellable) == nil and not rows[1]:IsShown(), "list empty")

-- Sign on the slots
local function Signed(button)
	local sign = inv.unsellableSigns[button]
	return sign ~= nil and sign:IsShown()
end
local function Slot(id)
	local b = CreateFrame("Button")
	b.GetID = function() return id end
	b.GetBagID = function() return 0 end
	return b
end
local bagSlots = { Slot(1), Slot(3), Slot(9) }
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs(bagSlots) end
inv.SetUnsellable(100, true)
ContainerFrameCombinedBags:UpdateItems()
Check(Signed(bagSlots[1]) and not Signed(bagSlots[2]) and not Signed(bagSlots[3]), "bags: sign only on the marked item")
inv.SetUnsellable(200, true)
Check(Signed(bagSlots[2]), "sign appears at once when marking")
QN_ITEMS_AT["0:1"] = nil
ContainerFrameCombinedBags:UpdateItems()
Check(not Signed(bagSlots[1]), "no sign on a slot that became empty")
inv.SetUnsellable(200, false)
Check(not Signed(bagSlots[2]), "sign disappears at once when removing the mark")

GetInventoryItemID = function(_, slot) return (slot == 16 or slot == 31) and 100 or nil end
local weaponSlot, bagBar = Slot(16), Slot(31)
PaperDollItemSlotButton_Update(weaponSlot)
PaperDollItemSlotButton_Update(bagBar)
Check(Signed(weaponSlot) and not Signed(bagBar), "equipment: sign on the equipped item, not on bag slots")

local bankSlot = CreateFrame("Button")
bankSlot.GetBankTabID, bankSlot.GetContainerSlotID = function() return 0 end, function() return 2 end
BankPanelItemButtonMixin.Refresh(bankSlot)
Check(Signed(bankSlot), "bank: sign on the marked item")

local own = inv.CreateItemButton(UIParent)
inv.SetItem(own, { "|cffffffff|Hitem:100::|h[A]|h|r", 1 })
Check(Signed(own), "views: sign on the marked item")
inv.SetItem(own, nil)
Check(not Signed(own), "views: no sign on an empty slot")

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
