-- Run with Lua 5.1 from the repository root: Breadcrumb Warnings. Off, it listens to nothing. On, a quest you take that
-- closes a breadcrumb you could still do is named in chat, and a popup offers to drop it where the game lets you, naming
-- the items that would go with it, unless you protected one of them. Nothing is dropped until you say so, and only while
-- the popup would still say the same: with more to say it asks again, and with nothing left to say it leaves the quest.
-- The game's own Abandon popup keeps the quest it asks about. A dropped quest is left alone by Accept Quests
-- (ns.DroppedForBreadcrumb) while its breadcrumb is still open.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local TARGET, CRUMB, OTHER_VERSION, PLAIN = 11, 239, 240, 12
local DELIVERY, TASK = 353, 1097
local PACKAGE, KEY = 1, 2
local SELECTED, ASKED_BY_GAME = 77, 78
local titles = { [TARGET] = "Riverpaw Gnoll Bounty", [CRUMB] = "Westbrook Garrison Needs Help!",
    [OTHER_VERSION] = "Westbrook Garrison Needs Help!", [PLAIN] = "The People's Militia",
    [DELIVERY] = "Stormpike's Delivery", [TASK] = "Elmore's Task" }
local givers = { [CRUMB] = "Marshal Dughan", [TASK] = "Smith Argus" }
local lostTo = { [TARGET] = { CRUMB, OTHER_VERSION }, [DELIVERY] = { TASK } }
local itemNames = { [PACKAGE] = "Package for Stormpike", [KEY] = "Old Key" }
local NONE = {}

local settings = { enabled = true, breadcrumbWarn = false }
local changed = {}
local S = { Get = function(key) return settings[key] end, OnChange = function(fn) changed[#changed + 1] = fn end }
local function Set(key, value)
    settings[key] = value
    for _, fn in ipairs(changed) do fn(key) end
end

local inLog, selected, abandoning, abandoned = {}, SELECTED, 0, {}
local canAbandon, lowLevelTracked, greyAsked = true, false, nil
local questItems = {}
local Q = {
    LostTo = function(id, grey) greyAsked = grey return lostTo[id] or NONE end,
    InLog = function(id) return inLog[id] == true end,
    Title = function(id) return titles[id] end,
    Giver = function(id) return givers[id] end,
    Spot = function(id) if givers[id] then return 1429, 42.1, 65.9 end end,
}
local printed, asked = {}, {}
local ns = {
    L = dofile("Tools/regression/locale_stub.lua").L,
    Shared = { Items = { Name = function(id) return itemNames[id] end } },
    Completo = { Settings = S, Quests = Q },
    OnApply = function() end,
    Print = function(text) printed[#printed + 1] = text end,
    Confirm = function(text, onYes, _, yes, no) asked[#asked + 1] = { text = text, yes = onYes, labels = yes .. "/" .. no } end,
}

local frames, timers = {}, {}
local env = setmetatable({
    _G = { NaowhForever = ns },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    Enum = { MinimapTrackingFilter = { TrivialQuests = 1024 } },
    C_Minimap = { IsFilteredOut = function(filter) return filter == 1024 and not lowLevelTracked end },
    C_Map = { GetMapInfo = function() return { name = "Elwynn Forest" } end },
    C_Timer = { After = function(seconds, fn) timers[#timers + 1] = { seconds = seconds, fn = fn } end },
    C_QuestLog = {
        CanAbandonQuest = function() return canAbandon end,
        GetSelectedQuest = function() return selected end,
        SetSelectedQuest = function(id) selected = id end,
        GetAbandonQuest = function() return abandoning end,
        SetAbandonQuest = function() abandoning = selected end,
        GetAbandonQuestItems = function() if questItems[abandoning] then return questItems[abandoning] end end,
        AbandonQuest = function()
            abandoned[#abandoned + 1] = abandoning
            inLog[abandoning] = nil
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
    Check(#printed == 0 and #timers == 1 and timers[1].seconds > 0, "looks a moment after the quest is taken, once its items are there")
    timers[1].fn()
end

Take(PLAIN)
Check(#printed == 0 and #asked == 0, "a quest that closes nothing says nothing")

local CLOSES = "Riverpaw Gnoll Bounty closes Westbrook Garrison Needs Help! (Marshal Dughan, Elwynn Forest), which you could still do."
local ASKS = CLOSES .. " Drop Riverpaw Gnoll Bounty to do that first?"
Take(TARGET)
Check(#printed == 1 and printed[1] == CLOSES, "chat names the quest and the breadcrumb, once for its versions, and where it starts")
Check(#asked == 1 and asked[1].text == ASKS and asked[1].labels == "Drop Quest/Keep Quest", "and asks whether to drop it")
Check(#abandoned == 0 and inLog[TARGET] and not ns.DroppedForBreadcrumb(TARGET), "nothing is dropped until you say so")
Check(greyAsked == false, "grey breadcrumbs are left out while low level quests are not tracked")
asked[1].yes()
Check(#abandoned == 1 and abandoned[1] == TARGET and selected == SELECTED, "Drop Quest drops that quest and keeps your selected one")
Check(ns.DroppedForBreadcrumb(TARGET) and not ns.DroppedForBreadcrumb(PLAIN), "Accept Quests leaves the dropped quest")
local lost = lostTo[TARGET]
lostTo[TARGET] = nil
Check(not ns.DroppedForBreadcrumb(TARGET), "until its breadcrumb is done")
lostTo[TARGET] = lost
lowLevelTracked = true
Check(ns.DroppedForBreadcrumb(TARGET) and greyAsked == true, "grey breadcrumbs count while low level quests are tracked")
lowLevelTracked = false

local function Kept(label)
    asked[1].yes()
    Check(#abandoned == 0 and #asked == 1, label)
end
Take(TARGET)
Check(#abandoned == 0 and #asked == 1, "taken again, it asks again")
inLog[TARGET] = nil
Kept("a quest already gone from the log is not dropped")
Take(TARGET)
lostTo[TARGET] = nil
Kept("nor one whose breadcrumb was hidden or done while the popup was open")
lostTo[TARGET] = lost
Take(TARGET)
canAbandon = false
Kept("nor one the game no longer lets you drop")
canAbandon = true
Take(TARGET)
Set("breadcrumbWarn", false)
Kept("nor any once the warnings are off")
Set("breadcrumbWarn", true)

Take(TARGET)
lostTo[TARGET] = { TASK }
asked[1].yes()
Check(#abandoned == 0 and #asked == 2 and asked[2].text:find("closes Elmore's Task (Smith Argus, Elwynn Forest), which", 1, true),
    "with another breadcrumb to name it asks again")
asked[2].yes()
Check(#abandoned == 1 and abandoned[1] == TARGET, "and drops the quest when you say so again")
lostTo[TARGET] = lost

canAbandon = false
Take(TARGET)
Check(#printed == 1 and printed[1] == CLOSES and #asked == 0, "one the game does not let you drop is only named in chat")
canAbandon = true

questItems[DELIVERY] = { PACKAGE, KEY }
Take(DELIVERY)
local DELIVERY_ASKS = "Stormpike's Delivery closes Elmore's Task (Smith Argus, Elwynn Forest), which you could still do."
    .. " Drop Stormpike's Delivery to do that first?"
Check(#asked == 1 and asked[1].text == DELIVERY_ASKS .. " Dropping it destroys Package for Stormpike, Old Key.",
    "a quest from an NPC that takes items with it names them before you say so")
Check(#abandoned == 0 and selected == SELECTED, "looking for them drops nothing and keeps your selected quest")
asked[1].yes()
Check(#abandoned == 1 and abandoned[1] == DELIVERY, "and is dropped when you say so")
questItems[DELIVERY] = nil
Take(DELIVERY)
Check(asked[1].text == DELIVERY_ASKS, "with none, only the question")
questItems[DELIVERY] = { PACKAGE }
asked[1].yes()
Check(#abandoned == 0 and #asked == 2 and asked[2].text == DELIVERY_ASKS .. " Dropping it destroys Package for Stormpike.",
    "an item that came after the popup is named before anything is dropped")
asked[2].yes()
Check(#abandoned == 1 and abandoned[1] == DELIVERY, "then dropped when you say so")

local protected = KEY
ns.ItemLocked = function(item) return item == protected end
Take(DELIVERY)
Check(#asked == 1, "an item you protected that stays in your bags changes nothing")
protected = PACKAGE
Kept("a quest whose item you protected while the popup was open is not dropped")
questItems[DELIVERY] = { KEY, PACKAGE }
Take(DELIVERY)
Check(#printed == 1 and #asked == 0 and selected == SELECTED, "and one that would take a protected item with it is only named in chat")
questItems[DELIVERY], protected = { PACKAGE }, nil

abandoning = ASKED_BY_GAME
Take(DELIVERY)
Check(abandoning == ASKED_BY_GAME and selected == SELECTED, "the game's own Abandon popup keeps the quest it asks about")
asked[1].yes()
Check(abandoned[1] == DELIVERY and abandoning == ASKED_BY_GAME, "after a drop too")

Take(TARGET)
Set("breadcrumbWarn", false)
Check(next(events.events) == nil and not ns.DroppedForBreadcrumb(TARGET), "turned off: listens to nothing and holds nothing back")
printed, asked = {}, {}
timers[1].fn()
Check(#printed == 0 and #asked == 0, "and a look still waiting says nothing")

print(("test-completo-breadcrumbs: %d checks passed"):format(checks))
