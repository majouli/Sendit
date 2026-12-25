--[[
  Live: the auction data behind the window's view, only while the view is shown (nothing at login, on a reload, in
  flight, in a dungeon or after a gear change while it is closed). Live.Show() (the view opened): a finished
  in-game scan goes to Rank, else the newer of the kept scan and the web data (Scan.Source) is decoded a part at a
  time inside Rank's steps. Live.Hide() (the view closed): the decode and the pass stop, the candidates and the
  pass's item reads go (Rank.Stop, Scan.Free). A scan finished while the view is closed is kept as a string only.
  New data resets the buy states it decides (Buy.Reset).
  Live.Show() / Hide() / Load() (the newest data again, while shown) / ToggleScan() / Scanning() -> bool
  Live.OnChange(fn) (scan progress and new data);  Live.Source() -> { at, auctions, web } of the data shown | nil
]]
local _, ns = ...
local Scan, Rank, Web = ns.AuctionScan, ns.AuctionRank, ns.AuctionWeb
local Live = {}
ns.AuctionLive = Live

local listeners, source, shown = {}, nil, false

local function Changed() for _, fn in ipairs(listeners) do fn() end end
function Live.OnChange(fn) listeners[#listeners + 1] = fn end

local function ScanChanged()
    local s = Scan.State()
    if s.phase == "done" and not s.ranked then
        s.ranked = true
        source = { at = s.at, auctions = s.auctions, web = s.web == true }
        ns.AuctionBuy.Reset(not s.kept)  -- a finished read of the house decides what the server never answered
        if shown then Rank.Start(s.candidates) else Scan.Free() end
    end
    Changed()
end

function Live.Source() return source end

function Live.Scanning()
    local phase = Scan.State().phase
    return phase == "loading" or phase == "reading" or phase == "items"
end

function Live.Load()
    if not shown then return end
    local items, wearableOnly, at, auctions, web = Scan.Source()
    if not items then return end
    source = { at = at, auctions = auctions, web = web }
    ns.AuctionBuy.Reset(false)
    Rank.Start({}, Web.Decoder(items, wearableOnly))
    Changed()
end

function Live.Show()
    shown = true
    local s = Scan.State()
    if s.phase == "done" and not s.ranked and #s.candidates > 0 then return ScanChanged() end
    Live.Load()
end

function Live.Hide()
    shown = false
    Rank.Stop()
    Scan.Free()
    Changed()
end

function Live.ToggleScan()
    if Live.Scanning() then
        Scan.Stop()
        return Changed()
    end
    Scan.Start(ScanChanged)
end
