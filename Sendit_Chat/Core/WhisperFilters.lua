--[[
  WhisperFilters: whether another addon hides a whisper with its chat filter (the filters Blizzard's chat frames run
  before they show a line). The messenger takes whispers from the events, so it would show them anyway; with
  ns.db.addonFilters on, a whisper one of them hides stays out of the messenger and its bubble.
  WhisperFilters.Hidden(event, text, sender, ...) -> true when a filter hides it
  The filters run the way the chat frames run them: ChatFrameUtil.ProcessMessageEventFilters (the main chat frame as
  their frame; its first return: discard). Forever keeps them in a registry object, not a list - the list read
  (ChatFrame_GetMessageEventFilters) is only for clients without it. Protected calls, the filters never changed.
]]
local _, ns = ...

local WhisperFilters = {}
ns.WhisperFilters = WhisperFilters

local function Listed(event, ...)
    local get = _G["ChatFrame_GetMessageEventFilters"]
    local list = get and get(event)
    if type(list) ~= "table" then return false end
    for _, fn in ipairs(list) do
        local ok, hide = pcall(fn, _G["ChatFrame1"], event, ...)
        if ok and hide == true then return true end
    end
    return false
end

function WhisperFilters.Hidden(event, ...)
    if not ns.db.addonFilters then return false end
    local util = _G["ChatFrameUtil"]
    local process = util and util.ProcessMessageEventFilters
    if not process then return Listed(event, ...) end
    local ok, discard = pcall(process, _G["ChatFrame1"], event, ...)
    return ok and discard == true
end
