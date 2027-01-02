-- Scenario 14: qnBuffMod 0.1.4 - "Non-expiring buffs: Before other buffs" with a grouping order that
-- starts with the non-expiring ones: they are above everything else, also above weapon enchants.
LoadAddon("qnCore")
local bm = LoadAddon("qnBuffMod")
local E = bm.enum
local function Aura(id, name, duration, cancelable, harmful)
	return { name = name, icon = 1, applications = 0, duration = duration, expirationTime = duration > 0 and GetTime() + duration or 0,
		sourceUnit = "player", spellId = id, isHelpful = not harmful, isHarmful = harmful, cancelable = cancelable, auraInstanceID = id }
end
AURAS.player = {
	Aura(1, "B timed", 1800, true),
	Aura(2, "C permanent", 0, true),
	Aura(3, "D permanent fixed", 0, false),
	Aura(4, "A timed fixed", 600, false),
	Aura(5, "E debuff", 30, false, true),
}
ENCHANTS[16] = { remainingTimeMs = 600000, chargesRemaining = 0 }
QN_TOOLTIP[16] = { "Poison (10 min)" }
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
RunTimers()

local function Order()
	RunTimers()
	local t = {}
	for i, rec in ipairs(bm.GetWindow(1).items) do t[i] = rec.weapon and "W" or rec.name:sub(1, 1) end
	return table.concat(t, " ")
end
Check(Order() == "E W B C A D", "default: by group, then name: " .. Order())

SETTINGS.QNBUFFMOD_G_SEPARATEZERO:SetValue(E.zero.FIRST)
Check(Order() == "E W C B D A", "order of the groups unchanged: permanent first within each group: " .. Order())

SETTINGS.QNBUFFMOD_G_GROUPBYPRIORITY:SetValue(5)   -- non-expiring > filters > own
Check(Order() == "C D E W B A", "permanent auras at the top, above the weapon enchant: " .. Order())
SETTINGS.QNBUFFMOD_G_SORTDIRECTION:SetValue(true)
SETTINGS.QNBUFFMOD_G_SORTMETHOD:SetValue(E.sort.TIME)
Check(Order():find("^[CD] [CD] E W ") ~= nil, "independent of the sorting: " .. Order())
SETTINGS.QNBUFFMOD_G_SORTDIRECTION:SetValue(false)
SETTINGS.QNBUFFMOD_G_SORTMETHOD:SetValue(E.sort.NAME)

SETTINGS.QNBUFFMOD_G_SEPARATEZERO:SetValue(E.zero.LAST)
Check(Order() == "E W B A C D", "permanent last: " .. Order())

-- only permanent auras: the weapon enchant follows them
SETTINGS.QNBUFFMOD_G_SEPARATEZERO:SetValue(E.zero.FIRST)
AURAS.player = { Aura(2, "C permanent", 0, true) }
FireEvent("UNIT_AURA", "player")
Check(Order() == "C W", "only permanent auras and a weapon enchant: " .. Order())

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
