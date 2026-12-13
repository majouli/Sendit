--[[
  Canvas: one instance map drawn from its WMO group tiles (map pixels; View scales and moves it).
  Canvas.Create(parent) -> canvas;  canvas.style = "drawn" | "rooms" (set before Build)
  canvas:Build(map)  map = ns.maps[id] (Data/Maps.lua header): every group tile and terrain tile; textures are
    pooled by slot, a second Build creates none it already has. Leaves the map painted as Paint(0, false).
  canvas:Paint(level, others, room)  level 0 = all; others: the other levels faint behind; room: the group
    index the player is in (tinted). Touches only the groups whose look changed.
  canvas:SetZoom(zoom)  the ink rim, the level's edge and the terrain seams keep their width on screen
  Tiles: a rectangle at (x, y) with size (w, h), map y down. The texture is turned by q quarter turns: corner i
  (UL, UR, LR, LL) shows texel corner (i - q) % 4 of (0,0) (1,0) (1,1) (0,1). A group's r turns each tile's
  corners r degrees around the tile's centre, map y down (the turn its tile grid is laid out with).
  Sheets bottom up: ground (terrain), back (other levels, cold and pale), four ink sheets (drawn style: every
  front picture again as a dark silhouette, each sheet shifted one way, so they show as a rim), front (the
  chosen level warm; drawn style: greyed, lifted by an added copy of itself), edge (the level's outline).
  In a sheet a building's groups lie by their floor's height, the higher on top: sublevels by rank, the slot
  (creation) order past them.
]]
local _, ns = ...
local T = Sendit.Theme
local Canvas = {}
ns.Canvas = Canvas

local RIM = 1.25        -- screen pixels the ink rim reaches past a room picture
local EDGE = 1.5        -- screen pixels of the level's outline
local EDGE_ALPHA = 0.55
local SEAM = 1          -- screen pixels a terrain tile reaches over its neighbours
local TINT = 0.45       -- how far the player's room leans towards the accent colour
local RANKS = 8         -- groups of a building with their own sublevel pair

local HIDDEN, BACK, FRONT, ROOM = 0, 1, 2, 3

-- vertex colours r, g, b, a; grey: desaturated
local LOOK = {
    drawn = {
        front = { 1, 0.92, 0.77, 1, grey = true },
        lift = { 0.50, 0.44, 0.33, 1, grey = true },    -- added on top: the picture brightened towards parchment
        back = { 0.62, 0.70, 0.82, 0.30, grey = true },
        ground = { 1, 0.92, 0.76, 0.38, grey = true },
        ink = { 0.16, 0.10, 0.05, 0.95 },
    },
    rooms = {
        front = { 1, 1, 1, 1 },
        back = { 0.56, 0.66, 0.86, 0.38, grey = true },
        ground = { 0.70, 0.70, 0.70, 1 },
    },
}
local SHIFTS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }  -- the ink sheets' directions (map y down)

local TEXEL = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 0, 1 } }
local function Turn(tex, q)
    local ul, ur = TEXEL[(0 - q) % 4 + 1], TEXEL[(1 - q) % 4 + 1]
    local lr, ll = TEXEL[(2 - q) % 4 + 1], TEXEL[(3 - q) % 4 + 1]
    tex:SetTexCoord(ul[1], ul[2], ll[1], ll[2], ur[1], ur[2], lr[1], lr[2])
end

-- vertex index (upper left 1, lower left 2, upper right 3, lower right 4) and its corner's side in x and y
local VERTICES = { { 1, -1, -1 }, { 2, -1, 1 }, { 3, 1, -1 }, { 4, 1, 1 } }
local function Spin(tex, w, h, deg)
    local c, s = math.cos(math.rad(deg)), math.sin(math.rad(deg))
    for _, v in ipairs(VERTICES) do
        local x, y = v[2] * w / 2, v[3] * h / 2
        tex:SetVertexOffset(v[1], x * c - y * s - x, -(x * s + y * c - y))  -- offsets are y up
    end
end

local function Lay(tex, anchor, tile, q, r)
    tex:SetTexture(tile[1])
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", anchor, "TOPLEFT", tile[2], -tile[3])
    tex:SetSize(tile[4], tile[5])
    Turn(tex, q)
    Spin(tex, tile[4], tile[5], r)
end

local function Tone(tex, c, tint)
    local r, g, b = c[1], c[2], c[3]
    if tint then r, g, b = r + (tint[1] - r) * TINT, g + (tint[2] - g) * TINT, b + (tint[3] - b) * TINT end
    tex:SetVertexColor(r, g, b, c[4])
    tex:SetDesaturated(c.grey == true)
end

-- sub-pixel placement: a scaled map neither jitters nor opens seams between its tiles
local function Texture(sheet, layer)
    local tex = sheet:CreateTexture(nil, layer)
    if tex.SetSnapToPixelGrid then
        tex:SetSnapToPixelGrid(false)
        tex:SetTexelSnappingBias(0)
    end
    return tex
end

local Methods = {}

-- the textures of tile slot i: the picture, in the drawn style its lift and four inks
function Methods:Slot(i)
    local s = self.slots[i]
    if not s then
        s = { pic = Texture(self.front, "ARTWORK") }
        self.slots[i] = s
    end
    if self.rim and not s.lift then
        s.lift = Texture(self.front, "ARTWORK")
        s.lift:SetBlendMode("ADD")
        s.inks = {}
        for k, sheet in ipairs(self.inkSheets) do s.inks[k] = Texture(sheet, "ARTWORK") end
    end
    return s
end

local function HideRim(s)
    if not s.lift then return end
    s.lift:Hide()
    for _, ink in ipairs(s.inks) do ink:Hide() end
end

function Methods:Fill(s, tile, q, r, sub, look)
    Lay(s.pic, self, tile, q, r)
    s.pic:SetParent(self.front)
    s.pic:SetDrawLayer("ARTWORK", sub)
    if not self.rim then return HideRim(s) end
    Lay(s.lift, self, tile, q, r)
    s.lift:SetDrawLayer("ARTWORK", sub + 1)
    Tone(s.lift, look.lift)
    for k, ink in ipairs(s.inks) do
        Lay(ink, self.inkSheets[k], tile, q, r)
        Tone(ink, look.ink)
    end
end

function Methods:Seams()
    local over = SEAM / self.zoom
    for i = 1, self.grounds do
        local size = self.terrain[i][4] + over
        self.ground.tiles[i]:SetSize(size, size)
    end
end

function Methods:Ground(terrain, look)
    local tiles = self.ground.tiles
    for i, t in ipairs(terrain) do
        local tex = tiles[i] or Texture(self.ground, "ARTWORK")
        tiles[i] = tex
        tex:SetTexture(t[1])
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", self, "TOPLEFT", t[2], -t[3])
        tex:SetTexCoord(0, 1, 0, 1)
        Tone(tex, look.ground)
        tex:Show()
    end
    for i = #terrain + 1, #tiles do tiles[i]:Hide() end
    self.terrain, self.grounds = terrain, #terrain
    self:Seams()
end

function Methods:Shift()
    local d = RIM / self.zoom
    for k, sheet in ipairs(self.inkSheets) do
        sheet:ClearAllPoints()
        sheet:SetPoint("TOPLEFT", self, "TOPLEFT", SHIFTS[k][1] * d, -SHIFTS[k][2] * d)
    end
end

function Methods:Build(map)
    self.map = map
    self:SetSize(map.w, map.h)
    for _, sheet in ipairs(self.inkSheets) do sheet:SetSize(map.w, map.h) end
    self.rim = self.style == "drawn"
    local look = LOOK[self.style] or LOOK.rooms
    local q, n, ranks, inks = map.q or 0, 0, {}, self.inks
    for i = #inks, 1, -1 do inks[i] = nil end
    local groups, order = map.groups or {}, {}
    for gi = 1, #groups do order[gi] = gi end
    local function Floor(gi) return groups[gi].z and groups[gi].z[1] or -math.huge end
    table.sort(order, function(a, b)  -- the higher floor drawn later, on top; the data's order between equals
        local fa, fb = Floor(a), Floor(b)
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    for _, gi in ipairs(order) do
        local group = groups[gi]
        local b = group.b or 0
        ranks[b] = (ranks[b] or 0) + 1
        local g = self.groups[gi] or {}
        self.groups[gi] = g
        g.first, g.state, g.on = n + 1, nil, {}
        g.sub = -8 + 2 * (math.min(ranks[b], RANKS) - 1)
        for _, l in ipairs(group.levels or {}) do g.on[l] = true end
        for _, tile in ipairs(group.tiles or {}) do
            n = n + 1
            local s = self:Slot(n)
            self:Fill(s, tile, q, group.r or 0, g.sub, look)
            if self.rim then inks[#inks + 1] = s.inks end
        end
        g.last = n
    end
    for gi = #self.groups, #groups + 1, -1 do self.groups[gi] = nil end
    for i = n + 1, #self.slots do
        self.slots[i].pic:Hide()
        HideRim(self.slots[i])
    end
    self:Ground(map.terrain or {}, look)
    self.edgeLevel, self.accent = nil, nil
    self:Paint(0, false)
end

function Methods:Dress(g, state, accent)
    local look = LOOK[self.style] or LOOK.rooms
    local front = state >= FRONT
    local sheet = front and self.front or self.back
    local colour = front and look.front or look.back
    if front and (g.state or HIDDEN) >= FRONT then  -- the player's room in or out: only the tone changes
        for i = g.first, g.last do Tone(self.slots[i].pic, colour, state == ROOM and accent) end
        g.state = state
        return
    end
    for i = g.first, g.last do
        local s = self.slots[i]
        local pic = s.pic
        if state == HIDDEN then
            pic:Hide()
        else
            if pic:GetParent() ~= sheet then
                pic:SetParent(sheet)
                pic:SetDrawLayer("ARTWORK", g.sub)
            end
            Tone(pic, colour, state == ROOM and accent)
            pic:Show()
        end
        if self.rim then
            s.lift:SetShown(front)
            for _, ink in ipairs(s.inks) do ink:SetShown(front) end
        end
    end
    g.state = state
end

function Methods:Edge(level)
    local outlines = self.map.outlines
    local loops = level ~= 0 and outlines and outlines[level] or {}
    local n, width = 0, EDGE / self.zoom
    for _, loop in ipairs(loops) do
        local count = math.floor(#loop / 2)
        for i = 1, count > 1 and count or 0 do
            local j = i % count + 1
            n = n + 1
            local line = self.lines[n]
            if not line then
                line = self.edge:CreateLine(nil, "OVERLAY")
                line:SetTexture(T.WHITE)
                T.Paint(line, "accent", EDGE_ALPHA)
                self.lines[n] = line
            end
            line:SetStartPoint("TOPLEFT", self, loop[2 * i - 1], -loop[2 * i])
            line:SetEndPoint("TOPLEFT", self, loop[2 * j - 1], -loop[2 * j])
            line:SetThickness(width)
            line:Show()
        end
    end
    for i = n + 1, self.edges do self.lines[i]:Hide() end
    self.edges, self.edgeLevel = n, level
end

function Methods:Paint(level, others, room)
    if not self.map then return end
    level = level or 0
    local ar, ag, ab = T.Color("accent")
    local accent = self.accent
    if not accent or accent[1] ~= ar or accent[2] ~= ag or accent[3] ~= ab then  -- a new palette: dress all
        accent = { ar, ag, ab }
        self.accent = accent
        for _, g in ipairs(self.groups) do g.state = nil end
    end
    for gi, g in ipairs(self.groups) do
        local state = HIDDEN
        if level == 0 or g.on[level] then
            state = gi == room and ROOM or FRONT
        elseif others then
            state = BACK
        end
        if state ~= g.state then self:Dress(g, state, accent) end
    end
    if level ~= self.edgeLevel then self:Edge(level) end
end

function Methods:SetZoom(zoom)
    if not zoom or zoom <= 0 or zoom == self.zoom then return end
    self.zoom = zoom
    self:Shift()
    local width = EDGE / zoom
    for i = 1, self.edges do self.lines[i]:SetThickness(width) end
    self:Seams()
end

local function Sheet(canvas, above)
    local sheet = CreateFrame("Frame", nil, canvas)
    sheet:SetFrameLevel(canvas:GetFrameLevel() + above)
    return sheet
end

function Canvas.Create(parent)
    local canvas = CreateFrame("Frame", nil, parent)
    for name, fn in pairs(Methods) do canvas[name] = fn end
    canvas.slots, canvas.groups, canvas.inks, canvas.lines = {}, {}, {}, {}
    canvas.zoom, canvas.edges, canvas.grounds, canvas.terrain = 1, 0, 0, {}
    canvas.ground = Sheet(canvas, 1)
    canvas.ground.tiles = {}
    canvas.back = Sheet(canvas, 2)
    canvas.inkSheets = {}
    for k = 1, #SHIFTS do canvas.inkSheets[k] = Sheet(canvas, 3) end
    canvas.front = Sheet(canvas, 4)
    canvas.edge = Sheet(canvas, 5)
    for _, sheet in ipairs({ canvas.ground, canvas.back, canvas.front, canvas.edge }) do sheet:SetAllPoints(canvas) end
    canvas:Shift()
    return canvas
end
