-- qnInventory: bags view of a character, recreated like Blizzard's combined
-- bags (ContainerFrameCombinedBags): 10 columns, slots from bottom right to top left,
-- backpack at the bottom, gold below. Blizzard does not show the reagent bag and keyring there,
-- so neither do we.
-- For the logged-in character it shows the stored contents while Blizzard's bags are closed
-- (View.lua never opens them); a hint line says that items are used from the real bags.

local _, ns = ...

local L = ns.L

local COLUMNS, SPACING, BUTTON_SIZE = 10, 5, 37
local PADDING_WIDTH, PADDING_HEIGHT = 15, 75
local HINT_HEIGHT = 14   -- extra height for the hint line between search box and slots

local view = {}
ns.RegisterView("bags", view)

local frame, money, notice, search, hint
local buttons = {}   -- button pool; the first `shown` are in use
local shown = 0

local function Button(i)
	local b = buttons[i]
	if not b then
		b = ns.CreateItemButton(frame)
		b.emptyBackgroundAtlas = "bags-item-slot64"
		buttons[i] = b
	end
	return b
end

local function ShownButtons()
	local list = {}
	for i = 1, shown do
		list[i] = buttons[i]
	end
	return list
end

local function Create()
	frame = CreateFrame("Frame", "qnInventoryBagsFrame", UIParent, "PortraitFrameFlatTemplate")
	view.frame = frame
	NineSliceUtil.ApplyLayoutByName(frame.NineSlice, "HeldBagLayout")
	frame:SetFrameStrata("MEDIUM")
	frame:SetPortraitToAsset("Interface/Icons/Inv_misc_bag_08")
	frame:SetTitle(COMBINED_BAG_TITLE)
	ns.SetupWindow(frame)

	money = CreateFrame("Frame", "qnInventoryBagsFrameMoneyFrame", frame, "ContainerMoneyFrameTemplate")
	MoneyFrame_SetType(money, "STATIC")
	money:UnregisterAllEvents()   -- does not show the gold of the logged-in character
	money:SetPoint("BOTTOMLEFT", 8, 8)
	money:SetPoint("BOTTOMRIGHT", -8, 8)

	search = ns.CreateSearchBox(frame, ShownButtons)
	search:SetPoint("TOPLEFT", 62, -37)
	search:SetWidth(330)

	notice = ns.CreateNotice(frame)
	notice:SetText(L["This character's bags have not been recorded yet. Logging in with it once is enough."])

	-- only for the logged-in character (Refresh)
	hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 12, -61)
	hint:SetPoint("RIGHT", -12, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L["Stored contents. Open your bags to use items."])
	hint:Hide()
	frame.Hint = hint

	ns.AttachHeader(frame, "bags")
end

-- Left of Blizzard's bags while they are open (they are not closed: that would run Blizzard's
-- code tainted), otherwise at their default position (always so for the logged-in character:
-- its view is only shown while Blizzard's bags are closed)
local function Place()
	local live = ContainerFrameCombinedBags
	frame:ClearAllPoints()
	frame:SetScale(live:GetScale())
	if live:IsShown() then
		frame:SetPoint("BOTTOMRIGHT", live, "BOTTOMLEFT", -8, 0)
	else
		frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", CONTAINER_OFFSET_X, CONTAINER_OFFSET_Y)
	end
end

function view:Refresh()
	local char = ns.CharFromKey(self.key)
	local containers = char and char.containers
	shown = 0
	-- like Blizzard (SortItems in UpdateItemSort): bags and slots descending, laid out from the
	-- bottom right, so backpack slot 1 ends up at the top left
	if containers then
		for bag = Constants.InventoryConstants.NumBagSlots, Enum.BagIndex.Backpack, -1 do
			local c = containers[bag]
			if c then
				for slot = c.size, 1, -1 do
					shown = shown + 1
					local b = Button(shown)
					ns.SetItem(b, c.items[slot])
					b:Show()
				end
			end
		end
	end
	for i = shown + 1, #buttons do
		buttons[i]:Hide()
	end
	notice:SetShown(not containers)
	local own = self.key == ns.PlayerKey()
	hint:SetShown(own)

	MoneyFrame_Update(money, char and char.money or 0)
	local list = ShownButtons()
	if #list > 0 then
		AnchorUtil.GridLayout(list, AnchorUtil.CreateAnchor("BOTTOMRIGHT", money, "TOPRIGHT", 0, 4),
			AnchorUtil.CreateGridLayout(GridLayoutMixin.Direction.BottomRightToTopLeft, COLUMNS, SPACING, SPACING))
	end

	-- size like ContainerFrameCombinedBagsMixin (without currency bar)
	local rows = math.max(math.ceil(shown / COLUMNS), 3)
	local width = COLUMNS * BUTTON_SIZE + (COLUMNS - 1) * SPACING + PADDING_WIDTH
	local height = rows * BUTTON_SIZE + (rows - 1) * SPACING + PADDING_HEIGHT + money:GetHeight() + 12
	if own then
		height = height + HINT_HEIGHT
	end
	frame:SetSize(width, height)
	NineSliceUtil.UpdateCornerCropping(frame, height)
	search.Apply()
end

function view:Show(key)
	if not frame then Create() end
	self.key = key
	local wasShown = frame:IsShown()
	if not wasShown then Place() end
	self:Refresh()
	frame:Show()
end
