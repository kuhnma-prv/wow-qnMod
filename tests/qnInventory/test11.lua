-- Scenario 11: qnInventory 0.5.1 - the views never call Blizzard's bag functions (called from addon
-- code they run tainted and using an item from the bags is blocked afterwards). The bags of the
-- logged-in character: Blizzard's window while it is open, otherwise the view with the stored
-- contents and a hint line.

C_Container.GetContainerItemInfo = function(bag, slot)
	if bag == 0 and slot == 1 then return { itemID = 100, stackCount = 5, hyperlink = "|Hitem:100|h[A]|h" } end
end
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end

LoadAddon("qnCore")
local inv = LoadAddon("qnInventory")
qnInventoryDB = { realms = { Realm = { Zwilling = { class = "MAGE", containers = {
	[0] = { size = 2, items = { [1] = { "|Hitem:200|h[B]|h", 1 } } },
} } } } }
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)

local me, twin = inv.PlayerKey(), nil
for _, e in ipairs(inv.CharEntries()) do if e[1]:find("Zwilling", 1, true) then twin = e[1] end end
Check(twin ~= nil, "other character in the selection")

-- every bag function of Blizzard the stub records
local function BagCalls()
	local calls = {}
	for _, entry in ipairs(LOG) do
		if entry:find("Bag", 1, true) or entry:find("Backpack", 1, true) then
			calls[#calls + 1] = entry
		end
	end
	return table.concat(calls, ";")
end

---------------------------------------------------------------------------
-- Blizzard's bags closed: the view shows the stored contents of the logged-in character
---------------------------------------------------------------------------
ContainerFrameCombinedBags:Hide()   -- frames of the stub start shown
LOG = {}
inv.Toggle("bags")
local frame = _G.qnInventoryBagsFrame
Check(frame and frame:IsShown(), "bags closed: Toggle shows the view")
Check(frame.Hint:IsShown() and frame.Hint:GetText() == inv.L["Stored contents. Open your bags to use items."], "hint line for the logged-in character")
local heightOwn = frame:GetHeight()

inv.Toggle("bags")
Check(not frame:IsShown(), "second Toggle closes the view")

inv.Show("bags", twin)
Check(frame:IsShown() and not frame.Hint:IsShown(), "other character: no hint line")
Check(frame:GetHeight() < heightOwn, "the hint line has its own height: " .. tostring(frame:GetHeight()) .. " / " .. tostring(heightOwn))

inv.Toggle("bags", me)
Check(frame:IsShown() and frame.Hint:IsShown(), "Toggle to the logged-in character replaces the other character")

-- the player opens Blizzard's bags: they replace the view
OPEN[0] = true
ContainerFrameCombinedBags:Show()
Check(not frame:IsShown(), "Blizzard's bags replace the view")

---------------------------------------------------------------------------
-- Blizzard's bags open: they are the bags of the logged-in character
---------------------------------------------------------------------------
inv.Toggle("bags", me)
Check(not frame:IsShown(), "bags open: Toggle shows no view")
inv.Show("bags", twin)
Check(frame:IsShown() and not frame.Hint:IsShown(), "bags open: the view of another character is shown")
inv.Show("bags", me)
Check(not frame:IsShown(), "bags open: selecting the logged-in character hides the view")
Check(IsAnyBagOpen(), "Blizzard's bags stay open")

Check(BagCalls() == "", "no bag function of Blizzard called: " .. BagCalls())

print(FAILS and ("FAILED: " .. FAILS) or "all checks passed")
