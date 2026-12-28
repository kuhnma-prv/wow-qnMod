-- Minimal WoW emulation for load tests of the qn addons (Forever client). No claim to fidelity:
-- unknown methods are no-ops, errors reveal gaps in the emulation OR real bugs.

LOG = {}
local function log(fmt, ...) LOG[#LOG + 1] = string.format(fmt, ...) end
function Log(...) log(...) end

unpack = table.unpack
format, strmatch, strsub, strfind, strlen, strupper, strlower, gsub, strrep = string.format, string.match, string.sub, string.find, string.len, string.upper, string.lower, string.gsub, string.rep
floor, ceil, abs, max, min, mod = math.floor, math.ceil, math.abs, math.max, math.min, math.fmod
function tContains(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
sort = table.sort
time, date = os.time, os.date
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s) local out = {} for p in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = p end return unpack(out) end
tinsert, tremove = table.insert, table.remove
function CopyTable(t) if type(t) ~= "table" then return t end local c = {} for k, v in pairs(t) do c[k] = CopyTable(v) end return c end
function tAppendAll(a, b) for _, v in ipairs(b) do a[#a + 1] = v end end
function nop() end
function Mixin(obj, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do obj[k] = v end end return obj end
function CreateFromMixins(...) return Mixin({}, ...) end
function GetClassAtlas(class) return "classicon-" .. tostring(class):lower() end
-- Context menu: MENU_LOG holds the entries of the most recently created menu ({ kind, text, callback })
MENU_LOG = {}
local function MenuRoot()
	local root = {}
	local function add(kind) return function(_, text, fn) MENU_LOG[#MENU_LOG + 1] = { kind, text, fn } return MenuRoot() end end
	root.CreateTitle, root.CreateButton, root.CreateCheckbox, root.CreateRadio = add("title"), add("button"), add("checkbox"), add("radio")
	root.CreateDivider, root.CreateSpacer, root.SetTag = add("divider"), add("spacer"), nop
	return root
end
MenuUtil = { CreateContextMenu = function(owner, gen) MENU_LOG = {} gen(owner, MenuRoot()) return {} end }
function geterrorhandler() return function(e) error(e, 0) end end
function securecallfunction(f, ...) return f(...) end
-- Locale of the emulated client (run.mjs: environment variable QN_LOCALE, default deDE) and the
-- real Blizzard GlobalStrings of Forever in this locale (GlobalStrings/<locale>.lua)
LOCALE = LOCALE or "deDE"
function GetLocale() return LOCALE end
do
	local src = READFILE(TESTDIR .. "GlobalStrings/" .. LOCALE .. ".lua")
	assert(src, "GlobalStrings missing: " .. LOCALE)
	-- only valid assignments (the file contains occasional junk lines like `Tests Iacobellis = "Hallo";`)
	local ok = {}
	for line in src:gmatch("[^\n]+") do
		if line:match("^[%a_][%w_]* = \"") or line:match("^_G%[\"") then
			ok[#ok + 1] = line
		end
	end
	-- GlobalStrings contains among others ADDONS = "AddOns"; keep the stub's folder path
	local addonsPath = ADDONS
	assert(load(table.concat(ok, "\n"), "=GlobalStrings/" .. LOCALE))()
	ADDONS = addonsPath
end
NUM_CONTAINER_FRAMES = 13
NUM_ACTIONBAR_BUTTONS = 12
NUM_TOTAL_BAG_FRAMES = 5

-- Time and timers -------------------------------------------------------------
local now = 1000
function GetTime() return now end
-- Set or advance the stub's time (scenarios with remaining times)
function SetTime(t) now = t end
function AdvanceTime(dt) now = now + dt end
local timers = {}
C_Timer = {}
function C_Timer.After(s, fn) timers[#timers + 1] = fn end
-- one-shot timer that can be cancelled (runs with RunTimers like C_Timer.After)
function C_Timer.NewTimer(s, fn) local t = {} function t:Cancel() self.cancelled = true end timers[#timers + 1] = function() if not t.cancelled then fn() end end return t end
-- Tickers only run via RunTickers() (one pass over all non-cancelled ones)
local tickers = {}
function C_Timer.NewTicker(s, fn) local t = { fn = fn } function t:Cancel() self.cancelled = true end tickers[#tickers + 1] = t return t end
function RunTickers() for _, t in ipairs(tickers) do if not t.cancelled then t.fn() end end end
function RunTimers()
	for _ = 1, 10 do
		if #timers == 0 then return end
		local list = timers
		timers = {}
		for _, fn in ipairs(list) do fn() end
	end
end

-- Events and frames ---------------------------------------------------------
local frames = {}
local VALID = {}
for _, e in ipairs({ "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_DEAD", "MINIMAP_UPDATE_TRACKING",
	"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED",
	"ZONE_CHANGED_NEW_AREA", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED",
	"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "MAIL_SHOW", "MAIL_CLOSED",
	"MAIL_INBOX_UPDATE", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "UNIT_THREAT_LIST_UPDATE",
	"UNIT_THREAT_SITUATION_UPDATE", "PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "UPDATE_BINDINGS",
	"ACTIONBAR_SLOT_CHANGED", "UPDATE_SHAPESHIFT_FORM", "PLAYER_FOCUS_CHANGED", "UNIT_PET",
	"PLAYERBANKSLOTS_CHANGED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "BANK_TABS_CHANGED", "MAIL_FAILED", "MAIL_SEND_SUCCESS", "PLAYER_SPECIALIZATION_CHANGED", "UNIT_AURA", "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "WEAPON_ENCHANT_CHANGED", "UNIT_EXITING_VEHICLE", "UNIT_ENTERING_VEHICLE", "WEAPON_SLOT_CHANGED", "ADDON_RESTRICTION_STATE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_PAGE_CHANGED", "CVAR_UPDATE" }) do
	VALID[e] = true
end
VALID.SECURE_TRANSFER_CANCEL = true   -- SecureTransferDocumentation (qnInventory)
VALID.ACCOUNT_MONEY = true   -- CurrencyInfoDocumentation (qnInventory)
VALID.SPELLS_CHANGED = true   -- SpellBookDocumentation (qnUnitFrames)
VALID.ITEM_DATA_LOAD_RESULT = true   -- ItemDocumentation (qnLoadout)
VALID.PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED = true   -- BankDocumentation (qnInventory)
-- UnitDocumentation, LootDocumentation, SystemDocumentation (qnGatherer)
for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
	"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "LOOT_OPENED", "UI_ERROR_MESSAGE", "PLAYER_LOGOUT",
	"SKILL_LINES_CHANGED", "UNIT_SPELLCAST_STOP", "CHAT_MSG_ADDON" }) do
	VALID[e] = true
end
C_EventUtils ={ IsEventValid = function(e) return VALID[e] or false end }

local Frame = {}
local FrameMT
local ChildMT
-- Unknown capitalized keys: callable child frame (method = no-op, field = parentKey child)
FrameMT = { __index = function(t, k)
	-- Edit boxes have no checkbox methods
	if (k == "SetChecked" or k == "GetChecked") and rawget(t, "_kind") == "EditBox" then return nil end
	local v = Frame[k]
	if v ~= nil then return v end
	if type(k) == "string" and (k:match("^%u") or (tostring(rawget(t, "_template")):find("Button") and k:match("^%l") and k ~= "db" and k ~= "entry" and k ~= "key")) then
		local child = setmetatable({ _scripts = {}, _events = {}, _kind = "Child", _shown = true, _w = 30, _h = 30 }, ChildMT)
		rawset(t, k, child)
		return child
	end
end }
ChildMT = { __index = FrameMT.__index, __call = function() return nil end }

local function NewFrame(kind, name, parent)
	local f = setmetatable({ _scripts = {}, _events = {}, _kind = kind, _shown = true, _name = name, _parent = parent, _w = 100, _h = 100 }, FrameMT)
	frames[#frames + 1] = f
	if name then _G[name] = f end
	return f
end

function Frame:SetScript(s, fn) self._scripts[s] = fn end
function Frame:GetScript(s) return self._scripts[s] end
function Frame:HookScript(s, fn)
	local old = self._scripts[s]
	self._scripts[s] = function(...) if old then old(...) end fn(...) end
end
function Frame:RegisterEvent(e)
	if not VALID[e] then error("Unknown event: " .. tostring(e), 2) end
	self._events[e] = true
end
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:UnregisterAllEvents() self._events = {} end
function Frame:IsEventRegistered(e) return self._events[e] end
function Frame:Show() local was = self._shown self._shown = true if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
function Frame:Hide() local was = self._shown self._shown = false if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function Frame:SetShown(on) if on then self:Show() else self:Hide() end end
function Frame:IsShown() return self._shown end
function Frame:IsVisible() return self._shown and (not self._parent or self._parent == UIParent or self._parent:IsVisible()) end
function Frame:GetName() return self._name end
function Frame:GetParent() return self._parent end
function Frame:SetParent(p) self._parent = p end
function Frame:GetWidth() return self._w end
function Frame:GetHeight() return self._h end
function Frame:SetWidth(w) self._w = w end
function Frame:SetHeight(h) self._h = h end
function Frame:SetSize(w, h) self._w, self._h = w, h end
function Frame:GetSize() return self._w, self._h end
function Frame:GetScale() return self._scale or 1 end
function Frame:SetScale(s) self._scale = s end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetLeft() return 0 end
function Frame:GetRight() return self._w end
function Frame:GetTop() return self._h end
function Frame:GetBottom() return 0 end
function Frame:GetCenter() return self._w / 2, self._h / 2 end
function Frame:GetRect() return 0, 0, self._w, self._h end
function Frame:GetFrameLevel() return 1 end
function Frame:GetFrameStrata() return "MEDIUM" end
function Frame:GetNumPoints() return 0 end
function Frame:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
function Frame:SetPoint(...) self._points = self._points or {} self._points[#self._points + 1] = { ... } end
function Frame:ClearAllPoints() self._points = {} end
function Frame:SetAllPoints(rel) self._points = { { "ALL", rel } } end
function Frame:IsProtected() return self._protected or false end
function Frame:IsForbidden() return false end
function Frame:IsMouseOver() return false end
function Frame:GetAlpha() return self._alpha or 1 end
function Frame:SetAlpha(a) self._alpha = a end
-- Record appearance (colors, tex coords, font, justification, mouse, clamping)
function Frame:SetVertexColor(r, g, b, a) self._color = { r, g, b, a or 1 } end
function Frame:SetColorTexture(r, g, b, a) self._color = { r, g, b, a or 1 } end
function Frame:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a or 1 } end
function Frame:SetTexCoord(...) self._texCoord = { ... } end
function Frame:SetTexture(t) self._texture = t end
function Frame:GetTexture() return self._texture end
function Frame:SetBlendMode(m) self._blend = m end
function Frame:SetJustifyH(j) self._justifyH = j end
function Frame:GetJustifyH() return self._justifyH end
function Frame:SetFontObject(f) self._font = f end
function Frame:GetFontObject() return self._font end
function Frame:EnableMouse(on) self._mouse = on and true or false end
function Frame:IsMouseEnabled() return self._mouse or false end
function Frame:SetMovable(on) self._movable = on end
function Frame:StartMoving() self._moving = true end
function Frame:StopMovingOrSizing() self._moving = false end
function Frame:SetClampedToScreen(on) self._clamped = on end
function Frame:IsClampedToScreen() return self._clamped or false end
function Frame:SetClampRectInsets(l, r, t, b) self._clampInsets = { l, r, t, b } end
function Frame:GetClampRectInsets() local c = self._clampInsets if c then return c[1], c[2], c[3], c[4] end end
-- BackdropTemplate
function Frame:SetBackdrop(b) self._backdrop = b end
function Frame:SetBackdropColor(r, g, b, a) self._bdColor = { r, g, b, a or 1 } end
function Frame:SetBackdropBorderColor(r, g, b, a) self._bdBorder = { r, g, b, a or 1 } end
function Frame:SetID(id) self._id = id end
function Frame:GetID() return self._id or 0 end
function Frame:GetChecked() return self._checked end
function Frame:SetChecked(v) self._checked = v end
function Frame:GetText() return self._text or (self._kind == "EditBox" and "" or nil) end
function Frame:SetText(v) self._text = v end
function Frame:GetStringHeight() local n = 1 for _ in tostring(self._text or ""):gmatch("\n") do n = n + 1 end return n * 12 end
-- The client also formats secret numbers (tables in the scenarios) with %d/%f: output them as %s then
function Frame:SetFormattedText(f, ...)
	local ok, text = pcall(string.format, f, ...)
	if not ok then
		local secret = false
		for i = 1, select("#", ...) do
			if issecretvalue((select(i, ...))) then secret = true end
		end
		if not secret then error(text, 2) end
		text = f:gsub("%%[%d%.]*[dfi]", "%%s"):format(...)
	end
	self._text = text
end
function Frame:HasFocus() return false end
function Frame:GetStringWidth() return 50 end
function Frame:NumLines() return 0 end
function Frame:GetUnboundedStringWidth() return 50 end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetVerticalScrollRange() return 0 end
function Frame:GetAttribute(k) return self._attr and self._attr[k] end
-- protected frames: attributes locked in combat (ADDON_ACTION_BLOCKED in the client)
function Frame:SetAttribute(k, v)
	if self._protected and InCombatLockdown() then error("ADDON_ACTION_BLOCKED: SetAttribute(" .. tostring(k) .. ") in combat", 2) end
	self._attr = self._attr or {} self._attr[k] = v
end
function Frame:GetObjectType() return self._kind end
function Frame:GetChildren() return end
function Frame:GetRegions() return end
function Frame:GetFontString() return NewFrame("FontString") end
function Frame:GetStatusBarTexture() return NewFrame("Texture") end
function Frame:GetMinMaxValues() return 0, 1 end
function Frame:GetValue() return 0 end
function Frame:IsEnabled() return self._enabled ~= false end
function Frame:SetEnabled(on) self._enabled = on and true or false end
function Frame:GetEditBox() return NewFrame("EditBox") end
function Frame:CreateTexture() return NewFrame("Texture", nil, self) end
function Frame:CreateFontString() return NewFrame("FontString", nil, self) end
function Frame:CreateMaskTexture() return NewFrame("Texture", nil, self) end
function Frame:CreateAnimationGroup() return NewFrame("AnimationGroup", nil, self) end
function Frame:CreateAnimation() return NewFrame("Animation", nil, self) end
function Frame:CreateLine() return NewFrame("Line", nil, self) end
-- Line (SimpleLineAPIDocumentation)
function Frame:SetThickness(t) self._thickness = t end
-- DropdownButton (WowStyle1DropdownTemplate)
function Frame:SetupMenu(gen) self._gen = gen self:GenerateMenu() end
function Frame:GenerateMenu()
	if not self._gen then return end
	local radios = {}
	local root = { CreateRadio = function(_, text, isSel, setSel) radios[#radios + 1] = { text = text, isSel = isSel, setSel = setSel } return {} end,
		CreateButton = nop, CreateCheckbox = nop, CreateTitle = nop, CreateDivider = nop,
		SetScrollMode = function(_, h) self._scrollHeight = h end }
	self._gen(self, root)
	self._radios = radios
	self._text = nil
	for _, r in ipairs(radios) do if r.isSel() then self._text = r.text end end
end
function Frame:PickRadio(i) self._radios[i].setSel() self:GenerateMenu() end

function CreateFrame(kind, name, parent, template)
	local f = NewFrame(kind, name, parent)
	f._template = template
	if kind == "ItemButton" then f.searchOverlay = NewFrame("Frame", nil, f) end   -- ItemButtonTemplate
	-- Secure* templates inherit SecureFrameTemplate (protected="true", SecureTemplatesBase.xml)
	if template and template:find("Secure") then f._protected = true end
	-- templates with hidden="true" in qnBuffMod
	if template and (template:find("Header") or template:find("Consolidated")) then f._shown = false end
	-- ScrollFrameTemplate (SecureUIPanelTemplates.xml): ScrollFrame_OnLoad attaches the scroll bar
	if template == "ScrollFrameTemplate" then
		f.ScrollBar = NewFrame("EventFrame", nil, f)
	end
	if template == "MinimalSliderWithSteppersTemplate" then
		function f:Init(v, mn, mx, steps, fmt) self._value, self._fmt = v, fmt end
		function f:RegisterCallback(ev, fn, owner) self._cb, self._owner = fn, owner end
		function f:SetValue(v) self._value = v if self._cb then self._cb(self._owner, v) end end
		function f:GetValue() return self._value end
		function f:SetEnabled(on) self._enabled = on end
	end
	return f
end

MinimalSliderWithSteppersMixin = {
	Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 },
	Event = { OnValueChanged = "OnValueChanged", OnInteractStart = "OnInteractStart", OnInteractEnd = "OnInteractEnd" },
}

function FireEvent(e, ...)
	for _, f in ipairs(frames) do
		if f._events[e] and f._scripts.OnEvent then
			f._scripts.OnEvent(f, e, ...)
		end
	end
end

UIParent = NewFrame("Frame", "UIParent")
UIParent._w, UIParent._h = 1920, 1080
-- Blizzard_UIParentUtil/UIParentUtil.lua (on PLAYER_ENTERING_WORLD): TOPLEFT offset by notch/debug bars
function UpdateUIParentPosition() UIParent:SetPoint("TOPLEFT", 0, -0) end
WorldFrame = NewFrame("Frame", "WorldFrame")
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
DEFAULT_CHAT_FRAME = NewFrame("ScrollingMessageFrame")
function DEFAULT_CHAT_FRAME:AddMessage(msg) print("  [Chat] " .. tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ColorPickerFrame = NewFrame("Frame", "ColorPickerFrame")
SettingsPanel = NewFrame("Frame", "SettingsPanel")
Minimap = NewFrame("Frame", "Minimap")
function GameTooltip_Hide() end
-- Record tooltip: TOOLTIP.owner/anchor, TOOLTIP.lines (texts in order), TOOLTIP.aura
TOOLTIP = { lines = {} }
function GameTooltip:SetOwner(owner, anchor) TOOLTIP = { owner = owner, anchor = anchor, lines = {} } self._shown = false end
function GameTooltip:IsOwned(f) return TOOLTIP.owner == f and TOOLTIP.owner ~= nil end
function GameTooltip:GetOwner() return TOOLTIP.owner end
function GameTooltip:AddLine(text, r, g, b) TOOLTIP.lines[#TOOLTIP.lines + 1] = { text = text, r = r, g = g, b = b } end
function GameTooltip:AddDoubleLine(l, r, ...) TOOLTIP.lines[#TOOLTIP.lines + 1] = { text = l, right = r } end
function GameTooltip:SetText(text) TOOLTIP.lines[#TOOLTIP.lines + 1] = { text = text } end
function GameTooltip:SetUnitAura(unit, index, filter) TOOLTIP.aura = { unit, index, filter } end
function GameTooltip:SetInventoryItem(unit, slot) TOOLTIP.item = { unit, slot } end
function GameTooltip:SetMinimumWidth(w) TOOLTIP.minWidth = w end
function GameTooltip:Hide() self._shown = false TOOLTIP.hidden = true end
-- Bag slot (ContainerFrameItemButtonMixin:OnUpdate) and comparison tooltips (GameTooltip.xml:
-- shoppingTooltips; SharedXMLGame\Tooltip\TooltipComparisonManager.lua). EnableTooltips replaces the
-- tooltips with more complete ones and sets both again there.
function GameTooltip:SetBagItem(bag, slot) TOOLTIP.bagItem = { bag, slot } self:Show() end
function GameTooltip:SetAnchorType(anchor, x, y) TOOLTIP.anchorType = { anchor, x, y } end
-- Blizzard_UIPanels_Game\Mainline\ContainerFrame.lua
function ContainerFrameItemButton_CalculateItemTooltipAnchors(self, mainTooltip)
	if self:GetRight() < GetScreenWidth() / 2 then
		mainTooltip:SetAnchorType("ANCHOR_RIGHT", 0, 0)
		mainTooltip:SetPoint("BOTTOMLEFT", self, "TOPRIGHT")
	else
		mainTooltip:SetAnchorType("ANCHOR_LEFT", 0, 0)
		mainTooltip:SetPoint("BOTTOMRIGHT", self, "TOPLEFT")
	end
end
ShoppingTooltip1 = NewFrame("GameTooltip", "ShoppingTooltip1")
ShoppingTooltip2 = NewFrame("GameTooltip", "ShoppingTooltip2")
GameTooltip.shoppingTooltips = { ShoppingTooltip1, ShoppingTooltip2 }
TooltipComparisonManager = {}
-- only showing and anchors as in Blizzard's code; side from TooltipComparisonManager.testSide
-- ("left"/"right", default "right"; Blizzard picks it by GetScreenWidth())
function TooltipComparisonManager:AnchorShoppingTooltips(primaryShown, secondaryShown)
	local tip = self.tooltip
	local p, s = tip.shoppingTooltips[1], tip.shoppingTooltips[2]
	local a = self.anchorFrame
	p:SetShown(primaryShown)
	s:SetShown(secondaryShown)
	p:SetPoint("TOP", a, 0, 0)
	if secondaryShown then
		s:SetPoint("TOP", a, 0, 0)
		if self.testSide == "left" then
			p:SetPoint("RIGHT", a, "LEFT")
			s:SetPoint("TOPRIGHT", p, "TOPLEFT")
		else
			s:SetPoint("LEFT", a, "RIGHT")
			p:SetPoint("TOPLEFT", s, "TOPRIGHT")
		end
	elseif self.testSide == "left" then
		p:SetPoint("RIGHT", a, "LEFT")
	else
		p:SetPoint("LEFT", a, "RIGHT")
	end
end
function print(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end io.write(table.concat(t, " "), "\n") end

-- Hooks -------------------------------------------------------------------------
function hooksecurefunc(a, b, c)
	local tbl, name, fn = a, b, c
	if type(a) == "string" then tbl, name, fn = _G, a, b end
	local old = tbl[name]
	if type(old) ~= "function" then
		assert(tbl ~= _G and type(old) == "table", "hooksecurefunc: " .. tostring(name) .. " is not a function")
		old = nop   -- method the emulation does not know
	end
	tbl[name] = function(...) local r = { old(...) } fn(...) return unpack(r) end
end

-- Player / client --------------------------------------------------------------
function UnitName(u) return "Tester" end
function GetRealmName() return "Realm" end
function UnitClass() return "Krieger", "WARRIOR" end
function UnitFactionGroup() return "Alliance" end
function UnitExists() return false end
function UnitGUID() return "Player-1" end
function InCombatLockdown() return QN_COMBAT or false end
function UnitIsDeadOrGhost() return QN_DEAD or false end

-- Minimap tracking (fields as in MinimapScriptTrackingFilter/-Info in Forever).
-- QN_TRACKING_BLOCKED: SetTracking has no effect (spell fails).
QN_TRACKING = {
	{ name = "Briefkasten", filterID = 12, active = true },
	{ name = "Kräutersuche", spellID = 2383, active = false },
	{ name = "Mineraliensuche", spellID = 2580, active = false },
}
C_Minimap = {}
function C_Minimap.GetNumTrackingTypes() return #QN_TRACKING end
function C_Minimap.GetTrackingFilter(i) local t = QN_TRACKING[i] return { spellID = t.spellID, filterID = t.filterID } end
function C_Minimap.GetTrackingInfo(i)
	local t = QN_TRACKING[i]
	if not t then return nil end
	return { name = t.name, texture = 0, active = t.active, type = t.spellID and "spell" or "other", subType = 0, spellID = t.spellID }
end
function C_Minimap.SetTracking(i, on)
	log("SetTracking(%d,%s)", i, tostring(on))
	if not QN_TRACKING_BLOCKED then QN_TRACKING[i].active = on end
	FireEvent("MINIMAP_UPDATE_TRACKING")
end
function C_Minimap.ClearAllTracking()
	for _, t in ipairs(QN_TRACKING) do t.active = false end
	FireEvent("MINIMAP_UPDATE_TRACKING")
end
function GetBuildInfo() return "1.60.1", "70009", "", 16001 end
function GetPhysicalScreenSize() return 5760, 2160 end
function GetCursorPosition() return 0, 0 end
function IsShiftKeyDown() return false end
function GetMoney() return 12345 end
function GetMoneyString(c) return tostring(c) end
function GetBindingKey() return nil end
function GetBindingAction() return "" end
function SetBinding() return true end
function SetOverrideBinding() end
function SetOverrideBindingClick() end
function ClearOverrideBindings() end
function RegisterStateDriver() end
function UnregisterStateDriver() end
function RegisterAttributeDriver() end
function UnregisterAttributeDriver() end
-- Action slots and cursor: QN_ACTIONS[slot] = { type, id, text }; QN_CURSOR = the same or nil.
-- PlaceAction swaps slot and cursor (like dropping onto an occupied button).
-- Spells: QN_SPELLS[id] = name (known spells); macros: QN_MACROS[index] = name, QN_NUM_MACROS = { account, character }.
QN_ACTIONS, QN_SPELLS, QN_MACROS, QN_NUM_MACROS = {}, {}, {}, { 0, 0 }
QN_CURSOR = nil
function GetActionInfo(slot) local a = QN_ACTIONS[slot] if a then return a.type, a.id end end
function GetActionText(slot) local a = QN_ACTIONS[slot] return a and a.text end
function GetCursorInfo() local c = QN_CURSOR if c then return c.type, c.id end end
function PickupAction(slot) QN_CURSOR, QN_ACTIONS[slot] = QN_ACTIONS[slot], nil end
function PlaceAction(slot) QN_ACTIONS[slot], QN_CURSOR = QN_CURSOR, QN_ACTIONS[slot] end
function ClearCursor() QN_CURSOR = nil end
-- QN_MACROS[index] is a name or { name, icon, body }; CreateMacro sorts by name within account
-- (1-120) and character macros (121-150) like WoW and returns the new index.
local function MacroInfo(index)
	local m = QN_MACROS[index]
	if type(m) == "table" then return m[1], m[2], m[3] end
	return m
end
function PickupMacro(index)
	local name = MacroInfo(index)
	if name then QN_CURSOR = { type = "macro", id = index, text = name } end
end
function GetNumMacros() return QN_NUM_MACROS[1], QN_NUM_MACROS[2] end
function GetMacroInfo(index) return MacroInfo(index) end
function CreateMacro(name, icon, body, perChar)
	local base, n = perChar and 120 or 0, QN_NUM_MACROS[perChar and 2 or 1]
	local list = {}
	for i = base + 1, base + n do list[#list + 1] = QN_MACROS[i] end
	list[#list + 1] = { name, icon, body }
	table.sort(list, function(a, b) return (type(a) == "table" and a[1] or a) < (type(b) == "table" and b[1] or b) end)
	local index
	for i, m in ipairs(list) do
		QN_MACROS[base + i] = m
		if type(m) == "table" and m[1] == name then index = base + i end
	end
	QN_NUM_MACROS[perChar and 2 or 1] = n + 1
	QN_MACRO_CALLS[#QN_MACRO_CALLS + 1] = "create " .. name
	return index
end
function EditMacro(index, name, icon, body)
	local oldName, oldIcon, oldBody = MacroInfo(index)
	QN_MACROS[index] = { name or oldName, icon or oldIcon, body or oldBody }
	QN_MACRO_CALLS[#QN_MACRO_CALLS + 1] = "edit " .. tostring(name or oldName)
	return index
end
function DeleteMacro() error("DeleteMacro must not be called") end
QN_MACRO_CALLS = {}
function HasAction() return false end
function GetNumShapeshiftForms() return 0 end
function PlaySound() end
SOUNDKIT = SOUNDKIT or {}
bit = bit or { band = function(a, b)
	local r, v = 0, 1
	while a > 0 and b > 0 do
		if a % 2 == 1 and b % 2 == 1 then r = r + v end
		a, b, v = math.floor(a / 2), math.floor(b / 2), v * 2
	end
	return r
end }
TooltipDataProcessor = { AddTooltipPostCall = nop, AllTypes = 'ALL' }
function SendMail() end
function GetInboxNumItems() return 0, 0 end
function GetInboxHeaderInfo() return nil end
function GetInboxItem() return nil end
function GetItemInfoInstant() return nil end
for _, n in ipairs({ 'SecureHandlerExecute', 'SecureHandlerSetFrameRef', 'SecureHandlerWrapScript', 'SecureHandlerUnwrapScript', 'ActionButton_UpdateCooldown', 'SetCVar' }) do _G[n] = nop end
function GetCVar(k) return C_CVar._v[k] end
function GetCVarBool(k) return C_CVar._v[k] == '1' end
function IsModifiedClick() return false end
function GetModifiedClick() return 'SHIFT' end
function GetActionTexture() return nil end
function UnitAffectingCombat() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function StaticPopup_Show(which, a1, a2, data) LAST_POPUP = { which = which, a1 = a1, data = data } end
function StaticPopup_Hide(which) if LAST_POPUP and LAST_POPUP.which == which then LAST_POPUP = nil end end
SlashCmdList, StaticPopupDialogs = {}, {}
C_AddOns = {
	GetAddOnMetadata = function(a, f) return "test" end,
	IsAddOnLoaded = function() return false end,
	LoadAddOn = function() return false end,
}
C_ClassColor = { GetClassColor = function() return { WrapTextInColorCode = function(_, s) return s end } end }
C_CVar = { _v = { showTimestamps = "none", mapFade = "1", combinedBags = "0" } }
function C_CVar.GetCVar(k) return C_CVar._v[k] end
function C_CVar.SetCVar(k, v) C_CVar._v[k] = v log("SetCVar %s=%s", k, tostring(v)) end
function C_CVar.GetCVarBool(k) return C_CVar._v[k] == "1" end
C_VideoOptions = { GetCurrentGameWindowSize = function() return { x = 5760, y = 2160 } end }
C_Container = { GetContainerNumSlots = function(id) return 16 end, GetContainerItemInfo = function() return nil end }
C_Map = { GetBestMapForUnit = function() return 1 end, GetMapWorldSize = function() return 1000, 1000 end,
	GetMapInfo = function(m) return QN_MAPINFO and QN_MAPINFO[m] or { mapID = m, name = "Map " .. tostring(m) } end }
C_ActionBar = setmetatable({}, { __index = function() return function() return false end end })
C_Bank = { FetchPurchasedBankTabData = function() return {} end }

Enum = {
	EditModeLayoutType = { Preset = 0, Account = 1, Character = 2, Server = 3 },
	EditModePresetLayoutsMeta = { NumValues = 2 },
	BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, Keyring = -1, CharacterBankTab_1 = 6 },
	DamageMeterStyle = {},
	TooltipDataType = { Item = 0 },
}

-- Record bag functions
for _, fn in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag", "UpdateContainerFrameAnchors" }) do
	_G[fn] = function(a) log("%s(%s)", fn, tostring(a)) end
end

OPEN = {}
function CloseAllBags(a) log("CloseAllBags(%s)", tostring(a)) OPEN = {} end
function OpenBackpack(a) log("OpenBackpack(%s)", tostring(a)) OPEN[0] = true end
function OpenBag(a) log("OpenBag(%s)", tostring(a)) OPEN[a] = true end
function IsAnyBagOpen() for i = 0, NUM_TOTAL_BAG_FRAMES do if OPEN[i] then return true end end return false end
EventRegistry = { cbs = {} }
function EventRegistry:RegisterCallback(ev, fn, owner) self.cbs[ev] = self.cbs[ev] or {} table.insert(self.cbs[ev], fn) end
function EventRegistry:TriggerEvent(ev) for _, fn in ipairs(self.cbs[ev] or {}) do fn() end end
function OpenAllBags(a) log("OpenAllBags(%s)", tostring(a)) for i = 0, 5 do OPEN[i] = true end EventRegistry:TriggerEvent("ContainerFrame.OpenAllBags") end
function IsBagOpen(id) return OPEN[id] or false end
function CloseBag(id) OPEN[id] = nil log("CloseBag(%d)", id) end
PROF_BAGS = { [3] = true }
function IsInventoryItemProfessionBag(u, inv) return PROF_BAGS[inv - 30] or false end
C_Container.ContainerIDToInventoryID = function(id) return id + 30 end
Enum.BagIndex.ReagentBag = 5

-- qnInventory needs: Blizzard's windows that receive the view header bars
ContainerFrameCombinedBags = NewFrame("Frame", "ContainerFrameCombinedBags", UIParent)
ContainerFrameCombinedBags.EnumerateValidItems = function() return ipairs({}) end
BankFrame = NewFrame("Frame", "BankFrame", UIParent)
MailFrame = NewFrame("Frame", "MailFrame", UIParent)
-- replica windows of qnInventory (grid layout, nine slice, money frame)
GridLayoutMixin = { Direction = { BottomRightToTopLeft = 1, TopLeftToBottomRight = 2 } }
AnchorUtil = {
	CreateAnchor = function(point, rel, relPoint, x, y) return { point, rel, relPoint, x, y } end,
	CreateGridLayout = function(direction, columns, hSpacing, vSpacing) return { direction, columns, hSpacing, vSpacing } end,
	GridLayout = function(items, anchor, layout) end,
}
NineSliceUtil = { ApplyLayoutByName = function() end, UpdateCornerCropping = function() end }
function MoneyFrame_SetType() end
function MoneyFrame_Update() end
C_Item = C_Item or {}
C_Item.GetItemIconByID = function() return 134400 end
C_Item.GetItemInfo = function() return nil end
C_Item.GetItemQualityByID = function() return 1 end
function SetItemButtonTexture() end
function SetItemButtonCount() end
function SetItemButtonQuality() end
UISpecialFrames = {}
-- Blizzard addons are always already loaded in the stub
EventUtil = { ContinueOnAddOnLoaded = function(name, fn) fn() end }
C_Bank.FetchMaxNumBankTabs = function() return 1 end
C_Bank.FetchNextPurchasableBankTabData = function() return nil end
function GetInventoryItemLink() return nil end
function GetInboxItemLink() return nil end
-- Items with location, client-side locks and the merchant (qnInventory, Unsellable.lua).
-- QN_ITEMS_AT["bag:slot"] / QN_ITEMS_AT["equip:slot"] = { id, guid, quality }; QN_LOCKS[guid] = true
QN_ITEMS_AT, QN_LOCKS, QN_CURSOR_ITEM = {}, {}, nil
ItemLocation = {}
function ItemLocation:CreateFromBagAndSlot(bag, slot) return { key = bag .. ":" .. slot } end
function ItemLocation:CreateFromEquipmentSlot(slot) return { key = "equip:" .. slot } end
C_Item.DoesItemExist = function(loc) return QN_ITEMS_AT[loc.key] ~= nil end
C_Item.GetItemID = function(loc) return QN_ITEMS_AT[loc.key].id end
C_Item.GetItemGUID = function(loc) return QN_ITEMS_AT[loc.key].guid end
C_Item.IsLocked = function(loc) return QN_LOCKS[QN_ITEMS_AT[loc.key].guid] or false end
C_Item.LockItem = function(loc) QN_LOCKS[QN_ITEMS_AT[loc.key].guid] = true end
C_Item.UnlockItem = function(loc) QN_LOCKS[QN_ITEMS_AT[loc.key].guid] = nil end
C_Cursor = C_Cursor or {}
C_Cursor.GetCursorItem = function() return QN_CURSOR_ITEM end
C_Container.UseContainerItem, C_Container.PickupContainerItem = nop, nop
C_Container.SortBags = nop
C_Container.GetBackpackAutosortDisabled = function() return false end
C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
BagItemAutoSortButton = NewFrame("Button", "BagItemAutoSortButton")
C_Container.GetBackpackSellJunkDisabled = function() return false end
C_Container.GetBagSlotFlag = function() return false end
function PickupInventoryItem() end
function HandleModifiedItemClick() return false end
function GetMouseButtonClicked() return QN_MOUSE_BUTTON or "LeftButton" end
BankPanelItemButtonMixin = { Refresh = nop }
function PaperDollItemSlotButton_Update() end
function MerchantFrame_OnSellAllJunkButtonClicked() StaticPopup_Show("GENERIC_CONFIRMATION") end
UIErrorsFrame = NewFrame("Frame", "UIErrorsFrame")
RED_FONT_COLOR = RED_FONT_COLOR or { GetRGB = function() return 1, 0.1, 0.1 end }
function UIErrorsFrame:AddExternalErrorMessage(text) LAST_ERROR = text end
INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED = 1, 19
Enum.ItemQuality = Enum.ItemQuality or { Poor = 0, Common = 1 }
Enum.BagSlotFlags = { DisableAutoSort = 1, ClassEquipment = 2, ClassConsumables = 4, ClassProfessionGoods = 8, ClassJunk = 16, ClassQuestItems = 32, ExcludeJunkSell = 64, ClassReagents = 128, ExpansionCurrent = 256, ExpansionLegacy = 512 }
VALID.ITEM_UNLOCKED = true   -- ContainerDocumentation (qnInventory)

-- qnBuffMod needs
BuffFrame = NewFrame("Frame", "BuffFrame")
DebuffFrame = NewFrame("Frame", "DebuffFrame")
ChatFontNormal = NewFrame("Font", "ChatFontNormal")
function ChatFontNormal:GetFont() return "Fonts\\ARIALN.TTF", 14, "" end
GameFontNormal = NewFrame("Font", "GameFontNormal")
function GameFontNormal:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function CreateFont(name) local f = NewFrame("Font", name) f.GetFont = function() return "x", 12, "" end return f end

-- Objective tracker (Blizzard_ObjectiveTracker) --------------------------------
-- Fonts with file/height; SetFontObject copies file and height of the template as in the client
local function TrackerFont(name, height)
	local f = NewFrame("Font", name)
	f._path, f._height, f._flags = "Fonts\\FRIZQT__.TTF", height, ""
	function f:GetFont() return self._path, self._height, self._flags end
	function f:SetFont(path, h, flags) self._path, self._height, self._flags = path, h, flags end
	function f:SetFontObject(src)
		if type(src) == "string" then src = _G[src] end
		self._font = src
		self._path, self._height, self._flags = src:GetFont()
	end
	_G[name] = f
	return f
end
for size = 12, 22 do TrackerFont("ObjectiveTrackerFont" .. size, size) end
TrackerFont("ObjectiveTrackerLineFont", 12)
TrackerFont("ObjectiveTrackerHeaderFont", 14)
-- as in Blizzard_ObjectiveTrackerManager.lua (limits 12-20, header 2 larger)
ObjectiveTrackerManager = { updates = 0 }
function ObjectiveTrackerManager:UpdateAll() self.updates = self.updates + 1 end
function ObjectiveTrackerManager:SetTextSize(textSize)
	if textSize < 12 or textSize > 20 then return end
	ObjectiveTrackerLineFont:SetFontObject("ObjectiveTrackerFont" .. textSize)
	ObjectiveTrackerHeaderFont:SetFontObject("ObjectiveTrackerFont" .. (textSize + 2))
	self:UpdateAll()
end
GameFontNormalSmall = NewFrame("Font", "GameFontNormalSmall")
ChatFontSmall = NewFrame("Font", "ChatFontSmall")
NumberFontNormal = NewFrame("Font", "NumberFontNormal")
-- Key text for a key (C function)
function GetBindingText(key) return key end
-- Tooltip data of an inventory slot: QN_TOOLTIP[slot] = { "line", ... } (leftText per line)
QN_TOOLTIP = {}
C_TooltipInfo = { GetInventoryItem = function(unit, slot)
	local lines = QN_TOOLTIP[slot]
	if not lines then return nil end
	local data = { lines = {} }
	for i, text in ipairs(lines) do data.lines[i] = { leftText = text } end
	return data
end }
INVSLOT_MAINHAND, INVSLOT_OFFHAND, INVSLOT_RANGED = 16, 17, 18
ENCHANTS = {}
C_PaperDollInfo = { GetTemporaryEnchantmentInfo = function(slot) return ENCHANTS[slot] end }
AURAS = {}
-- Filter as in the client: HELPFUL/HARMFUL (isHarmful), CANCELABLE or !CANCELABLE (field cancelable)
local function MatchesFilter(a, filter)
	filter = filter or "HELPFUL"
	if (a.isHarmful or false) ~= (filter:find("HARMFUL") ~= nil) then return false end
	if filter:find("!CANCELABLE", 1, true) then return not a.cancelable end
	if filter:find("CANCELABLE", 1, true) then return a.cancelable or false end
	return true
end
-- QN_AURAS_SECRET: aura data locked (combat); the query then aborts as in the client.
-- Auras with locked = true are locked individually.
C_UnitAuras = { GetAuraDataByIndex = function(unit, i, filter)
	if QN_AURAS_SECRET then error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted") end
	local n = 0
	for _, a in ipairs(AURAS[unit] or {}) do
		if MatchesFilter(a, filter) then n = n + 1 if n == i then if a.locked then error("GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted") end return a end end
	end
end }
C_Spell = { IsSpellUsable = function() return true, false end }
-- gathering spells of Forever (qnGatherer offers its kinds only if the client knows the spell)
QN_GATHER_SPELLS = { [2366] = "Herb Gathering", [2575] = "Mining", [7620] = "Fishing", [3365] = "Opening", [22810] = "Opening", [1804] = "Pick Lock" }
function C_Spell.GetSpellName(id) return QN_SPELLS[id] or QN_GATHER_SPELLS[id] end
-- spell ID or name (SpellIdentifier)
function C_Spell.PickupSpell(spell)
	if type(spell) == "string" then
		for id, name in pairs(QN_SPELLS) do if name == spell then spell = id end end
	end
	if QN_SPELLS[spell] then QN_CURSOR = { type = "spell", id = spell, text = nil } end
end
Constants = { MacroConsts = { MAX_ACCOUNT_MACROS = 120, MAX_CHARACTER_MACROS = 30 }, InventoryConstants = { NumBagSlots = 4, NumReagentBagSlots = 1 } }
function SecureCmdOptionParse(c) return "show", nil end
function GetInventoryItemTexture() return 134400 end
function CancelUnitBuff() end
function IsAltKeyDown() return false end
function IsControlKeyDown() return false end
function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end
function UnitHasVehicleUI() return false end
function UnitIsUnit(a, b) return a == b end
function PlaySoundFile() end
function UnitIsPlayer(u) return u == "player" end
function UnitPlayerControlled(u) return u == "player" or u == "pet" end
function UnitIsFriend() return true end
function UnitCanAttack() return false end
function UnitInVehicle() return false end
function UnitClassBase() return "WARRIOR" end
function GetUnitName(u) return u end
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end })
function RegisterUnitWatch() end
function UnregisterUnitWatch() end
function GetInventoryItemID() return nil end
function GetItemInfo() return nil end
function IsInInstance() return false end
function CreateColor(r, g, b, a)
	local c = { r = r, g = g, b = b, a = a or 1 }
	function c:GetRGB() return self.r, self.g, self.b end
	function c:GenerateHexColor() return ("ff%02x%02x%02x"):format(math.floor(self.r * 255 + 0.5), math.floor(self.g * 255 + 0.5), math.floor(self.b * 255 + 0.5)) end
	function c:WrapTextInColorCode(s) return "|c" .. self:GenerateHexColor() .. s .. "|r" end
	return c
end
function CreateColorFromHexString(h)
	local a, r, g, b = h:match("^(%x%x)(%x%x)(%x%x)(%x%x)$")
	return CreateColor(tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, tonumber(a, 16) / 255)
end
AuraUtil = {
	GetAuraBorderColor = function(t) return CreateColor(t == "Magic" and 0.2 or 0.8, 0, 0) end,
	SetAuraSymbol = function(fs) fs:Hide() end,
}
function UnitInRange() return false end

-- Blizzard globals used directly (Forever)
issecretvalue = function() return false end
TIMESTAMP_FORMAT_NONE = "Keine"
TIMESTAMP_FORMAT_HHMM, TIMESTAMP_FORMAT_HHMMSS = "%I:%M ", "%I:%M:%S "
TIMESTAMP_FORMAT_HHMM_AMPM, TIMESTAMP_FORMAT_HHMMSS_AMPM = "%I:%M %p ", "%I:%M:%S %p "
TIMESTAMP_FORMAT_HHMM_24HR, TIMESTAMP_FORMAT_HHMMSS_24HR = "%H:%M ", "%H:%M:%S "
TimeUtil = { BetterDate = function(f, t) return os.date(f, t) end }
C_Secrets = { ShouldAurasBeSecret = function() return QN_AURAS_SECRET or false end, ShouldUnitThreatValuesBeSecret = function() return false end, ShouldUnitThreatStateBeSecret = function() return false end }
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
-- Account bank (BankDocumentation): contents only if CanViewBank; gold via FetchDepositedMoney
QN_ACCOUNT_BANK = { view = false, money = 0 }
C_Bank.CanViewBank = function(t) return t == Enum.BankType.Account and QN_ACCOUNT_BANK.view or t == Enum.BankType.Character end
C_Bank.FetchDepositedMoney = function(t) return t == Enum.BankType.Account and QN_ACCOUNT_BANK.money or 0 end
Enum.DamageMeterStyle = { Default = 0, Thin = 1, Bordered = 2, FullBackground = 3 }
RaidWarningFrame = NewFrame("Frame", "RaidWarningFrame")
ChatTypeInfo = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1 } end })
function BattlefieldMap_LoadUI() end
function ToggleWorldMap() end
function FCF_SavePositionAndDimensions() end
function GetSendMailMoney() return 0 end
function GetSendMailCOD() return 0 end
-- connected realms (C_AutoComplete, AutoCompleteDocumentation); scenarios set QN_CONNECTED_REALMS
C_AutoComplete = C_AutoComplete or {}
function C_AutoComplete.GetAutoCompleteRealms() return QN_CONNECTED_REALMS or {} end
C_Item.IsItemInRange = function() return nil end
-- Item names: QN_ITEM_NAMES[id] = name once cached; RequestLoadItemDataByID only records QN_ITEM_REQUESTS[id]
-- (scenarios then set the name and fire ITEM_DATA_LOAD_RESULT)
QN_ITEM_NAMES, QN_ITEM_REQUESTS = {}, {}
function C_Item.GetItemNameByID(id) return QN_ITEM_NAMES[id] end
function C_Item.IsItemDataCachedByID(id) return QN_ITEM_NAMES[id] ~= nil end
function C_Item.RequestLoadItemDataByID(id) QN_ITEM_REQUESTS[id] = true end
C_Bank.FetchPurchasedBankTabData = function() return {} end

-- Settings-API ------------------------------------------------------------------
Settings = { VarType = { Boolean = "boolean", Number = "number", String = "string" } }
local variables = {}
SETTINGS = variables
local function Category(name)
	local c = { name = name }
	function c:GetID() return name end
	return c
end
local function Layout()
	local l = { inits = {} }
	function l:AddInitializer(i) self.inits[#self.inits + 1] = i end
	return l
end
-- initializers of the controls by variable name (INITIALIZERS[var]); pred = modify predicate of S.Depends
INITIALIZERS = {}
local function Initializer(data)
	local i = data or {}
	if i.setting then INITIALIZERS[i.setting.var] = i end
	function i:SetParentInitializer(p, pred) self.parent, self.pred = p, pred end
	-- like SettingsElementHierarchyMixin: all predicates must be true (modify = pred of the parent included)
	function i:AddModifyPredicate(fn) self.modifyPreds = self.modifyPreds or {} table.insert(self.modifyPreds, fn) end
	function i:IsModifiable()
		if self.pred and not self.pred() then return false end
		for _, fn in ipairs(self.modifyPreds or {}) do if not fn() then return false end end
		return true
	end
	function i:AddSearchTags() end
	return i
end
function Settings.RegisterVerticalLayoutCategory(n) return Category(n), Layout() end
function Settings.RegisterVerticalLayoutSubcategory(p, n) return Category(p.name .. "/" .. n), Layout() end
function Settings.RegisterCanvasLayoutCategory(f, n) return Category(n) end
function Settings.RegisterCanvasLayoutSubcategory(p, f, n) return Category(p.name .. "/" .. n) end
function Settings.RegisterAddOnCategory(c) log("Kategorie %s", c.name) end
function Settings.OpenToCategory(id) log("Öffne %s", tostring(id)) end
function Settings.RegisterAddOnSetting() error("RegisterAddOnSetting should no longer be used") end
function Settings.RegisterProxySetting(cat, var, vt, name, default, get, set)
	assert(not variables[var], "Duplicate variable: " .. var)
	assert(default ~= nil, "Proxy without default: " .. var)
	local s = { var = var, cbs = {}, vt = vt }
	function s:GetValue() return get() end
	function s:SetValue(v)
		assert(type(v) == vt, ("Type error %s: %s instead of %s"):format(var, type(v), vt))
		set(v)
		for _, cb in ipairs(self.cbs) do cb(self, v) end
	end
	function s:NotifyUpdate() local v = get() for _, cb in ipairs(self.cbs) do cb(self, v) end end
	function s:SetValueChangedCallback(cb) self.cbs[#self.cbs + 1] = cb end
	function s:GetDefaultValue() return default end
	variables[var] = s
	local dv = get()
	assert(type(dv) == vt, ("Type error on read %s: %s instead of %s"):format(var, type(dv), vt))
	return s
end
function Settings.CreateCheckbox(cat, s, tip) return Initializer({ setting = s }) end
function Settings.CreateSlider(cat, s, o, tip) return Initializer({ setting = s }) end
function Settings.CreateDropdown(cat, s, getOptions, tip)
	local opts = getOptions()
	assert(type(opts) == "table" and #opts > 0, "Dropdown without entries: " .. s.var)
	return Initializer({ setting = s, getOptions = getOptions })
end
function Settings.CreateSliderOptions() return { SetLabelFormatter = nop } end
function Settings.CreateColorSwatch(cat, s, tip) return Initializer({ setting = s }) end
function Settings.CreateControlTextContainer()
	local c = { data = {} }
	function c:Add(v, t) self.data[#self.data + 1] = { value = v, label = t } end
	function c:GetData() return self.data end
	return c
end
function CreateSettingsListSectionHeaderInitializer(t) return Initializer({ header = t }) end
function CreateSettingsButtonInitializer(n, bt, click) return Initializer({ button = bt, click = click }) end

-- Edit mode -------------------------------------------------------------
EditModeManagerFrame = NewFrame("Frame", "EditModeManagerFrame")
EDIT_LAYOUTS = {
	{ layoutType = 0, layoutName = "Modern" },
	{ layoutType = 0, layoutName = "Klassisch" },
	{ layoutType = 1, layoutName = "Raid" },
	{ layoutType = 2, layoutName = "Solo" },
}
function EditModeManagerFrame:UpdateLayoutInfo(info) self.layoutInfo = info end
function EditModeManagerFrame:SelectLayout(i) self.layoutInfo.activeLayout = i end
function EditModeManagerFrame:SaveLayouts() end
function EditModeManagerFrame:IsEditModeActive() return QN_EDIT_MODE or false end

-- Edit Mode systems (Blizzard_ActionBar, Blizzard_MicroMenu, Blizzard_StatusTrackingBar): protected
-- action bars; SetPoint/ClearAllPoints/SetScale overridden in Lua (EditModeSystemMixin), the override
-- counts the calls (addon code must use the raw widget methods)
EDIT_MODE_OVERRIDE_CALLS = 0
local function EditModeSystem(name, w, h, parent, protected)
	local f = NewFrame("Frame", name, parent or UIParent)
	f._w, f._h, f._protected = w, h, protected
	for _, m in ipairs({ "SetPoint", "ClearAllPoints", "SetScale" }) do
		local base = Frame[m]
		f[m] = function(self, ...) EDIT_MODE_OVERRIDE_CALLS = EDIT_MODE_OVERRIDE_CALLS + 1 return base(self, ...) end
	end
	return f
end
EditModeSystem("MainActionBar", 540, 45, nil, true)
EditModeSystem("MultiBarBottomLeft", 540, 45, nil, true)
EditModeSystem("MultiBarBottomRight", 540, 45, nil, true)
EditModeSystem("MultiBarRight", 540, 45, nil, true)
EditModeSystem("MultiBarLeft", 45, 540, nil, true)
EditModeSystem("PetActionBar", 330, 30, nil, true)
EditModeSystem("StanceBar", 330, 30, nil, true)
EditModeSystem("MicroMenuContainer", 290, 40)
EditModeSystem("MainMenuBarVehicleLeaveButton", 32, 32, MainActionBar, true)
EditModeSystem("MainStatusTrackingBarContainer", 830, 11)
EditModeSystem("PossessActionBar", 90, 30, nil, true)._shown = false   -- hidden="true" in the XML
EditModeSystem("ExtraAbilityContainer", 200, 100)._shown = false
EditModeSystem("SecondaryStatusTrackingBarContainer", 830, 11)
function SetEditModeLayout(i, viaSelect)
	if viaSelect and EditModeManagerFrame.layoutInfo then
		EditModeManagerFrame:SelectLayout(i)
	else
		EditModeManagerFrame.layoutInfo = { layouts = EDIT_LAYOUTS, activeLayout = i }
		FireEvent("EDIT_MODE_LAYOUTS_UPDATED")
	end
	RunTimers()
end

-- Loading addons ------------------------------------------------------------------
function LoadAddon(name)
	local ns = {}
	local toc = READFILE(ADDONS .. "/" .. name .. "/" .. name .. ".toc")
	assert(toc, "no TOC: " .. name)
	for line in toc:gmatch("[^\n]+") do
		line = line:gsub("\r", "")
		if line ~= "" and not line:match("^#") and not line:match("%.xml$") then
			local path = ADDONS .. "/" .. name .. "/" .. line:gsub("\\", "/")
			-- WoW skips missing files; qnViewPort\Monitors.lua is machine-specific (not in the
			-- repo), the scenarios set qnViewPortMonitors themselves
			if line ~= "Monitors.lua" and READFILE(path) then
				local chunk, err = loadfile(path)
				assert(chunk, err)
				chunk(name, ns)
			end
		end
	end
	FireEvent("ADDON_LOADED", name)
	return ns
end

function Check(cond, msg)
	if cond then print("OK    " .. msg) else print("FAIL  " .. msg) FAILS = (FAILS or 0) + 1 end
end

-- qnInventory needs
local UMLAUT = { ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü" }
local function lowerUtf8(s) return (s:lower():gsub("\195[\132\150\156]", UMLAUT)) end
function strcmputf8i(a, b) a, b = lowerUtf8(a), lowerUtf8(b) return a == b and 0 or (a < b and -1 or 1) end
function GetNormalizedRealmName() return (GetRealmName():gsub("[%s%-]", "")) end
ATTACHMENTS_MAX_SEND, ATTACHMENTS_MAX_RECEIVE = 12, 16
NORMAL_FONT_COLOR = CreateColor(1, 0.82, 0)

-- combined bags (CVar combinedBags)
ContainerFrameSettingsManager = { IsUsingCombinedBags = function(_, id) return C_CVar._v.combinedBags == "1" and (not id or (id >= 0 and id <= 4)) end }

-- qnThreatMeter needs: built-in damage meter (Blizzard_DamageMeter), bar helpers
AbbreviateLargeNumbers = function(v) if issecretvalue(v) then return v end return tostring(math.floor(v)) end
Enum.StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 }
QN_DM = { barHeight = 30, spacing = 4, style = 1, textScale = 1.2, bgAlpha = 0.7, windowAlpha = 0.9, icons = false, classColor = true }
DamageMeter = NewFrame("Frame", "DamageMeter")
for key, field in pairs({ BarHeight = "barHeight", BarSpacing = "spacing", Style = "style", TextScale = "textScale", BackgroundAlpha = "bgAlpha", WindowAlpha = "windowAlpha" }) do
	DamageMeter["Get" .. key] = function() return QN_DM[field] end
	DamageMeter["Set" .. key] = function(_, v) QN_DM[field] = v end
end
function DamageMeter:ShouldShowBarIcons() return QN_DM.icons end
function DamageMeter:SetShowBarIcons(v) QN_DM.icons = v end
function DamageMeter:ShouldUseClassColor() return QN_DM.classColor end
function DamageMeter:SetUseClassColor(v) QN_DM.classColor = v end
-- Damage Meter windows (Blizzard_DamageMeter, DamageMeterSessionWindow.xml/.lua): header texts are
-- FontStrings inheriting GameFontNormalMed1, Header is a texture of height 32, SessionTimer is
-- anchored TOPLEFT to it. DamageMeter:SetupSessionWindow creates/refreshes a window.
TrackerFont("GameFontNormalMed1", 13)
DamageMeter.windowDataList = {}
local function DamageText(name)
	local f = TrackerFont(name, 13)
	f:SetFontObject("GameFontNormalMed1")
	f.SetPoint = Frame.SetPoint
	f.ClearAllPoints = Frame.ClearAllPoints
	_G[name] = nil
	return f
end
function DamageMeter:SetupSessionWindow(index, data)
	if not data.sessionWindow then
		local w = NewFrame("Frame", "DamageMeterSessionWindow" .. index)
		w.Header = NewFrame("Frame")
		w.Header:SetHeight(32)
		w.SessionTimer = DamageText("QN_DMTimer" .. index)
		w.SessionTimer:SetPoint("TOPLEFT", w.Header, "TOPLEFT", 1, -9)
		w.sessionName, w.typeName, w.notActive = DamageText("QN_DMSession" .. index), DamageText("QN_DMType" .. index), DamageText("QN_DMNot" .. index)
		function w:GetHeader() return self.Header end
		function w:GetSessionTimerFontString() return self.SessionTimer end
		function w:GetSessionName() return self.sessionName end
		function w:GetDamageMeterTypeName() return self.typeName end
		function w:GetNotActiveFontString() return self.notActive end
		data.sessionWindow = w
	end
end
function DamageMeter:ForEachSessionWindow(func, ...)
	for _, data in pairs(self.windowDataList) do
		if data.sessionWindow then func(data.sessionWindow, ...) end
	end
end
-- qnViewPort needs: world map (Blizzard_WorldMap is not load-on-demand), CVar defaults
WorldMapFrame = NewFrame("Frame", "WorldMapFrame")
WorldMapFrame._shown = false
function WorldMapFrame:SetMapID(id) self.mapID = id end
-- Maximize/minimize (Blizzard_WorldMap.lua): the panel manager places the maximized map with
-- maximizePoint "TOP" at UIParent, the minimized one as a left panel at UIParent TOPLEFT
-- (UIParentPanelManager.lua, UpdateUIPanelPositions); the blackout area covers UIParent (XML).
WorldMapFrame.minimizedWidth, WorldMapFrame.minimizedHeight = 702, 534
WorldMapFrame.isMaximized = false
WorldMapFrame.BlackoutFrame = NewFrame("Frame", nil, WorldMapFrame)
WorldMapFrame.BlackoutFrame:SetAllPoints(UIParent)
function WorldMapFrame:IsMaximized() return self.isMaximized == true end
function WorldMapFrame:GetPoint(i) local p = (self._points or {})[i or 1] if p then return unpack(p) end end
function WorldMapFrame:OnFrameSizeChanged() end
function WorldMapFrame:UpdateMaximizedSize() self:SetSize(UIParent:GetHeight() * 1.3, UIParent:GetHeight()) end
function WorldMapFrame:SynchronizeDisplayState()
	self:ClearAllPoints()
	if self:IsMaximized() then
		self:SetPoint("TOP", UIParent, "TOP")
	else
		self:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
	end
end
function WorldMapFrame:Maximize() self.isMaximized = true self:UpdateMaximizedSize() self:SynchronizeDisplayState() end
function WorldMapFrame:Minimize() self.isMaximized = false self:SetSize(self.minimizedWidth, self.minimizedHeight) self:SynchronizeDisplayState() end
-- Panel manager (UIParentPanelManager.lua): shows/hides; the map above sets its position itself
function ShowUIPanel(frame) if frame then frame:Show() if frame.SynchronizeDisplayState then frame:SynchronizeDisplayState() end end end
function HideUIPanel(frame) if frame then frame:Hide() end end
function UpdateUIPanelPositions(frame) if frame and frame.SynchronizeDisplayState then frame:SynchronizeDisplayState() end end
C_CVar.GetCVarDefault = function(k) return ({ mapFade = "1" })[k] end

-- qnUnitFrames needs: raid-style frames (Blizzard_UnitFrame\Shared\CompactUnitFrame.lua),
-- classic party frames (Shared\PartyFrame.lua: pool of PartyMemberFrameTemplate), spellbook
function CompactUnitFrame_SetUpFrame(frame, func, ...) if func then func(frame, ...) end end
PartyFrame = NewFrame("Frame", "PartyFrame")
QN_PARTY_FRAMES = {}   -- active frames of the pool
PartyFrame.PartyMemberFramePool = { EnumerateActive = function()
	local i = 0
	return function() i = i + 1 return QN_PARTY_FRAMES[i] end
end }
function PartyFrame:InitializePartyMemberFrames() end
Enum.TooltipDataType.Unit = 2
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
Enum.SpellBookItemType = { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }
-- QN_SPELLBOOK[skill line] = { info = SpellBookSkillLineInfo fields, items = { SpellBookItemInfo, ... } }
QN_SPELLBOOK = {}
C_SpellBook = {}
function C_SpellBook.GetNumSpellBookSkillLines() return #QN_SPELLBOOK end
function C_SpellBook.GetSpellBookSkillLineInfo(i)
	local line = QN_SPELLBOOK[i]
	if not line then return nil end
	local offset = 0
	for j = 1, i - 1 do offset = offset + #QN_SPELLBOOK[j].items end
	local info = CopyTable(line.info or {})
	info.name = info.name or ("Linie " .. i)
	info.itemIndexOffset, info.numSpellBookItems = offset, #line.items
	info.isGuild, info.shouldHide = false, info.shouldHide or false
	return info
end
function C_SpellBook.GetSpellBookItemInfo(slot, bank)
	for _, line in ipairs(QN_SPELLBOOK) do
		if slot <= #line.items then
			local item = CopyTable(line.items[slot])
			item.itemType = item.itemType or Enum.SpellBookItemType.Spell
			item.isPassive = item.isPassive or false
			return item
		end
		slot = slot - #line.items
	end
end
-- spell book item with isAutoAttack = true is the melee auto attack
function C_SpellBook.IsAutoAttackSpellBookItem(slot, bank)
	local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
	return item and item.isAutoAttack or false
end
-- Range checks (qnUnitFrames): QN_SPELLINFO[id] = { name, minRange, maxRange, harmful, usable,
-- noPower, icon }, QN_DISTANCE[unit] = distance in yards; nil range = cannot be checked (unknown
-- spell, no unit, QN_FRIENDLY[unit] for harmful spells); QN_DISTANCE_CHECKED[unit]: UnitDistanceSquared
-- reports the distance (otherwise 0, false)
QN_SPELLINFO, QN_DISTANCE, QN_FRIENDLY, QN_DISTANCE_CHECKED = {}, {}, {}, {}
function C_Spell.IsSpellHarmful(id) local s = QN_SPELLINFO[id] return s and s.harmful or false end
function C_Spell.GetSpellInfo(id)
	local s = QN_SPELLINFO[id]
	if s then return { name = s.name or tostring(id), spellID = id, iconID = s.icon or id, originalIconID = s.icon or id, castTime = 0, minRange = s.minRange or 0, maxRange = s.maxRange or 0 } end
end
function C_Spell.IsSpellInRange(id, unit)
	local s, d = QN_SPELLINFO[id], QN_DISTANCE[unit]
	if not s or s.unchecked or not d or not UnitExists(unit) or (s.harmful and QN_FRIENDLY[unit]) then return nil end
	-- alwaysInRange: as Heroic Strike in the game (true at charge distance);
	-- closeInRange: within the minimum range still true (not known how the game reports it)
	if s.alwaysInRange then return true end
	return d <= (s.maxRange or 0) and (s.closeInRange or d >= (s.minRange or 0))
end
function UnitDistanceSquared(unit)
	local d = QN_DISTANCE[unit]
	if d and QN_DISTANCE_CHECKED[unit] then return d * d, true end
	return 0, false
end
-- QN_POSITION[unit] = { x, y, z, mapID }; without an entry the game reports nothing (nil)
QN_POSITION = {}
function UnitPosition(unit)
	local p = QN_POSITION[unit]
	if p then return p[1], p[2], p[3], p[4] end
end
-- PlayerScriptDocumentation: 1 inspect (28 yd), 2 trade (11.11), 3 duel (9.9), 4 follow (28)
function CheckInteractDistance(unit, i)
	local d = QN_DISTANCE[unit]
	return d ~= nil and d <= ({ 28, 11.11, 9.9, 28 })[i]
end
function C_Spell.IsSpellUsable(id)
	local s = QN_SPELLINFO[id]
	if not s then return true, false end
	return s.usable ~= false, s.noPower or false
end
C_Spell.GetSpellTexture = C_Spell.GetSpellTexture or function(id) local s = QN_SPELLINFO[id] return s and s.icon or id end

-- Restricted environment (Blizzard_RestrictedAddOnEnvironment), only on request of a scenario:
-- call EnableRestrictedEnvironment() before LoadAddon. Modeled on the Forever source:
--   SecureHandlerWrapScript (SecureHandlers.lua: Wrapped_Drag, Wrapped_Attribute, Wrapped_ShowHide;
--   false from the pre-snippet aborts), SecureHandlerExecute, frame handles (RestrictedFrames.lua:
--   Get/SetAttribute, Show/Hide with statehidden, ClearBindings, SetBindingClick, ChildUpdate only direct
--   children), scope (RestrictedEnvironment.lua, excerpt; PlayerInCombat = UnitAffectingCombat),
--   state drivers (SecureStateDriver.lua: resolveDriver, visibility sets statehidden),
--   _onstate-<state> (SecureHandlerStateTemplate), click via key binding (SecureTemplates.lua:
--   SecureActionButton_OnClick with useOnKeyDown/CVar ActionButtonUseKeyDown, SECURE_ACTIONS.click).
-- Insecure code must not change bindings, state drivers and wraps in combat (error).
-- Macro conditions: QN_CONDITIONS[name] = true (vehicleui, combat, bonusbar:1 ...), then UpdateStateDrivers().
-- Bindings: BINDINGS[owner][key] = "frameName:mouseButton"; PressBinding(key, down) presses or
-- releases (click only if the frame registered that direction with RegisterForClicks).
-- WRAPPED[frame][script] = { header, pre }: installed wraps.
function EnableRestrictedEnvironment()
	BINDINGS, WRAPPED = {}, {}
	QN_CONDITIONS = QN_CONDITIONS or {}
	local all, handles, drivers = {}, {}, {}
	local secureDepth = 0
	local Changed, Run

	local function Blocked(what)
		if InCombatLockdown() and secureDepth == 0 then
			error("ADDON_ACTION_BLOCKED: " .. what .. " in combat", 3)
		end
	end

	-- Set an attribute from secure code (no combat lock) and emulate OnAttributeChanged
	local function RawSet(frame, k, v)
		frame._attr = frame._attr or {}
		frame._attr[k] = v
		Changed(frame, k, v)
	end

	local HANDLE = {}
	HANDLE.__index = HANDLE
	local function Handle(frame)
		if not frame then return nil end
		local h = handles[frame]
		if not h then
			h = setmetatable({ _frame = frame }, HANDLE)
			handles[frame] = h
		end
		return h
	end
	function HANDLE:GetAttribute(k) return self._frame:GetAttribute(k) end
	function HANDLE:SetAttribute(k, v)
		assert(type(k) == "string" and not k:match("^_"), "Invalid attribute name")
		RawSet(self._frame, k, v)
	end
	function HANDLE:GetName() return self._frame:GetName() end
	function HANDLE:IsShown() return self._frame:IsShown() end
	function HANDLE:Show(skip) self._frame:Show() if not skip then RawSet(self._frame, "statehidden", nil) end end
	function HANDLE:Hide(skip) self._frame:Hide() if not skip then RawSet(self._frame, "statehidden", true) end end
	function HANDLE:ClearBindings() ClearOverrideBindings(self._frame) end
	function HANDLE:SetBindingClick(prio, key, name, button)
		if getmetatable(name) == HANDLE then name = name:GetName() end
		assert(type(name) == "string" and not name:find(":"), "Invalid click target name")
		SetOverrideBindingClick(self._frame, prio, key, name, button)
	end
	function HANDLE:ChildUpdate(id, message)
		for _, f in ipairs(all) do
			if f:GetParent() == self._frame and f:IsProtected() then
				local body = f:GetAttribute("_childupdate-" .. tostring(id)) or f:GetAttribute("_childupdate")
				if body then Run(body, f, self._frame, "self,scriptid,message", id, message) end
			end
		end
	end

	Run = function(body, frame, header, signature, ...)
		local env = {
			self = Handle(frame), control = Handle(header),
			math = math, string = string, select = select, tonumber = tonumber, tostring = tostring,
			format = string.format, strsub = string.sub, strmatch = string.match, strfind = string.find,
			IsModifiedClick = IsModifiedClick, SecureCmdOptionParse = SecureCmdOptionParse,
			PlayerInCombat = function() return UnitAffectingCombat("player") or UnitAffectingCombat("pet") end,
		}
		local chunk = assert(load("local " .. signature .. " = ...\n" .. body, "=snippet", "t", env))
		secureDepth = secureDepth + 1
		local r = table.pack(pcall(chunk, Handle(frame), ...))
		secureDepth = secureDepth - 1
		if not r[1] then error(r[2], 0) end
		return table.unpack(r, 2, r.n)
	end

	Changed = function(frame, k, v)
		local w = WRAPPED[frame] and WRAPPED[frame].OnAttributeChanged
		if w and type(k) == "string" and not k:match("^_") then
			Run(w.pre, frame, w.header, "self,name,value", k, v)
		end
		local id = type(k) == "string" and k:match("^state%-(.+)$")
		local body = id and frame:GetAttribute("_onstate-" .. id)
		if body then Run(body, frame, frame, "self,stateid,newstate", id, v) end
	end

	-- Remember frames (ChildUpdate), report attributes, register clicks, Click()
	local create = CreateFrame
	CreateFrame = function(...)
		local f = create(...)
		all[#all + 1] = f
		local set = f.SetAttribute
		f.SetAttribute = function(self, k, v)
			set(self, k, v)
			Changed(self, k, v)
		end
		f.RegisterForClicks = function(self, ...) self._clicks = { ... } end
		f.Click = function(self, button, down)
			if self._scripts.OnClick then self._scripts.OnClick(self, button or "LeftButton", down or false) end
		end
		return f
	end

	function SecureHandlerWrapScript(frame, script, header, pre)
		Blocked("SecureHandlerWrapScript")
		assert(header and header:IsProtected(), "Header frame must be explicitly protected")
		assert(type(pre) == "string", "Invalid pre-handler body")
		WRAPPED[frame] = WRAPPED[frame] or {}
		WRAPPED[frame][script] = { header = header, pre = pre }
		if script == "OnAttributeChanged" then
			return   -- handled by Changed()
		end
		local orig = frame._scripts[script]
		local drag = script == "OnDragStart" or script == "OnReceiveDrag"
		frame._scripts[script] = function(self, ...)
			if not InCombatLockdown() or self:IsProtected() then
				local r
				if drag then
					r = Run(pre, self, header, "self,button,kind,value", (...))
				else
					r = Run(pre, self, header, "self")
				end
				if r == false then return end
			end
			if orig then return orig(self, ...) end
		end
	end

	function SecureHandlerExecute(frame, body)
		Blocked("SecureHandlerExecute")
		assert(frame:IsProtected(), "Header frame must be explicitly protected")
		Run(body, frame, frame, "self")
	end

	function SetOverrideBindingClick(owner, prio, key, name, button)
		Blocked("SetOverrideBindingClick")
		BINDINGS[owner] = BINDINGS[owner] or {}
		BINDINGS[owner][key] = name .. ":" .. (button or "LeftButton")
	end
	function SetOverrideBinding(owner, prio, key, action)
		Blocked("SetOverrideBinding")
		BINDINGS[owner] = BINDINGS[owner] or {}
		BINDINGS[owner][key] = action
	end
	function ClearOverrideBindings(owner)
		Blocked("ClearOverrideBindings")
		BINDINGS[owner] = nil
	end

	-- Macro condition (excerpt of SecureCmdOptionParse): "[a,b][c] value; value", noX negates
	local function Parse(values)
		for clause in (values .. ";"):gmatch("([^;]*);") do
			clause = strtrim(clause)
			local conds, value = clause:match("^(%[.*%])%s*(.*)$")
			if not conds then
				return clause
			end
			for group in conds:gmatch("%[(.-)%]") do
				local ok = true
				for c in (group .. ","):gmatch("([^,]*),") do
					c = strtrim(c)
					if c ~= "" then
						local neg = c:match("^no(.+)$")
						local on
						if neg then on = not QN_CONDITIONS[neg] else on = QN_CONDITIONS[c] end
						if not on then ok = false end
					end
				end
				if ok then return value end
			end
		end
	end
	local function Resolve(frame, attribute, values)
		local v = Parse(values)
		if attribute == "state-visibility" then
			if v == "show" then
				frame:Show()
				RawSet(frame, "statehidden", nil)
			elseif v == "hide" then
				frame:Hide()
				RawSet(frame, "statehidden", true)
			end
		elseif v then
			if v == "nil" then v = nil else v = tonumber(v) or v end
			if frame:GetAttribute(attribute) ~= v then RawSet(frame, attribute, v) end
		end
	end
	function RegisterAttributeDriver(frame, attribute, values)
		Blocked("RegisterAttributeDriver")
		drivers[frame] = drivers[frame] or {}
		drivers[frame][attribute] = values
		Resolve(frame, attribute, values)
	end
	function UnregisterAttributeDriver(frame, attribute)
		Blocked("UnregisterAttributeDriver")
		if drivers[frame] then drivers[frame][attribute] = nil end
	end
	function RegisterStateDriver(frame, state, values) RegisterAttributeDriver(frame, "state-" .. state, values) end
	function UnregisterStateDriver(frame, state) UnregisterAttributeDriver(frame, "state-" .. state) end
	function UpdateStateDrivers()
		for frame, list in pairs(drivers) do
			for attribute, values in pairs(list) do Resolve(frame, attribute, values) end
		end
	end

	local function Registered(f, button, down)
		for _, r in ipairs(f._clicks or {}) do
			if (r == "AnyDown" and down) or (r == "AnyUp" and not down) or r == button .. (down and "Down" or "Up") then
				return true
			end
		end
		return false
	end
	function PressBinding(key, down)
		for _, list in pairs(BINDINGS) do
			local target = list[key]
			if target then
				local name, button = target:match("^(.-):(.+)$")
				local f = _G[name]
				if f and Registered(f, button, down) then
					if f._template == "SecureActionButtonTemplate" then
						-- SecureActionButton_OnClick without isKeyPress/isSecureAction (addon frames)
						local useOnKeyDown = f:GetAttribute("useOnKeyDown")
						if useOnKeyDown == nil then useOnKeyDown = GetCVarBool("ActionButtonUseKeyDown") end
						if (down and useOnKeyDown) or (not down and not useOnKeyDown) then
							local delegate = f:GetAttribute("type") == "click" and f:GetAttribute("clickbutton")
							if delegate then delegate:Click(button) end
						end
					elseif f._scripts.OnClick then
						f._scripts.OnClick(f, button, down)
					end
				end
				return true
			end
		end
		return false
	end
end

-- qnTooltip needs: complete tooltips, only on request of a scenario: call EnableTooltips() before
-- LoadAddon. Modeled on the Forever source:
--   tooltip data (TooltipDataHandler.lua InternalProcessInfo): add lines, set lineIndex,
--   post calls per type, Show; types and line types from TooltipInfoSharedDocumentation.
--   GameTooltipTemplate (Mainline\GameTooltip.xml): lines $parentTextLeftN/RightN, NineSlice, StatusBar.
-- Units: QN_UNITS[unit] = { name, realm, class, className, level, raceName, factionGroup,
--   factionName, reaction, classif, creature, isPlayer, guid, guild = { name, rank, index, realm }, surname,
--   dead, health, maxHealth, pvpName, afk, raidIcon, role, title (NPC), target = unit }.
--   "<unit>target" resolves via .target; QN_GUIDS[GUID] = unit (UnitTokenFromGUID).
-- ProcessTooltip(tip, data) processes tooltip data; tip:SetUnit(unit) builds it from QN_UNITS.
function EnableTooltips()
	for _, e in ipairs({ "MODIFIER_STATE_CHANGED", "INSPECT_READY", "UPDATE_CHAT_WINDOWS" }) do VALID[e] = true end
	Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2, Corpse = 3, Object = 4, Currency = 5, UnitAura = 7, Mount = 10, Quest = 23, Macro = 25 }
	Enum.TooltipDataLineType = { None = 0, Blank = 1, UnitName = 2, SpellName = 13, ItemName = 22, UnitLevel = 47, UnitType = 48, UnitDead = 49 }
	POSTCALLS = {}
	TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPreCall = nop, AddLinePreCall = nop, AddLinePostCall = nop }
	function TooltipDataProcessor.AddTooltipPostCall(t, fn)
		POSTCALLS[t] = POSTCALLS[t] or {}
		table.insert(POSTCALLS[t], fn)
	end

	-- Fonts
	local function Font(name, file, size, flag)
		local f = NewFrame("Font", name)
		f._fontInfo = { file, size, flag }
		function f:GetFont() return unpack(self._fontInfo) end
		function f:SetFont(a, b, c) self._fontInfo = { a, b, c } end
		function f:SetShadowOffset() end
		function f:SetShadowColor() end
		return f
	end
	Font("GameTooltipHeaderText", "Fonts\\FRIZQT__.TTF", 14, "")
	Font("GameTooltipText", "Fonts\\FRIZQT__.TTF", 12, "")
	Font("Tooltip_Small", "Fonts\\FRIZQT__.TTF", 10, "")
	function NumberFontNormal:GetFont() return "Fonts\\ARIALN.TTF", 12, "" end

	-- Tooltip with lines
	local function Tooltip(name)
		local tip = NewFrame("GameTooltip", name, UIParent)
		tip._shown = false
		tip._lines = 0
		tip.NineSlice = NewFrame("Frame", nil, tip)
		local function Line(side, n)
			local key = name .. "Text" .. side .. n
			return _G[key] or NewFrame("FontString", key, tip)
		end
		function tip:NumLines() return self._lines end
		function tip:AddLine(text, r, g, b)
			self._lines = self._lines + 1
			local left, right = Line("Left", self._lines), Line("Right", self._lines)
			left._text, right._text, left._textColor = text, nil, r and { r, g, b, 1 } or nil
		end
		function tip:AddDoubleLine(l, r)
			self:AddLine(l)
			Line("Right", self._lines)._text = r
		end
		function tip:ClearLines()
			for i = 1, self._lines do Line("Left", i)._text, Line("Right", i)._text = nil, nil end
			self._lines = 0
			self._data = nil
			if self._scripts.OnTooltipCleared then self._scripts.OnTooltipCleared(self) end
		end
		function tip:SetOwner(owner, anchor, x, y)
			self._owner, self._anchor = owner, { anchor, x, y }
			self:ClearLines()
		end
		function tip:GetOwner() return self._owner end
		function tip:SetText(t) self:ClearLines() self:AddLine(t) end
		function tip:HasScript() return true end
		function tip:SetScale(s) self._scale = s end
		function tip:SetHyperlink(link) self._link = link end
		function tip:SetUnit(unit) ProcessTooltip(self, UnitTooltipData(unit)) end
		function tip:GetUnit()
			local d = self._data
			if d and d.type == Enum.TooltipDataType.Unit then
				local unit = UnitTokenFromGUID(d.guid)
				return unit and UnitName(unit), unit, d.guid
			end
		end
		-- left texts of all lines (empty ones as "")
		function tip:Texts()
			local t = {}
			for i = 1, self._lines do t[i] = Line("Left", i)._text or "" end
			return t
		end
		return tip
	end
	GameTooltip = Tooltip("GameTooltip")
	for _, n in ipairs({ "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
		Tooltip(n)
	end
	-- Comparison tooltips (GameTooltip.xml: shoppingTooltips)
	GameTooltip.shoppingTooltips = { ShoppingTooltip1, ShoppingTooltip2 }
	ItemRefTooltip.shoppingTooltips = { ItemRefShoppingTooltip1, ItemRefShoppingTooltip2 }
	function GameTooltip:SetBagItem(bag, slot) self._bagItem = { bag, slot } self:Show() end
	-- Health bar (GameTooltipUnitHealthBarMixin: value 0-1)
	local bar = NewFrame("StatusBar", "GameTooltipStatusBar", GameTooltip)
	bar._shown = false
	bar._value = 0
	function bar:SetValue(v) self._value = v if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end end
	function bar:GetValue() return self._value end
	function bar:SetStatusBarColor(r, g, b) self._barColor = { r, g, b } end
	function bar:SetStatusBarTexture(t) self._barTexture = t end
	GameTooltip.StatusBar = bar

	function ProcessTooltip(tip, data)
		tip:ClearLines()
		for _, line in ipairs(data.lines or {}) do
			tip:AddLine(line.leftText)
			line.lineIndex = tip:NumLines()
		end
		tip._data = data
		for _, fn in ipairs(POSTCALLS[data.type] or {}) do fn(tip, data) end
		tip:Show()
		SharedTooltip_SetBackdropStyle(tip)
	end
	function SharedTooltip_SetBackdropStyle(tip) tip.NineSlice:Show() end
	function GameTooltip_SetDefaultAnchor(tip, parent)
		tip:SetOwner(parent, "ANCHOR_NONE")
		tip:ClearAllPoints()
		tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -13, 64)
	end
	function GameTooltip_AddInstructionLine(tip, text) tip:AddLine(text) end
	function GameTooltip_AddBlankLineToTooltip(tip) tip:AddLine(" ") end

	-- Units
	QN_UNITS = QN_UNITS or {}
	QN_GUIDS = QN_GUIDS or {}
	local function Resolve(u)
		if type(u) ~= "string" then return nil end
		if QN_UNITS[u] then return u end
		local base = u:match("^(.+)target$")
		if base then
			local b = Resolve(base)
			return b and QN_UNITS[b] and Resolve(QN_UNITS[b].target)
		end
	end
	local function U(u) local r = Resolve(u) return r and QN_UNITS[r] end
	UNIT_RESOLVE = Resolve
	function UnitTokenFromGUID(guid) return QN_GUIDS[guid] end
	function UnitExists(u) return U(u) ~= nil end
	function UnitIsUnit(a, b) local ra, rb = Resolve(a), Resolve(b) return ra ~= nil and ra == rb end
	-- Forever (camelot): first and last name (NameUtil.GetUnitFirstName); realm via GetPlayerInfoByGUID
	function UnitName(u) local d = U(u) if d then return d.name, d.surname end end
	function GetPlayerInfoByGUID(guid) local d = U(QN_GUIDS[guid]) if d then return d.className, d.class, d.raceName, nil, d.sex, d.name, d.realm or "" end end
	function UnitPVPName(u) local d = U(u) return d and (d.pvpName or d.name) end
	function UnitGUID(u) local d = U(u) return d and d.guid end
	function UnitIsPlayer(u) local d = U(u) return d and d.isPlayer or false end
	function UnitLevel(u) local d = U(u) return d and d.level or 0 end
	function UnitEffectiveLevel(u) return UnitLevel(u) end
	function UnitRace(u) local d = U(u) return d and d.raceName end
	function UnitClass(u) local d = U(u) if d then return d.className, d.class end end
	function UnitFactionGroup(u) local d = U(u) if d then return d.factionGroup, d.factionName end end
	function UnitReaction(u) local d = U(u) return d and d.reaction end
	function UnitClassification(u) local d = U(u) return d and d.classif or "normal" end
	function UnitCreatureType(u) local d = U(u) return d and d.creature end
	function UnitSex(u) local d = U(u) return d and d.sex or 1 end
	function GetGuildInfo(u) local d = U(u) if d and d.guild then return unpack(d.guild) end end
	function UnitGroupRolesAssigned(u) local d = U(u) return d and d.role or "NONE" end
	function GetRaidTargetIndex(u) local d = U(u) return d and d.raidIcon end
	function UnitIsPVPFreeForAll() return false end
	function UnitIsQuestBoss(u) local d = U(u) return d and d.questBoss or false end
	function UnitIsAFK(u) local d = U(u) return d and d.afk or false end
	function UnitIsDND() return false end
	function UnitIsConnected() return true end
	function UnitIsDeadOrGhost(u) local d = U(u) return d and d.dead or false end
	function UnitHealth(u) local d = U(u) return d and d.health or 0 end
	function UnitHealthMax(u) local d = U(u) return d and d.maxHealth or 1 end
	function UnitHealthPercent(u) local d = U(u) if d then if issecretvalue(d.health) then return d.health end return d.health / d.maxHealth * 100 end end
	function UnitSelectionColor(u) local d = U(u) if d and d.selection then return unpack(d.selection) end return 1, 1, 0 end
	function UnitIsOtherPlayersPet() return false end
	function UnitInRaid() return nil end
	function UnitIsVisible(u) return U(u) ~= nil end
	function GetUnitSpeed(u) local d = U(u) return d and d.speed or 0 end
	function GetNumGroupMembers() return QN_GROUP and #QN_GROUP or 0 end
	function IsInRaid() return QN_GROUP_RAID or false end
	function IsInGroup() return QN_GROUP ~= nil end
	function GetRaidRosterInfo() return nil end
	QN_UNITS.player = QN_UNITS.player or { name = "Tester", class = "WARRIOR", className = "Krieger", level = 60, isPlayer = true, guid = "Player-1", factionGroup = "Alliance", factionName = FACTION_ALLIANCE, raceName = "Mensch" }
	QN_GUIDS["Player-1"] = "player"
	C_FriendList = { IsFriend = function(guid) return QN_FRIENDS and QN_FRIENDS[guid] or false end }
	-- Inspect
	QN_INSPECT = {}   -- log of NotifyInspect calls
	function CanInspect(u) return U(u) ~= nil end
	function NotifyInspect(u) QN_INSPECT[#QN_INSPECT + 1] = u end
	function ClearInspectPlayer() QN_INSPECT.cleared = true end
	C_PaperDollInfo.GetInspectItemLevel = function(u) local d = U(u) return d and d.itemLevel end
	function GetAverageItemLevel() return 70.4, 65.6 end

	-- Blizzard tables and functions
	ICON_LIST = {}
	for i = 1, 8 do ICON_LIST[i] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i .. ":" end
	CLASS_ICON_TCOORDS = setmetatable({}, { __index = function() return { 0, 0.25, 0, 0.25 } end })
	FACTION_BAR_COLORS = {}
	for i = 1, 8 do FACTION_BAR_COLORS[i] = { r = i / 8, g = 0.5, b = 0 } end
	function GetCreatureDifficultyColor(level) return { r = 1, g = level > 60 and 0 or 1, b = 0 } end
	function GetQuestDifficultyColor(level) return { r = 0.25, g = 0.75, b = 0.25 } end
	CurveConstants = { ScaleTo100 = {} }
	BASE_MOVEMENT_SPEED = 7
	Constants.ChatFrameConstants = { MaxChatWindows = 10 }
	for i = 1, 10 do NewFrame("ScrollingMessageFrame", "ChatFrame" .. i) end
	function HealthBar_OnValueChanged(self, value, smooth) self._smooth = smooth and value end
	function GetMouseFoci() return { QN_FOCUS or WorldFrame } end
	C_Item = C_Item or {}
	C_Item.GetItemQualityByID = function(id) return QN_ITEMS and QN_ITEMS[id] and QN_ITEMS[id].quality end
	C_Item.GetItemQualityColor = function(q) return 0.64, 0.21, 0.93, "ffa335ee" end
	C_Item.GetItemIconByID = function(id) return QN_ITEMS and QN_ITEMS[id] and QN_ITEMS[id].icon end
	C_Item.GetItemInfo = function(id) local it = QN_ITEMS and QN_ITEMS[id] if it then return it.name, nil, it.quality, nil, nil, nil, nil, it.stack end end
	C_Spell.GetSpellTexture = function(id) return 136000 + id end
	C_QuestLog = { GetQuestDifficultyLevel = function(id) return 12 end }
	function ColorPickerFrame:SetupColorPickerAndShow(info) self._info = info end
	function ColorPickerFrame:GetColorRGB() return unpack(self._rgb or { 1, 1, 1 }) end
	-- as in ColorPickerFrameMixin: GetPreviousValues returns single values, OnCancel passes the table
	function ColorPickerFrame:GetPreviousValues() local i = self._info return i.r, i.g, i.b, i.a end
	function ColorPickerFrame:Cancel() local i = self._info if i.cancelFunc then i.cancelFunc({ r = i.r, g = i.g, b = i.b, a = i.a }) end end
end

-- Tooltip data of a unit as in Forever: name, (guild), (NPC title), level, (faction, PvP)
function UnitTooltipData(unit)
	local d = QN_UNITS[UNIT_RESOLVE(unit)]
	local lines = { { type = Enum.TooltipDataLineType.UnitName, leftText = d.pvpName or d.name } }
	if d.guild then lines[#lines + 1] = { type = 0, leftText = d.guild[1] } end
	if d.title then lines[#lines + 1] = { type = 0, leftText = "<" .. d.title .. ">" } end
	-- Forever: level line without line type (levelType = true: with type UnitLevel), class on its own line
	local levelText = TOOLTIP_UNIT_LEVEL:format(tostring(d.level)) .. (d.isPlayer and (" " .. tostring(d.raceName) .. " (" .. PLAYER .. ")") or "")
	lines[#lines + 1] = { type = d.levelType and Enum.TooltipDataLineType.UnitLevel or 0, leftText = levelText }
	if d.isPlayer then lines[#lines + 1] = { type = 0, leftText = d.className } end
	if d.isPlayer then lines[#lines + 1] = { type = 0, leftText = d.factionName } end
	if d.pvp then lines[#lines + 1] = { type = 0, leftText = PVP } end
	for _, extra in ipairs(d.extra or {}) do lines[#lines + 1] = { type = 0, leftText = extra } end
	return { type = Enum.TooltipDataType.Unit, guid = d.guid, lines = lines, healthGUID = d.guid }
end

-- qnGatherer needs: loot window, player position and facing, item class
-- (scenarios set QN_LOOT = { { item = id, n = count, source = guid }, ... }, QN_POS = { x, y },
-- QN_FACING, QN_ITEMCLASS[id] = { classID, subClassID })
Enum.LootSlotType = { None = 0, Item = 1, Money = 2, Currency = 3 }
Enum.ItemClass = Enum.ItemClass or { Consumable = 0, Weapon = 2, Armor = 4, Tradegoods = 7 }
QN_LOOT = {}
function GetNumLootItems() return #QN_LOOT end
function GetLootSlotType(i) local l = QN_LOOT[i] if not l then return 0 end return l.item and 1 or 2 end
function GetLootSlotLink(i) local l = QN_LOOT[i] return l and l.item and ("|cffffffff|Hitem:" .. l.item .. "::::::::|h[x]|h|r") end
function GetLootSlotInfo(i) local l = QN_LOOT[i] if l then return 134400, "x", l.n or 1 end end
function GetLootSourceInfo(i) local l = QN_LOOT[i] if l and l.source then return l.source, l.n or 1 end end
function GetPlayerFacing() return QN_FACING end
C_Map.GetPlayerMapPosition = function() if QN_POS then return { GetXY = function() return QN_POS[1], QN_POS[2] end } end end
C_Item.GetItemInfoInstant = function(id) local c = QN_ITEMCLASS and QN_ITEMCLASS[id] if c then return id, "", "", "", 134400, c[1], c[2] end end

-- qnGatherer needs: skill lines (QN_SKILLS[skillLineID] = rank), minimap view radius, map canvas mixins
QN_SKILLS = {}
C_SkillInfo = { GetSkillLineInfoByID = function(id) local r = QN_SKILLS[id] if r then return { skillID = id, name = "", rank = r, maxRank = 300 } end end }
C_Minimap.GetViewRadius = function() return QN_VIEW_RADIUS or 100 end
MapCanvasDataProviderMixin = MapCanvasDataProviderMixin or { GetMap = function(self) return self.owningMap end }
MapCanvasPinMixin = MapCanvasPinMixin or {}
AM_PIN_SCALE_STYLE_WITH_TERRAIN = 3

-- qnGatherer journal: map art (QN_MAPART[map] = { layer, textures }) and explored overlays (QN_EXPLORED[map])
C_Map.GetMapArtLayers = function(map) local a = QN_MAPART and QN_MAPART[map] return a and { a.layer } or {} end
C_Map.GetMapArtLayerTextures = function(map) local a = QN_MAPART and QN_MAPART[map] return a and a.textures or {} end
C_MapExplorationInfo = { GetExploredMapTextures = function(map) return QN_EXPLORED and QN_EXPLORED[map] or {} end }
C_Map.GetMapArtID = function(map) return QN_MAPARTID and QN_MAPARTID[map] or map end

-- qnGatherer guild exchange: addon messages (QN_SENT collects { prefix, text, channel, target },
-- QN_SEND_RESULT overrides the result, QN_CHAT_LOCKDOWN, QN_IN_GUILD = false outside a guild)
Enum.SendAddonMessageResult = { Success = 0, InvalidPrefix = 1, InvalidMessage = 2, AddonMessageThrottle = 3, InvalidChatType = 4,
	NotInGroup = 5, TargetRequired = 6, InvalidChannel = 7, ChannelThrottle = 8, GeneralError = 9, NotInGuild = 10,
	AddOnMessageLockdown = 11, TargetOffline = 12 }
QN_SENT = {}
C_ChatInfo = C_ChatInfo or {}
C_ChatInfo.RegisterAddonMessagePrefix = function(p) QN_PREFIXES = QN_PREFIXES or {} QN_PREFIXES[p] = true return 0 end
C_ChatInfo.SendAddonMessage = function(p, t, c, tg) local r = QN_SEND_RESULT or 0 if r == 0 then QN_SENT[#QN_SENT + 1] = { p, t, c, tg } end return r end
C_ChatInfo.InChatMessagingLockdown = function() return QN_CHAT_LOCKDOWN or false end
function IsInGuild() return QN_IN_GUILD ~= false end
function Ambiguate(name) return (name:gsub("%-" .. GetNormalizedRealmName() .. "$", "")) end

-- qnMarkers needs: raid markers (RaidMarkersDocumentation), group leader functions (PartyInfo-,
-- UnitDocumentation) and secure clicks of action buttons (SecureTemplates.lua: SecureActionButton_OnClick
-- for mouse clicks acts on release; SecureButton_GetModifiedAttribute excerpt: "<name><button number>"
-- before "<name>"; SECURE_ACTIONS.worldmarker, raidtarget, macro).
-- QN_WORLD_MARKERS = false: world markers not available (IsRaidMarkerSystemEnabled);
-- QN_WORLD_ACTIVE[index] = placed world markers; QN_RAID_TARGETS[unit] = target marker;
-- QN_PARTY_CALLS: calls of C_PartyInfo ("readycheck", "countdown 5", "leave"); QN_MACROS_RUN: macro texts;
-- QN_LEADER / QN_ASSIST: player is group leader / assistant.
VALID.PARTY_LEADER_CHANGED = true   -- PartyInfoDocumentation
-- NamePlateManager-, PartyInfo-, FriendList-, GuildInfo-, UnitDocumentation (nameplate markers)
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ROLES_ASSIGNED", "FRIENDLIST_UPDATE",
	"BN_FRIEND_INFO_CHANGED", "PLAYER_GUILD_UPDATE", "UNIT_FACTION" }) do VALID[e] = true end
QN_WORLD_ACTIVE, QN_RAID_TARGETS, QN_PARTY_CALLS, QN_MACROS_RUN = {}, {}, {}, {}
function IsRaidMarkerSystemEnabled() return QN_WORLD_MARKERS ~= false end
function IsRaidMarkerActive(i) return QN_WORLD_ACTIVE[i] or false end
function PlaceRaidMarker(i) QN_WORLD_ACTIVE[i] = true end
function ClearRaidMarker(i) if i then QN_WORLD_ACTIVE[i] = nil else wipe(QN_WORLD_ACTIVE) end end
GetRaidTargetIndex = GetRaidTargetIndex or function(u) return QN_RAID_TARGETS[u] end
function SetRaidTarget(u, i) QN_RAID_TARGETS[u] = i ~= 0 and i or nil end
function RemoveRaidTargets() wipe(QN_RAID_TARGETS) end
function UnitIsGroupLeader(u) return u == "player" and QN_LEADER or false end
function UnitIsGroupAssistant(u) return u == "player" and QN_ASSIST or false end
C_PartyInfo = C_PartyInfo or {}
function C_PartyInfo.DoReadyCheck() QN_PARTY_CALLS[#QN_PARTY_CALLS + 1] = "readycheck" end
function C_PartyInfo.DoCountdown(s) QN_PARTY_CALLS[#QN_PARTY_CALLS + 1] = "countdown " .. s end
function C_PartyInfo.LeaveParty() QN_PARTY_CALLS[#QN_PARTY_CALLS + 1] = "leave" end
-- Mouse click on a secure action button (mouseButton "LeftButton"/"RightButton"), then PostClick.
function SecureClick(f, mouseButton)
	local suffix = ({ LeftButton = "1", RightButton = "2", MiddleButton = "3" })[mouseButton] or ""
	local function Attr(name) local v = f:GetAttribute(name .. suffix) if v == nil then v = f:GetAttribute(name) end return v end
	local kind = Attr("type")
	if kind == "worldmarker" then
		local marker, action = tonumber(Attr("marker")), Attr("action") or "toggle"
		if action == "set" then PlaceRaidMarker(marker or 1)
		elseif action == "clear" then ClearRaidMarker(marker)
		elseif action == "toggle" then marker = marker or 1 if IsRaidMarkerActive(marker) then ClearRaidMarker(marker) else PlaceRaidMarker(marker) end end
	elseif kind == "raidtarget" then
		local unit, marker, action = Attr("unit") or "target", tonumber(Attr("marker")) or 1, Attr("action") or "toggle"
		if action == "set" and GetRaidTargetIndex(unit) ~= marker then SetRaidTarget(unit, marker)
		elseif action == "clear" then SetRaidTarget(unit, 0)
		elseif action == "clear-all" then RemoveRaidTargets()
		elseif action == "toggle" then if GetRaidTargetIndex(unit) == marker then SetRaidTarget(unit, 0) else SetRaidTarget(unit, marker) end end
	elseif kind == "macro" then
		QN_MACROS_RUN[#QN_MACROS_RUN + 1] = Attr("macrotext")
	end
	if f._scripts.PostClick then f._scripts.PostClick(f, mouseButton, false) end
end
-- qnMarkers needs: nameplates, only on request of a scenario: call EnableNamePlates() after
-- EnableTooltips() (units in QN_UNITS). Modeled on the Forever source:
--   C_NamePlate.GetNamePlateForUnit / GetNamePlates (NamePlateDocumentation), events
--   NAME_PLATE_UNIT_ADDED/REMOVED (the plate is still found while REMOVED is handled,
--   NamePlateDriverMixin:OnNamePlateRemoved), GetIconForRole (Blizzard_SharedXMLBase\TextureUtil.lua),
--   UnitCreatureType returns name, id.
-- AddNamePlate(unit, data) puts data into QN_UNITS and adds a nameplate; RemoveNamePlate(unit).
-- Unit fields additionally: inParty, myGuild, enemy, pvp, otherPet, creatureID.
-- QN_NO_ATLAS[atlas] = true: C_Texture.GetAtlasInfo finds no such atlas. QN_BNET[guid]: Battle.net friend.
-- Textures record SetAtlas (._atlas), SetDesaturated (._desat), SetRotation (._rotation), portraits (._portrait).
function EnableNamePlates()
	QN_PLATES, QN_NO_ATLAS, QN_BNET = {}, {}, {}
	local U = function(u) local r = UNIT_RESOLVE(u) return r and QN_UNITS[r] end
	C_NamePlate = {
		GetNamePlateForUnit = function(u) return QN_PLATES[u] end,
		GetNamePlates = function() local t = {} for _, p in pairs(QN_PLATES) do t[#t + 1] = p end return t end,
	}
	function AddNamePlate(unit, data)
		QN_UNITS[unit] = data
		if data.guid then QN_GUIDS[data.guid] = unit end
		QN_PLATES[unit] = QN_PLATES[unit] or NewFrame("Frame", nil, WorldFrame)
		FireEvent("NAME_PLATE_UNIT_ADDED", unit)
		RunTimers()
		return QN_PLATES[unit]
	end
	function RemoveNamePlate(unit)
		FireEvent("NAME_PLATE_UNIT_REMOVED", unit)
		QN_PLATES[unit], QN_UNITS[unit] = nil, nil
		RunTimers()
	end
	function UnitInParty(u) local d = U(u) return d and d.inParty or false end
	function UnitIsInMyGuild(u) local d = U(u) return d and d.myGuild or false end
	function UnitIsEnemy(a, b) local d = U(b) return d and d.enemy or false end
	function UnitIsPVP(u) local d = U(u) return d and d.pvp or false end
	function UnitIsOtherPlayersPet(u) local d = U(u) return d and d.otherPet or false end
	function UnitCreatureType(u) local d = U(u) if d then return d.creature, d.creatureID end end
	C_Texture = C_Texture or {}
	C_Texture.GetAtlasInfo = function(a) if a and not QN_NO_ATLAS[a] then return { file = a } end end
	local ROLE_ICONS = { GUIDE = "UI-LFG-RoleIcon-Leader", TANK = "UI-LFG-RoleIcon-Tank", HEALER = "UI-LFG-RoleIcon-Healer", DAMAGER = "UI-LFG-RoleIcon-DPS", NONE = "UI-LFG-RoleIcon-DPS" }
	function GetIconForRole(role) return ROLE_ICONS[role] end
	C_BattleNet = C_BattleNet or {}
	C_BattleNet.GetAccountInfoByGUID = function(guid) return QN_BNET[guid] and { isFriend = true } or nil end
	function SetPortraitTexture(tex, unit) tex._portrait = unit tex._texture = nil tex._atlas = nil end
	function Frame:SetAtlas(a) self._atlas, self._texture = a, nil end
	function Frame:SetTexture(t) self._texture, self._atlas = t, nil end
	function Frame:SetDesaturated(on) self._desat = on end
	function Frame:SetRotation(r) self._rotation = r end
	function Frame:SetIgnoreParentAlpha(on) self._ignoreAlpha = on end
	function Frame:AddMaskTexture(m) self._mask = m end
	function Frame:RemoveMaskTexture() self._mask = nil end
end