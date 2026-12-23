-- Sorter.lua: NF's own sort: merges part stacks, packs everything to the front (or the back), then orders it a batch of moves at a time, fills special bags and the reagent bag with what they take, never moves an item into a bag that refuses it, a locked item or one in a section set to Ignore Sort, and keeps the last sort to undo (Bags.Sorter).
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local PickupContainerItem = C_Container.PickupContainerItem
local SplitContainerItem = C_Container.SplitContainerItem
local GetItemInfo = C_Item.GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant
local GetItemFamily = C_Item.GetItemFamily
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo

local B = ns.Bags
local S = B.Settings
local C = B.C
local Lock, Sections = B.Lock, B.Sections

local TICK = 0.05
local GIVE_UP = 3
local SETTLE = 0.5
local GAME_SORT = 2
local MAX_PASSES = 100
local MAX_TRIES = 3
local STACK_SIZE = 8
local SELL_PRICE = 11
local PLAIN = 0
local REAGENTS_ONLY = -1
local CRAFTING_REAGENT = 17
local CHAR_KEY = "bagsChar"
local GEAR = { [Enum.ItemClass.Weapon] = true, [Enum.ItemClass.Armor] = true }
local NO_CLASS = 99
local TEXT_STOPPED = ns.L("Sort stopped: combat, a vendor, mailbox or trade window, or something on your cursor.")
local TEXT_NOTHING = ns.L("Nothing to undo.")
local TEXT_STUCK = ns.L("Sort stopped: %s wouldn't move.")
local TEXT_AN_ITEM = ns.L("an item")
local SLOT_KEY = "%d:%d"

local running, ticker, waitedFor, onDone, events
local slots, targets, phase, passes = {}, {}, nil, 0
local snapshot, moving, busy = {}, {}, {}
local taken = {}
local settled, sentAt, lastLink, lastLayout, tries

local Sorter = {}
B.Sorter = Sorter

local function Char()
    return ns.Shared.CharacterData(CHAR_KEY, true)
end

function Sorter.Ignored(bag)
    local char = Char()
    return char ~= nil and type(char.ignoredBags) == "table" and char.ignoredBags[bag] == true
end

function Sorter.SetIgnored(bag, on)
    local char = Char()
    if not char then return end
    char.ignoredBags = char.ignoredBags or {}
    char.ignoredBags[bag] = on or nil
end

function Sorter.Blocked()
    return InCombatLockdown() or GetCursorInfo() ~= nil or (MerchantFrame and MerchantFrame:IsShown())
        or (MailFrame and MailFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
end

function Sorter.Running()
    return running == true
end

local function Kept(kind, info, bag, slot)
    if not info then return false end
    return Lock.Is(info.itemID) or (kind ~= nil and Sections.Holds(kind, bag, slot))
end

local function Reverse(list)
    local n = #list
    for i = 1, math.floor(n / 2) do list[i], list[n + 1 - i] = list[n + 1 - i], list[i] end
end

local function Read(bags, kind)
    wipe(slots)
    for _, bag in ipairs(bags) do
        if not Sorter.Ignored(bag) then
            local _, family = GetContainerNumFreeSlots(bag)
            if bag == C.REAGENT_BAG then family = REAGENTS_ONLY end
            for slot = 1, GetContainerNumSlots(bag) do
                local info = GetContainerItemInfo(bag, slot)
                if info and bag == C.REAGENT_BAG then taken[info.itemID] = true end
                if not Kept(kind, info, bag, slot) then
                    slots[#slots + 1] = { bag = bag, slot = slot, family = family or PLAIN,
                        link = info and info.hyperlink, id = info and info.itemID, count = info and info.stackCount,
                        locked = info and info.isLocked, quality = info and info.quality,
                        name = info and info.itemName }
                end
            end
        end
    end
    if snapshot.fromEnd then Reverse(slots) end
end

local function Reagent(id)
    return select(CRAFTING_REAGENT, GetItemInfo(id)) == true
end

local function Fits(id, family)
    if family == PLAIN then return true end
    if family == REAGENTS_ONLY then return id ~= nil and (taken[id] or Reagent(id)) end
    local itemFamily = id and GetItemFamily(id)
    return itemFamily ~= nil and bit.band(itemFamily, family) ~= 0
end

function Sorter.FreeSlot(bags, id)
    for _, bag in ipairs(bags) do
        local free, family = GetContainerNumFreeSlots(bag)
        if bag == C.REAGENT_BAG then family = REAGENTS_ONLY end
        if (free or 0) > 0 and Fits(id, family or PLAIN) then
            for slot = 1, GetContainerNumSlots(bag) do
                if not GetContainerItemInfo(bag, slot) then return bag, slot end
            end
        end
    end
end

local function Price(s)
    return select(SELL_PRICE, GetItemInfo(s.link)) or 0
end

local function Ilvl(s, classID)
    return GEAR[classID] and GetDetailedItemLevelInfo(s.link) or 0
end

local ORDERS = {
    quality = function(s, classID, subclassID)
        return { -s.quality, classID, subclassID, s.name, s.id }
    end,
    ilvl = function(s, classID, subclassID)
        return { -Ilvl(s, classID), -s.quality, classID, subclassID, s.name, s.id }
    end,
    name = function(s)
        return { s.name, -s.quality, s.id }
    end,
    value = function(s, classID, subclassID)
        return { -Price(s), classID, subclassID, s.name, s.id }
    end,
    type = function(s, classID, subclassID)
        return { classID, subclassID, -s.quality, -Ilvl(s, classID), s.name, s.id }
    end,
}

local function Key(order, s)
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(s.id)
    s.quality = s.quality or 0
    s.name = s.name or ""
    return order(s, classID or NO_CLASS, subclassID or NO_CLASS)
end

local function Before(a, b)
    for i = 1, math.max(#a.key, #b.key) do
        local x, y = a.key[i], b.key[i]
        if x ~= y then
            if x == nil then return true end
            if y == nil then return false end
            return x < y
        end
    end
    return (a.count or 0) > (b.count or 0)
end

local function FillReagents(items, used)
    local free, stays = 0, {}
    for _, s in ipairs(slots) do
        if s.family == REAGENTS_ONLY then free = free + 1 end
    end
    for _, item in ipairs(items) do
        if item.reagents then free = free - 1 end
    end
    for j, item in ipairs(items) do
        local joins = not item.reagents and not used[j] and free > 0 and Reagent(item.id)
        if joins then free = free - 1 end
        if joins or item.reagents then
            used[j] = true
            stays[#stays + 1] = item
        end
    end
    local at = 0
    for i, s in ipairs(slots) do
        if s.family == REAGENTS_ONLY then
            at = at + 1
            targets[i] = stays[at]
        end
    end
end

local function Plan()
    wipe(targets)
    local order = ORDERS[S.Get("sortOrder")] or ORDERS.type
    local items = {}
    for _, s in ipairs(slots) do
        if s.link then items[#items + 1] = { link = s.link, id = s.id, count = s.count, key = Key(order, s),
            reagents = s.family == REAGENTS_ONLY } end
    end
    table.sort(items, Before)
    local used = {}
    for i, s in ipairs(slots) do
        if s.family ~= PLAIN and s.family ~= REAGENTS_ONLY then
            for j, item in ipairs(items) do
                if not used[j] and not item.reagents and Fits(item.id, s.family) then
                    used[j], targets[i] = true, item
                    break
                end
            end
        end
    end
    FillReagents(items, used)
    local j = 1
    for i, s in ipairs(slots) do
        if s.family == PLAIN then
            while used[j] do j = j + 1 end
            if items[j] then
                used[j], targets[i] = true, items[j]
                j = j + 1
            end
        end
    end
end

local function Busy()
    if GetCursorInfo() then return true end
    for _, s in pairs(moving) do
        local info = GetContainerItemInfo(s.bag, s.slot)
        if info and info.isLocked then return true end
    end
    return not settled and GetTime() - sentAt < SETTLE
end

local function Stuck()
    local _, _, link = GetCursorInfo()
    return TEXT_STUCK:format(link or lastLink or TEXT_AN_ITEM)
end

local function Layout()
    local parts = {}
    for i, s in ipairs(slots) do parts[i] = (s.link or "") .. (s.count or "") end
    return table.concat(parts, ",")
end

local function Sent(from, to)
    lastLink = lastLink or from.link
    busy[from], busy[to] = true, true
    moving[#moving + 1], moving[#moving + 2] = from, to
end

local function Move(from, to)
    Sent(from, to)
    PickupContainerItem(from.bag, from.slot)
    PickupContainerItem(to.bag, to.slot)
end

local function Fill(from, to, amount)
    Sent(from, to)
    SplitContainerItem(from.bag, from.slot, amount)
    PickupContainerItem(to.bag, to.slot)
end

local function MergeAll()
    local partial = {}
    for _, s in ipairs(slots) do
        if s.link and not s.locked then
            local max = select(STACK_SIZE, GetItemInfo(s.link)) or 1
            if (s.count or 1) < max then
                local into = partial[s.link]
                if into then
                    if s.family == REAGENTS_ONLY then s, into = into, s end
                    local room = max - (into.count or 1)
                    if (s.count or 1) <= room then Move(s, into) else Fill(s, into, room) end
                    partial[s.link] = nil
                else
                    partial[s.link] = s
                end
            end
        end
    end
end

local function PackAll()
    local plain = {}
    for _, s in ipairs(slots) do
        if s.family == PLAIN and not s.locked then plain[#plain + 1] = s end
    end
    local front, back = 1, #plain
    while true do
        while plain[front] and plain[front].link do front = front + 1 end
        while plain[back] and not plain[back].link do back = back - 1 end
        if not (plain[front] and plain[back]) or front >= back then return end
        Move(plain[back], plain[front])
        front, back = front + 1, back - 1
    end
end

local function Has(s, want)
    return want ~= nil and s.link == want.link and (want.count == nil or s.count == want.count)
end

local function OrderAll()
    for i, s in ipairs(slots) do
        local want = targets[i]
        if want and not Has(s, want) and not s.locked and not busy[s] then
            for j, other in ipairs(slots) do
                if j ~= i and not busy[other] and not other.locked and Has(other, want) and not Has(other, targets[j])
                    and (not s.link or Fits(s.id, other.family)) then
                    Move(other, s)
                    break
                end
            end
        end
    end
end

local PHASES = { merge = MergeAll, pack = PackAll, order = OrderAll }
local NEXT = { merge = "pack", pack = "order" }

local function Stop(message)
    running, phase = false, nil
    if ticker then ticker:Cancel() end
    ticker = nil
    if events then events:UnregisterAllEvents() end
    wipe(moving)
    if GetCursorInfo() then ClearCursor() end
    if message then ns.Print(message) end
    if onDone then onDone() end
end

local function Step()
    if InCombatLockdown() then return Stop(TEXT_STOPPED) end
    if Busy() then
        if GetTime() - waitedFor > GIVE_UP then Stop(Stuck()) end
        return
    end
    waitedFor = GetTime()
    Read(snapshot.bags, snapshot.kind)
    local layout = Layout()
    if #moving > 0 then
        tries = layout == lastLayout and tries + 1 or 0
        if tries >= MAX_TRIES then return Stop(Stuck()) end
    end
    lastLayout = layout
    passes = passes + 1
    if passes > MAX_PASSES then return Stop() end
    wipe(moving)
    wipe(busy)
    lastLink = nil
    PHASES[phase]()
    if #moving > 0 then
        settled, sentAt = false, GetTime()
        return
    end
    if not NEXT[phase] then return Stop() end
    phase = NEXT[phase]
    if phase == "order" and not snapshot.undoing then Plan() end
end

local function Tick()
    local ok, err = pcall(Step)
    if not ok then
        Stop()
        geterrorhandler()(err)
    end
end

local function Settled()
    settled = true
end

local function Remember(kind, bags, keep)
    local char = Char()
    if not char then return end
    local at = {}
    for _, s in ipairs(slots) do at[SLOT_KEY:format(s.bag, s.slot)] = s.link or false end
    char.undo = char.undo or {}
    char.undo[kind] = { bags = bags, at = at, keep = keep }
end

local function Start(bags, first, done, keep)
    running, passes, phase, onDone = true, 0, first, done
    settled, sentAt, lastLink, lastLayout, tries = true, 0, nil, nil, 0
    wipe(moving)
    snapshot.bags, snapshot.kind = bags, keep
    waitedFor = GetTime()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", Settled)
    end
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    ticker = C_Timer.NewTicker(TICK, Tick)
end

function Sorter.AfterGame(done)
    C_Timer.After(GAME_SORT, done)
end

function Sorter.Run(kind, bags, done)
    if running then return end
    if Sorter.Blocked() then return ns.Print(TEXT_STOPPED) end
    bags = { unpack(bags) }
    local game = S.Get("sorter") == "blizzard"
    local keep = not game and kind or nil
    snapshot.fromEnd = S.Get("sortFromEnd")
    Read(bags, keep)
    Remember(kind, bags, keep)
    snapshot.undoing = false
    if game then
        if kind == "bank" then C_Container.SortBank(Enum.BankType.Character) else C_Container.SortBags() end
        if done then Sorter.AfterGame(done) end
        return
    end
    Start(bags, "merge", done, keep)
end

function Sorter.CanUndo(kind)
    local char = Char()
    return char ~= nil and type(char.undo) == "table" and char.undo[kind] ~= nil
end

function Sorter.Undo(kind, done)
    if running then return end
    if Sorter.Blocked() then return ns.Print(TEXT_STOPPED) end
    local char = Char()
    local record = char and type(char.undo) == "table" and char.undo[kind]
    if not record then return ns.Print(TEXT_NOTHING) end
    char.undo[kind] = nil
    local keep = record.keep and kind or nil
    Read(record.bags, keep)
    wipe(targets)
    local at = record.at or {}
    for i, s in ipairs(slots) do
        local link = at[SLOT_KEY:format(s.bag, s.slot)]
        targets[i] = link and { link = link } or nil
    end
    snapshot.undoing = true
    Start(record.bags, "order", done, keep)
end

function Sorter.Stop()
    if running then Stop() end
end
