-- Run with Lua 5.1 from the repository root: Upgrade Marks on quest rewards (NaowhForever_BiS/StatWeights/UI/Marks.lua).
-- The game sets each reward button's quality before filling it in and again once its item data loads, after it is
-- shown. The coin goes on the choice that sells for most, among two or more, drawn with the game's coin-gold atlas:
-- Forever has no coin-gold-20x20, so the badge showed only its dark backing.
local Load = dofile("Tools/regression/load_files.lua")

local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Noop() end
local hooks = {}
local settings = { upgradeMarks = false }
local listeners = {}
local S = { Get = function(k) return settings[k] end, OnChange = function(fn) listeners[#listeners + 1] = fn end }
local applies = {}

local made = {}
local function Region()
    return { SetShown = function(self, on) self.shown = on end, SetText = Noop, SetTextColor = Noop,
        SetSize = Noop, SetFont = Noop, ClearAllPoints = Noop, SetPoint = Noop }
end
local Parts = {
    ItemMarks = function(owner)
        local set = { level = Region(), shade = Region(), up = Region(), ClearAllPoints = Noop, SetAllPoints = Noop,
            Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end }
        made[owner] = set
        return set
    end,
    ItemBadge = function(_, _, atlas) local badge = Region(); badge.atlas = atlas; return badge end,
    PaintItemMarks = Noop,
}

local ns = {
    StatWeights = { Settings = S },
    Shared = { Parts = Parts, Items = { SlotsFor = function() return nil end },
        Style = { UPGRADE_RGB = { r = 0, g = 1, b = 0 } } },
    OnApply = function(fn) applies[#applies + 1] = fn end,
    GamepadStandDown = function() return false end,
}

local ROD, BOOTS = 2950, 2949
local prices = { ["link:" .. ROD] = 3476, ["link:" .. BOOTS] = 1200 }
local rewardsFrame = { RewardButtons = {} }
local env = setmetatable({
    NaowhForever = ns,
    GetTime = function() return 1 end,
    C_Item = {
        GetItemInfo = function(link) return "Item", link, 2, 1, 1, "", "", 1, "", 1, prices[link] end,
        GetItemInfoInstant = function(link) return tonumber(tostring(link):match("%d+")) end,
    },
    C_AddOns = { IsAddOnLoaded = function() return false end },
    CreateFrame = function() return { RegisterEvent = Noop, UnregisterAllEvents = Noop, SetScript = Noop } end,
    hooksecurefunc = function(target, name, fn)
        if type(target) == "string" then hooks[target] = name else hooks[name] = fn end
    end,
    QuestInfoFrame = { rewardsFrame = rewardsFrame },
    GetQuestItemLink = function(kind, index)
        local button = rewardsFrame.RewardButtons[index]
        return button and button.item and ("link:" .. button.item) or nil
    end,
}, { __index = _G })
env._G = env

Load({ "NaowhForever_BiS/StatWeights/UI/Marks.lua" }, env)

local function Button(index)
    local button = { index = index, Icon = { GetHeight = function() return 37 end } }
    function button.IsShown(self) return self.shown == true end
    function button.GetID(self) return self.id end
    function button.GetParent() return rewardsFrame end
    rewardsFrame.RewardButtons[index] = button
    return button
end

-- What QuestInfo_ShowRewards does: a button's quality is set before it is filled in and shown, then again from its
-- item-load callback, which runs at once for an item already loaded.
local function FirstOpen(items)
    for i = 1, #rewardsFrame.RewardButtons do rewardsFrame.RewardButtons[i].shown = false end
    for i, item in ipairs(items) do
        local button = rewardsFrame.RewardButtons[i] or Button(i)
        if hooks.SetItemButtonQuality then hooks.SetItemButtonQuality(button) end
        button.item, button.objectType, button.type, button.id, button.shown = item, "item", "choice", i, true
        if hooks.SetItemButtonQuality then hooks.SetItemButtonQuality(button) end
    end
end

local function Coin(index)
    local set = made[rewardsFrame.RewardButtons[index]]
    return set ~= nil and set.shown == true and set.coin.shown == true
end

for _, fn in ipairs(applies) do fn() end
check("off by its switch, it hooks nothing", next(hooks) == nil)

settings.upgradeMarks = true
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("switching it on hooks the quest reward painters",
    hooks.QuestInfo_ShowRewards ~= nil and hooks.SetItemButtonQuality ~= nil)

FirstOpen({ ROD, BOOTS })
check("on first open the coin goes on the choice that sells for most", Coin(1))
check("and not on the other one", not Coin(2))
check("drawn with the coin-gold atlas the game's money frames use",
    made[rewardsFrame.RewardButtons[1]].coin.atlas == "coin-gold")

FirstOpen({ BOOTS, ROD })
check("the next quest moves the coin to its own best seller", Coin(2) and not Coin(1))

FirstOpen({ ROD })
check("a single choice gets no coin", not Coin(1))

FirstOpen({ ROD, BOOTS })
settings.upgradeMarks = false
for _, fn in ipairs(listeners) do fn("upgradeMarks") end
check("switching it off hides the coin", not Coin(1))

print(("test-upgrade-marks-quest: %d checks passed"):format(checks))
