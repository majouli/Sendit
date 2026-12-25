--[[
  BossHead: the fixed head of a boss page (it never scrolls) - round portrait (the page's one 3D model; hover: the
  turning model), order number, name, what it is (creature type, level and rank: BossFacts.Info), "killed" in green
  when it is down this run (Facts.Killed), and the boss's best gain in gold (with sets: its set pieces' count after
  it; without a gain the count alone, not gold) - the page's one gold number.
  BossHead.Create(parent) -> h;  h:Set(d, index, boss, best, hits, width);  BossHead.HEIGHT
  BossHead.Kind(info) -> "Undead, Level 62 elite" | nil;  BossHead.Killed(d, boss) -> true | false
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local L = ns.L
local Head = {}
ns.BossHead = Head
Head.HEIGHT = 58
local PORTRAIT = 42
local RANK = { [1] = "bossElite", [2] = "bossRareElite", [3] = "bossBoss", [4] = "rankRare" }
local kinds, kindsOf

local function Kinds()
    if kindsOf ~= L.creatureKinds then
        kinds, kindsOf = {}, L.creatureKinds
        for k in (L.creatureKinds .. ","):gmatch("([^,]*),") do kinds[#kinds + 1] = k end
    end
    return kinds
end

-- "Undead, Level 62 elite" (nil without a level: a boss of Forever's own dungeons)
function Head.Kind(info)
    if not (info and info.min) then return nil end
    local level = info.min == info.max and tostring(info.min) or (info.min .. "-" .. info.max)
    local parts, kind = {}, Kinds()[info.kind]
    if kind and kind ~= "" then parts[#parts + 1] = kind end
    if info.rank == 3 then  -- the game shows a boss's level as a skull: "Boss", never "Level ??"
        parts[#parts + 1] = L.bossBossTitle
    else
        parts[#parts + 1] = L.bossLevel:format(level) .. (RANK[info.rank] and (" " .. L[RANK[info.rank]]) or "")
    end
    return table.concat(parts, ", ")
end

Head.Killed = ns.Facts.Killed

local function Set(h, d, index, boss, best, hits, width)
    h:SetSize(width, Head.HEIGHT)
    h.boss = boss
    ns.Art.Portrait(h.portrait, boss, h.model)
    h.number:SetText(("%02d"):format(index) .. (boss.rare and (", " .. L.rare) or ""))
    h.name:SetText(DB.BossName(boss))
    local kind = Head.Kind(ns.BossFacts.Info(boss.npc))
    h.kind:SetText(kind or "")
    local dead = Head.Killed(d, boss)
    h.killed:SetShown(dead)
    h.killed:SetText(dead and L.killed or "")
    local sets = (hits or 0) > 0
    local lit = best ~= nil or sets
    h.best:SetShown(lit)
    local count = sets and (hits == 1 and L.setCountOne or L.setCount:format(hits)) or nil
    h.best:SetText(best and (S.Upgrade(best) .. (count and (", " .. count) or "")) or count or "")
    T.Paint(h.best, best and "accent" or "textDim")
    local room = width - PORTRAIT - 40 - (lit and h.best:GetStringWidth() + 10 or 0)
    local mark = dead and h.killed:GetStringWidth() + 12 or 0
    h.name:SetWidth(math.max(60, math.min(h.name:GetStringWidth() + 4, room - mark)))
    h.kind:SetWidth(math.max(60, room))
    h:Show()
end

function Head.Create(parent)
    local h = CreateFrame("Frame", nil, parent)
    T.Fill(h, S.surface.card, "BACKGROUND"):SetAllPoints()
    local face = CreateFrame("Frame", nil, h)
    face:SetSize(PORTRAIT, PORTRAIT)
    face:SetPoint("LEFT", S.space.card + 2, 0)
    T.Circle(face, "border", PORTRAIT + 2, "BACKGROUND"):SetPoint("CENTER")
    h.portrait = face:CreateTexture(nil, "ARTWORK")
    h.portrait:SetAllPoints()
    pcall(h.portrait.SetMask, h.portrait, ns.Art.MASK)
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, face)
    if ok and model then
        model:SetAllPoints()
        model:Hide()
        ns.Art.Still(model)
        h.model = model
    end
    face:EnableMouse(true)
    face:SetScript("OnEnter", function() if h.boss then ns.Art.ShowModel(face, h.boss) end end)
    face:SetScript("OnLeave", function() ns.Art.HideModel() end)
    h.number = T.Text(h, S.font.caption, "textMuted")
    h.number:SetPoint("TOPLEFT", face, "TOPRIGHT", 10, 2)
    h.name = T.Text(h, S.font.section, "text")
    h.name:SetPoint("TOPLEFT", h.number, "BOTTOMLEFT", 0, -3)
    h.name:SetJustifyH("LEFT")
    h.name:SetWordWrap(false)
    h.killed = T.Text(h, S.font.caption, "success")
    h.killed:SetPoint("LEFT", h.name, "RIGHT", 8, 0)
    h.kind = T.Text(h, S.font.meta, "textMuted")
    h.kind:SetPoint("TOPLEFT", h.name, "BOTTOMLEFT", 0, -3)
    h.kind:SetJustifyH("LEFT")
    h.kind:SetWordWrap(false)
    h.best = T.Text(h, S.font.meta, "accent")
    h.best:SetPoint("TOPRIGHT", -S.space.card, -10)
    h.Set = Set
    return h
end
