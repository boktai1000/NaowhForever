-- Breadcrumbs.lua: Breadcrumb Warnings: warns when a quest you take closes a breadcrumb you could still do, and can drop it.
local ns = _G.NaowhForever

local Completo = ns.Completo
local S = Completo.Settings
local Q = Completo.Quests

local NEXT_FRAME = 0
local TEXT_CLOSES = ns.L("%s closes %s, which you could still do.")
local TEXT_ASK = ns.L("%s closes %s, which you could still do. Drop %s to do that first?")
local TEXT_DROPPED = ns.L("Dropped %s: it closes %s, which you could still do. Take it again to keep it.")
local TEXT_DROP, TEXT_KEEP = ns.L("Drop Quest"), ns.L("Keep Quest")
local TEXT_FROM, TEXT_LIST = "%s (%s)", ", "

local events
local dropped = {}
local names, seen, place = {}, {}, {}

local function On()
    return S.Get("enabled") and S.Get("breadcrumbWarn")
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
    for _, other in ipairs(Q.LostTo(id)) do
        local title = Q.Title(other)
        if not seen[title] then
            seen[title] = true
            names[#names + 1] = Named(other, title)
        end
    end
    if #names > 0 then return table.concat(names, TEXT_LIST) end
end

local function Drop(id)
    if not (Q.InLog(id) and C_QuestLog.CanAbandonQuest(id)) then return false end
    local previous = C_QuestLog.GetSelectedQuest()
    C_QuestLog.SetSelectedQuest(id)
    C_QuestLog.SetAbandonQuest()
    C_QuestLog.AbandonQuest()
    if previous and previous ~= id then C_QuestLog.SetSelectedQuest(previous) end
    dropped[id] = true
    return true
end

local function Check(id)
    if not (On() and Q.InLog(id)) then return end
    local lost = LostNames(id)
    if not lost then return end
    local title = Q.Title(id)
    if S.Get("breadcrumbDrop") and not dropped[id] and not Q.Item(id) and Drop(id) then
        ns.Print(TEXT_DROPPED:format(title, lost))
        return
    end
    ns.Print(TEXT_CLOSES:format(title, lost))
    ns.Confirm(TEXT_ASK:format(title, lost, title), function() Drop(id) end, nil, TEXT_DROP, TEXT_KEEP)
end

local function OnQuestAccepted(_, _, id)
    C_Timer.After(NEXT_FRAME, function() Check(id) end)
end

function ns.DroppedForBreadcrumb(id)
    return On() and dropped[id] == true and #Q.LostTo(id) > 0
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
