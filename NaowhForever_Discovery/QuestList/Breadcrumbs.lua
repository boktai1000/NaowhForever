-- Breadcrumbs.lua: Breadcrumb Warnings: warns when a quest you take closes a breadcrumb you could still do, and offers to drop it.
local ns = _G.NaowhForever

local Completo = ns.Completo
local S = Completo.Settings
local Q = Completo.Quests
local Items = ns.Shared.Items

local LOOK_DELAY = 0.5
local TEXT_CLOSES = ns.L("%s closes %s, which you could still do.")
local TEXT_ASK = ns.L("%s closes %s, which you could still do. Drop %s to do that first?")
local TEXT_ITEMS = ns.L("Dropping it destroys %s.")
local TEXT_DROP, TEXT_KEEP = ns.L("Drop Quest"), ns.L("Keep Quest")
local TEXT_FROM, TEXT_LIST, TEXT_BOTH = "%s (%s)", ", ", "%s %s"

local NONE = {}
local events
local dropped = {}
local names, seen, place = {}, {}, {}

local function On()
    return S.Get("enabled") and S.Get("breadcrumbWarn")
end

local function Lost(id)
    return Q.LostTo(id, not C_Minimap.IsFilteredOut(Enum.MinimapTrackingFilter.TrivialQuests))
end

local function Named(id, title)
    local map = Q.Spot(id)
    local info = map and C_Map.GetMapInfo(map)
    wipe(place)
    place[#place + 1] = Q.Giver(id)
    place[#place + 1] = info and info.name
    if #place == 0 then return title end
    return TEXT_FROM:format(title, table.concat(place, TEXT_LIST))
end

local function LostNames(id)
    wipe(names)
    wipe(seen)
    for _, other in ipairs(Lost(id)) do
        local title = Q.Title(other)
        if not seen[title] then
            seen[title] = true
            names[#names + 1] = Named(other, title)
        end
    end
    if #names > 0 then return table.concat(names, TEXT_LIST) end
end

local function WithAbandon(id, act)
    local selected, abandoning = C_QuestLog.GetSelectedQuest(), C_QuestLog.GetAbandonQuest()
    C_QuestLog.SetSelectedQuest(id)
    C_QuestLog.SetAbandonQuest()
    local answer = act()
    if abandoning > 0 then
        C_QuestLog.SetSelectedQuest(abandoning)
        C_QuestLog.SetAbandonQuest()
    end
    C_QuestLog.SetSelectedQuest(selected)
    return answer
end

local function ItemNames(id)
    wipe(names)
    for _, item in ipairs(WithAbandon(id, C_QuestLog.GetAbandonQuestItems) or NONE) do
        if ns.ItemLocked and ns.ItemLocked(item) then return nil, true end
        names[#names + 1] = Items.Name(item)
    end
    if #names > 0 then return table.concat(names, TEXT_LIST) end
end

local function Question(id)
    if not (On() and Q.InLog(id) and C_QuestLog.CanAbandonQuest(id)) then return end
    local lost = LostNames(id)
    if not lost then return end
    local title, items, locked = Q.Title(id), ItemNames(id)
    if locked then return end
    local text = TEXT_ASK:format(title, lost, title)
    return items and TEXT_BOTH:format(text, TEXT_ITEMS:format(items)) or text
end

local function Drop(id)
    WithAbandon(id, C_QuestLog.AbandonQuest)
    dropped[id] = true
end

local function Ask(id)
    local text = Question(id)
    if not text then return end
    ns.Confirm(text, function()
        if Question(id) == text then Drop(id) else Ask(id) end
    end, nil, TEXT_DROP, TEXT_KEEP)
end

local function Check(id)
    if not (On() and Q.InLog(id)) then return end
    local lost = LostNames(id)
    if not lost then return end
    ns.Print(TEXT_CLOSES:format(Q.Title(id), lost))
    Ask(id)
end

local function OnQuestAccepted(_, _, id)
    C_Timer.After(LOOK_DELAY, function() Check(id) end)
end

function ns.DroppedForBreadcrumb(id)
    return On() and dropped[id] == true and #Lost(id) > 0
end

local function Apply()
    if not On() then
        if events then events:UnregisterAllEvents() end
        return
    end
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnQuestAccepted)
    end
    events:RegisterEvent("QUEST_ACCEPTED")
end

S.OnChange(function(key)
    if key == "enabled" or key == "breadcrumbWarn" then Apply() end
end)
ns.OnApply(Apply)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    Apply()
end)
