-- Run with Lua 5.1 from the repository root: the open bag window (NaowhForever_Bags/UI/Window.lua) redraws for late
-- item data only when it is for an item in your bags that was drawn without it (Items.Waiting in
-- NaowhForever_Bags/Rules/Items.lua). The game sends that event for every item any window or addon asks about.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local CACHED, UNCACHED, ELSEWHERE = 100, 200, 300
local BAG, SLOTS = 0, { CACHED, UNCACHED }
local names = { [CACHED] = "Linen Cloth" }
local settings = { categories = true, columns = 10, scale = 1, barMode = "always", font = "", goldSize = 12 }

local function Region()
    local r = setmetatable({ scripts = {}, events = {}, shown = false },
        { __index = function(_, key) return key:find("^%u") and noop or nil end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    r.HookScript = r.SetScript
    function r:RegisterEvent(event) self.events[event] = true end
    function r:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function r:Hide() self.shown = false end
    function r:SetShown(on) self.shown = on == true end
    function r:IsShown() return self.shown end
    function r:GetStringWidth() return 10 end
    return r
end

local frames, timers, draws = {}, {}, 0
local B
local Layout = { New = Region, Reset = noop, Dim = noop, Forget = noop, DimAll = noop, Placed = function() return {} end,
    Categories = function() for slot = 1, #SLOTS do B.Items.Facts(BAG, slot) end return 100 end,
    Done = function() draws = draws + 1 end }
B = { C = setmetatable({ BAGS = { 0, 1 }, REAGENT_BAG = 5, KEYRING = -2, TOOLS = {} }, { __index = function() return 1 end }),
    Settings = { Get = function(key) return settings[key] end, OnChange = noop },
    Grid = { Size = function(bag) return bag == BAG and #SLOTS or 0 end, Width = function() return 300 end, Hide = noop },
    Button = {}, Layout = Layout, Sorter = {}, Lock = { OnChange = noop, Is = noop }, Themes = { Paint = noop },
    BagBar = { New = Region, Set = noop, Paint = noop, Width = function() return 100 end },
    Mover = { Where = noop }, Takeover = {}, Sections = { Any = function() return false end } }
local function Labelled()
    local b = Region()
    b.label = Region()
    return b
end
local function Window()
    local w = Region()
    w.backdrop, w.title, w.subtitle = Region(), Region(), Region()
    return w
end
local function Note()
    local n = Region()
    n.text = Region()
    return n
end
local ns = { Bags = B, L = function(text) return text end, Button = Labelled, Border = noop,
    UIScale = function() return 1 end,
    Shared = { Style = setmetatable({}, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Parts = setmetatable({ Window = Window, TitleBar = Region, FooterNote = Note, SearchBox = Region,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local env = setmetatable({
    NaowhForever = ns, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local f = Region()
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }, GetMoney = function() return 0 end,
    Enum = { ItemQuality = { Poor = 0 }, ItemClass = { Weapon = 2, Armor = 4, Questitem = 12 } },
    C_Container = { GetContainerNumFreeSlots = function() return 0 end, GetContainerItemQuestInfo = noop,
        GetContainerItemInfo = function(_, slot)
            local id = SLOTS[slot]
            return id and { itemID = id, hyperlink = "item:" .. id, stackCount = 1, quality = 1 }
        end },
    C_Item = { GetItemInfoInstant = function(id) return id, "Trade Goods", "Cloth", "", 1, 7, 5 end,
        GetItemInfo = function(link) return names[tonumber(link:match("%d+"))] end, GetDetailedItemLevelInfo = noop },
    C_NewItems = { IsNewItem = function() return false end }, C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end },
}, { __index = _G })
env._G = env
for _, path in ipairs({ "NaowhForever_Bags/Rules/Items.lua", "NaowhForever_Bags/UI/Window.lua" }) do
    setfenv(assert(loadfile(path)), env)()
end

local function NextFrame()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Drawn(id, success)
    local events
    for _, f in ipairs(frames) do if f.events.GET_ITEM_INFO_RECEIVED then events = f end end
    draws = 0
    events.scripts.OnEvent(events, "GET_ITEM_INFO_RECEIVED", id, success)
    NextFrame()
    return draws
end

B.Window.Open()
NextFrame()
check("the window is open and drawn by category", B.Window.IsShown() and draws > 0)
check("one item came without its data", B.Items.Facts(BAG, 1).complete and not B.Items.Facts(BAG, 2).complete)
check("an item another window asked for redraws nothing", Drawn(ELSEWHERE, true) == 0)
check("nor does a bag item already drawn with its data", Drawn(CACHED, true) == 0)
check("nor data the game could not get", Drawn(UNCACHED, false) == 0)
names[UNCACHED] = "Frostweave Cloth"
check("late data for a bag item redraws the window once", Drawn(UNCACHED, true) == 1)
check("and its facts are read again", B.Items.Facts(BAG, 2).name == "frostweave cloth")
check("after which it waits for nothing", not B.Items.Waiting(UNCACHED) and Drawn(UNCACHED, true) == 0)

print(("test-bags-item-data: %d checks passed"):format(checks))
