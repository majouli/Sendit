--[[
  Grip: the drawn resize corner of the module windows (three hairlines, gold on hover). Dragging it sizes the
  frame by the cursor itself, within the frame's resize bounds, its top left corner held (it is anchored there
  for the drag); onDone(width, height) runs after a drag (to store the size).
  Sendit.Widgets.Grip(frame, onDone) -> grip
]]
local _, ns = ...
local T, W = ns.Theme, ns.Widgets

function W.Grip(frame, onDone)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    local lines = {}
    for i = 1, 3 do
        local line = grip:CreateLine(nil, "ARTWORK")
        line:SetTexture(T.WHITE)
        line:SetThickness(1)
        line:SetStartPoint("BOTTOMRIGHT", grip, -2, 2 + i * 4)
        line:SetEndPoint("BOTTOMRIGHT", grip, -2 - i * 4, 2)
        lines[i] = line
    end
    local function Paint(role) for _, l in ipairs(lines) do T.Paint(l, role) end end
    Paint("textMuted")
    grip:SetScript("OnEnter", function() Paint("accent") end)
    grip:SetScript("OnLeave", function() Paint("textMuted") end)
    -- the size follows the cursor itself (not the client's sizing: at a bound that loses the cursor and goes on
    -- off by the overshoot): the corner stays under the cursor, at a bound the frame waits for it to come back
    local function Bounds()
        local minW, minH, maxW, maxH
        if frame.GetResizeBounds then minW, minH, maxW, maxH = frame:GetResizeBounds() end
        return minW or 1, minH or 1, (maxW and maxW > 0) and maxW or 4096, (maxH and maxH > 0) and maxH or 4096
    end
    local function Track(self)
        local scale = frame:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local minW, minH, maxW, maxH = Bounds()
        local w = math.max(minW, math.min(maxW, self.w0 + (x / scale - self.x0)))
        local h = math.max(minH, math.min(maxH, self.h0 + (self.y0 - y / scale)))
        frame:SetSize(w, h)
    end
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local scale = frame:GetEffectiveScale()
        local x, y = GetCursorPosition()
        self.x0, self.y0, self.w0, self.h0 = x / scale, y / scale, frame:GetWidth(), frame:GetHeight()
        local left, top = frame:GetLeft(), frame:GetTop()
        if left and top then  -- the top left corner holds still while it grows to the bottom right
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        self:SetScript("OnUpdate", Track)
    end)
    grip:SetScript("OnMouseUp", function(self)
        if not self:GetScript("OnUpdate") then return end
        self:SetScript("OnUpdate", nil)
        if onDone then onDone(frame:GetWidth(), frame:GetHeight()) end
    end)
    return grip
end
