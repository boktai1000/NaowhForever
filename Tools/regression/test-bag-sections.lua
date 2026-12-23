-- Loads the Bags module's By Bag sections (NaowhForever_Bags/Rules/Sections.lua) with its categories, sorter and
-- layout against stubbed settings, fake bags and stub buttons, and checks: a By Bag pin never moves an item's By
-- Type category, and the reverse; the bag window's and the bank's sections and pins are separate; a pin beats every
-- rule, rules go in section order, no match means the main grid, and deleting a section drops its pins; a section
-- claims a matching item from the reagent bag, whose own rows no longer show it; Sort leaves an Ignore
-- Sort section's items where they are and sorts the rest, for the bags and the bank, and sorts a section with it
-- off; Undo restores around those slots; with no sections By Bag lays out as one grid, as before, in both windows;
-- a profile with the old bagSplits saved still loads; and the bank window follows a bag that changes size and ends a
-- sort in bag order.
-- Run from the repo root: lua Tools/regression/test-bag-sections.lua
local checks = 0
local function Check(label, ok) assert(ok, label); checks = checks + 1 end

local REAGENT_BAG, KEYRING = 5, -2
local BANK_1, BANK_2 = 6, 7
local ITEMS = {
    [118] = { name = "Minor Healing Potion", stack = 5, class = 0, quality = 1 },
    [858] = { name = "Lesser Healing Potion", stack = 5, class = 0, quality = 1 },
    [2447] = { name = "Peacebloom", stack = 20, class = 7, quality = 1, reagent = true },
    [2488] = { name = "Gladius", stack = 1, class = 2, quality = 2 },
    [4865] = { name = "Ruined Pelt", stack = 10, class = 15, quality = 0, reagent = true },
}
local bags = {}
local function Reset(sizes)
    for bag in pairs(bags) do bags[bag] = nil end
    for bag, size in pairs(sizes) do bags[bag] = { size = size } end
end
local function Put(bag, slot, id, count) bags[bag][slot] = id and { id = id, count = count or 1 } or nil end
local function At(bag, slot)
    local item = bags[bag] and bags[bag][slot]
    return item and item.id
end
local function Link(id) return "item:" .. id end
local function IdOf(link) return tonumber(link:match("item:(%d+)")) end

local cursor
local function Pickup(bag, slot)
    local here = bags[bag][slot]
    if not cursor then
        if here then cursor, bags[bag][slot] = { id = here.id, count = here.count, bag = bag, slot = slot }, nil end
        return
    end
    local held = cursor
    cursor = nil
    if here and here.id == held.id and here.count + held.count <= ITEMS[held.id].stack then
        here.count = here.count + held.count
        return
    end
    bags[bag][slot] = { id = held.id, count = held.count }
    if here then Put(held.bag, held.slot, here.id, here.count) end
end

-- Stub frames: any method (a capitalised key) is a no-op unless named here.
local Frame = {}
Frame.__index = function(_, key)
    if Frame[key] then return Frame[key] end
    if key:find("^%u") then return function() end end
end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown == true end
function Frame:SetPoint(_, relative, _, x, y) self.relative, self.x, self.y = relative, x, y end
function Frame:SetShown(v) self.shown = v end
function Frame:SetText(text) self.text = text end
function Frame:GetUnboundedStringWidth() return 0 end
local function NewFrame() return setmetatable({}, Frame) end

local values, listeners, account, charData = {}, {}, {}, {}
local ticker, frame
local ns = {
    L = function(s) return s end,
    AccountSettings = function() return account end,
    Print = function() end,
    THEME = { accent = { r = 0, g = 0, b = 1 } },
    Font = function() return NewFrame() end,
    UI = { ModuleSettings = function(_, defaults)
        local S = {}
        function S.Get(k) if values[k] == nil then return defaults[k] end return values[k] end
        function S.Raw(k) return values[k] end
        function S.DB() return values end
        function S.Set(k, v) values[k] = v for _, fn in ipairs(listeners) do fn(k, v) end end
        function S.OnChange(fn) listeners[#listeners + 1] = fn end
        return S
    end },
    FEATURES = { bags = { enabled = true } },
    Shared = { Bags = {}, Style = { SMALL_SIZE = 11 }, CharacterData = function() return charData end },
}
local env = setmetatable({
    _G = { NaowhForever = ns },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    bit = { band = function(a, b) return (a % (2 * b) >= b) and b or 0 end },
    C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and bags[bag].size or 0 end,
        GetContainerNumFreeSlots = function(bag)
            local free = 0
            for slot = 1, bags[bag] and bags[bag].size or 0 do
                if not bags[bag][slot] then free = free + 1 end
            end
            return free, 0
        end,
        GetContainerItemInfo = function(bag, slot)
            local item = bags[bag] and bags[bag][slot]
            return item and { itemID = item.id, hyperlink = Link(item.id), stackCount = item.count,
                quality = ITEMS[item.id].quality, itemName = ITEMS[item.id].name }
        end,
        PickupContainerItem = Pickup,
        SplitContainerItem = function() end,
        SortBags = function() end,
        SortBank = function() end,
    },
    C_Item = {
        GetItemInfo = function(link)
            local item = ITEMS[tonumber(link) or IdOf(link)]
            return item.name, link, item.quality, 1, 1, "", "", item.stack, "", 0, 1, 0, 0, 0, 0, nil, item.reagent == true
        end,
        GetItemInfoInstant = function(id) return id, "", "", "", 0, ITEMS[id].class, 0 end,
        GetItemFamily = function() return 0 end,
        GetDetailedItemLevelInfo = function() return 1 end,
    },
    C_Timer = { NewTicker = function(_, fn)
        ticker = { fn = fn, Cancel = function(self) self.cancelled = true end }
        return ticker
    end },
    CreateFrame = function()
        frame = NewFrame()
        function frame.SetScript(self, name, fn)
            if name == "OnEvent" then self.onEvent = fn end
            self.scripts = self.scripts or {}
            self.scripts[name] = fn
        end
        return frame
    end,
    InCombatLockdown = function() return false end,
    GetCursorInfo = function() if cursor then return "item", cursor.id end end,
    ClearCursor = function() cursor = nil end,
    geterrorhandler = function() return error end,
    GetTime = function() return 0 end,
    Enum = {
        BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = REAGENT_BAG,
            Keyring = KEYRING },
        ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Armor = 4, Reagent = 5, Projectile = 6,
            Tradegoods = 7, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13 },
    },
}, { __index = _G })
local function Load(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    chunk()
end

values.bagSplits = true
Load("Shared/Game/Search.lua")
Load("NaowhForever_Bags/Bags.lua")
Load("NaowhForever_Bags/Constants.lua")
Load("NaowhForever_Bags/Rules/Lock.lua")

-- Item facts and buttons as the game's would read them, from the fake bags.
local B = ns.Bags
B.Items = {}
function B.Items.Facts(bag, slot)
    local id = At(bag, slot)
    if not id then return nil end
    local item = ITEMS[id]
    return { id = id, name = item.name:lower(), classID = item.class, quality = item.quality, type = "" }
end
function B.Items.Fresh(f) return f end

Load("NaowhForever_Bags/Rules/Categories.lua")
Load("NaowhForever_Bags/Rules/Sections.lua")
Load("NaowhForever_Bags/Rules/Sorter.lua")
local Cat, Sec, Sorter = B.Categories, B.Sections, B.Sorter

Check("an old profile with bagSplits saved loads, with no sections", not Sec.Any("bags") and not Sec.Any("bank"))

-- The store: separate from By Type, and the bags separate from the bank.
local potion = { id = 118, classID = 0, name = "minor healing potion", type = "consumable" }
local herb = { id = 2447, classID = 7, name = "peacebloom", type = "trade goods", subtype = "herb" }
local sword = { id = 2488, classID = 2, name = "gladius", gear = true }

local healing = Sec.Add("bags", "Healing", "healing")
local herbs = Sec.Add("bags", "Herbs", "peacebloom")
Check("a section is added after the others", Sec.Index("bags", healing) == 1 and Sec.Index("bags", herbs) == 2)
Check("a rule claims what it matches", Sec.Of("bags", potion) == healing and Sec.Of("bags", herb) == herbs)
Check("no match means the main grid", Sec.Of("bags", sword) == nil)

Sec.Pin("bags", 118, herbs)
Check("a pin beats every rule", Sec.Of("bags", potion) == herbs and Sec.Pins("bags", herbs) == 1)
Check("a By Bag pin leaves the item's By Type category alone", Cat.Of(potion) == "consumable"
    and Cat.PinOf(118) == nil)
Cat.Pin(2447, "consumable")
Check("a By Type pin leaves its By Bag section alone", Sec.Of("bags", herb) == herbs and Sec.PinOf("bags", 2447) == nil
    and Cat.Of(herb) == "consumable")
Cat.Pin(2447, nil)
Sec.Pin("bags", 118, nil)

local both = Sec.Add("bags", "Both", "potion | peacebloom")
Check("rules go in section order", Sec.Of("bags", potion) == healing and Sec.Of("bags", herb) == herbs)
Sec.MoveTo("bags", both, 1)
Check("and follow it when it changes", Sec.Of("bags", potion) == both and Sec.Of("bags", herb) == both)
Sec.Pin("bags", 2488, both)
Sec.Remove("bags", both)
Check("deleting a section drops its pins", Sec.PinOf("bags", 2488) == nil and Sec.Of("bags", sword) == nil
    and not Sec.Exists("bags", both) and Sec.Of("bags", potion) == healing)

Sec.Pin("bags", 2488, healing)
Check("the bank has none of the bag window's sections or pins", not Sec.Any("bank")
    and Sec.Of("bank", potion) == nil and Sec.PinOf("bank", 2488) == nil)
local vault = Sec.Add("bank", "Vault", "gladius")
local function Named(kind, name)
    for _, section in ipairs(Sec.Ordered(kind)) do
        if section.name == name then return true end
    end
    return false
end
Check("and its own don't show in the bag window", Sec.Of("bank", sword) == vault and Sec.Of("bags", sword) == healing
    and Named("bank", "Vault") and not Named("bags", "Vault") and #Sec.Ordered("bank") == 1)
Sec.Pin("bags", 2488, nil)

local stray = {}
for key in pairs(values) do
    if key:find("^cat") and key ~= "catPins" then stray[#stray + 1] = key end
end
Check("sections never write a By Type key", #stray == 0 and type(values.bagSections) == "table"
    and type(values.bagSections.bags) == "table" and type(values.bagPins) == "table")

Sec.Rename("bags", healing, "  Heals ")
Sec.SetFolded("bags", healing, true)
Check("a section can be renamed and folded", Sec.Name("bags", healing) == "Heals" and Sec.Folded("bags", healing))
Sec.SetFolded("bags", healing, false)

-- Sort: an Ignore Sort section's slots are left out, for the bags and for the bank.
local function Run()
    for _ = 1, 200 do
        if not ticker or ticker.cancelled then return end
        ticker.fn()
        frame.onEvent(frame, "BAG_UPDATE_DELAYED")
    end
end

Reset({ [0] = 4, [1] = 4 })
Put(0, 1, 2488); Put(0, 3, 118, 2); Put(1, 2, 858, 3); Put(1, 4, 4865, 2)
Sec.SetNoSort("bags", healing, true)
Check("Holds names the slots of an Ignore Sort section", Sec.Holds("bags", 0, 3) and Sec.Holds("bags", 1, 2)
    and not Sec.Holds("bags", 0, 1) and not Sec.Holds("bank", 0, 3))
Sorter.Run("bags", { 0, 1 })
local sortEvents = frame
Run()
Check("Sort leaves an Ignore Sort section's items where they are", At(0, 3) == 118 and At(1, 2) == 858
    and bags[0][3].count == 2 and bags[1][2].count == 3)
Check("and sorts everything else around them", At(0, 1) == 2488 and At(0, 2) == 4865 and At(0, 4) == nil
    and At(1, 1) == nil and At(1, 4) == nil)

Sorter.Undo("bags")
Run()
Check("Undo restores around those slots without touching them", At(1, 4) == 4865 and At(0, 2) == nil
    and At(0, 3) == 118 and At(1, 2) == 858)

Sec.SetNoSort("bags", healing, false)
Sorter.Run("bags", { 0, 1 })
Run()
Check("a section with Ignore Sort off is sorted normally", At(0, 1) == 858 and At(0, 2) == 118 and At(0, 3) == 2488
    and At(0, 4) == 4865 and At(1, 2) == nil)

Reset({ [BANK_1] = 3, [BANK_2] = 3 })
Put(BANK_1, 3, 2488); Put(BANK_2, 3, 118, 1); Put(BANK_2, 1, 4865, 1)
Sec.SetNoSort("bank", vault, true)
Sec.SetNoSort("bags", healing, true)
Sorter.Run("bank", { BANK_1, BANK_2 })
Run()
Check("the bank's Ignore Sort section stays, the bag window's doesn't apply", At(BANK_1, 3) == 2488
    and At(BANK_1, 1) == 118 and At(BANK_1, 2) == 4865 and At(BANK_2, 3) == nil)
Sec.SetNoSort("bank", vault, false)
Sec.SetNoSort("bags", healing, false)

values.sorter = "blizzard"
Sec.SetNoSort("bags", healing, true)
Reset({ [0] = 2 })
Put(0, 2, 118, 1)
Sorter.Run("bags", { 0 })
Check("with the game's sort every slot is kept for Undo", charData.undo.bags.at["0:2"] == Link(118)
    and charData.undo.bags.keep == nil)
values.sorter = nil
Sec.SetNoSort("bags", healing, false)

-- Layout: stub buttons in place of the game's.
local buttons = {}
local STEP, GAP = 41, 4
B.Themes = { Header = function() return { r = 1, g = 1, b = 1 } end }
local Dropped, taking
B.Button = { Free = function() end, OnDrop = function(fn) Dropped = fn end }
function B.Button.Take()
    local from = taking
    taking = nil
    return from
end
function B.Button.Draw(button)
    button.facts = B.Items.Facts(button.bag, button.slot)
    return button.facts ~= nil
end
B.Grid = {
    Step = function() return STEP end,
    Gap = function() return GAP end,
    Size = function(bag) return bags[bag] and bags[bag].size or 0 end,
    Holder = function() end,
    Hide = function() end,
    HideFrom = function() end,
    Width = function(c) return c > 0 and c * STEP - GAP or 0 end,
    Height = function(r) return r > 0 and r * STEP - GAP or 0 end,
    Each = function() end,
    At = function(bag, slot) return buttons[bag] and buttons[bag][slot] end,
}
function B.Grid.Slot(bag, slot)
    buttons[bag] = buttons[bag] or {}
    local button = buttons[bag][slot]
    if not button then
        button = NewFrame()
        button.bag, button.slot = bag, slot
        buttons[bag][slot] = button
    end
    return button
end
function B.Grid.Put(button, _, left, top) button.x, button.y, button.shown = left, top, true end
Load("NaowhForever_Bags/View/Layout.lua")
local Layout = B.Layout
local C = B.C
local REAGENT_TAIL = { REAGENT_BAG }
local function Label(header) return header.text.text end
local function Top(header) return -header.y end

local function Snapshot(v, h)
    local out = { "h=" .. h }
    for bag, list in pairs(buttons) do
        for slot, button in pairs(list) do
            if v.bags[bag] then
                out[#out + 1] = ("%d:%d=%s,%s,%s"):format(bag, slot, tostring(button.x), tostring(button.y),
                    tostring(button.shown))
            end
        end
    end
    for key, header in pairs(v.headers) do
        if v.used[key] then out[#out + 1] = ("%s@%s,%s:%s"):format(key, header.x, header.y, header.text.text) end
    end
    table.sort(out)
    return table.concat(out, " ")
end

local function Before(v, columns)
    Layout.Reset(v)
    local top = C.PAD
    top = top + Layout.Plain(v, C.BAGS, columns, top)
    top = top + GAP + Layout.Plain(v, { REAGENT_BAG }, columns, top + GAP)
    Layout.Done(v)
    return Snapshot(v, top - C.PAD)
end

local function After(v, columns)
    Layout.Reset(v)
    local h = Layout.ByBag(v, C.BAGS, columns, C.PAD, nil, REAGENT_TAIL)
    Layout.Done(v)
    return Snapshot(v, h)
end

-- With no sections: By Bag as it was, in both windows.
values.bagSections, values.bagPins = nil, nil
Reset({ [0] = 6, [1] = 4, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3 })
Put(0, 1, 2488); Put(0, 4, 118, 2); Put(1, 2, 858, 1); Put(REAGENT_BAG, 1, 4865, 3); Put(REAGENT_BAG, 2, 2447, 5)
local bagView = Layout.New(NewFrame(), "bags")
for _, down in ipairs({ true, false }) do
    values.fillTopDown = down
    Check("no sections: the bag window lays out as before" .. (down and "" or ", filled from the bottom"),
        Before(bagView, 4) == After(bagView, 4))
end
values.fillTopDown = nil

Reset({ [BANK_1] = 5, [BANK_2] = 5 })
Put(BANK_1, 2, 2488); Put(BANK_2, 5, 118, 1)
local bankView = Layout.New(NewFrame(), "bank")
Layout.Reset(bankView)
local plainH = Layout.Plain(bankView, { BANK_1, BANK_2 }, 4, C.PAD)
local plain = Snapshot(bankView, plainH)
Layout.Reset(bankView)
local byBag = Snapshot(bankView, Layout.ByBag(bankView, { BANK_1, BANK_2 }, 4, C.PAD))
Check("no sections: the bank lays out as before", plain == byBag)

-- With sections: above the main grid, in order, claiming from the reagent bag too.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3 })
Put(0, 1, 2488); Put(0, 2, 118, 1); Put(0, 3, 858, 1); Put(REAGENT_BAG, 1, 4865, 3); Put(REAGENT_BAG, 2, 2447, 5)
local heals = Sec.Add("bags", "Heals", "healing")
local mats = Sec.Add("bags", "Mats", "peacebloom")
Layout.Reset(bagView)
local h = Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Layout.Done(bagView)
local herbButton, gladius = buttons[REAGENT_BAG][2], buttons[0][1]
local healsHeader, matsHeader = bagView.headers["bag:" .. heals], bagView.headers["bag:" .. mats]
Check("each section has a header, in your order", Top(healsHeader) < Top(matsHeader)
    and Top(matsHeader) < gladius.y and Label(healsHeader) == "Heals")
Check("a section's items sit under its header, in bag and slot order", buttons[0][2].cat == heals
    and buttons[0][3].cat == heals and buttons[0][2].x < buttons[0][3].x and buttons[0][2].y > Top(healsHeader))
Check("a section claims a matching item from the reagent bag", herbButton.cat == mats
    and herbButton.y < gladius.y and herbButton.y > Top(matsHeader))
local inReagents = 0
for slot = 1, 3 do
    local button = buttons[REAGENT_BAG][slot]
    if button.cat == nil and button.y == gladius.y + STEP then inReagents = inReagents + 1 end
end
Check("and the reagent bag's row, right under the main grid, doesn't show it too", inReagents == 2 and h > 0)
Check("the main grid has no header and holds the rest", gladius.cat == nil and buttons[0][4].cat == nil)

Sec.SetFolded("bags", heals, true)
Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("a folded section shows its name and count, no grid", Label(healsHeader) == "Heals (2)"
    and not buttons[0][2].shown and buttons[0][2].cat == heals)
Sec.Remove("bags", mats)
Sec.SetFolded("bags", heals, false)
Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("an empty section still shows as Name (0)", (function()
    local empty = Sec.Add("bags", "Empty", "nothing here")
    Layout.Reset(bagView)
    Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
    local header = bagView.headers["bag:" .. empty]
    Sec.Remove("bags", empty)
    return Label(header) == "Empty (0)" and header.shown
end)())

Layout.Reset(bagView)
Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
Check("nothing to place when nothing changed", not Layout.NeedsPlace(bagView, { [0] = true }))
Put(0, 4, 118, 1)
Check("a new item that belongs to a section relayouts", Layout.NeedsPlace(bagView, { [0] = true }))
Put(0, 4, nil)
Put(0, 2, nil)
Check("a used-up item leaves its slot where it is", not Layout.NeedsPlace(bagView, { [0] = true }))

-- Dragging an item out of the section it's pinned to unpins it.
local function Relayout()
    Layout.Reset(bagView)
    Layout.ByBag(bagView, C.BAGS, 4, C.PAD, nil, REAGENT_TAIL)
end
Put(0, 2, 2447, 1)
local junk = Sec.Add("bags", "Junk", "")
Sec.Pin("bags", 2488, heals)
Sec.Pin("bags", 2447, junk)
Relayout()
Dropped(buttons[0][1], buttons[0][3])
Check("a pinned item moved within its section stays pinned", Sec.PinOf("bags", 2488) == heals)
Check("and the layout stays still", not Layout.NeedsPlace(bagView, {}))
Dropped(buttons[0][1], buttons[0][4])
Check("a pinned item dragged to the main grid is unpinned", Sec.PinOf("bags", 2488) == nil)
Check("and the section closes up its slot straight away", Layout.NeedsPlace(bagView, {}))
Sec.Pin("bags", 2488, heals)
Relayout()
Dropped(buttons[0][1], buttons[0][2])
Check("and so is one dragged into another section", Sec.PinOf("bags", 2488) == nil
    and Sec.PinOf("bags", 2447) == junk)
Dropped(buttons[0][3], buttons[0][4])
Check("an item there by its search rule stays in its section", Sec.Of("bags", B.Items.Facts(0, 3)) == heals)
Sec.Remove("bags", junk)

-- Dropping an item from the other window on a section's name pins it and moves it over.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 3, [BANK_1] = 4, [BANK_2] = 0 })
Put(0, 1, 2488); Put(BANK_1, 1, 4865, 3)
local pelts = Sec.Add("bank", "Pelts", "pelt")
Relayout()
Layout.Reset(bankView)
Layout.ByBag(bankView, { BANK_1, BANK_2 }, 4, C.PAD)
local healsName = bagView.headers["bag:" .. heals]
Pickup(BANK_1, 1)
taking = buttons[BANK_1][1]
healsName.scripts.OnReceiveDrag(healsName)
Check("the bank closes up the slot it left", Layout.NeedsPlace(bankView, {}))
Check("an item dropped from the bank on a bag section's name is pinned and moved into the bags",
    Sec.PinOf("bags", 4865) == heals and At(BANK_1, 1) == nil and At(0, 2) == 4865 and cursor == nil)
Pickup(0, 1)
taking = buttons[0][1]
healsName.scripts.OnReceiveDrag(healsName)
Sec.Remove("bank", pelts)
Check("one dropped from the same window is pinned and left where it was", Sec.PinOf("bags", 2488) == heals
    and At(0, 3) == nil and At(0, 4) == nil and cursor == nil)

-- An item dragged out of a section onto the main grid stays in the slot it was dropped on.
for _, down in ipairs({ true, false }) do
    values.fillTopDown = down
    Reset({ [0] = 6, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0 })
    Put(0, 1, 4865, 1); Put(0, 2, 2488); Put(0, 6, 118, 1)
    Sec.Pin("bags", 4865, heals)
    Sec.Pin("bags", 2488, nil)
    Layout.Forget(bagView)
    Relayout()
    local x, y = buttons[0][4].x, buttons[0][4].y
    Dropped(buttons[0][1], buttons[0][4])
    Put(0, 4, 4865, 1); Put(0, 1, nil)
    Relayout()
    local tail = buttons[0][1]
    local last = true
    for slot = 2, 5 do
        local b = buttons[0][slot]
        if b.y > tail.y or (b.y == tail.y and b.x > tail.x) then last = false end
    end
    Check("the dropped item keeps its spot in the main grid" .. (down and "" or ", filled from the bottom"),
        buttons[0][4].x == x and buttons[0][4].y == y)
    Check("and the slot it left joins at the end" .. (down and "" or ", filled from the bottom"),
        tail.cat == nil and last)
end
values.fillTopDown = nil
Layout.Forget(bagView)
Relayout()
Check("opening the window again puts the main grid back in bag order", buttons[0][1].y < buttons[0][2].y
    or (buttons[0][1].y == buttons[0][2].y and buttons[0][1].x < buttons[0][2].x))

-- Two stacks of a pinned item leave the section together: the other lands beside the one you moved.
local function Cell(a, b) return (b.y - a.y) / STEP * 4 + (b.x - a.x) / STEP end
for _, case in ipairs({ { true, true }, { false, true }, { true, false }, { false, false } }) do
    local down, early = case[1], case[2]
    values.fillTopDown = down
    Reset({ [0] = 8, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0 })
    Put(0, 1, 4865, 10); Put(0, 3, 4865, 3); Put(0, 6, 118, 1)
    Sec.Pin("bags", 4865, heals)
    Layout.Forget(bagView)
    Relayout()
    local was = {}
    for slot = 1, 8 do was[slot] = { x = buttons[0][slot].x, y = buttons[0][slot].y } end
    Dropped(buttons[0][1], buttons[0][4])
    if early then Relayout() end
    Put(0, 4, 4865, 10); Put(0, 1, nil)
    if early then
        Check("the move landing needs no second layout", not Layout.NeedsPlace(bagView, { [0] = true }))
    else
        Relayout()
    end
    local still = true
    for _, slot in ipairs({ 4, 7, 8 }) do
        if buttons[0][slot].x ~= was[slot].x or buttons[0][slot].y ~= was[slot].y then still = false end
    end
    local label = (down and "" or ", filled from the bottom") .. (early and ", laid out before the move lands" or "")
    Check("the moved stack and the main grid stay put" .. label, still and buttons[0][3].cat == nil)
    Check("the other stack lands right after it" .. label, Cell(buttons[0][4], buttons[0][3]) == 1)
end
values.fillTopDown = nil

-- A key dropped from the keyring flyout is pinned and left on the keyring.
Reset({ [0] = 4, [1] = 0, [2] = 0, [3] = 0, [4] = 0, [REAGENT_BAG] = 0, [KEYRING] = 2 })
Put(KEYRING, 1, 2488)
Layout.Forget(bagView)
Relayout()
local keyView = Layout.New(NewFrame())
Layout.Reset(keyView)
Layout.Plain(keyView, { KEYRING }, 4, C.PAD)
Pickup(KEYRING, 1)
taking = buttons[KEYRING][1]
healsName.scripts.OnReceiveDrag(healsName)
Check("a key dropped on a section's name isn't moved into the bags", Sec.PinOf("bags", 2488) == heals
    and At(0, 1) == nil and cursor == nil)
Sec.Pin("bags", 2488, nil)

-- A folded section's count follows its items.
Put(0, 1, 118, 1); Put(0, 2, 858, 1)
Sec.SetFolded("bags", heals, true)
Relayout()
Put(0, 1, nil)
Check("using up an item in a folded section redraws its count", Layout.NeedsPlace(bagView, { [0] = true }))
Relayout()
Check("and only once", Label(healsName) == "Heals (1)" and not Layout.NeedsPlace(bagView, { [0] = true }))
Sec.SetFolded("bags", heals, false)

-- The bank window itself: a bag that changes size is laid out again, and a sort ends in bag order.
local hidden, timers, made = {}, {}, {}
local newFrame = env.CreateFrame
env.CreateFrame = function(...)
    local f = newFrame(...)
    function f.HookScript(self, name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
    made[#made + 1] = f
    return f
end
local function Part()
    local f = env.CreateFrame()
    f.text, f.title, f.subtitle, f.backdrop, f.label = NewFrame(), NewFrame(), NewFrame(), NewFrame(), NewFrame()
    function f.text.GetStringWidth() return 0 end
    return f
end
local bankWindow, bankSearch, bankArrow
local bankBars = {}
local buttonsBy = {}
ns.Button = function(_, text, _, _, click)
    local b = Part()
    buttonsBy[text], b.click = b, click
    return b
end
ns.UIScale = function() return 1 end
ns.Shared.Bags = { AddOwn = function() end, OwnUpdated = function() end }
ns.Shared.Style.SEARCH_H, ns.Shared.Style.BAR_GAP = 20, 4
ns.Shared.Parts = { Window = function() bankWindow = Part() return bankWindow end, TitleBar = Part,
    FooterBrand = function() end, FooterNote = Part, SearchBox = function() bankSearch = Part() return bankSearch end, HudFont = function() end }
setmetatable(ns.Shared.Style, { __index = function() return 20 end })
B.BuySlots = { Wire = function() end }
B.BagBar = { New = function(_, pick)
    local b = Part()
    b.pick = pick
    bankBars[#bankBars + 1] = b
    return b
end, AlignTitle = function() end, Arrow = function(_, _, click)
    bankArrow = Part()
    bankArrow.click = click
    return bankArrow
end, Set = function(b, list) b.list = list end, Paint = function() end, Width = function() return 0 end }
B.Mover, B.Window, B.Themes.Paint = {}, {}, function() end
B.Grid.Holder = function(_, bag) hidden[bag] = false end
B.Grid.Hide = function(bag) hidden[bag] = true end
B.Grid.Redraw = function(bag) for _, b in pairs(buttons[bag] or {}) do B.Button.Draw(b) end end
B.Button.Locked = function() end
C.BANK_BAGS, C.ACCOUNT_BAGS = { BANK_1, BANK_2 }, {}
env.Enum.BankType = { Character = 0, Account = 2 }
env.Enum.BagIndex.CharacterBankTab_1 = BANK_1
env.C_Bank = { CanViewBank = function() return false end, CloseBankFrame = function() end,
    FetchPurchasedBankTabData = function() return {} end, FetchMaxNumBankTabs = function() return 2 end }
env.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
env.GameTooltip_Hide = function() end
Load("NaowhForever_Bags/UI/BankWindow.lua")

values.bagSections, values.bagPins, values.categories = nil, nil, false
Reset({ [BANK_1] = 8, [BANK_2] = 0 })
Put(BANK_1, 2, 2488); Put(BANK_1, 3, 4865, 2); Put(BANK_1, 6, 118, 2); Put(BANK_1, 8, 858, 3)
Sec.Add("bank", "Heals", "healing")
B.BankWindow.Apply(true)
local listener = made[#made]
listener.scripts.OnEvent(listener, "BANKFRAME_OPENED")
local bankEvents
for _, f in ipairs(made) do
    if f ~= listener and f.scripts and f.scripts.OnEvent then bankEvents = f end
end
bankWindow.scripts.OnShow()
local function Flush()
    while #timers > 0 do table.remove(timers, 1)() end
end
local function Update(...)
    for _, bag in ipairs({ ... }) do bankEvents.scripts.OnEvent(bankEvents, "BAG_UPDATE", bag) end
    bankEvents.scripts.OnEvent(bankEvents, "BAG_UPDATE_DELAYED")
    Flush()
end
do
    local summary, row = bankBars[1], bankBars[2]
    local buy, sort, switch = buttonsBy["Buy Slots"], buttonsBy["Sort"], buttonsBy["Account"]
    local free, total = summary.free()
    Check("bank starts collapsed with free and total slots", free == 4 and total == 8 and not row.shown
        and summary.list[1] == C.BAG_TOGGLE and bankSearch.relative == bankArrow)
    Check("no missing account button gap", buy.shown and buy.relative == sort)
    bankSearch:SetText("linen")
    bankArrow.click()
    Check("arrow exposes bank slots to the left and preserves search", row.shown and #row.list == 2
        and row.relative == bankArrow and bankSearch.relative == row and bankSearch.text == "linen")
    row.pick(BANK_2, "bank")
    Check("an empty bag cannot filter away the entire bank", not row.only)
    row.pick(BANK_1, "bank")
    Check("equipped bank bag can be selected", row.only == BANK_1)
    summary.pick(C.BAG_TOGGLE, "toggle")
    Check("summary collapses and clears the bag filter", not row.shown and not row.only and bankSearch.relative == bankArrow)
    env.C_Bank.CanViewBank = function() return true end
    B.BankWindow.Relayout()
    Check("buy sits beside the account switch when available", switch.shown and buy.relative == switch)
    switch.click()
    Check("account bank counts only purchased tabs", B.BankWindow.Account() and select(2, summary.free()) == 0)
    Check("no empty expander with zero account tabs", not bankArrow.shown and bankSearch.relative == summary)
    env.C_Bank.CanViewBank = function() return false end
    B.BankWindow.Relayout()
    Check("losing account access returns to the character bank", not B.BankWindow.Account()
        and buy.relative == sort and bankArrow.shown and select(2, summary.free()) == 8)
    env.C_Bank.FetchPurchasedBankTabData = function() return { { ID = BANK_1 }, { ID = BANK_2 } } end
    bankEvents.scripts.OnEvent(bankEvents, "BANK_TABS_CHANGED")
    Flush()
    Check("all slots bought hides the purchase button", not buy.shown and not switch.shown)
end
buttons[BANK_2] = nil
bags[BANK_2].size = 4
Update(BANK_2)
Check("bag changes refresh capacity", select(2, bankBars[1].free()) == 12)
Check("a bank bag put in an empty slot is drawn", buttons[BANK_2] ~= nil and #buttons[BANK_2] == 4
    and hidden[BANK_2] == false)
local tall = buttons[BANK_2] and buttons[BANK_2][1].stamp
bags[BANK_2].size = 2
Update(BANK_2)
Check("a smaller bank bag is laid out again", tall ~= nil and buttons[BANK_2][1].stamp ~= tall)
bankArrow.click()
bankBars[2].pick(BANK_2, "bank")
bags[BANK_2].size = 0
Update(BANK_2)
Check("removing a selected bag clears the filter", not bankBars[2].only)
Check("and one taken out is hidden", hidden[BANK_2] == true)

local function InBagOrder()
    local last
    for slot = 1, 8 do
        local b = buttons[BANK_1][slot]
        if b.cat == nil then
            if last and (b.y < last.y or (b.y == last.y and b.x < last.x)) then return false end
            last = b
        end
    end
    return true
end
values.fillTopDown = true
local sort = buttonsBy["Sort"]
sort.scripts.OnClick(sort, "LeftButton")
for _ = 1, 200 do
    if ticker.cancelled then break end
    ticker.fn()
    sortEvents.onEvent(sortEvents, "BAG_UPDATE_DELAYED")
    Update(BANK_1)
end
Check("a sort ends with the main grid in bag order", ticker.cancelled and InBagOrder())

values.sorter = "blizzard"
Reset({ [BANK_1] = 8, [BANK_2] = 0 })
Put(BANK_1, 2, 2488); Put(BANK_1, 6, 118, 2); Put(BANK_1, 8, 858, 3)
B.BankWindow.Relayout()
sort.scripts.OnClick(sort, "LeftButton")
local settle = table.remove(timers)
Put(BANK_1, 6, nil); Put(BANK_1, 1, 118, 2)
Update(BANK_1)
Put(BANK_1, 1, nil); Put(BANK_1, 4, 118, 2)
Update(BANK_1)
settle()
Flush()
Check("and so does the game's sort", InBagOrder())
values.sorter, values.fillTopDown, values.categories = nil, nil, nil

print(("PASS bag sections: %d checks"):format(checks))
