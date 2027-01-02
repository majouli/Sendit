--[[
  Mesh3D (Sendit.Mesh3D): a textured triangle mesh drawn as UI textures under a camera (a ModelScene's, or a pose set
  with Sendit.Projection3D.Remember on any frame) - the renderer for rooms the client's model frames cannot load (world
  models), any mesh in the packed form of Sendit_Caves' Data/Cave_*.lua (Sendit.Cave3D). Used by Replay's films.
  Each frame the camera moved: every corner projected (Projection), each triangle kept when it faces
  the camera (the room's inner side; a wall between the camera and the fight faces away and drops out, as in a doll's
  house; which winding faces it is measured each layout on the floor, seen from above), is in front and big enough; the kept ones sorted far to near into the frame's draw layers (painter's order
  over LAYERS x SUBLEVELS steps) and drawn as a quad whose fourth corner sits on its third (UL = A, LL = B,
  UR = LR = C), with its texture repeated and its baked light as the vertex colour. Ceiling triangles never draw (the
  camera looks in from above). Behind it a backdrop: the area's sky (mesh.sky = { top r, g, b, middle, horizon,
  fog }: horizon at the foot, top above) where the data has one, else the room's own darkest light. Nothing runs while the camera
  holds still.
  Mesh.Decode(raw) -> mesh (cached per raw: x, y, z, u, v per corner, texture, flags, light per triangle)
  Mesh.New(parent, scene) -> view;  view:Set(mesh, dx, dy) (shift: film yards of this kill against the mesh's);
  A texture's blend (mesh.blend[i]: 1 alpha keyed, else opaque) sets its blend mode. Layers (format 2: one, format 3:
  up to three per triangle; nl[i] of them from slot l0[i] + 1: texture lt, coordinates lu, lv and share lw per corner)
  drawn over the base in their order, a sublevel up each, alpha blended by the shares; a mesh with layers has fewer
  depth steps (each triangle takes 1 + most sublevels).
  view:Layout() (after every camera move);  view:Show() / view:Hide();  view.stats = { kept, drawn }
]]
local Mesh = { MIN_AREA = 2, LIGHT = 2, TOP = 14 }  -- px squared a kept triangle covers at least; the light's gain;
-- TOP: yards above the floor a triangle's middle may lie (higher walls and the rock hanging from the roof would cover
-- the fight from a low camera: the room is cut off there, a low frame of walls stays)
Sendit.Mesh3D = Mesh

local LAYERS = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }
local SUBLEVELS, BASE = 16, 92 * 46 -- draw sublevels -8..7 per layer; the numbers' zero (92 * hi + lo - BASE)
local floor, sqrt = math.floor, math.sqrt
local cache = setmetatable({}, { __mode = "k" })

local VALUE = {}
do
    local k = 0
    for c = 33, 126 do
        if c ~= 34 and c ~= 92 then VALUE[c] = k; k = k + 1 end
    end
end

function Mesh.Decode(raw)
    if cache[raw] then return cache[raw] end
    local s, n = raw.tris, raw.n
    local m = { n = n, textures = raw.textures, blend = raw.blend, sky = raw.sky, tex = {}, flags = {}, r = {}, g = {}, b = {},
        x = {}, y = {}, z = {}, u = {}, v = {}, nl = {}, l0 = {}, lt = {}, lu = {}, lv = {}, lw = {}, most = 0 }
    local format = raw.v or 1  -- 2: one optional layer (91: none); 3: a count (0..3), then that many layers
    local byte, pos, slot = string.byte, 1, 0
    local function num()
        local hi, lo = VALUE[byte(s, pos)], VALUE[byte(s, pos + 1)]
        pos = pos + 2
        return hi * 92 + lo - BASE
    end
    for i = 1, n do
        m.tex[i] = VALUE[byte(s, pos)] + 1
        m.flags[i] = VALUE[byte(s, pos + 1)]
        pos = pos + 2
        local c = (i - 1) * 3
        for k = 1, 3 do m.x[c + k], m.y[c + k], m.z[c + k] = num() / 10, num() / 10, num() / 10 end
        for k = 1, 3 do m.u[c + k], m.v[c + k] = num() / 256, num() / 256 end
        m.r[i], m.g[i], m.b[i] = VALUE[byte(s, pos)] / 91, VALUE[byte(s, pos + 1)] / 91, VALUE[byte(s, pos + 2)] / 91
        pos = pos + 3
        local count = 0
        if format == 2 then
            if VALUE[byte(s, pos)] ~= 91 then count = 1 else pos = pos + 1 end
        elseif format >= 3 then
            count = VALUE[byte(s, pos)]
            pos = pos + 1
        end
        m.nl[i], m.l0[i] = count, slot
        for _ = 1, count do  -- a layer: texture, its coordinates, its share per corner
            slot = slot + 1
            m.lt[slot] = VALUE[byte(s, pos)] + 1
            pos = pos + 1
            local d = (slot - 1) * 3
            for k = 1, 3 do m.lu[d + k], m.lv[d + k] = num() / 256, num() / 256 end
            for k = 1, 3 do m.lw[d + k] = VALUE[byte(s, pos + k - 1)] / 91 end
            pos = pos + 3
        end
        if count > m.most then m.most = count end
    end
    cache[raw] = m
    return m
end

local Methods = {}
local meta = { __index = Methods }

function Mesh.New(parent, scene)
    local clip = CreateFrame("Frame", nil, parent)  -- never past the film's frame
    clip:SetAllPoints(scene)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(math.max(0, (scene:GetFrameLevel() or 1) - 3))  -- under the shadows (scene - 1)
    local holder = CreateFrame("Frame", nil, clip)
    holder:SetAllPoints(clip)
    -- behind the room: the room's own darkest light (no window colour shows through its gaps)
    local back = clip:CreateTexture(nil, "BACKGROUND")  -- on the clip frame: under every triangle of the holder
    back:SetAllPoints(clip)
    back:SetColorTexture(0, 0, 0, 1)
    return setmetatable({ clip = clip, holder = holder, back = back, proj = Sendit.Projection3D.New(scene), pool = {}, used = 0, pool2 = {}, used2 = 0,
        sx = {}, sy = {}, sd = {}, order = {}, depth = {}, stats = { kept = 0, drawn = 0 } }, meta)
end

function Methods:Set(mesh, dx, dy)
    self.mesh, self.dx, self.dy = mesh, dx or 0, dy or 0
    local sky = mesh and mesh.sky
    if sky then  -- the backdrop: an outdoor area's sky, its horizon band below, its top above
        self.back:SetColorTexture(1, 1, 1, 1)
        self.back:SetGradient("VERTICAL", CreateColor(sky[7], sky[8], sky[9], 1), CreateColor(sky[1], sky[2], sky[3], 1))
    elseif mesh then  -- the backdrop: a fifth of the room's mean light
        local r, g, b = 0, 0, 0
        for i = 1, mesh.n do r, g, b = r + mesh.r[i], g + mesh.g[i], b + mesh.b[i] end
        local k = 0.2 / math.max(1, mesh.n)
        self.back:SetColorTexture(1, 1, 1, 1)
        self.back:SetGradient("VERTICAL", CreateColor(r * k, g * k, b * k, 1), CreateColor(r * k, g * k, b * k, 1))
    end
    self:Layout()
end

function Methods:Show() self.clip:Show() end
function Methods:Hide() self.clip:Hide() end

local function Texture(self, i, pool)
    pool = pool or self.pool
    local t = pool[i]
    if not t then
        t = self.holder:CreateTexture()
        pool[i] = t
    end
    return t
end

-- a triangle's quad on a texture: placed over the bounding box, its corners moved onto A, B, C (UL = A, LL = B,
-- UR = LR = C)
local function Quad(t, holder, ax, ay, bx, by, cx, cy)
    local x0, x1 = math.min(ax, bx, cx), math.max(ax, bx, cx)
    local y0, y1 = math.min(ay, by, cy), math.max(ay, by, cy)
    t:ClearAllPoints()
    t:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", x0, y0)
    t:SetSize(math.max(1, x1 - x0), math.max(1, y1 - y0))
    t:SetVertexOffset(1, ax - x0, ay - y1)
    t:SetVertexOffset(2, bx - x0, by - y0)
    t:SetVertexOffset(3, cx - x1, cy - y1)
    t:SetVertexOffset(4, cx - x1, cy - y0)
end

function Methods:Layout()
    local m, p = self.mesh, self.proj
    if not m or not self.clip:IsShown() or not p:Read() then return end
    local sx, sy, sd, dx, dy = self.sx, self.sy, self.sd, self.dx, self.dy
    for k = 1, m.n * 3 do
        local x, y, d = p:Point(m.x[k] + dx, m.y[k] + dy, m.z[k])
        sx[k], sy[k], sd[k] = x, y, d
    end
    local order, depth, kept = self.order, self.depth, 0
    local w, h = p.w or 0, p.h or 0
    -- which winding faces the camera, measured on the floor (always seen from above): its triangles' area on the frame
    local floorArea = 0
    for i = 1, m.n do
        if m.flags[i] == 2 then
            local c = (i - 1) * 3
            local ax, bx, cx = sx[c + 1], sx[c + 2], sx[c + 3]
            if ax and bx and cx then
                local ay, by, cy = sy[c + 1], sy[c + 2], sy[c + 3]
                floorArea = floorArea + (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
            end
        end
    end
    local facing = floorArea >= 0 and 1 or -1
    for i = 1, m.n do
        local c = (i - 1) * 3
        local ax, bx, cx = sx[c + 1], sx[c + 2], sx[c + 3]
        local mz = (m.z[c + 1] + m.z[c + 2] + m.z[c + 3]) / 3
        if m.flags[i] ~= 1 and mz <= Mesh.TOP and ax and bx and cx then
            local ay, by, cy = sy[c + 1], sy[c + 2], sy[c + 3]
            local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)  -- > 0: faces the camera (screen y up)
            local x0, x1 = math.min(ax, bx, cx), math.max(ax, bx, cx)
            local y0, y1 = math.min(ay, by, cy), math.max(ay, by, cy)
            if area * facing > Mesh.MIN_AREA and x1 >= 0 and x0 <= w and y1 >= 0 and y0 <= h then
                kept = kept + 1
                order[kept] = i
                depth[i] = sd[c + 1] + sd[c + 2] + sd[c + 3]
            end
        end
    end
    for k = kept + 1, #order do order[k] = nil end
    table.sort(order, function(a, b) return depth[a] > depth[b] end)  -- far first
    local span = 1 + m.most  -- sublevels a triangle takes: its base, then each layer one up
    local per = floor(SUBLEVELS / span)
    local steps = #LAYERS * per
    local used2 = 0
    for k = 1, kept do
        local i = order[k]
        local c = (i - 1) * 3
        local t = Texture(self, k)
        local step = floor((k - 1) / math.max(1, kept) * steps)
        local layer = LAYERS[floor(step / per) + 1]
        local sub = (step % per) * span - 8
        t:SetDrawLayer(layer, sub)
        local tex = m.textures[m.tex[i]]
        if t.file ~= tex then
            t:SetTexture(tex, "REPEAT", "REPEAT")
            t.file = tex
            -- the mesh data's blend per texture: 1 alpha keyed (webs), 0 or none opaque (an alpha channel holding other
            -- data must not thin the texture)
            local keyed = m.blend and m.blend[m.tex[i]] == 1
            t:SetBlendMode(keyed and "BLEND" or "DISABLE")
        end
        local ax, ay, bx, by, cx, cy = sx[c + 1], sy[c + 1], sx[c + 2], sy[c + 2], sx[c + 3], sy[c + 3]
        Quad(t, self.holder, ax, ay, bx, by, cx, cy)
        t:SetTexCoord(m.u[c + 1], m.v[c + 1], m.u[c + 2], m.v[c + 2], m.u[c + 3], m.v[c + 3], m.u[c + 3], m.v[c + 3])
        local L = Mesh.LIGHT
        local r, g, b = math.min(1, m.r[i] * L), math.min(1, m.g[i] * L), math.min(1, m.b[i] * L)
        t:SetVertexColor(r, g, b)
        t:Show()
        for j = 1, m.nl[i] do  -- the layers: the same quad a sublevel up each, its corners' shares as alpha (A, B left; C right)
            local slot = m.l0[i] + j
            local d = (slot - 1) * 3
            used2 = used2 + 1
            local o = Texture(self, used2, self.pool2)
            o:SetDrawLayer(layer, sub + j)
            local file = m.textures[m.lt[slot]]
            if o.file ~= file then o:SetTexture(file, "REPEAT", "REPEAT"); o.file = file; o:SetBlendMode("BLEND") end
            Quad(o, self.holder, ax, ay, bx, by, cx, cy)
            local lu, lv = m.lu, m.lv
            o:SetTexCoord(lu[d + 1], lv[d + 1], lu[d + 2], lv[d + 2], lu[d + 3], lv[d + 3], lu[d + 3], lv[d + 3])
            local left, right = (m.lw[d + 1] + m.lw[d + 2]) / 2, m.lw[d + 3]
            o:SetVertexColor(1, 1, 1, 1)
            o:SetGradient("HORIZONTAL", CreateColor(r, g, b, left), CreateColor(r, g, b, right))
            o:Show()
        end
    end
    for k = kept + 1, self.used do self.pool[k]:Hide() end
    for k = used2 + 1, self.used2 do self.pool2[k]:Hide() end
    self.used2 = used2
    self.used = math.max(kept, 0)
    self.stats.kept, self.stats.drawn = kept, kept
end

-- the mesh's winding: the sign that makes its floor (flag 2, facing up) face a camera looking down
function Mesh.Winding(mesh)
    local up = 0
    for i = 1, mesh.n do
        if mesh.flags[i] == 2 then
            local c = (i - 1) * 3
            local ux, uy = mesh.x[c + 2] - mesh.x[c + 1], mesh.y[c + 2] - mesh.y[c + 1]
            local vx, vy = mesh.x[c + 3] - mesh.x[c + 1], mesh.y[c + 3] - mesh.y[c + 1]
            up = up + (ux * vy - uy * vx)  -- the normal's z in film axes (x north, y west, z up)
        end
    end
    return up >= 0 and 1 or -1
end
