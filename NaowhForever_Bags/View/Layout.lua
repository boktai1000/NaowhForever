-- Layout.lua: a set of bags drawn into a window's content, as one grid under your own By Bag sections or as category sections you fold, move and pin to, with locked items kept where you drop them, and dimmed by search.
local ns = _G.NaowhForever

local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local S = B.Settings
local C = B.C
local T = ns.THEME
local St = ns.Shared.Style
local Grid, Button, Items, Categories, Sections = B.Grid, B.Button, B.Items, B.Categories, B.Sections
local Sorter = B.Sorter

local LABEL_RISE = 2
local FOLDED = "%s (%d)"
local TEXT_FREE = ns.L("Empty")
local TEXT_SECTION_TIP = ns.L("Click to fold. Drag onto another section to move it there. Drop an item here to pin it. "
    .. "Right-click for more.")
local KEY_FREE = "free"
local KEY_SECTION = "bag:"
local UP, DOWN = 1, -1
local SECTION_ORDERS = {
    type = { { "classID", UP }, { "subclassID", UP }, { "quality", DOWN }, { "ilvl", DOWN }, { "name", UP } },
    quality = { { "quality", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
    ilvl = { { "ilvl", DOWN }, { "quality", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
    name = { { "name", UP }, { "quality", DOWN } },
    value = { { "price", DOWN }, { "classID", UP }, { "subclassID", UP }, { "name", UP } },
}

local views = {}
local kept, joined, spill = {}, {}, {}
local fixed = {}
local dragging, stale, keys

local Layout = {}
B.Layout = Layout

local function Paint(header, lit)
    local c = lit and T.accent or B.Themes.Header()
    header.text:SetTextColor(c.r, c.g, c.b)
end

local function Holding()
    local kind, itemID = GetCursorInfo()
    return kind == "item" and itemID or nil
end

local STORES = {
    categories = {
        Name = function(header) return Categories.Name(header.cat) end,
        Pin = function(header, itemID) Categories.Pin(itemID, header.cat) end,
        Fold = function(header) Categories.SetFolded(header.cat, not Categories.Folded(header.cat)) end,
        Menu = function(header) if B.SectionMenu then B.SectionMenu(header, header.cat) end end,
        Move = function(header, target) Categories.MoveTo(header.cat, Categories.Index(target.cat)) end,
        Note = function() return nil end,
    },
    sections = {
        Name = function(header) return Sections.Name(header.kind, header.cat) end,
        Pin = function(header, itemID) Sections.Pin(header.kind, itemID, header.cat) end,
        Fold = function(header)
            Sections.SetFolded(header.kind, header.cat, not Sections.Folded(header.kind, header.cat))
        end,
        Menu = function(header) if B.BagSectionMenu then B.BagSectionMenu(header, header.kind, header.cat) end end,
        Move = function(header, target)
            Sections.MoveTo(header.kind, header.cat, Sections.Index(header.kind, target.cat))
        end,
        Note = function(header)
            if not (B.NoSortReason and Sections.NoSort(header.kind, header.cat)) then return nil end
            return B.NoSortReason(header.kind)
        end,
    },
}

local function Stow(v, itemID)
    local bags = {}
    for bag in pairs(v.bags) do bags[#bags + 1] = bag end
    table.sort(bags)
    local bag, slot = Sorter.FreeSlot(bags, itemID)
    if bag then PickupContainerItem(bag, slot) end
end

local function PinHeld(header)
    local itemID = Holding()
    if not (itemID and header.cat) then return false end
    header.store.Pin(header, itemID)
    local from = Button.Take()
    if from and from.view.kind and from.view ~= header.view then
        if from.cat then from.view.emptied = true end
        Stow(header.view, itemID)
    end
    if GetCursorInfo() then ClearCursor() end
    return true
end

local function OnClick(header, mouse)
    if not header.cat or PinHeld(header) then return end
    if mouse == "RightButton" then return header.store.Menu(header) end
    header.store.Fold(header)
end

local function OnEnter(header)
    if not header.cat then return end
    Paint(header, true)
    GameTooltip:SetOwner(header, "ANCHOR_TOP")
    GameTooltip:SetText(header.store.Name(header))
    GameTooltip:AddLine(TEXT_SECTION_TIP, 1, 1, 1, true)
    local note = header.store.Note(header)
    if note then GameTooltip:AddLine(note, 1, 1, 1, true) end
    GameTooltip:Show()
end

local function OnLeave(header)
    if dragging ~= header then Paint(header, false) end
    GameTooltip:Hide()
end

local function OnDragStart(header)
    if not header.cat then return end
    dragging = header
    Paint(header, true)
end

local function Target(v, store)
    for _, header in pairs(v.headers) do
        if header:IsShown() and header.cat and header.store == store and header ~= dragging and header:IsMouseOver() then
            return header
        end
    end
end

local function OnDragStop(header)
    if dragging ~= header then return end
    dragging = nil
    Paint(header, false)
    local target = Target(header.view, header.store)
    if target then header.store.Move(header, target) end
end

local function NewHeader(v)
    local header = CreateFrame("Button", nil, v.content)
    header:SetHeight(C.LABEL_H)
    header.view = v
    header.text = ns.Font(header, St.SMALL_SIZE, nil, B.Themes.Header())
    header.text:SetPoint("LEFT")
    header.text:SetPoint("RIGHT")
    header.text:SetJustifyH("LEFT")
    header.text:SetWordWrap(false)
    header:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnClick", OnClick)
    header:SetScript("OnEnter", OnEnter)
    header:SetScript("OnLeave", OnLeave)
    header:SetScript("OnDragStart", OnDragStart)
    header:SetScript("OnDragStop", OnDragStop)
    header:SetScript("OnReceiveDrag", PinHeld)
    return header
end

function Layout.New(content, kind, pad)
    local v = { content = content, kind = kind, pad = pad or C.PAD, headers = {}, used = {}, groups = {}, claims = {}, bags = {},
        placed = {}, ranks = {} }
    views[#views + 1] = v
    return v
end

local function Header(v, key, text, left, top, width, cat, store)
    local header = v.headers[key]
    if not header then
        header = NewHeader(v)
        v.headers[key] = header
    end
    header.cat, header.store, header.kind = cat, store or STORES.categories, v.kind
    Paint(header, false)
    header.text:SetText(text)
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", v.content, "TOPLEFT", left, -(top - LABEL_RISE))
    header:SetWidth(math.max(width, header.text:GetUnboundedStringWidth()))
    header:Show()
    v.used[key] = true
end

local function Track(v, bags, only)
    for _, bag in ipairs(bags) do
        if only and bag ~= only then
            Grid.Hide(bag)
        else
            v.bags[bag] = true
        end
    end
end

local function Place(v, button, left, top, cat, spot)
    Grid.Put(button, v.content, left, top)
    button.stamp, button.view, button.cat, button.spot = v.stamp, v, cat, spot
    v.placed[#v.placed + 1] = button
end

local function Dropped(from, to)
    local f, v = from.facts, from.view
    if not f then return end
    if from.cat and (v ~= to.view or from.cat ~= to.cat) then v.emptied = true end
    if v ~= to.view then return end
    if f.locked and from.cat and from.cat == to.cat and to.spot then
        Categories.SetSpot(f.id, to.spot)
    elseif from.cat and from.cat ~= to.cat and Sections.PinOf(v.kind, f.id) == from.cat then
        v.from, v.to, v.moving = from, to, f.id
        Sections.Pin(v.kind, f.id, nil)
    end
end

Button.OnDrop(Dropped)

function Layout.Reset(v)
    wipe(v.bags)
    wipe(v.used)
    wipe(v.placed)
    v.stamp = (v.stamp or 0) + 1
    v.emptied = nil
end

function Layout.Done(v)
    for key, header in pairs(v.headers) do
        if not v.used[key] then header:Hide() end
    end
end

function Layout.Placed(v)
    return v.placed
end

function Layout.Section(v, key, text, top)
    Header(v, key, text, v.pad, top, Grid.Width(C.MIN_SECTION))
    return top + C.LABEL_H
end

local function Draw(button, bag, drawn)
    if not drawn or drawn[bag] or button.has == nil then button.has = Button.Draw(button) end
    return button.has
end

local function Reverse(list)
    local n = #list
    for i = 1, math.floor(n / 2) do list[i], list[n + 1 - i] = list[n + 1 - i], list[i] end
end

local function Beside(v, list, button)
    local id = button.facts and button.facts.id
    if not id or button == v.from then return false end
    local after
    for i = #list, 1, -1 do
        local f = list[i].facts
        if (f and f.id == id) or (list[i] == v.to and v.moving == id) then
            after = i
            break
        end
    end
    if not after then return false end
    for i = after + 1, #list do
        if not list[i].facts then
            spill[#spill + 1] = list[i]
            list[i] = button
            return true
        end
    end
    return false
end

local function Steady(v, key, list)
    if not Sections.Any(v.kind) then return list end
    local down = S.Get("fillTopDown")
    if not down then Reverse(list) end
    local ranks = v.ranks[key]
    if ranks then
        wipe(kept)
        wipe(joined)
        for _, button in ipairs(list) do
            if ranks[button] then kept[#kept + 1] = button else joined[#joined + 1] = button end
        end
        table.sort(kept, function(a, b) return ranks[a] < ranks[b] end)
        wipe(list)
        wipe(spill)
        for _, button in ipairs(kept) do list[#list + 1] = button end
        for _, button in ipairs(joined) do
            if not Beside(v, list, button) then spill[#spill + 1] = button end
        end
        for _, button in ipairs(spill) do list[#list + 1] = button end
        wipe(ranks)
    else
        ranks = {}
        v.ranks[key] = ranks
    end
    for i, button in ipairs(list) do ranks[button] = i end
    if not down then Reverse(list) end
    return list
end

function Layout.Forget(v)
    wipe(v.ranks)
end

local function Fill(v, list, columns, top, cat)
    local n, down, step = #list, S.Get("fillTopDown"), Grid.Step()
    for i, button in ipairs(list) do
        local at = down and i - 1 or n - i
        Place(v, button, v.pad + (at % columns) * step, top + math.floor(at / columns) * step, cat)
    end
    return Grid.Height(math.ceil(n / columns))
end

function Layout.Plain(v, bags, columns, top, only, drawn)
    Track(v, bags, only)
    local list = {}
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Draw(button, bag, drawn)
                Button.Free(button, nil)
                list[#list + 1] = button
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
    return Fill(v, list, columns, top)
end

local function SectionOf(v, button)
    return button.facts and Sections.Of(v.kind, Items.Fresh(button.facts))
end

local function Claim(v, bags, drawn, rest)
    for _, bag in ipairs(bags) do
        local size = Grid.Size(bag)
        Grid.Holder(v.content, bag)
        for slot = 1, size do
            local button = Grid.Slot(bag, slot)
            Draw(button, bag, drawn)
            Button.Free(button, nil)
            local id = SectionOf(v, button)
            local list = id and v.claims[id] or rest
            list[#list + 1] = button
        end
        Grid.HideFrom(bag, size + 1)
    end
end

local function Shelve(v, id, list, columns, top)
    local kind = v.kind
    local text = Sections.Name(kind, id)
    local open = #list > 0 and not Sections.Folded(kind, id)
    if not open then text = FOLDED:format(text, #list) end
    Header(v, KEY_SECTION .. id, text, v.pad, top, Grid.Width(columns), id, STORES.sections)
    top = top + C.LABEL_H
    if not open then
        for _, button in ipairs(list) do
            button:Hide()
            button.stamp, button.view, button.cat, button.spot = v.stamp, v, id, nil
        end
        return top
    end
    return top + Fill(v, list, columns, top, id)
end

function Layout.ByBag(v, bags, columns, top, drawn, tail)
    Track(v, bags)
    if tail then Track(v, tail) end
    local ordered = Sections.Ordered(v.kind)
    for _, list in pairs(v.claims) do wipe(list) end
    for _, section in ipairs(ordered) do
        v.claims[section.id] = v.claims[section.id] or {}
    end
    local main, rest = {}, {}
    Claim(v, bags, drawn, main)
    if tail then Claim(v, tail, drawn, rest) end
    local y = top
    for _, section in ipairs(ordered) do
        y = Shelve(v, section.id, v.claims[section.id], columns, y) + C.SECTION_GAP
    end
    y = y + Fill(v, Steady(v, "main", main), columns, y)
    if tail then
        if #main > 0 and #rest > 0 then y = y + Grid.Gap() end
        y = y + Fill(v, Steady(v, "rest", rest), columns, y)
    end
    v.from, v.to, v.moving = nil, nil, nil
    return y - top
end

function Layout.NeedsPlace(v, dirty)
    if v.emptied then return true end
    for bag in pairs(dirty) do
        if v.bags[bag] then
            for slot = 1, Grid.Size(bag) do
                local button = Grid.At(bag, slot)
                if not button or button.stamp ~= v.stamp then return true end
                local f = Items.Facts(bag, slot)
                if f and Sections.Of(v.kind, f) ~= button.cat then return true end
                if not f and button.cat and Sections.Folded(v.kind, button.cat) then return true end
            end
        end
    end
    return false
end

local function InOrder(a, b)
    local fa, fb = a.facts, b.facts
    for i = 1, #keys do
        local field, way = keys[i][1], keys[i][2]
        local x, y = fa[field], fb[field]
        if x ~= y then
            if x == nil then return false end
            if y == nil then return true end
            if way == UP then return x < y end
            return x > y
        end
    end
    if fa.id ~= fb.id then return fa.id < fb.id end
    return a.order < b.order
end

local function Group(v, id)
    local list = v.groups[id]
    if not list then
        list = {}
        v.groups[id] = list
    end
    return list
end

local function Gather(v, bags, only, drawn)
    for _, list in pairs(v.groups) do wipe(list) end
    local empty, order = Group(v, KEY_FREE), 0
    local mainOnly = S.Get("mainFree") and not only
    v.freeCount = 0
    for _, bag in ipairs(bags) do
        if not only or bag == only then
            local size = Grid.Size(bag)
            Grid.Holder(v.content, bag)
            for slot = 1, size do
                local button = Grid.Slot(bag, slot)
                Button.Free(button, nil)
                order = order + 1
                button.order = order
                if Draw(button, bag, drawn) and button.facts then
                    local f = Items.Fresh(button.facts)
                    f.category = nil
                    local id = Categories.Of(f)
                    f.category = Categories.Name(id):lower()
                    local list = Group(v, id)
                    list[#list + 1] = button
                else
                    empty[#empty + 1] = button
                    if not mainOnly or bag ~= C.REAGENT_BAG then v.freeCount = v.freeCount + 1 end
                end
            end
            Grid.HideFrom(bag, size + 1)
        end
    end
end

local function PlaceAll(v, list, w, left, top, cat)
    local step = Grid.Step()
    for i, button in ipairs(list) do
        local col, row = (i - 1) % w, math.floor((i - 1) / w)
        Place(v, button, left + col * step, top + row * step, cat, cat and i)
    end
end

local function SpotOf(button)
    local f = button.facts
    return f.locked and Categories.Spot(f.id)
end

local function BySpot(a, b)
    local sa, sb = SpotOf(a), SpotOf(b)
    if sa ~= sb then return sa < sb end
    return a.order < b.order
end

local function Spots(list)
    for i = #list, 1, -1 do
        if SpotOf(list[i]) then fixed[#fixed + 1] = table.remove(list, i) end
    end
    if #fixed == 0 then return end
    table.sort(fixed, BySpot)
    for _, button in ipairs(fixed) do table.insert(list, math.min(SpotOf(button), #list + 1), button) end
    wipe(fixed)
end

local function Box(cat, list, max)
    if #list == 0 or (cat and Categories.Folded(cat)) then return math.min(max, C.MIN_SECTION), 0 end
    local w = math.min(#list, max)
    return w, Grid.Height(math.ceil(#list / w))
end

local function Title(cat, text, list)
    if #list == 0 or (cat and Categories.Folded(cat)) then return FOLDED:format(text, #list) end
    return text
end

local function Flow(v, key, cat, text, list, columns, at, newRow)
    local w, h = Box(cat, list, columns)
    if at.x > 0 and (newRow or at.x + w > columns) then
        at.top, at.x, at.lineH = at.top + at.lineH + C.SECTION_GAP, 0, 0
    end
    local left = v.pad + at.x * Grid.Step()
    Header(v, key, Title(cat, text, list), left, at.top, Grid.Width(w), cat)
    if h > 0 then PlaceAll(v, list, w, left, at.top + C.LABEL_H, cat) end
    at.lineH = math.max(at.lineH, C.LABEL_H + h)
    at.x = at.x + w + 1
end

local function Stack(v, key, cat, text, list, columns, cols)
    local k = #cols.tops
    local w = math.max(1, math.floor((columns + 1) / k) - 1)
    local pick = 1
    for i = 2, k do
        if cols.tops[i] < cols.tops[pick] then pick = i end
    end
    local bw, h = Box(cat, list, w)
    local left = v.pad + (pick - 1) * (w + 1) * Grid.Step()
    local top = cols.tops[pick]
    Header(v, key, Title(cat, text, list), left, top, Grid.Width(bw), cat)
    if h > 0 then PlaceAll(v, list, bw, left, top + C.LABEL_H, cat) end
    cols.tops[pick] = top + C.LABEL_H + h + C.SECTION_GAP
end

local function HideStale(button)
    if button.stamp ~= stale then button:Hide() end
end

local function Free(v)
    local empty = v.groups[KEY_FREE]
    if #empty == 0 then return nil end
    if S.Get("foldEmpty") then
        if v.freeCount == 0 then return nil end
        Button.Free(empty[1], v.freeCount)
        return { empty[1] }
    end
    return empty
end

function Layout.Categories(v, bags, columns, top, only, drawn)
    Track(v, bags, only)
    Gather(v, bags, only, drawn)
    local mode = S.Get("layout")
    keys = SECTION_ORDERS[S.Get("sortOrder")] or SECTION_ORDERS.type
    local at = { x = 0, top = top, lineH = 0 }
    local cols = { tops = {} }
    for i = 1, C.FLOW_COLUMNS do cols.tops[i] = top end
    local function Put(key, cat, text, list)
        if cat then
            table.sort(list, InOrder)
            Spots(list)
        end
        if mode == "columns" then
            Stack(v, key, cat, text, list, columns, cols)
        else
            Flow(v, key, cat, text, list, columns, at, mode == "rows" or (cat and Categories.Breaks(cat)))
        end
    end
    for _, cat in ipairs(Categories.Ordered()) do
        local list = v.groups[cat.id]
        if list and #list > 0 then
            Put(cat.id, cat.id, Categories.Name(cat.id), list)
        elseif Categories.IsCustom(cat.id) and not Categories.Hidden(cat.id) then
            Put(cat.id, cat.id, Categories.Name(cat.id), Group(v, cat.id))
        end
    end
    local free = Free(v)
    if free then Put(KEY_FREE, nil, TEXT_FREE, free) end
    stale = v.stamp
    Grid.Each(HideStale, v.bags)
    if mode == "columns" then
        local bottom = top
        for _, t in ipairs(cols.tops) do bottom = math.max(bottom, t - C.SECTION_GAP) end
        return bottom - top
    end
    return at.top + at.lineH - top
end

local function Lit(button, bag)
    if B.focus and B.focus ~= bag then return false end
    if not B.matcher then return true end
    local f = button.facts or Items.Facts(bag, button:GetID())
    return f ~= nil and B.matcher(f)
end

local function DimOne(button, bag)
    Button.Dim(button, not Lit(button, bag))
end

function Layout.Dim(v)
    Grid.Each(DimOne, v.bags)
end

function Layout.DimAll()
    for _, v in ipairs(views) do
        if v.content:IsVisible() then Layout.Dim(v) end
    end
end
