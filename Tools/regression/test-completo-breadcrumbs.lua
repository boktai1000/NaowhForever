-- Run with Lua 5.1 from the repository root: Breadcrumb Warnings. Off, it listens to nothing. On, a quest you take that
-- closes a breadcrumb you could still do is named in chat and asked about, and dropped when you say so. With Drop
-- Without Asking it is dropped by itself once, then asked about; one an item begins is always asked about. A dropped
-- quest is left alone by Accept Quests (ns.DroppedForBreadcrumb) while its breadcrumb is still open.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local TARGET, CRUMB, OTHER_VERSION, PLAIN, FROM_ITEM = 11, 239, 240, 12, 13
local titles = { [TARGET] = "Riverpaw Gnoll Bounty", [CRUMB] = "Westbrook Garrison Needs Help!",
    [OTHER_VERSION] = "Westbrook Garrison Needs Help!", [PLAIN] = "The People's Militia", [FROM_ITEM] = "A Torn Note" }
local givers = { [CRUMB] = "Marshal Dughan" }
local lostTo = { [TARGET] = { CRUMB, OTHER_VERSION }, [FROM_ITEM] = { CRUMB } }
local NONE = {}

local settings = { enabled = true, breadcrumbWarn = false, breadcrumbDrop = false }
local changed = {}
local S = { Get = function(key) return settings[key] end, OnChange = function(fn) changed[#changed + 1] = fn end }
local function Set(key, value)
    settings[key] = value
    for _, fn in ipairs(changed) do fn(key) end
end

local inLog, selected, abandonSet, abandoned = {}, 77, nil, {}
local canAbandon = true
local Q = {
    LostTo = function(id) return lostTo[id] or NONE end,
    InLog = function(id) return inLog[id] == true end,
    Title = function(id) return titles[id] end,
    Giver = function(id) return givers[id] end,
    Spot = function(id) if givers[id] then return 1429, 42.1, 65.9 end end,
    Item = function(id) return id == FROM_ITEM and 1307 or nil end,
}
local printed, asked = {}, {}
local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L,
    Completo = { Settings = S, Quests = Q },
    OnApply = function() end,
    Print = function(text) printed[#printed + 1] = text end,
    Confirm = function(text, onYes, _, yes, no) asked[#asked + 1] = { text = text, yes = onYes, labels = yes .. "/" .. no } end,
}

local frames, timers = {}, {}
local env = setmetatable({
    _G = { NaowhForever = ns },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_Map = { GetMapInfo = function() return { name = "Elwynn Forest" } end },
    C_Timer = { After = function(seconds, fn) timers[#timers + 1] = { seconds = seconds, fn = fn } end },
    C_QuestLog = {
        CanAbandonQuest = function() return canAbandon end,
        GetSelectedQuest = function() return selected end,
        SetSelectedQuest = function(id) selected = id end,
        SetAbandonQuest = function() abandonSet = selected end,
        AbandonQuest = function()
            abandoned[#abandoned + 1] = abandonSet
            inLog[abandonSet] = nil
        end,
    },
    CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:UnregisterAllEvents() self.events = {} end
        function f:SetScript(_, fn) self.OnEvent = fn end
        frames[#frames + 1] = f
        return f
    end,
}, { __index = _G })
local chunk = assert(loadstring(Read("NaowhForever_Discovery/QuestList/Breadcrumbs.lua")))
setfenv(chunk, env)
chunk()
frames[1].OnEvent(frames[1])
Check(#frames == 1 and next(frames[1].events) == nil, "off: no event frame, nothing listened to")

Set("breadcrumbWarn", true)
local events = frames[2]
Check(events.events.QUEST_ACCEPTED, "on: listens for a quest taken")

local function Take(id)
    printed, asked, timers, abandoned = {}, {}, {}, {}
    inLog[id] = true
    events.OnEvent(events, "QUEST_ACCEPTED", id)
    Check(#printed == 0 and #timers == 1 and timers[1].seconds == 0, "looks a frame after the quest is taken")
    timers[1].fn()
end

Take(PLAIN)
Check(#printed == 0 and #asked == 0, "a quest that closes nothing says nothing")

local CLOSES = "Riverpaw Gnoll Bounty closes Westbrook Garrison Needs Help! (Marshal Dughan, Elwynn Forest), which you could still do."
Take(TARGET)
Check(#printed == 1 and printed[1] == CLOSES, "chat names the quest and the breadcrumb, once for its versions, and where it starts")
Check(#asked == 1 and asked[1].text == CLOSES .. " Drop Riverpaw Gnoll Bounty to do that first?"
    and asked[1].labels == "Drop Quest/Keep Quest", "and asks whether to drop it")
Check(#abandoned == 0 and inLog[TARGET] and not ns.DroppedForBreadcrumb(TARGET), "nothing is dropped until you say so")
asked[1].yes()
Check(#abandoned == 1 and abandoned[1] == TARGET and selected == 77, "Drop Quest drops that quest and keeps your selected one")
Check(ns.DroppedForBreadcrumb(TARGET) and not ns.DroppedForBreadcrumb(PLAIN), "Accept Quests leaves the dropped quest")
local lost = lostTo[TARGET]
lostTo[TARGET] = nil
Check(not ns.DroppedForBreadcrumb(TARGET), "until its breadcrumb is done")
lostTo[TARGET] = lost

Take(TARGET)
inLog[TARGET] = nil
asked[1].yes()
Check(#abandoned == 0, "a quest already gone from the log is not dropped again")

frames, changed = {}, {}
chunk = assert(loadstring(Read("NaowhForever_Discovery/QuestList/Breadcrumbs.lua")))
setfenv(chunk, env)
settings.breadcrumbDrop = true
chunk()
frames[1].OnEvent(frames[1])
events = frames[2]
Take(TARGET)
Check(#abandoned == 1 and #asked == 0 and #printed == 1 and printed[1]:find("^Dropped Riverpaw Gnoll Bounty: it closes Westbrook"),
    "Drop Without Asking drops it and says why")
Take(TARGET)
Check(#abandoned == 0 and #asked == 1 and inLog[TARGET], "taken again, it asks instead")
Take(FROM_ITEM)
Check(#abandoned == 0 and #asked == 1, "a quest an item begins is asked about, not dropped")

canAbandon = false
frames, changed = {}, {}
chunk()
frames[1].OnEvent(frames[1])
events = frames[2]
Take(TARGET)
Check(#abandoned == 0 and #asked == 1, "one the game does not let you drop is asked about")
canAbandon = true

Set("breadcrumbWarn", false)
Check(next(events.events) == nil and not ns.DroppedForBreadcrumb(TARGET), "turned off: listens to nothing and holds nothing back")
inLog[TARGET], printed = true, {}
timers[1].fn()
Check(#printed == 0, "and a look still waiting says nothing")

print(("test-completo-breadcrumbs: %d checks passed"):format(checks))
