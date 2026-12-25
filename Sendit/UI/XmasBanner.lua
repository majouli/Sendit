--[[
  XmasBanner: the season's strip at the top of the "What's new" window (Dec 20 to Jan 6, client date):
  "Merry Christmas!", a line in the suite language and a small pixel scene - Santa with a candy-cane sword
  fights a black dragon, snow falls. The sprites are grids of solid textures built once (a colour run of a
  row = one texture); the scene's own colours (suit, scales, fire, night) are art, not Theme roles.
  The animation runs only while the strip is visible (OnUpdate set on show, cleared on hide), and not at
  all when the design turns animations off.
  Sendit.XmasBanner.Place(parent, inset, y) -> height it takes below y (0 out of season)
  Sendit.XmasBanner.InSeason([dateTable])
]]
local _, ns = ...
local T = ns.Theme
local XmasBanner = {}
ns.XmasBanner = XmasBanner

local HEIGHT, GAP = 84, 10
local PX = 3                              -- screen pixels per art pixel
local SCENE_W, SCENE_H, GROUND = 232, 72, 9
local STEP = 1 / 15                       -- animation frame rate
local PERIOD = 3.2                        -- one round of the fight, seconds

XmasBanner.L = ns.Locale.New({
    enUS = { LINE = "Cosy holidays and plenty of loot!" },
    deDE = { LINE = "Frohe Weihnachten und viel Beute!" },
    frFR = { LINE = "Joyeuses fêtes et bon butin !" },
    esES = { LINE = "¡Felices fiestas y mucho botín!" },
    ruRU = { LINE = "Счастливых праздников и богатой добычи!" },
})

local COLORS = {
    R = { 0.82, 0.13, 0.15 }, W = { 0.97, 0.97, 1.00 }, S = { 0.98, 0.78, 0.62 }, K = { 0.08, 0.07, 0.09 },
    G = { 0.95, 0.76, 0.25 }, c = { 0.90, 0.10, 0.14 },
    D = { 0.11, 0.10, 0.14 }, d = { 0.27, 0.24, 0.34 }, M = { 0.36, 0.11, 0.22 }, E = { 1.00, 0.40, 0.10 },
    T = { 0.88, 0.85, 0.74 },
    Y = { 1.00, 0.90, 0.30 }, O = { 1.00, 0.55, 0.10 }, F = { 0.90, 0.20, 0.08 },
}
local NIGHT, SNOW = { 0.05, 0.07, 0.16, 1 }, { 0.92, 0.95, 1.00 }

local SANTA_READY = {
    "...RRRR....W",
    "..RRRRRR...c",
    "WRWWWWWWW..W",
    "...SSSKS...c",
    "...SSSSSS..W",
    "..WWWWWWW..c",
    "..WWWWWWW.GGG",
    ".RRWWWWWRRS",
    "RRRRWWWRRRS",
    "RRRRRRRRR",
    "KKKKGKKKK",
    "RRRRRRRRR",
    ".RRR..RRR",
    ".RRR..RRR",
    "KKKK..KKKK",
}
local SANTA_SWING = {
    "...RRRR",
    "..RRRRRR",
    "WRWWWWWWW",
    "...SSSKS",
    "...SSSSSS",
    "..WWWWWWW",
    "..WWWWWWW..G",
    ".RRWWWWWRRSGWcWcWc",
    "RRRRWWWRRRSG",
    "RRRRRRRRR",
    "KKKKGKKKK",
    "RRRRRRRRR",
    ".RRR...RRR",
    ".RRR...RRR",
    "KKKK...KKKK",
}
local DRAGON_UP = {
    "...........D.....D",
    "..........DM....DM",
    ".........DMM...DMM",
    "........DMMM..DMMM",
    "..DDD...DMMMMDMMMM",
    ".DdEDD..DMMMMMMMMD",
    "DDDDDDD..DDMMMMMD",
    "TDTDdDDD.DDDDDDD",
    ".....DDDDdDdDDDDD",
    "......DDdDdDdDDDDDD..D",
    ".......DDDDDDDDD.DDDD",
    "........DdD..DdD..DD",
    "........TDT..TDT",
}
local DRAGON_DOWN = {
    "",
    "",
    "",
    "",
    "..DDD",
    ".DdEDD",
    "DDDDDDD..DDDD",
    "TDTDdDDD.DMMMMMMD",
    ".....DDDDDMMMMMMMMD",
    "......DDdMMMMMMMMMDD..D",
    ".......DDDMMMMMMDDDDD",
    "........DdDMMMMDD..DD",
    "........TDT.MMDT",
}
local DRAGON_BREATH = {
    "...........D.....D",
    "..........DM....DM",
    ".........DMM...DMM",
    "........DMMM..DMMM",
    "..DDD...DMMMMDMMMM",
    ".DdEDD..DMMMMMMMMD",
    "DDDDDDD..DDMMMMMD",
    "T.T.DDDD.DDDDDDD",
    ".....DDDDdDdDDDDD",
    "TDTDDDDDdDdDdDDDDDD..D",
    ".......DDDDDDDDD.DDDD",
    "........DdD..DdD..DD",
    "........TDT..TDT",
}
local FIRE = {
    {
        "..........O.YO",
        "....OY.YOOYYOY",
        "OYOOYFYOOFYOFY",
        "...YOFOYO.OYOO",
        "......O...Y.O",
    },
    {
        "........Y..OY",
        "..YO.OYOOYYOFO",
        "YOFYOOYYOFOYYO",
        ".....OYOFOO.OY",
        "........Y.O",
    },
}
local SPARK = {
    "Y.W.Y",
    ".WWW.",
    "WWYWW",
    ".WWW.",
    "Y.W.Y",
}
local DRAGON_W, DRAGON_H = 22, 13
local FIRE_W = 14
local SANTA_X, DASH, JUMP = 46, 64, 14
local DRAGON_X, DRAGON_Y = 146, 14
local FLAKES = 14

-- one sprite frame: each colour run of a row becomes one texture; `only` paints every pixel one colour
local function Sprite(parent, rows, only)
    local f = CreateFrame("Frame", nil, parent)
    local w = 0
    for r, row in ipairs(rows) do
        w = math.max(w, #row)
        local x = 1
        while x <= #row do
            local ch = row:sub(x, x)
            local n = 1
            while row:sub(x + n, x + n) == ch do n = n + 1 end
            if ch ~= "." then
                local col = only or COLORS[ch]
                local t = f:CreateTexture(nil, "ARTWORK")
                t:SetColorTexture(col[1], col[2], col[3], 1)
                t:SetSize(n * PX, PX)
                t:SetPoint("TOPLEFT", (x - 1) * PX, -(r - 1) * PX)
            end
            x = x + n
        end
    end
    f:SetSize(w * PX, #rows * PX)
    f:SetPoint("BOTTOMLEFT")
    f:Hide()
    return f
end

local function Only(set, pick)
    for _, f in pairs(set) do f:SetShown(f == pick) end
end

local function Move(f, box, x, y)
    f:ClearAllPoints()
    f:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", x, y)
end

local function Scene(b)
    local box = CreateFrame("Frame", nil, b)
    box:SetSize(SCENE_W, SCENE_H)
    box:SetPoint("RIGHT", -6, 0)
    if box.SetClipsChildren then box:SetClipsChildren(true) end
    local night = box:CreateTexture(nil, "BACKGROUND")
    night:SetColorTexture(NIGHT[1], NIGHT[2], NIGHT[3], NIGHT[4])
    night:SetAllPoints()
    local ground = box:CreateTexture(nil, "BORDER")
    ground:SetColorTexture(SNOW[1], SNOW[2], SNOW[3], 0.9)
    ground:SetPoint("BOTTOMLEFT")
    ground:SetPoint("BOTTOMRIGHT")
    ground:SetHeight(GROUND)
    T.Border(box, "border")
    b.box = box

    b.santa = CreateFrame("Frame", nil, box)
    b.santa:SetSize(18 * PX, #SANTA_READY * PX)
    b.santaFrames = { ready = Sprite(b.santa, SANTA_READY), swing = Sprite(b.santa, SANTA_SWING) }

    b.dragon = CreateFrame("Frame", nil, box)
    b.dragon:SetSize(DRAGON_W * PX, DRAGON_H * PX)
    b.dragonFrames = { up = Sprite(b.dragon, DRAGON_UP), down = Sprite(b.dragon, DRAGON_DOWN),
        breath = Sprite(b.dragon, DRAGON_BREATH), flash = Sprite(b.dragon, DRAGON_UP, COLORS.W) }
    b.fire = {}
    for i, rows in ipairs(FIRE) do
        local f = Sprite(b.dragon, rows)
        f:ClearAllPoints()
        f:SetPoint("TOPRIGHT", b.dragon, "TOPLEFT", PX, -6 * PX)  -- out of the open jaw
        b.fire[i] = f
    end
    b.spark = Sprite(b.dragon, SPARK)
    b.spark:ClearAllPoints()
    b.spark:SetPoint("CENTER", b.dragon, "TOPLEFT", 2 * PX, -6 * PX)

    b.flakes = {}
    for i = 1, FLAKES do
        local t = box:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(SNOW[1], SNOW[2], SNOW[3], 0.55 + (i % 3) * 0.15)
        t:SetSize(i % 4 == 0 and 2 * PX or PX, i % 4 == 0 and 2 * PX or PX)
        b.flakes[i] = { tex = t, x = (i * 37) % SCENE_W, y = (i * 23) % SCENE_H, speed = 10 + (i * 7) % 14,
            drift = (i % 2 == 0) and 1 or -1 }
    end
end

-- the fight at time t of a round: idle flaps, fire and Santa's jump, his dash and strike, the walk back
local function Pose(b, t)
    local santaX, santaY, santa, fire, spark, knock = 0, 0, "ready", nil, false, 0
    local flap = (math.floor(t / 0.25) % 2 == 0) and "up" or "down"
    local dragon = flap
    if t < 1.0 then
        santaY = (math.floor(t / 0.25) % 2 == 0) and 0 or PX
    elseif t < 1.8 then
        local u = (t - 1.0) / 0.8
        santaY = math.floor(4 * JUMP * u * (1 - u) + 0.5)
        dragon = "breath"
        fire = (math.floor(t / 0.1) % 2) + 1
    elseif t < 2.4 then
        local u = math.min(1, (t - 1.8) / 0.25)
        santaX = math.floor(DASH * u + 0.5)
        if t >= 2.0 then santa = "swing" end
        if t >= 2.05 and t < 2.3 then
            spark, knock = true, PX
            if math.floor((t - 2.05) / 0.08) % 2 == 0 then dragon = "flash" end
        end
    else
        santaX = math.floor(DASH * (1 - (t - 2.4) / (PERIOD - 2.4)) + 0.5)
        santaY = (math.floor(t / 0.2) % 2 == 0) and 0 or PX
    end
    Only(b.santaFrames, b.santaFrames[santa])
    Only(b.dragonFrames, b.dragonFrames[dragon])
    for i, f in ipairs(b.fire) do f:SetShown(i == fire) end
    b.spark:SetShown(spark)
    Move(b.santa, b.box, SANTA_X + santaX, GROUND + santaY)
    Move(b.dragon, b.box, DRAGON_X + knock, DRAGON_Y + (flap == "down" and PX or 0))
end

local function Snow(b, dt)
    for _, f in ipairs(b.flakes) do
        f.y = f.y - f.speed * dt
        if f.y < GROUND then f.y, f.x = SCENE_H, (f.x + 53) % SCENE_W end
        local x = math.floor(f.x + f.drift * math.sin(f.y / 9) * PX)
        f.tex:ClearAllPoints()
        f.tex:SetPoint("BOTTOMLEFT", b.box, "BOTTOMLEFT", x - x % PX, math.floor(f.y) - math.floor(f.y) % PX)
    end
end

local function Tick(b, elapsed)
    b.wait = b.wait + elapsed
    if b.wait < STEP then return end
    b.clock = (b.clock + b.wait) % PERIOD
    Snow(b, b.wait)
    b.wait = 0
    Pose(b, b.clock)
end

local function Build(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(HEIGHT)
    T.Fill(b, "panelAlt", "BACKGROUND"):SetAllPoints()
    local stripe = T.Fill(b, "accent", "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(3)
    b.title = T.Text(b, "heading", "accent")
    b.title:SetPoint("TOPLEFT", 18, -24)
    b.line = T.Text(b, "note", "textDim")
    b.line:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6)
    b.line:SetPoint("RIGHT", b, "RIGHT", -(SCENE_W + 18), 0)
    b.line:SetWordWrap(true)
    Scene(b)
    b.clock, b.wait = 0, 0
    Pose(b, 0)
    Snow(b, 0)
    b:SetScript("OnShow", function(self)
        if T.Animated() then self:SetScript("OnUpdate", Tick) end
    end)
    b:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    b:Hide()
    return b
end

function XmasBanner.InSeason(d)
    d = d or date("*t")
    return (d.month == 12 and d.day >= 20) or (d.month == 1 and d.day <= 6)
end

function XmasBanner.Place(parent, inset, y)
    if not XmasBanner.InSeason() then
        if XmasBanner.frame then XmasBanner.frame:Hide() end
        return 0
    end
    local b = XmasBanner.frame or Build(parent)
    XmasBanner.frame = b
    b.title:SetText("Merry Christmas!")
    b.line:SetText(XmasBanner.L.LINE)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", inset, -y)
    b:SetPoint("RIGHT", -inset, 0)
    b:Show()
    return HEIGHT + GAP
end
