--[[
  Arrow: the player's arrow on a map view. It glides to each new position (a located fix wobbles a few
  yards between readings); it shows the located facing as given (Camera, every frame, eased by the Locator), turns
  at once with the turn keys and smoothly to a facing given with Target; the client's own facing, when it gives
  one, is taken every frame. A jump farther than SNAP is taken at once.
  Arrow.Create(view[, onMove(x, y)]) -> arrow;  arrow:Target(x, y, facing) (hidden without x, y) / arrow:Hide()
  arrow:SetTurn(turn, sign) the map shown lies turned (and mirrored: sign -1) against the world: every facing is
    drawn as turn + sign * facing (Art.Turn; 0, 1 for maps with north up)
]]
local _, ns = ...
local Arrow = {}
ns.Arrow = Arrow

local SIZE = 28
local GLIDE = 20  -- per second: the share of the remaining way covered (the Locator eases its corrections itself)
local SNAP = 40   -- map pixels
local TURN = 10   -- per second: the share of the remaining turn covered
local PI2 = math.pi * 2

local Plain = Sendit.Safe.IsPlain

-- the facing (world) drawn on the map shown
local function Draw(self, facing) self.arrow:SetRotation((self.turn or 0) + (self.sign or 1) * facing) end

local function SetTurn(self, turn, sign)
    if self.turn == turn and self.sign == sign then return end
    self.turn, self.sign = turn, sign
    if self.angle then Draw(self, self.angle) end
end

local function Target(self, x, y, facing)
    if not (x and y) then return self:Hide() end  -- a floor known without a spot on it
    if not self:IsShown() or not self.mapX or math.abs(x - self.mapX) + math.abs(y - self.mapY) > SNAP then
        self.mapX, self.mapY = x, y
    end
    self.toX, self.toY = x, y
    if facing then
        self.toAngle = facing
        if not self.angle then
            self.angle = facing
            Draw(self, facing)
        end
    end
    self:Show()
    self.view:Place(self)
    ns.ViewLog.Arrow(self.view, x, y, self.mapX, self.mapY, self.toAngle)
    if self.onMove then self.onMove(self.mapX, self.mapY) end
end

function Arrow.Create(view, onMove)
    local arrow = CreateFrame("Frame", nil, view.viewport)
    arrow:SetSize(SIZE, SIZE)
    arrow:SetFrameLevel(view.viewport:GetFrameLevel() + 680)
    arrow.arrow = arrow:CreateTexture(nil, "OVERLAY")
    arrow.arrow:SetAllPoints()
    arrow.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    arrow.view, arrow.onMove, arrow.Target, arrow.SetTurn = view, onMove, Target, SetTurn
    arrow:Hide()
    view:Add(arrow)
    arrow:SetScript("OnUpdate", function(self, elapsed)
        local facing = GetPlayerFacing and GetPlayerFacing()
        local camera = ns.Camera.Yaw()
        if Plain(facing) then
            self.angle, self.toAngle = facing, facing
            Draw(self, facing)
        elseif self.angle and ns.Motion.Turning() ~= 0 then
            -- a key turn: the client's turn speed, at once (a located facing comes only when walking)
            self.angle = self.angle + ns.Motion.Turning() * ns.Motion.TURN_RATE * elapsed
            self.toAngle = self.angle
            Draw(self, self.angle)
        elseif camera then  -- the located facing as shown (the Locator eases it already)
            self.angle, self.toAngle = camera, camera
            Draw(self, camera)
        elseif self.toAngle and self.angle then
            local d = (self.toAngle - self.angle + math.pi) % PI2 - math.pi  -- the short way round
            if math.abs(d) > 0.01 then
                self.angle = self.angle + d * math.min(1, elapsed * TURN)
                Draw(self, self.angle)
            end
        end
        if not self.toX then return end
        local dx, dy = self.toX - self.mapX, self.toY - self.mapY
        if math.abs(dx) + math.abs(dy) < 0.05 then return end
        local k = math.min(1, elapsed * GLIDE)
        self.mapX, self.mapY = self.mapX + dx * k, self.mapY + dy * k
        self.view:Place(self)
        if self.onMove then self.onMove(self.mapX, self.mapY) end
    end)
    return arrow
end
