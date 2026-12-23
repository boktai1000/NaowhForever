-- Run with Lua 5.1 from the repository root: the bag window (NaowhForever_Bags/UI/Window.lua) and a button for
-- every slot (NaowhForever_Bags/View/Grid.lua) are ready before a fight. The game blocks item use on a button an
-- addon made in combat until a reload, so bags first opened in a fight must find every button already made.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end
local function noop() end

local BACKPACK, FIRST_BAG, REAGENT, KEYRING = 0, 1, 5, -2
local sizes = { [BACKPACK] = 20, [FIRST_BAG] = 16, [REAGENT] = 14, [KEYRING] = 4 }
local settings = { categories = false, reagentSection = true, keyringSection = true, columns = 10, scale = 1,
    barMode = "always", font = "", goldSize = 12, slotSize = 37, spacing = 4 }
local fighting = false
local frames, timers, made = {}, {}, {}
local B

local function Region()
    local r = setmetatable({ scripts = {}, events = {}, shown = true },
        { __index = function(_, key) return key:find("^%u") and noop or nil end })
    function r:SetScript(name, fn) self.scripts[name] = fn end
    r.HookScript = r.SetScript
    function r:RegisterEvent(event) self.events[event] = true end
    function r:UnregisterAllEvents() self.events = {} end
    function r:Show()
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function r:Hide()
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function r:SetShown(on) self.shown = on == true end
    function r:IsShown() return self.shown end
    function r:GetStringWidth() return 10 end
    return r
end
local function With(...)
    local r = Region()
    for _, key in ipairs({ ... }) do r[key] = Region() end
    return r
end
local function Window()
    local w = With("backdrop", "title", "subtitle", "resizeGrip")
    w.shown = false
    return w
end
local function Labelled() return With("label") end
local function Note() return With("text") end
local function NewButton(_, bag, slot)
    local button = Region()
    button.bag, button.slot, button.blocked = bag, slot, fighting
    made[#made + 1] = button
    return button
end

local function DrawBags(v, bags)
    for _, bag in ipairs(bags) do
        B.Grid.Holder(v.content, bag)
        for slot = 1, B.Grid.Size(bag) do B.Grid.Slot(bag, slot):Show() end
    end
    return 100
end
local function DrawByBag(v, bags, _, _, _, tail)
    DrawBags(v, bags)
    if tail then DrawBags(v, tail) end
    return 100
end

B = { C = setmetatable({ BAGS = { BACKPACK, FIRST_BAG }, REAGENT_BAG = REAGENT, KEYRING = KEYRING },
        { __index = function() return 1 end }),
    Settings = { Get = function(key) return settings[key] end, OnChange = noop },
    Button = { New = NewButton }, Sorter = { Blocked = noop }, Lock = { OnChange = noop },
    Themes = { Paint = noop, OnChange = noop },
    Layout = { New = function(content) return { content = content } end, Reset = noop, Dim = noop, Forget = noop,
        Done = noop, Placed = function() return {} end, Section = function() return 0 end,
        Plain = DrawBags, ByBag = DrawByBag },
    BagBar = { New = Region, Arrow = Labelled, AlignTitle = noop, Set = noop, Paint = noop, Width = function() return 100 end },
    Mover = { Where = noop }, Takeover = {}, Sections = { Any = noop } }
local ns = { Bags = B, L = function(text) return text end, Button = Labelled, Border = noop,
    UIScale = function() return 1 end,
    Shared = { Style = setmetatable({}, { __index = function() return 1 end }), Bags = { AddOwn = noop, OwnUpdated = noop },
        Parts = setmetatable({ Window = Window, TitleBar = Region, FooterBrand = Region, FooterNote = Note, SearchBox = Region,
            Backdrop = Region, Coins = tostring }, { __index = function() return noop end }) } }
local env = setmetatable({
    NaowhForever = ns, wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function()
        local f = Region()
        frames[#frames + 1] = f
        return f
    end,
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }, GetMoney = function() return 0 end,
    InCombatLockdown = function() return fighting end, C_NewItems = { IsNewItem = noop },
    C_Container = { GetContainerNumSlots = function(bag) return sizes[bag] or 0 end,
        GetContainerNumFreeSlots = function() return 0 end },
}, { __index = _G })
env._G = env
for _, path in ipairs({ "NaowhForever_Bags/View/Grid.lua", "NaowhForever_Bags/UI/Window.lua" }) do
    setfenv(assert(loadfile(path)), env)()
end

local function Fire(event)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end
    end
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Slots()
    local total = 0
    for _, size in pairs(sizes) do total = total + size end
    return total
end
local function Blocked()
    local count = 0
    for _, button in ipairs(made) do if button.blocked then count = count + 1 end end
    return count
end

B.Window.Apply(false)
check("off, nothing is made or listened for", #frames == 0 and #made == 0)

B.Window.Apply(true)
check("on, every slot has its button at login", #made == Slots())
check("and the window stays closed", not B.Window.IsShown())
local anyShown = false
for _, button in ipairs(made) do anyShown = anyShown or button:IsShown() end
check("with its buttons hidden until they are placed", not anyShown)

fighting = true
B.Window.Open()
check("first opened in a fight, no button is made", B.Window.IsShown() and #made == Slots())
check("so every item can be used", Blocked() == 0)
B.Window.Close()
fighting = false

sizes[FIRST_BAG] = 18
Fire("BAG_UPDATE_DELAYED")
check("a bigger bag gets its buttons with the bags closed", #made == Slots())

fighting = true
sizes[FIRST_BAG] = 20
Fire("BAG_UPDATE_DELAYED")
check("one equipped in a fight waits", #made == Slots() - 2)
fighting = false
Fire("PLAYER_REGEN_ENABLED")
check("and has them when the fight ends", #made == Slots() and Blocked() == 0)

settings.reagentSection = false
local reagents = B.Grid.Holder({}, REAGENT)
B.Window.Open()
Fire("BAG_UPDATE_DELAYED")
check("a bag the window leaves out stays hidden", not reagents:IsShown())

B.Window.Apply(false)
sizes[FIRST_BAG] = 24
B.Window.Close()
Fire("BAG_UPDATE_DELAYED")
check("turned off, it stops listening", #made == Slots() - 4)

print(("test-bags-combat-open: %d checks passed"):format(checks))
