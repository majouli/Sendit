--[[
  NewYearBanner: the season's strip at the top of the "What's new" window (Dec 31 to Jan 14, client date):
  "Happy New Year!", a line in the suite language and a PixelArt scene - a human, an orc, a dwarf, a troll,
  a night elf, a tauren, a gnome and an undead side by side, each in turn lifts a rocket and fires it; it
  bursts into a ring of sparks over their heads while they hop. Positions are whole art pixels.
  NewYearBanner.Place(parent, inset, y) -> height it takes below y (0 out of season)
  NewYearBanner.InSeason([dateTable])
]]
local _, ns = ...
local Sprite = ns.PixelArt.Sprite
local NewYearBanner = {}
ns.NewYearBanner = NewYearBanner

local PX = 2                                  -- screen pixels per art pixel
local SCENE_W, SCENE_H = 260, 72
local ART_W = SCENE_W / PX
local GROUND, SPACING = 4, 8                  -- art pixels
local STEP, PERIOD = 1 / 20, 3.6              -- frame rate; one round of every figure's rocket, seconds
local LIFT, FLIGHT, BURST = 0.35, 0.7, 1.2    -- rocket in the raised hand, in the air, the burst
local SPARKS, RADIUS, STARS = 20, 10, 14

NewYearBanner.L = ns.Locale.New({
    enUS = { LINE = "Fireworks over all of Azeroth - have a great new year!" },
    deDE = { LINE = "Feuerwerk über ganz Azeroth - ein starkes neues Jahr!" },
    frFR = { LINE = "Un feu d'artifice sur tout Azeroth - bonne année !" },
    esES = { LINE = "¡Fuegos artificiales sobre todo Azeroth, feliz año nuevo!" },
    ruRU = { LINE = "Салют над всем Азеротом - с Новым годом!" },
})

local COLORS = {
    S = { 0.98, 0.78, 0.62 }, H = { 0.45, 0.27, 0.12 }, B = { 0.22, 0.38, 0.82 }, Y = { 1.00, 0.84, 0.30 },
    P = { 0.38, 0.32, 0.28 }, K = { 0.09, 0.08, 0.09 }, E = { 0.08, 0.07, 0.09 }, G = { 0.38, 0.62, 0.24 },
    R = { 0.80, 0.16, 0.16 }, U = { 0.95, 0.92, 0.80 }, L = { 0.52, 0.32, 0.16 }, I = { 0.62, 0.64, 0.68 },
    T = { 0.36, 0.58, 0.78 }, y = { 1.00, 0.92, 0.35 }, D = { 0.82, 0.42, 0.16 }, g = { 1.00, 0.48, 0.78 },
    Z = { 0.62, 0.26, 0.56 }, V = { 0.58, 0.45, 0.80 }, A = { 0.30, 0.86, 0.76 }, w = { 0.80, 0.98, 1.00 },
    N = { 0.28, 0.18, 0.44 }, C = { 0.56, 0.38, 0.22 }, c = { 0.78, 0.62, 0.46 }, k = { 0.58, 0.66, 0.58 },
}
local SKY, GRASS, GRASS_TOP = { 0.04, 0.05, 0.14, 1 }, { 0.10, 0.16, 0.10 }, { 0.20, 0.32, 0.16 }
local STAR, ROCKET, FUSE, EMBER, FLASH = { 1, 1, 0.9 }, COLORS.R, COLORS.y, { 1.00, 0.55, 0.15 }, { 1, 1, 1 }

-- arm = the right arm's column and its rows below the shoulder (the cheer lifts it); spark colours of the burst
local FIGURES = {
    { arm = { 7, 8, 10 }, burst = { { 1.00, 0.84, 0.30 }, { 1.00, 0.55, 0.15 } }, rows = {   -- human
        "..HHH..", ".HHHHH.", ".HSSSH.", ".SESES.", ".SSSSS.", "..SSS..", "BBBBBBB",
        "BBBYBBB", "BBBBBBB", "SYYYYYS", ".PPPPP.", ".PP.PP.", ".PP.PP.", ".KK.KK." } },
    { arm = { 7, 8, 10 }, burst = { { 1.00, 0.30, 0.30 }, { 1.00, 0.80, 0.80 } }, rows = {   -- orc
        "...K...", "..KKK..", ".GGGGG.", ".GRGRG.", ".GGGGG.", ".GUGUG.", "IILLLII",
        "GLLLLLG", "GLLLLLG", "GRRRRRG", ".LLLLL.", ".LL.LL.", ".LL.LL.", ".KK.KK." } },
    { arm = { 7, 7, 8 }, burst = { { 0.45, 1.00, 0.45 }, { 0.90, 1.00, 0.60 } }, rows = {    -- dwarf
        "U.....U", "U.III.U", ".IIIII.", ".SESES.", "DDSSSDD", "DDDDDDD", "IDDDDDI",
        "SDDDDDS", ".BBYBB.", ".BB.BB.", ".KK.KK." } },
    { arm = { 7, 10, 11 }, burst = { { 0.35, 0.90, 1.00 }, { 0.85, 1.00, 1.00 } }, rows = {  -- troll
        "...R...", "..RRR..", "..TTT..", "TTTTTTT", ".TyTyT.", ".TTTTT.", "UTTTTTU", "U.TTT.U",
        "ITTTTTI", "T.TTT.T", "T.TTT.T", "..LLL..", "..T.T..", "..T.T..", ".TT.TT." } },
    { arm = { 8, 8, 10 }, burst = { { 1.00, 0.40, 0.90 }, { 1.00, 0.85, 1.00 } }, rows = {   -- night elf
        "...AAA...", "..AAAAA..", "V.AVVVA.V", ".VVwVwVV.", "..AVVVA..", "..AVVVA..", ".NNNNNNN.",
        ".NNNYNNN.", ".NNNNNNN.", ".VNNNNNV.", "..NNNNN..", "..NNNNN..", "..NN.NN..", "..NN.NN..",
        "..KK.KK.." } },
    { arm = { 9, 9, 11 }, burst = { { 1.00, 0.62, 0.20 }, { 1.00, 0.92, 0.50 } }, rows = {   -- tauren
        "U.......U", "UU.....UU", ".UUCCCUU.", "..CECEC..", "..CCCCC..", "..cKcKc..", "...cYc...",
        ".CLLLLLC.", "C.LLLLL.C", "C.LRRRL.C", "C.LLLLL.C", "..CC.CC..", "..CC.CC..", "..KK.KK.." } },
    { arm = { 7, 6, 7 }, burst = { { 0.55, 0.60, 1.00 }, { 1.00, 1.00, 1.00 } }, rows = {    -- gnome
        "..g.g..", ".ggggg.", "gSSSSSg", ".SESES.", "..SSS..", "ZZZZZZZ", "SZZZZZS", ".ZZ.ZZ.", ".KK.KK." } },
    { arm = { 7, 7, 9 }, burst = { { 0.75, 0.45, 1.00 }, { 0.60, 1.00, 0.55 } }, rows = {    -- undead
        ".KKKKK.", "KkkkkkK", ".kykyk.", ".kkkkk.", "..kKk..", "NNNNNNN", "kNNINNk",
        "kNNNNNk", "kNNNNNk", ".NN.NN.", ".kk.kk.", ".kk.kk.", ".KK.KK." } },
}

-- the cheering pose: the arm in column col, rows from..to, lifted above the shoulder one column further out;
-- returns the rows and the hand's column and row
local function Raise(rows, col, from, to)
    local out = {}
    for r, row in ipairs(rows) do out[r] = row end
    local sleeve, hand = rows[from]:sub(col, col), rows[to]:sub(col, col)
    for r = from, to do out[r] = out[r]:sub(1, col - 1) .. "." .. out[r]:sub(col + 1) end
    local top = from - (to - from + 1)
    for r = top, from - 1 do
        local row = out[r] .. string.rep(".", col + 1 - #out[r])
        out[r] = row:sub(1, col) .. (r == top and hand or sleeve) .. row:sub(col + 2)
    end
    return out, col + 1, top
end

local function Tex(box, c, w, h, layer, sub)
    local t = box:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    t:SetSize(w * PX, h * PX)
    return t
end

-- art pixels from the scene's bottom left
local function At(o, box, x, y)
    o:ClearAllPoints()
    o:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", math.floor(x + 0.5) * PX, math.floor(y + 0.5) * PX)
end

local function Scene(b, box)
    local ground = Tex(box, GRASS, 1, GROUND, "BORDER")
    ground:SetPoint("BOTTOMLEFT")
    ground:SetPoint("BOTTOMRIGHT")
    local edge = Tex(box, GRASS_TOP, 1, 1, "BORDER", 1)
    edge:SetPoint("BOTTOMLEFT", 0, (GROUND - 1) * PX)
    edge:SetPoint("BOTTOMRIGHT", 0, (GROUND - 1) * PX)

    b.stars = {}
    for j = 1, STARS do
        local t = Tex(box, STAR, 1, 1, "BACKGROUND", 1)
        At(t, box, (j * 53 + 7) % ART_W, 20 + (j * 11) % 15)
        b.stars[j] = t
    end

    local width = 0
    for _, spec in ipairs(FIGURES) do width = width + #spec.rows[1] end
    local x = math.floor((ART_W - width - SPACING * (#FIGURES - 1)) / 2)
    b.figs = {}
    for i, spec in ipairs(FIGURES) do
        local rows, w = spec.rows, #spec.rows[1]
        local f = CreateFrame("Frame", nil, box)
        f:SetSize((w + 1) * PX, #rows * PX)
        local lifted, hc, hr = Raise(rows, spec.arm[1], spec.arm[2], spec.arm[3])
        local fig = { i = i, frame = f, x = x, w = w, c1 = spec.burst[1], c2 = spec.burst[2],
            idle = Sprite(f, rows, COLORS, PX), cheer = Sprite(f, lifted, COLORS, PX),
            hx = x + hc - 1, hy = GROUND + #rows - hr + 1,
            offset = ((i - 1) * 0.45 + (i % 2) * 0.15) % PERIOD,
            rocket = Tex(box, ROCKET, 1, 2), fuse = Tex(box, FUSE, 1, 1), ember = Tex(box, EMBER, 1, 1),
            flashH = Tex(box, FLASH, 3, 1, "OVERLAY"), flashV = Tex(box, FLASH, 1, 3, "OVERLAY"), sparks = {} }
        for k = 1, SPARKS do
            fig.sparks[k] = Tex(box, fig.c1, 1, 1)
            fig.sparks[k]:Hide()
        end
        b.figs[i] = fig
        x = x + w + SPACING
    end
end

local function Burst(b, fig, v, bx, by, round)
    local on = v >= 0 and v < 1
    fig.flashH:SetShown(on and v < 0.12)
    fig.flashV:SetShown(on and v < 0.12)
    if not on then
        if fig.bursting then
            for _, t in ipairs(fig.sparks) do t:Hide() end
            fig.bursting = false
        end
        return
    end
    fig.bursting = true
    At(fig.flashH, b.box, bx - 1, by)
    At(fig.flashV, b.box, bx, by - 1)
    local r, drop = RADIUS * (1 - (1 - v) ^ 2), 3 * v * v
    local alpha = v < 0.6 and 1 or (1 - v) / 0.4
    local blink = math.floor(v * 20)
    for k, t in ipairs(fig.sparks) do
        local a = (k - 1) / SPARKS * 2 * math.pi + round * 0.4
        local outer = k % 2 == 0
        local rr = outer and r or r * 0.55
        local c = outer and fig.c1 or fig.c2
        At(t, b.box, bx + math.cos(a) * rr, by + math.sin(a) * rr - drop)
        t:SetColorTexture(c[1], c[2], c[3], alpha)
        t:SetShown(v < 0.5 or (k + blink) % 3 ~= 0)
    end
end

local function Figure(b, fig, time)
    local since = time - fig.offset
    local u, round = since % PERIOD, math.floor(since / PERIOD)
    local cheer = u < LIFT + FLIGHT
    local open = u - LIFT - FLIGHT
    fig.idle:SetShown(not cheer)
    fig.cheer:SetShown(cheer)
    At(fig.frame, b.box, fig.x, GROUND + ((open >= 0 and open < 0.3) and 1 or 0))

    local bx = fig.x + math.floor(fig.w / 2) + (round * 7 + fig.i * 5) % 17 - 8
    local by = 21 + (round * 3 + fig.i * 4) % 7
    local flying = u >= LIFT and cheer
    fig.rocket:SetShown(cheer)
    fig.fuse:SetShown(cheer and (flying or math.floor(u * 20) % 2 == 0))
    fig.ember:SetShown(flying)
    if u < LIFT then
        At(fig.rocket, b.box, fig.hx, fig.hy)
        At(fig.fuse, b.box, fig.hx, fig.hy - 1)
    elseif flying then
        local function Pos(v)
            v = math.max(0, v)
            return fig.hx + (bx - fig.hx) * v, fig.hy + (by - fig.hy) * (1 - (1 - v) ^ 2)
        end
        local v = (u - LIFT) / FLIGHT
        At(fig.rocket, b.box, Pos(v))
        local fx, fy = Pos(v - 0.08)
        At(fig.fuse, b.box, fx, fy - 1)
        local ex, ey = Pos(v - 0.16)
        At(fig.ember, b.box, ex, ey - 1)
    end
    Burst(b, fig, open / BURST, bx, by, round)
end

local function Tick(b, dt)
    b.clock = b.clock + dt
    for _, fig in ipairs(b.figs) do Figure(b, fig, b.clock) end
    local beat = math.floor(b.clock * 3)
    for j, t in ipairs(b.stars) do t:SetShown((beat + j * 2) % 7 ~= 0) end
end

function NewYearBanner.InSeason(d)
    d = d or date("*t")
    return (d.month == 12 and d.day == 31) or (d.month == 1 and d.day <= 14)
end

function NewYearBanner.Place(parent, inset, y)
    if not NewYearBanner.InSeason() then
        if NewYearBanner.frame then NewYearBanner.frame:Hide() end
        return 0
    end
    NewYearBanner.frame = NewYearBanner.frame or ns.PixelArt.Strip(parent, { sceneW = SCENE_W, sceneH = SCENE_H,
        sky = SKY, step = STEP, build = Scene, tick = Tick })
    return ns.PixelArt.Place(NewYearBanner.frame, "Happy New Year!", NewYearBanner.L.LINE, inset, y)
end
