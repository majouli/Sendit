--[[
  Stage: the parts of a dungeon's page around its boss cards - on top its story (Story), at the end what is not a
  boss (Foot: its quests - QuestBox - and the way in - AccessBox).
  Stage.Create(content, on) -> st   on = { refresh() }
  Stage.Head(st, d, list, width) -> height;  Stage.Foot(st, d, width, y) -> height;  Stage.Release(st) (window closed)
]]
local _, ns = ...
local S = ns.Style
local Stage = {}
ns.Stage = Stage

local GAP = 10

function Stage.Create(content, on)
    local st = { parts = {} }
    st.story = ns.Story.Create(content, on.refresh)
    local quests, access = ns.QuestBox.Create(content), ns.AccessBox.Create(content)
    st.parts = { { frame = quests, Set = function(d, width) return quests:Set(d, width) end },
        { frame = access, Set = function(d, width) return access:Set(d, width) end } }
    return st
end

function Stage.Head(st, d, list, width)
    local y = 0
    for _, part in ipairs({ { st.story, function() return st.story:Set(d, width) end } }) do
        local h = part[2]()
        if h > 0 then
            part[1]:ClearAllPoints()
            part[1]:SetPoint("TOPLEFT", S.space.inner, -y)
            y = y + h + GAP
        end
    end
    return y
end

-- the parts after the boss cards (st.parts = { { frame, Set(d, width) -> h } })
function Stage.Foot(st, d, width, y)
    local start = y
    for _, part in ipairs(st.parts) do
        local h = part.Set(d, width)
        if h > 0 then
            part.frame:ClearAllPoints()
            part.frame:SetPoint("TOPLEFT", S.space.inner, -y)
            y = y + h + GAP
        end
    end
    return y - start
end

function Stage.Release(st)
    st.story:Release()
    for _, part in ipairs(st.parts) do if part.frame.Release then part.frame:Release() end end
end
