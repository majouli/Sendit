--[[
  RunAuto: in an instance with no run picked, the Sendit Route is picked by itself - the one of the wing the player
  stands in (RunWing.WingHere), else the instance's first - at the first fix once its runs are built, once a visit: a
  run the player picks or drops after that stays their choice. Back outside, the next visit looks again.
  RunAuto.Look() (on each fix; tests);  RunAuto.Reset() (a new visit; tests)
]]
local _, ns = ...
local RunAuto = {}
ns.RunAuto = RunAuto

local looked  -- the instance looked at this visit

function RunAuto.Look()
    local id = ns.Catalog.Here()
    if not id or looked == id then return end
    local runs = ns.Tours.Of(id)
    if not (runs and runs[1]) then return end
    looked = id
    if ns.TourBar.Picked(id) then return end
    local wing = ns.RunWing.WingHere(id)
    local pick
    for _, t in ipairs(runs) do
        if t.key == "sendit" and (not pick or (wing and t.wing == wing and pick.wing ~= wing)) then pick = t end
    end
    if not pick then return end
    ns.Trace("run auto", id, ns.TourBar.Key(pick))
    ns.TourBar.Pick(id, pick)
end

function RunAuto.Reset() looked = nil end

ns.Locator.OnFix(RunAuto.Look)
local visit = CreateFrame("Frame")
visit:RegisterEvent("PLAYER_ENTERING_WORLD")
visit:SetScript("OnEvent", function()
    if not ns.Catalog.Here() then looked = nil end
end)
