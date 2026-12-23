-- SplitsPanel.lua: Speedrun Splits' panel: the raid run's time against your best, each boss's split against its best, and Start, Stop and Reset (J.SplitsPanel).
local ns = _G.NaowhForever

local J = ns.Journal
local S = J.Settings
local Splits = J.Splits
local Runs = J.Runs
local Parts = ns.Shared.Parts
local VP = J.View.Parts
local St = J.Style

local Display = J.SplitsDisplay
local SECOND = 1
local MIN_MAX_H, SCREEN_SHARE = 300, 0.6
local PLACE = { "RIGHT", "RIGHT", -60, 160 }
local SETTINGS_PAGE = "Dungeon Journal/Journal"
local SETTINGS_CARD = "speedrunSplits"
local SPEEDRUN_RAID = "HyjalSummit"
local BUTTON_W, BUTTON_GAP = 56, 4

local MOVER_LABEL = "Speedrun Splits"
local TEXT_TITLE = ns.L(MOVER_LABEL)
local TEXT_SETTINGS_TIP = ns.L("Speedrun Splits settings")
local TEXT_SETTINGS_HINT = ns.L("Opens the Speedrun Splits settings.")
local TEXT_START = ns.L("Start")
local TEXT_STOP = ns.L("Stop")
local TEXT_RESET = ns.L("Reset")
local TEXT_RESET_CONFIRM = ns.L("Reset this run? Its splits are not kept.")
local panel
local closed
local unlocked
local ticker
local bosses, entries = {}, {}
local kills

local SplitsPanel = {}
J.SplitsPanel = SplitsPanel

local function On()
    return Splits.On()
end

local function Scale()
    return ns.UIScale() * (S.Get("splitsScale") or 1)
end

local function MaxH()
    local screen = (UIParent:GetHeight() or 0) * SCREEN_SHARE / Scale()
    return math.max(MIN_MAX_H, math.floor(screen))
end

local function Opacity()
    return S.Get("splitsAlpha") or 1
end

local function LoadPosition()
    local pos = S.Get("splitsPos")
    if type(pos) == "table" then return pos.point, pos.relPoint, pos.x, pos.y end
end

local function SavePosition(point, relPoint, x, y)
    S.Set("splitsPos", { point = point, relPoint = relPoint, x = x, y = y })
end

local function Mover(frame, onMoved)
    return ns.UI.AttachMover(frame, MOVER_LABEL, onMoved, SETTINGS_PAGE, SETTINGS_PAGE .. ":" .. SETTINGS_CARD)
end

local function BySplit(a, b)
    return kills[a.encounters[1]] < kills[b.encounters[1]]
end

local function Order(dungeon)
    for _, wing in ipairs(dungeon.wings) do
        for _, boss in ipairs(wing.bosses) do
            if Runs.Counts(boss) and kills and kills[boss.encounters[1]] then bosses[#bosses + 1] = boss end
        end
    end
    table.sort(bosses, BySplit)
    local done = #bosses
    for _, wing in ipairs(dungeon.wings) do
        for _, boss in ipairs(wing.bosses) do
            if Runs.Counts(boss) and not (kills and kills[boss.encounters[1]]) then bosses[#bosses + 1] = boss end
        end
    end
    return done
end

local function Compared(run, dungeon)
    if run then return run.vs end
    return dungeon and Splits.Best(dungeon.key)
end

local Tick

local function StopClock()
    if ticker then ticker:Cancel(); ticker = nil end
end

local function Draw()
    local run = Splits.Run()
    local dungeon = run and J.Get(run.dungeon) or Splits.Here()
    kills = run and run.kills
    local compared = Compared(run, dungeon)
    local vs = compared and compared.kills
    wipe(bosses)
    local done = dungeon and Order(dungeon) or 0
    for i, boss in ipairs(bosses) do
        local entry = entries[i] or {}
        local id = boss.encounters[1]
        entry.name, entry.at, entry.best = boss.name, kills and kills[id], vs and vs[id]
        entries[i] = entry
    end
    for i = #entries, #bosses + 1, -1 do entries[i] = nil end
    local width = S.Get("splitsWidth")
    panel:SetTrackerWidth(width)
    local title = dungeon and dungeon.name or TEXT_TITLE
    local elapsed, best = run and Splits.Elapsed(run) or 0, compared and compared.done
    local finish = run and run.done
    local function Paint()
        if unlocked and not dungeon then return Display.Sample(panel, false) end
        return Display.Paint(panel, title, entries, done, elapsed, best, finish)
    end
    if panel:Fit(Paint()) then
        panel:SetTrackerWidth(width)
        panel:Fit(Paint())
    end
    local running = Splits.Running()
    panel.start.label:SetText(running and TEXT_STOP or TEXT_START)
    panel.start:SetEnabled(running or Splits.Here() ~= nil)
    panel.reset:SetEnabled(run ~= nil)
    if running then
        if not ticker then ticker = C_Timer.NewTicker(SECOND, Tick) end
    else
        StopClock()
    end
end

function Tick()
    local run = Splits.Run()
    if not run then return end
    panel.clock:SetText(VP.FightLength(Splits.Elapsed(run)))
    if not panel.stackCount and not Display.ClockFits(panel) then Draw() end
end

local function StartClicked()
    if Splits.Running() then return Splits.Stop() end
    Splits.Start()
end

local function ResetClicked()
    if Splits.Running() then return ns.Confirm(TEXT_RESET_CONFIRM, Splits.Reset) end
    Splits.Reset()
end

local function Hide()
    StopClock()
    panel:Hide()
end

local function Closed()
    closed = true
    Hide()
end

local function Build()
    panel = Parts.TrackerPanel(TEXT_TITLE, {
        width = S.Get("splitsWidth"), maxHeight = MaxH, titleTip = TEXT_TITLE,
        settings = { page = SETTINGS_PAGE, card = SETTINGS_CARD, tip = TEXT_SETTINGS_TIP, hint = TEXT_SETTINGS_HINT },
        opacity = Opacity, onClose = Closed,
        load = LoadPosition, save = SavePosition, place = PLACE, mover = Mover,
    })
    Display.Build(panel)
    panel.start = ns.Button(panel, TEXT_START, BUTTON_W, St.ACTION, StartClicked)
    panel.start:SetPoint("BOTTOMLEFT", St.PANEL_PAD, St.PANEL_PAD)
    ns.AccentBorder(panel.start)
    panel.reset = ns.Button(panel, TEXT_RESET, BUTTON_W, St.ACTION, ResetClicked)
    panel.reset:SetPoint("LEFT", panel.start, "RIGHT", BUTTON_GAP, 0)
    panel:Hide()
end

local function OpensHere(arriving)
    local raid, run = Splits.Here(), Splits.Run()
    if not raid then return Splits.Running() end
    if raid.key == SPEEDRUN_RAID or S.Get("splitsEveryRaid") then return true end
    if not run or run.dungeon ~= raid.key then return false end
    return not run.ended or (run.done ~= nil and not arriving and SplitsPanel.IsShown())
end

local function Wanted(arriving)
    if not On() then return false end
    if unlocked then return true end
    return not closed and OpensHere(arriving)
end

local function Refresh(kind)
    local arriving = kind == "place"
    if arriving and Splits.Here() and OpensHere(arriving) then closed = nil end
    if not Wanted(arriving) then
        if panel then Hide() end
        return
    end
    if not panel then Build() end
    panel:SetScale(Scale())
    panel:Paint()
    if not panel:IsShown() then
        panel:Place()
        panel:Show()
    end
    panel.mover:SetShown(unlocked == true)
    Draw()
end

local function OnSettingChanged(key, value)
    if key == "splitsEveryRaid" and value then closed = nil end
    if (panel and key ~= "splitsPos" and key:find("^splits")) or key == "splitsEveryRaid" then Refresh() end
end

function SplitsPanel.IsShown()
    return panel ~= nil and panel:IsShown()
end

Splits.OnChange(Refresh)
S.OnChange(OnSettingChanged)
hooksecurefunc(ns, "ShowUnlockMode", function()
    unlocked = On() == true
    Refresh()
end)
hooksecurefunc(ns, "HideUnlockMode", function()
    unlocked = false
    Refresh()
end)
