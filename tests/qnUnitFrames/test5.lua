---------------------------------------------------------------------------
-- Scenario 5: qnUnitFrames - range icon of a hunter shows the icon of Aimed Shot in ranged range
-- (whichever shot decides the range, Aimed Shot known or not), melee icon in melee range, no icon
-- in the dead zone and out of range; other classes keep the icon of the spell (scenarios 2 and 3)
---------------------------------------------------------------------------

qnCoreCharDB = { layout = "preset:1" }
qnUnitFramesDB = { global = {}, settingsVersion = "1.3", profiles = {
	["preset:1"] = { rangeTarget = true, rangeTargetDistance = false },
} }

CreateFrame("Button", "TargetFrame", UIParent)
CreateFrame("Button", "FocusFrame", UIParent)

function UnitClass(u) return "Jäger", "HUNTER" end

-- Spell book of a hunter without Aimed Shot: auto attack, Raptor Strike, Auto Shot and Arcane
-- Shot (8-35 yd), Hunter's Mark
local AIMED_SHOT, AIMED_ICON = 19434, 135130
QN_SPELLBOOK = {
	{ items = {
		{ name = "Angreifen", spellID = 6603, isAutoAttack = true },
		{ name = "Raptorstoß", spellID = 2973 },
		{ name = "Automatischer Schuss", spellID = 75 },
		{ name = "Arkaner Schuss", spellID = 3044 },
		{ name = "Mal des Jägers", spellID = 14325 },
	} },
}
QN_SPELLINFO = {
	[6603] = { maxRange = 5, harmful = true, icon = 1001 },
	[2973] = { maxRange = 5, harmful = true, icon = 2973 },
	[75] = { minRange = 8, maxRange = 35, harmful = true, icon = 1075 },
	[3044] = { minRange = 8, maxRange = 35, harmful = true, icon = 3044 },
	[14325] = { name = "Mal des Jägers", maxRange = 100, harmful = true, icon = 1130 },
	[1130] = { name = "Mal des Jägers", maxRange = 100, harmful = true, icon = 1130 },
	[AIMED_SHOT] = { name = "Gezielter Schuss", minRange = 8, maxRange = 35, harmful = true, icon = AIMED_ICON },
}
function UnitExists(u) return QN_DISTANCE[u] ~= nil end
function UnitCanAttack(a, u) return UnitExists(u) and not QN_FRIENDLY[u] end

LoadAddon("qnCore")
local uf = LoadAddon("qnUnitFrames")

SetEditModeLayout(1)
FireEvent("PLAYER_LOGIN")
RunTimers()
local icon = uf.rangeIcons.target
Check(icon ~= nil, "target icon created")

---------------------------------------------------------------------------
-- Aimed Shot not known
---------------------------------------------------------------------------
QN_DISTANCE.target = 30
FireEvent("PLAYER_TARGET_CHANGED")
Check(icon:IsShown() and icon.tex:GetTexture() == AIMED_ICON, "30 yd: Aimed Shot icon (not in the spell book)")

QN_DISTANCE.target = 12
RunTickers()
Check(icon:IsShown() and icon.tex:GetTexture() == AIMED_ICON, "12 yd: Aimed Shot icon")

QN_DISTANCE.target = 6
RunTickers()
Check(not icon:IsShown(), "6 yd: dead zone, no icon")

QN_DISTANCE.target = 3
RunTickers()
Check(icon:IsShown() and icon.tex:GetTexture() == 1001, "3 yd: melee icon stays the auto attack")

QN_DISTANCE.target = 50
RunTickers()
Check(not icon:IsShown(), "50 yd: out of range, Hunter's Mark does not count")

-- the range check still follows the shots: Auto Shot not usable, Arcane Shot decides
QN_SPELLINFO[75].usable = false
QN_DISTANCE.target = 30
RunTickers()
Check(icon:IsShown() and icon.tex:GetTexture() == AIMED_ICON, "30 yd: other shot decides, still Aimed Shot icon")
QN_SPELLINFO[75].usable = nil

---------------------------------------------------------------------------
-- Aimed Shot known (talent)
---------------------------------------------------------------------------
QN_SPELLBOOK[1].items[6] = { name = "Gezielter Schuss", spellID = AIMED_SHOT }
FireEvent("SPELLS_CHANGED")
RunTimers()
Check(icon:IsShown() and icon.tex:GetTexture() == AIMED_ICON, "30 yd: Aimed Shot known, same icon")
print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
