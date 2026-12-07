--[[
  Optimize share: what each changed slot of the best set adds - the set's value against the same set with
  that slot back to what is worn, in % of the unchanged character. Both hands count as one change when a
  two-hander is on either side (a main hand alone cannot go back under a worn off hand then).
  Share.Rows(ev, set, value) -> { { slot, cand, pct } } in slot order; the off hand of such a pair has
    pct = false (its share is in the main hand's row)
]]
local _, ns = ...
local Set = ns.OptimizeSet

local Share = {}
ns.OptimizeShare = Share

local function TwoHand(cand) return cand ~= nil and cand.item.equipLoc == "INVTYPE_2HWEAPON" end

function Share.Rows(ev, set, value)
    local worn, rows = ev.worn, {}
    local handsTogether = set[16] ~= worn[16] and set[17] ~= worn[17] and (TwoHand(worn[16]) or TwoHand(set[16]))
    for slot = 1, 18 do
        local cand = set[slot]
        if cand and cand ~= worn[slot] then
            local back = { [slot] = worn[slot] or false }
            if handsTogether and slot == 16 then back[17] = worn[17] or false end
            local row = { slot = slot, cand = cand, pct = false }
            if not (handsTogether and slot == 17) then
                row.pct = ev.base > 1e-6 and (value - Set.Value(ev, Set.With(set, back))) / ev.base * 100 or 0
            end
            rows[#rows + 1] = row
        end
    end
    return rows
end
