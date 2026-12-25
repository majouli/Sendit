--[[
  ListPane: the browser's left pane - caption (only while it has text), the scrolling list of ListModel's entries
  (DungeonRow for a dungeon, BossNav for a boss of the open one; only the rows in view are drawn, from pools), the
  open dungeon's row pinned on top while its bosses are in view and its own row scrolled away, and the empty note.
  The search box steers it: Up / Down move the cursor through the visible rows while it has the keyboard, Enter
  opens the cursor's row and gives the keyboard back to the game.
  ListPane.Create(frame, on) builds frame.list / resultTitle / resultScroll / listEmpty / listPin
    on = { pick(id) (a click on a dungeon), boss(index) (a boss picked), open(entry) (Enter on a row) }
  ListPane.Paint(frame) (caption, height, rows);  ListPane.Render(frame) (rows in view only, their marks looked up
    anew);  ListPane.Scrolled(frame) (the view moved: rows drawn again only when other entries come into view)
  ListPane.Scroll(frame, keep) (keep: the place held within the new height, else the picked row in view)
  ListPane.Reveal(frame, glide) (the cursor's, picked boss's or picked dungeon's row into view)
  ListPane.Keys(frame) (binds the search box);  ListPane.Head() -> the caption's height (0 without text)
  Paint and Render are timed (Perf "list", "rows").
]]
local _, ns = ...
local S, Model = ns.Style, ns.ListModel
local T, W = Sendit.Theme, Sendit.Widgets
local Pane = {}
ns.ListPane = Pane
local on
local rowPool, navPool = {}, {}

function Pane.Head() return Model.Title() ~= "" and S.size.paneHead or 0 end

local function Cursor() return Model.Cursor() end

local function PaintPin(frame, top, cursorAt)
    local at = Model.Pinned(top)
    local pin = frame.listPin
    if not at then pin:Hide() return end
    local e = Model.entries[at]
    ns.DungeonRow.Paint(pin, e.d, frame.metrics.left, e.h, true, true, cursorAt == at)
    pin.line:SetShown(true)
end

-- the entries in view between top and bottom: first, last
local function Span(top, bottom)
    local first, last
    for i, e in ipairs(Model.entries) do
        local y = Model.tops[i]
        if y > bottom then break end
        if y + e.h >= top then
            first = first or i
            last = i
        end
    end
    return first, last
end

local function Draw(frame)
    local scroll = frame.resultScroll
    local top = scroll:GetVerticalScroll() or 0
    local bottom = top + scroll:GetHeight()
    local db = ns.module.db
    if db then db.listScroll = top end
    local rows, navs = 0, 0
    local cursorAt = Cursor()
    local first, last = Span(top, bottom)
    frame.drawn = { first = first, last = last, pin = Model.Pinned(top) }
    for i = first or 1, last or 0 do
        local e, y = Model.entries[i], Model.tops[i]
        local row
        if e.boss then
            navs = navs + 1
            row = navPool[navs] or ns.BossNav.Create(scroll.content, on.boss)
            navPool[navs] = row
            ns.BossNav.Paint(row, e, frame.metrics.left, Model.boss == e.index, cursorAt == i)
        else
            rows = rows + 1
            row = rowPool[rows] or ns.DungeonRow.Create(scroll.content, on.pick)
            rowPool[rows] = row
            local picked = Model.picked == e.d.id
            ns.DungeonRow.Paint(row, e.d, frame.metrics.left, e.h, picked, picked and Model.open, cursorAt == i)
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
    end
    for i = rows + 1, #rowPool do rowPool[i]:Hide() end
    for i = navs + 1, #navPool do navPool[i]:Hide() end
    PaintPin(frame, top, cursorAt)
end

function Pane.Render(frame)
    ns.BossNav.Fresh()
    Draw(frame)
end

-- a wheel glide moves the view every frame: the rows stay where they are on the scrolled content
function Pane.Scrolled(frame)
    local scroll, drawn = frame.resultScroll, frame.drawn
    local top = scroll:GetVerticalScroll() or 0
    local first, last = Span(top, top + scroll:GetHeight())
    if not drawn or first ~= drawn.first or last ~= drawn.last then return Draw(frame) end
    local db = ns.module.db
    if db then db.listScroll = top end
    local pin = Model.Pinned(top)
    if pin ~= drawn.pin then
        drawn.pin = pin
        PaintPin(frame, top, Cursor())
    end
end

function Pane.Paint(frame)
    frame.resultTitle:SetText(Model.Title())
    frame.resultScroll.content:SetHeight(math.max(1, Model.Entries()))
    frame.listEmpty:SetShown(#Model.results == 0)
    frame.listEmpty:SetText(Model.Empty())
    Pane.Render(frame)
end

-- the row in view; a boss also keeps room above it for the pinned dungeon row, an open dungeon shows its bosses
function Pane.Reveal(frame, glide)
    local i = Cursor() or (Model.picked and (Model.Find(Model.picked, Model.boss) or Model.Find(Model.picked)))
    if not i then return end
    local scroll, e = frame.resultScroll, Model.entries[i]
    local view = scroll:GetHeight() or 0
    if view <= 0 then return end
    local top, bottom = Model.tops[i], Model.tops[i] + e.h
    if e.boss then
        local at = Model.Find(e.d.id)
        top = top - (at and Model.entries[at].h or 0)
    else
        local last = i
        while Model.entries[last + 1] and Model.entries[last + 1].boss do last = last + 1 end
        bottom = math.min(Model.tops[last] + Model.entries[last].h, top + view)
    end
    local now = scroll.target or scroll:GetVerticalScroll() or 0
    local y = now
    if top < now then y = top elseif bottom > now + view then y = bottom - view end
    if y == now then return Pane.Render(frame) end
    if glide then scroll:ScrollTo(y) else scroll:SetVerticalScroll(y) end
    Pane.Render(frame)
end

function Pane.Scroll(frame, keep)
    local scroll = frame.resultScroll
    if keep then
        scroll:SetVerticalScroll(scroll:GetVerticalScroll() or 0)  -- held within the new height
        Pane.Render(frame)
    else
        scroll:SetVerticalScroll(0)
        Pane.Reveal(frame)
    end
end

-- Up / Down / Enter through the search box (it already has the keyboard: nothing is captured on the window)
function Pane.Keys(frame)
    local box = frame.search
    if box.SetAltArrowKeyMode then pcall(box.SetAltArrowKeyMode, box, false) end  -- plain arrows reach the box
    box:SetScript("OnArrowPressed", function(_, key)
        local delta = (key == "UP" and -1) or (key == "DOWN" and 1) or nil
        if not delta or not Model.Move(delta) then return end
        Pane.Reveal(frame, true)
    end)
    box:SetScript("OnEnterPressed", function(self)
        local e = Model.entries[Cursor() or 1]
        if e then on.open(e) end
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function()
        if not Model.cursor then return end
        Model.cursor = nil
        Pane.Render(frame)
    end)
end

function Pane.Create(frame, handlers)
    on = handlers
    frame.list = CreateFrame("Frame", nil, frame)
    T.Fill(frame.list, S.surface.list, "BACKGROUND"):SetAllPoints()
    frame.resultTitle = T.Text(frame.list, S.font.caption, "textMuted")
    frame.resultTitle:SetPoint("TOPLEFT", S.space.inner + 2, -10)
    frame.resultScroll = W.ScrollArea(frame.list)
    frame.resultScroll:SetPoint("TOPLEFT")
    frame.resultScroll:SetScript("OnVerticalScroll", function() Pane.Scrolled(frame) end)
    frame.listPin = ns.DungeonRow.Create(frame.list, on.pick)
    frame.listPin:SetFrameLevel(frame.resultScroll:GetFrameLevel() + 10)  -- above the rows, below the scroll bar
    frame.listPin:SetPoint("TOPLEFT", frame.resultScroll, "TOPLEFT")
    frame.listPin.line = T.Fill(frame.listPin, S.surface.hairline, "OVERLAY")
    frame.listPin.line:SetPoint("BOTTOMLEFT")
    frame.listPin.line:SetPoint("BOTTOMRIGHT")
    frame.listPin.line:SetHeight(1)
    frame.listPin:Hide()
    frame.listEmpty = T.Text(frame.list, S.font.meta, "textMuted")
    frame.listEmpty:SetPoint("TOPLEFT", frame.resultScroll, "TOPLEFT", S.space.inner, -30)
    frame.listEmpty:SetPoint("RIGHT", -S.space.inner, 0)
    frame.listEmpty:SetWordWrap(true)
end

ns.Perf.Wrap(Pane, "Paint", "list")
ns.Perf.Wrap(Pane, "Render", "rows")
