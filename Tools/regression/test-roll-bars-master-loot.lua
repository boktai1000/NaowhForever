-- Run with Lua 5.1 from the repository root: under Master Loot the leader hands an item out and the
-- loot history never names a winner, so the result row Roll Bars leaves after you pick waited out the
-- roll's whole timer. "receives loot" for its item now finishes it with "Given to" (or the history's
-- winner when it has one), and the game cancelling a roll you never picked cuts the wait to GRACE.
-- Picking closes the popup with that same cancel, before or after RollOnLoot returns, so a roll you
-- picked keeps waiting; the wait is the roll's own time, as Need's animation empties the popup's bar.
-- Only the master looter sees the rolls, so anyone else gets no result row at all. Frames here are
-- stubs: this does not emulate the game's renderer, chat or roll timing.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local methods = {}
local frameMeta = { __index = function(_, k)
    local m = methods[k]
    if m then return m end
    if type(k) == "string" and k:find("^[A-Z]") then return methods.Nothing end
end }
local frames = {}
local function New(kind, parent)
    local f = setmetatable({ kind = kind, parent = parent, scripts = {}, hooks = {}, events = {},
        shown = true, enabled = true, w = 0, h = 0 }, frameMeta)
    frames[#frames + 1] = f
    return f
end
local function Fire(f, k, ...)
    if f.scripts[k] then f.scripts[k](f, ...) end
    for _, fn in ipairs(f.hooks[k] or {}) do fn(f, ...) end
end
function methods.Nothing() end
function methods:SetScript(k, v) self.scripts[k] = v end
function methods:HookScript(k, v)
    self.hooks[k] = self.hooks[k] or {}
    table.insert(self.hooks[k], v)
end
function methods:RegisterEvent(e) self.events[e] = true end
function methods:UnregisterAllEvents() self.events = {} end
function methods:Show() self.shown = true end
function methods:Hide()
    local was = self.shown
    self.shown = false
    if was then Fire(self, "OnHide") end
end
function methods:SetShown(on) if on then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:SetEnabled(on) self.enabled = on end
function methods:IsEnabled() return self.enabled end
function methods:IsMouseOver() return false end
function methods:GetParent() return self.parent end
function methods:GetFrameLevel() return 1 end
function methods:GetNumPoints() return 0 end
function methods:GetWidth() return self.w end
function methods:GetHeight() return self.h end
function methods:SetSize(w, h) self.w, self.h = w, h end
function methods:GetValue() return 0 end
function methods:SetText(t) self.text = t end
function methods:GetText() return self.text end
function methods:GetStringWidth() return 0 end
function methods:GetLineHeight() return 12 end
function methods:GetNormalTexture() return New("Texture", self) end
function methods:CreateTexture() return New("Texture", self) end
function methods:CreateFontString() return New("FontString", self) end
function methods:CreateAnimationGroup() return New("AnimationGroup", self) end
function methods:CreateAnimation() return New("Animation", self) end

local lines = {}
local tooltip = setmetatable({}, { __index = function() return methods.Nothing end })
function tooltip.IsOwned() return false end
function tooltip.GetOwner() return nil end
function tooltip.AddDoubleLine(_, left, right) lines[#lines + 1] = { left, tostring(right) } end
function tooltip.AddLine(_, text) lines[#lines + 1] = { text } end

local function Color(r, g, b)
    return { r = r, g = g, b = b, WrapTextInColorCode = function(_, text) return text end }
end

local settings = {
    enabled = true, lootRollBars = true, lootRollBarsWidth = 320, lootRollBarsHeight = 44,
    lootRollBarsSpacing = 6, lootRollBarsGrowth = "up", lootRollBarsButtonSize = 28, lootRollBarsFont = "",
    lootRollBarsFontSize = 13, lootRollBarsOutline = "OUTLINE", lootRollBarsTexture = "",
    lootRollBarsBarHeight = 8, lootRollBarsBarColor = "quality", lootRollBarsNamePos = "above",
    lootRollBarsTimePos = "right", lootRollBarsTimeSize = 11, lootRollBarsSmallSize = 10, lootRollBarsBis = true,
    lootRollBarsBisGlow = "flash", lootRollBarsBisGlowTime = "1", lootRollBarsItemLevel = true,
    lootRollBarsCounts = true, lootRollBarsWho = true, lootRollBarsPos = false,
    lootRollBarsBgColor = { r = 0, g = 0, b = 0 }, lootRollBarsBgAlpha = 0.92, lootRollBarsBorder = true,
    lootRollBarsBorderColor = "black", lootRollBarsBarBorder = true, lootRollBarsIlvlPos = "bottomright",
    lootRollBarsIlvlX = 0, lootRollBarsIlvlY = 0, lootRollBarsNameX = 0, lootRollBarsNameY = 0,
    lootRollBarsTimeX = 0, lootRollBarsTimeY = 0, lootRollBarsWinner = true, lootRollBarsWinnerSide = "right",
    lootRollBarsWinnerTime = 10, lootRollBarsIconSize = 36, lootRollBarsFinished = "end",
    lootRollBarsEuiOff = true, lootRollBarsEuiWas = false, lootRollBarsIconX = 0, lootRollBarsIconY = 0,
    lootRollBarsIconBorder = "quality", lootRollBarsNameColor = "quality",
    lootRollBarsNameRGB = { r = 1, g = 1, b = 1 }, lootRollBarsBarBg = "bar",
    lootRollBarsBarBgColor = { r = 0, g = 0, b = 0 }, lootRollBarsBarBgAlpha = 0.25, lootRollBarsBoe = true,
    lootRollBarsBoePos = "buttons", lootRollBarsBoeX = 0, lootRollBarsBoeY = 0,
}
local S = {}
function S.Get(key) return settings[key] end
function S.Set(key, value) settings[key] = value end

local border = function(parent)
    local b = New("Border", parent)
    b._frame = New("Frame", parent)
    return b
end
local ns = {
    QoLSettings = S, THEME = { muted = Color(0.5, 0.5, 0.5), line = Color(0, 0, 0), accent = Color(1, 1, 1) },
    UI = { TexturePath = function(_, fallback) return fallback end, AttachMover = function() return New("Mover") end },
    Shared = { Parts = { HudFont = function() end }, Style = { STAR = "star" },
        Items = { IDFrom = function(v) return tonumber(tostring(v):match("item:(%d+)")) or 1 end, OnLoaded = function() end } },
    L = function(key) return key end, Border = border, PixelInset = function() end, OnApply = function() end,
    Print = function() end, ConfirmReload = function() end, ShowUnlockMode = function() end,
    HideUnlockMode = function() end,
}

local LINK = "|Hitem:12640|h[Lionheart Helm]|h"
local STATE = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local drop
local timers, soon = {}, {}
local cancelsInPick
-- You are the master looter unless a check says otherwise.
local loot = { method = 2, party = 0 }

local env = setmetatable({}, { __index = _G })
env._G = env
local function Hook(a, b, c)
    local tbl, name, fn = a, b, c
    if type(a) == "string" then tbl, name, fn = env, a, b end
    local old = tbl[name]
    tbl[name] = function(...)
        old(...)
        fn(...)
    end
end
for k, v in pairs({
    NaowhForever = ns,
    Enum = { EncounterLootDropRollState = STATE, ItemBind = { OnEquip = 2 }, ItemQuality = { Common = 1 },
        LootMethod = { Masterlooter = 2, Group = 3 } },
    C_PartyInfo = { GetLootMethod = function() return loot.method, loot.party, loot.raid end },
    UnitIsUnit = function(a, b) return a == b or (a == loot.me and b == "player") end,
    NEED = "Need", GREED = "Greed", TRANSMOGRIFICATION = "Transmog", PASS = "Pass",
    CreateAtlasMarkup = function(atlas) return "|A:" .. atlas .. "|a" end,
    CreateFrame = function(kind, _, parent) return New(kind, parent) end,
    hooksecurefunc = Hook,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    issecretvalue = function() return false end,
    GameTooltip = tooltip, GameTooltip_SetTitle = function(_, text) lines[#lines + 1] = { text } end,
    GameTooltip_Hide = function() end,
    RAID_CLASS_COLORS = setmetatable({}, { __index = function() return Color(1, 1, 1) end }),
    HIGHLIGHT_FONT_COLOR = Color(1, 1, 1), RED_FONT_COLOR = Color(1, 0, 0),
    ITEM_QUALITY_COLORS = setmetatable({}, { __index = function() return Color(1, 1, 1) end }),
    InputUtil = { IsGamepadUIEnabled = function() return false end },
    C_AddOns = { IsAddOnLoaded = function() return false end },
    C_Item = { IsEquippableItem = function() return false end, GetItemInfo = function() end,
        GetItemNameByID = function() end, GetItemIconByID = function() end },
    Item = { CreateFromItemLink = function() return { ContinueOnItemLoad = function() end } end },
    C_LootHistory = { GetAllEncounterInfos = function() return {} end,
        GetSortedInfoForDrop = function() return drop end },
    C_Timer = { After = function(_, fn) soon[#soon + 1] = fn end, NewTimer = function(seconds, fn)
        local t = { seconds = seconds, cancelled = false, fn = fn }
        t.Cancel = function() t.cancelled = true end
        timers[#timers + 1] = t
        return t
    end },
    LOOT_ITEM = "%s receives loot: %s.", LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d.",
    LOOT_ITEM_SELF = "You receive loot: %s.", LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d.",
    UnitName = function() return "Glyalith" end,
    GetLootRollItemInfo = function() return "icon", "Lionheart Helm", 1, 4, true, true, true end,
    GetLootRollItemLink = function() return LINK end,
    GetTime = function() return 1000 end, GetLootRollTimeLeft = function() return 170 * 1000 end,
    RollOnLoot = function(rollID) if cancelsInPick then cancelsInPick(rollID) end end,
    LibStub = function() return { PixelGlow_Stop = function() end, PixelGlow_Start = function() end } end,
    GroupLootFrame_SetupItemDisplay = function() end, GroupLootContainer_Update = function() end,
}) do env[k] = v end
env.UIParent = New("Frame")
env.GroupLootContainer = New("Frame")
env.GroupLootContainer.maxIndex, env.GroupLootContainer.rollFrames = 0, {}

local chunk = assert(loadfile("NaowhForever_QoL/Loot/RollBars.lua"))
setfenv(chunk, env)
chunk()
local RollBars = ns.RollBars

for i = 1, 4 do
    local f = RollBars.NewSample(env.UIParent)
    f.shown = i == 1
    env["GroupLootFrame" .. i] = f
end
local live = env.GroupLootFrame1
live.rollID = 7

for _, f in ipairs(frames) do
    if f.events.PLAYER_LOGIN then f.scripts.OnEvent(f, "PLAYER_LOGIN") end
end
local events
for _, f in ipairs(frames) do
    if f.events.LOOT_HISTORY_UPDATE_DROP then events = f end
end
check("Roll Bars listens for loot and cancelled rolls while on", events and events.events.CHAT_MSG_LOOT
    and events.events.CANCEL_LOOT_ROLL)


local COLORED = "|cffa335ee" .. LINK .. "|r"
local function Pending(winner)
    drop = { itemHyperlink = LINK, allPassed = false,
        winner = winner and { playerName = "Maela", playerClass = "PALADIN", roll = 87 } or nil,
        rollInfos = { { playerName = "Glyalith", playerClass = "WARRIOR", state = STATE.Greed, roll = 33 } } }
end
local function NextFrame()
    local due = soon
    soon = {}
    for _, fn in ipairs(due) do fn() end
end
local function Send(event, ...)
    events.scripts.OnEvent(events, event, ...)
    NextFrame()
end
local function Result()
    for _, f in ipairs(frames) do
        if f.result and f:IsShown() then return f end
    end
end
local function Flush()
    for _, t in ipairs(timers) do
        if not t.cancelled then
            t.cancelled = true
            t.fn()
        end
    end
end
local function Pick()
    Flush()
    live:Show()
    live.rollID = live.rollID + 1
    env.GroupLootFrame_SetupItemDisplay(live)
    Pending(false)
    Send("LOOT_HISTORY_UPDATE_DROP", 1, 2)
    env.RollOnLoot(live.rollID, 2)
    NextFrame()
    if live:IsShown() then
        live:Hide()
        Send("CANCEL_LOOT_ROLL", live.rollID)
    end
    return Result()
end
local function Won(r)
    for _, f in ipairs(frames) do
        local up = f.parent
        while up and up ~= r do up = up.parent end
        if up and f.kind == "FontString" and type(f.text) == "string" and (f.text:find("^Given") or f.text:find("^Won")) then
            return f.text
        end
    end
end
local function Last() return timers[#timers] end

local r = Pick()
check("picking Greed leaves a result row waiting on the roll's timer, though the pick cancels the popup",
    r and Last().seconds == 175)
Send("CHAT_MSG_LOOT", "Maela receives loot: " .. COLORED .. ".")
check("the master looter handing it out finishes the row", Won(r) == "Given to Maela" and Last().seconds == 10)

r = Pick()
Send("CHAT_MSG_LOOT", "Thorne receives loot: |cffa335ee|Hitem:2589|h[Linen Cloth]|h|rx2.")
check("another item leaves the row waiting", not Won(r))
Send("CHAT_MSG_LOOT", "You receive loot: " .. COLORED .. ".")
check("handed to you: your name", Won(r) == "Given to Glyalith")

r = Pick()
Pending(true)
Send("CHAT_MSG_LOOT", "Maela receives loot: " .. COLORED .. ".")
check("a real roll keeps the history's winner and roll", Won(r) == "Won by Maela (87)")

r = Pick()
Send("CHAT_MSG_LOOT", "Maela receives loot: " .. COLORED .. ".")
Pending(true)
Send("LOOT_HISTORY_UPDATE_DROP", 1, 2)
check("the history naming its winner after the loot line still shows the roll", Won(r) == "Won by Maela (87)")

r = Pick()
Send("CANCEL_LOOT_ROLL", 3)
check("another roll cancelled changes nothing", Last().seconds == 175)
Send("CANCEL_LOOT_ROLL", live.rollID)
check("your own roll cancelled again: the row still waits on the timer", r and Last().seconds == 175)

cancelsInPick = function(rollID)
    events.scripts.OnEvent(events, "CANCEL_LOOT_ROLL", rollID)
    live:Hide()
end
check("the cancel firing inside the pick, before the hook on it: the row waits on the timer",
    Pick() and Last().seconds == 175)
cancelsInPick = function(rollID)
    live:Hide()
    events.scripts.OnEvent(events, "CANCEL_LOOT_ROLL", rollID)
end
check("the same with Blizzard hiding the popup first", Pick() and Last().seconds == 175)
cancelsInPick = nil

Flush()
live:Show()
live.rollID = live.rollID + 1
env.RollOnLoot(live.rollID, 2)
env.GroupLootFrame_SetupItemDisplay(live)
live:Hide()
Send("CANCEL_LOOT_ROLL", live.rollID)
check("picked by another addon before the popup opened: the row waits on the timer",
    Result() and Last().seconds == 175)

Flush()
live:Show()
live.rollID = live.rollID + 1
env.GroupLootFrame_SetupItemDisplay(live)
events.scripts.OnEvent(events, "CANCEL_LOOT_ROLL", live.rollID)
live:Hide()
r = Result()
check("handed out before you picked: Blizzard hides the popup after our handler", r and Last().seconds == 175)
NextFrame()
check("the next frame's look cuts it to GRACE", Last().seconds == 5)

loot.party = 1
check("someone else's Master Loot: no result row after you pick, you never see the rolls", Pick() == nil)
loot.party = nil
check("in a raid, without the looter in your party, the same", Pick() == nil)
loot.raid, loot.me = 12, "raid12"
check("in a raid and you are the master looter: the row stays", Pick() ~= nil)
loot.method, loot.raid, loot.me = 3, nil, nil
check("Group Loot: the row stays", Pick() ~= nil)

print(("test-roll-bars-master-loot: %d checks passed"):format(checks))
