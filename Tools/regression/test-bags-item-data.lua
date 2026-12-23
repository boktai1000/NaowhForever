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

local bars, search, brand, changed = {}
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
    function r:SetText(text) self.value = text end
    function r:SetSize(w, h) self.w, self.h = w, h end
    function r:SetPoint(point, relative) self.point, self.relative = point, relative end
    function r:GetStringWidth() return self.value and #self.value * 10 or 10 end
    function r:SetWidth(w) self.w = w end
    return r
end

local frames, timers, draws, money = {}, {}, 0, 0
local B
local Layout = { New = Region, Reset = noop, Dim = noop, Forget = noop, DimAll = noop, Placed = function() return {} end,
    Categories = function() for slot = 1, #SLOTS do B.Items.Facts(BAG, slot) end return 100 end,
    Done = function() draws = draws + 1 end }
B = { C = setmetatable({ BAGS = { 0, 1 }, BAG_PAD = 8, REAGENT_BAG = 5, KEYRING = -2, TOOLS = {} }, { __index = function() return 1 end }),
    Settings = { Get = function(key) return settings[key] end, OnChange = function(fn) changed = fn end },
    Grid = { Size = function(bag) return bag == BAG and #SLOTS or 0 end, Width = function() return 300 end, Hide = noop },
    Button = {}, Layout = Layout, Sorter = {}, Lock = { OnChange = noop, Is = noop }, Themes = { Paint = noop },
    BagBar = { New = function()
        local bar = Region()
        bars[#bars + 1] = bar
        return bar
    end, Set = function(bar, bags) bar.bags = bags end, Paint = noop, Width = function() return 100 end },
    Mover = { Where = noop }, Takeover = {}, Sections = { Any = function() return false end } }
local function Labelled()
    local b = Region()
    b.label = Region()
    return b
end
B.BagBar.AlignTitle = noop
B.BagBar.Arrow = function(_, _, click)
    local arrow = Labelled()
    arrow:SetScript("OnClick", click)
    return arrow
end
local function Window()
    local w = Region()
    w.resizeGrip = Region()
    w.backdrop, w.title, w.subtitle, w.logo = Region(), Region(), Region(), Region()
    return w
end
local function Note()
    local n = Region()
    n.text = Region()
    return n
end
local ns = { Bags = B, L = function(text) return text end, Button = Labelled, Border = noop, Font = Region,
    UIScale = function() return 1 end,
    Shared = { Style = setmetatable({}, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Parts = setmetatable({ Window = Window, TitleBar = Region, FooterNote = Note,
            FooterBrand = function() brand = Region() return brand end,
            SearchBox = function() search = Region() return search end,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local env = setmetatable({
    NaowhForever = ns, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local f = Region()
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }, GetMoney = function() return money end,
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

local window = B.Window.Frame()
local height = window.h
local summary, slots = bars[1], bars[2]
local arrow = slots.relative
check("gold starts at bottom right without free space", window.note.point == "BOTTOMRIGHT" and window.note.text.value == "0")
check("the summary is beside the bag slots", summary.bags[1] == B.C.BAG_TOGGLE and summary.free() == 0)
check("expanded slots shorten search", slots.shown and search.relative == slots)
arrow.scripts.OnClick()
check("the arrow collapses the bags and widens search", not slots.shown and search.relative == arrow)
settings.goldPosition = "header"
changed("goldPosition")
NextFrame()
check("the resize grip stays in the corner", window.resizeGrip.w == 8 and window.resizeGrip.relative == nil)
check("header gold removes the footer", not brand.shown and window.h < height and window.note.point == "RIGHT")
money, draws = 123456, 0
for _, f in ipairs(frames) do
    if f.events.PLAYER_MONEY then f.scripts.OnEvent(f, "PLAYER_MONEY") end
end
check("a wider balance updates without repainting the grid", window.note.text.value == "123456" and draws == 0)
settings.goldPosition, settings.barMode = "bottom", "hover"
changed("barMode")
NextFrame()
check("bottom gold restores the footer", brand.shown and window.h == height)
summary.enter()
check("hover shows all bags", slots.shown)
slots.leave()
slots.leave()
check("hover transitions queue a single collapse", #timers == 1)
NextFrame()
check("leaving collapses them", not slots.shown)
settings.barMode = "hidden"
B.Window.Relayout()
NextFrame()
summary.enter()
check("collapsed waits for a click", not slots.shown)
arrow.scripts.OnClick()
check("arrow opens the collapsed row", slots.shown)

settings.barMode = "hover"
B.Window.Relayout()
NextFrame()
check("profile changes restore the new mode", not slots.shown)
print(("test-bags-item-data: %d checks passed"):format(checks))
