-- Run with Lua 5.1 from the repository root: hovering a Roll Bars button lists who picked it with
-- their roll once the game has one, highest first and main spec before off spec, the winner
-- marked; names still without a roll keep a blank or "off spec". The same list shows on the
-- result row left after the popup closes, and on the preview's samples. Frames here are stubs:
-- this does not emulate the game's renderer, tooltips or roll timing.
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
function methods:EnableMouse(on) self.mouse = on end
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
        Items = { IDFrom = function() return 1 end, OnLoaded = function() end } },
    L = function(key) return key end, Border = border, PixelInset = function() end, OnApply = function() end,
    Print = function() end, ConfirmReload = function() end, ShowUnlockMode = function() end,
    HideUnlockMode = function() end,
}

local LINK = "|Hitem:12640|h[Lionheart Helm]|h"
local STATE = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
local drop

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
    C_PartyInfo = { GetLootMethod = function() return 3 end },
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
    C_Timer = { After = function(_, fn) fn() end, NewTimer = function() return { Cancel = function() end } end },
    GetLootRollItemInfo = function() return "icon", "Lionheart Helm", 1, 4, true, true, true end,
    GetLootRollItemLink = function() return LINK end,
    GetTime = function() return 0 end, GetLootRollTimeLeft = function() return 0 end,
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
check("Roll Bars listens for loot history while on", events)
check("the moved rolls leave Blizzard's container click-through", env.GroupLootContainer.mouse == false)

local function Roll(name, state, roll, winner)
    return { playerName = name, playerClass = "WARRIOR", state = state, roll = roll, isWinner = winner or false }
end
local function Update(winner)
    drop = { itemHyperlink = LINK, winner = winner and { playerName = "Maela", playerClass = "PALADIN", roll = 87 } or nil,
        allPassed = false, rollInfos = {
            Roll("Kerrin", STATE.NeedOffSpec, 95),
            Roll("Brask", STATE.Greed, 41),
            Roll("Aren", STATE.NeedMainSpec),
            Roll("Thorne", STATE.NeedMainSpec, 12),
            Roll("Maela", STATE.NeedMainSpec, 87, winner),
        } }
    events.scripts.OnEvent(events, "LOOT_HISTORY_UPDATE_DROP", 1, 2)
end
local function Hover(f, key)
    for i = #lines, 1, -1 do lines[i] = nil end
    Fire(f.LootButtonContainer[key], "OnEnter")
    return lines
end
local MARK = "|A:lootroll-icon-checkmark|a "
local function Shows(got, want)
    if #got ~= #want + 1 then return false end
    for i, row in ipairs(want) do
        if got[i + 1][1] ~= row[1] or got[i + 1][2] ~= row[2] then return false end
    end
    return true
end

Update(false)
check("mid-roll: main spec highest first, no roll yet after them, off spec last, nobody marked",
    Shows(Hover(live, "NeedButton"), { { "Maela", "87" }, { "Thorne", "12" }, { "Aren", "" },
        { "Kerrin", "off spec 95" } }))
check("mid-roll: Greed lists its roll", Shows(Hover(live, "GreedButton"), { { "Brask", "41" } }))

Update(true)
check("settled: the winner is marked",
    Shows(Hover(live, "NeedButton"), { { "Maela", MARK .. "87" }, { "Thorne", "12" }, { "Aren", "" },
        { "Kerrin", "off spec 95" } }))

live:Hide()
local result
for _, f in ipairs(frames) do
    if f.result then result = f end
end
check("the closed popup leaves a result row", result and result:IsShown())
check("the result row lists the same rolls",
    Shows(Hover(result, "NeedButton"), { { "Maela", MARK .. "87" }, { "Thorne", "12" }, { "Aren", "" },
        { "Kerrin", "off spec 95" } }))

settings.lootRollBarsWho = false
check("nothing listed with Who Rolled off", #Hover(result, "NeedButton") == 0)

local sample = RollBars.Samples()[3].who.GreedButton
check("the preview's winner carries a roll and the mark", sample[1].roll == 87 and sample[1].winner == true)

S.Set("lootRollBars", false)
check("turning Roll Bars off gives the container its clicks back", env.GroupLootContainer.mouse == true)

print(("test-roll-bars-hover: %d checks passed"):format(checks))
