-- qnInventory: "Clean Up Bags" puts items marked as unsellable (Unsellable.lua) first.
-- The game sorts in the client (C_Container.SortBags) without any setting for the order, but it
-- leaves locked items where they are and sorts the others around them (confirmed in game). So:
--   1. The game sorts as usual.
--   2. Marked items that are not at the front swap places with the items there.
--   3. The marked items are locked, the game sorts the others once more, the locks are released.
-- If the marked items are already at the front when Blizzard's button is clicked, they are locked
-- before the click and step 1 is enough.
-- Front = first slots of the backpack (top left), then the next bags. Bags excluded from cleanup,
-- profession bags and the reagent bag are left alone. Not in combat and not at a merchant (there
-- the marked items are locked anyway and stay where they are).
-- The client reports every locked item it leaves out ("Item is locked."); these messages are hidden
-- while sorting, all other error messages are passed on.

local _, ns = ...

local INTERVAL = 0.1   -- seconds between two checks
local QUIET = 0.6      -- sorting counts as finished after this time without changes in the bags
local TIMEOUT = 20
local MAX_MOVES = 3    -- attempts for step 2
local MERCHANT_MUTE = 2   -- seconds without the messages after a click at the merchant

local phase            -- nil (idle), "game" (step 1), "front" (step 2), "rest" (step 3)
local ticker
local lastChange, started, moves = 0, 0, 0

local function Excluded(bag)
	if bag == Enum.BagIndex.Backpack then
		return C_Container.GetBackpackAutosortDisabled()
	end
	local _, family = C_Container.GetContainerNumFreeSlots(bag)
	return (family or 0) ~= 0 or C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.DisableAutoSort)
end

-- Slots in the order of the sorting: { { bag, slot, marked }, ... }, number of marked items,
-- true if an item is still being moved
local function Slots()
	local list, count, busy = {}, 0, false
	for bag = Enum.BagIndex.Backpack, Constants.InventoryConstants.NumBagSlots do
		if not Excluded(bag) then
			for slot = 1, C_Container.GetContainerNumSlots(bag) do
				local info = C_Container.GetContainerItemInfo(bag, slot)
				local marked = info ~= nil and ns.IsUnsellable(info.itemID)
				if marked then
					count = count + 1
				end
				if info and info.isLocked and not (marked and ns.IsHoldingUnsellable()) then
					busy = true
				end
				list[#list + 1] = { bag = bag, slot = slot, marked = marked }
			end
		end
	end
	return list, count, busy
end

local function AtFront(list, count)
	for i = 1, count do
		if not list[i].marked then
			return false
		end
	end
	return true
end

-- Every wrong item in the first slots swaps places with a marked item from behind; the pairs do not
-- overlap, so all moves can start at once.
local function MoveToFront(list, count)
	local from = count
	for i = 1, count do
		if not list[i].marked then
			repeat
				from = from + 1
			until list[from].marked
			C_Container.PickupContainerItem(list[from].bag, list[from].slot)
			C_Container.PickupContainerItem(list[i].bag, list[i].slot)
			ClearCursor()
		end
	end
end

local LOCKED_TEXTS = { [ERR_ITEM_LOCKED] = true, [ERR_USE_LOCKED] = true }
local muted = false   -- UIErrorsFrame does not receive the messages itself

local function Mute(on)
	if on and not muted and UIErrorsFrame:IsEventRegistered("UI_ERROR_MESSAGE") then
		muted = true
		UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
	elseif not on and muted then
		muted = false
		UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
	end
end

local function OnErrorMessage(_, messageType, message)
	if muted and not LOCKED_TEXTS[ns.Plain(message, "")] then
		UIErrorsFrame:TryDisplayMessage(messageType, message, RED_FONT_COLOR:GetRGB())
	end
end

local function Hold(on)
	Mute(on)
	ns.HoldUnsellable(on)
end

local function Finish()
	phase = nil
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	Hold(false)
end

local function Enter(newPhase)
	phase = newPhase
	lastChange = GetTime()
end

local function Blocked()
	return InCombatLockdown() or ns.IsMerchantOpen() or GetCursorInfo() ~= nil
end

local function Tick()
	local now = GetTime()
	if Blocked() or now - started > TIMEOUT then
		Finish()
		return
	end
	if now - lastChange < QUIET then return end
	local list, count, busy = Slots()
	if busy then return end
	if phase == "rest" or phase == "game" and AtFront(list, count) then
		Finish()
	elseif AtFront(list, count) then
		Hold(true)
		Enter("rest")
		C_Container.SortBags()
	elseif moves < MAX_MOVES then
		moves = moves + 1
		Enter("front")
		MoveToFront(list, count)
	else
		Finish()
	end
end

local function Wanted()
	return ns.options.unsellableFirst and not phase and not Blocked()
end

-- Before Blizzard's button sorts: marked items that are already at the front stay there
local function BeforeClick()
	if ns.IsMerchantOpen() then
		-- the marked items are locked there anyway: only hide the messages
		Mute(true)
		C_Timer.After(MERCHANT_MUTE, function()
			if not phase then
				Mute(false)
			end
		end)
		return
	end
	if not Wanted() then return end
	local list, count = Slots()
	if count > 0 and AtFront(list, count) then
		Hold(true)
		-- in case the click does not sort
		C_Timer.After(QUIET, function()
			if not phase then
				Hold(false)
			end
		end)
	end
end

-- After every start of the sorting (button, bag menu, other addons)
local function OnSortBags()
	if not Wanted() then return end
	local _, count = Slots()
	if count == 0 then return end
	started, moves = GetTime(), 0
	Enter("game")
	ticker = C_Timer.NewTicker(INTERVAL, Tick)
end

function ns.InitUnsellableSort()
	ns.events.Register("BAG_UPDATE", function()
		lastChange = GetTime()
	end)
	ns.events.Register("PLAYER_LOGOUT", Finish)
	ns.events.Register("UI_ERROR_MESSAGE", OnErrorMessage)
	BagItemAutoSortButton:HookScript("PreClick", BeforeClick)
	hooksecurefunc(C_Container, "SortBags", OnSortBags)
end
