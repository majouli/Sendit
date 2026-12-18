--[[
  Fmt: how run numbers read - the run panel's tiles and the Journal's rows.
  Fmt.Clock(seconds) -> "1:02:03" | "2:03";  Fmt.Gold(copper) -> the client's coin text (copper only below a gold);
  Fmt.Short(n) -> "12.3k" | "950"
]]
local _, ns = ...
local Fmt = {}
ns.Fmt = Fmt

function Fmt.Clock(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

function Fmt.Gold(copper)
    if copper >= 10000 then copper = copper - copper % 100 end
    local fn = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
    if fn then
        local ok, text = pcall(fn, copper)
        if ok and type(text) == "string" then return text end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

function Fmt.Short(n)
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(math.floor(n))
end
