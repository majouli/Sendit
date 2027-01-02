--[[
  Projection3D (Sendit.Projection3D): scene points (yards; x north, y west, z up) -> points on a ModelScene frame (frame units from its
  BOTTOMLEFT, y up) through the scene camera as a pinhole. The camera's position and axes are read back from the scene
  (else the pose Camera remembered for it); the focal lengths come from the client's Project3DPointTo2D (its numbers /
  the frame's effective scale) on points straight ahead, else from the field of view (vertical). The centre is the
  frame's middle, so points beside or off the frame project too (a floor tile half out of view keeps its corners).
  Projection.New(scene) -> p;  p:Read() after every camera move -> true | false (no camera known yet)
  p:Point(x, y, z) -> sx, sy, depth (yards along the view) | nil (nearer than Projection.NEAR or behind)
  p:View(x, y, z) -> right, up, depth (camera space, yards; also behind the camera)
  p.w, p.h (frame size), p.fx (frame units per yard right / depth; its sign from the client: the scene's right axis
    may point left), p.fy (the same for up, always > 0: the camera's up is up on the frame)
  Projection.Remember(scene, pose) - pose = { x, y, z, f = {x,y,z}, r = {x,y,z}, u = {x,y,z}, fov } as Camera set it
]]
local Projection = { NEAR = 0.5, FOV = 0.9, PROBE = 10 }
Sendit.Projection3D = Projection

local poses = setmetatable({}, { __mode = "k" })

function Projection.Remember(scene, pose) poses[scene] = pose end

local function Vec(scene, method)
    local fn = scene[method]
    if not fn then return nil end
    local ok, x, y, z = pcall(fn, scene)
    if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then return x, y, z end
end

local function Client(p, x, y, z)
    local fn = p.scene.Project3DPointTo2D
    if not fn then return nil end
    local ok, sx, sy = pcall(fn, p.scene, x, y, z)
    if ok and type(sx) == "number" and type(sy) == "number" then return sx / p.scale, sy / p.scale end
end

local function Axes(p)
    local s, pose = p.scene, poses[p.scene]
    local px, py, pz = Vec(s, "GetCameraPosition")
    local fx, fy, fz = Vec(s, "GetCameraForward")
    local rx, ry, rz = Vec(s, "GetCameraRight")
    local ux, uy, uz = Vec(s, "GetCameraUp")
    if not (px and fx and rx and ux) then
        if not pose then return false end
        px, py, pz = pose.x, pose.y, pose.z
        fx, fy, fz = pose.f[1], pose.f[2], pose.f[3]
        rx, ry, rz = pose.r[1], pose.r[2], pose.r[3]
        ux, uy, uz = pose.u[1], pose.u[2], pose.u[3]
    end
    p.px, p.py, p.pz = px, py, pz
    p.Fx, p.Fy, p.Fz, p.Rx, p.Ry, p.Rz, p.Ux, p.Uy, p.Uz = fx, fy, fz, rx, ry, rz, ux, uy, uz
    return true
end

-- focal lengths from the client on points PROBE yd ahead, one yard along right and up
local function Calibrate(p)
    local d = Projection.PROBE
    local cx, cy, cz = p.px + p.Fx * d, p.py + p.Fy * d, p.pz + p.Fz * d
    local x0, y0 = Client(p, cx, cy, cz)
    local x1 = Client(p, cx + p.Rx, cy + p.Ry, cz + p.Rz)
    local _, y2 = Client(p, cx + p.Ux, cy + p.Uy, cz + p.Uz)
    if x0 and x1 and y2 and math.abs(x1 - x0) > 0.01 and math.abs(y2 - y0) > 0.01 then
        p.fx, p.fy, p.calibrated = (x1 - x0) * d, math.abs(y2 - y0) * d, true
        return
    end
    local pose = poses[p.scene]
    local fov = pose and pose.fov or Projection.FOV
    local f = p.h / 2 / math.tan(fov / 2)
    p.fx, p.fy, p.calibrated = f, f, false
end

function Projection.New(scene)
    return setmetatable({ scene = scene, w = 0, h = 0, scale = 1 }, { __index = Projection })
end

function Projection:Read()
    local s = self.scene
    self.w, self.h = s:GetWidth() or 0, s:GetHeight() or 0
    self.scale = s:GetEffectiveScale() or 1
    if self.scale <= 0 then self.scale = 1 end
    if self.w <= 0 or self.h <= 0 or not Axes(self) then
        self.ready = false
        return false
    end
    Calibrate(self)
    self.ready = true
    return true
end

-- camera space: yards along the scene's right axis, up and ahead (also behind the camera)
function Projection:View(x, y, z)
    local dx, dy, dz = x - self.px, y - self.py, z - self.pz
    return dx * self.Rx + dy * self.Ry + dz * self.Rz, dx * self.Ux + dy * self.Uy + dz * self.Uz,
        dx * self.Fx + dy * self.Fy + dz * self.Fz
end

function Projection:Point(x, y, z)
    if not self.ready then return nil end
    local right, up, depth = self:View(x, y, z)
    if depth < Projection.NEAR then return nil end
    return self.w / 2 + self.fx * right / depth, self.h / 2 + self.fy * up / depth, depth
end
