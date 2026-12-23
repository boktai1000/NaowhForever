-- BagBar.lua: a row of bag slots with how full each is: hover lights a bag's items, a click shows only that bag, and bags drag on and off.
local ns = _G.NaowhForever

local GetContainerNumSlots = C_Container.GetContainerNumSlots
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo
local ContainerIDToInventoryID = C_Container.ContainerIDToInventoryID
local PickupContainerItem = C_Container.PickupContainerItem

local B = ns.Bags
local C = B.C
local T = ns.THEME

local S = B.Settings
local EDGE_OUT = 1
local WHITE = { r = 1, g = 1, b = 1 }
local TITLE_GAP, ARROW_SIZE = 10, 18
local COUNT_INSET = 1
local TEXT_CAPACITY = ns.L("%d of %d slots free")
local TEXT_SHOW_ONE = ns.L("Click to show only this bag.")
local TEXT_SHOW_ALL = ns.L("Click to show every bag.")
local TEXT_KEYRING_TIP = ns.L("Click to show your keyring.")
local TEXT_FREE = ns.L("%d free")
local TEXT_TOGGLE = ns.L("Bags")
local TEXT_TOGGLE_TIP = ns.L("Click to show or hide your bag slots.")
local TEXT_EMPTY = ns.L("Empty bag slot")
local TEXT_BACKPACK = ns.L("Backpack")
local TEXT_KEYRING = ns.L("Keyring")
local TEXT_BANK = ns.L("Bank")
local TEXT_UNBOUGHT = ns.L("Click to buy the next bank slot.")
local TEXT_IGNORE = ns.L("Ignore in Sort")
local TEXT_MENU_TIP = ns.L("Right-click for more.")
local KIND_BACKPACK, KIND_BAG, KIND_BANK, KIND_KEYRING = "backpack", "bag", "bank", "keyring"
local KIND_REAGENT, KIND_TOGGLE = "reagent", "toggle"
local EMPTY_ALPHA = 0.35
local REAGENT_RGB = { r = 0.35, g = 0.8, b = 0.45 }
local TEXT_REAGENT_EMPTY = ns.L("Reagent bag slot")
local TEXT_REAGENT_TIP = ns.L("Takes a reagent bag only.")
local BANK_SLOTS = Enum.BagIndex.Characterbanktab
local BUY_NAME = "NaowhForeverBuyBankSlot%d"

local BagBar = {}
B.BagBar = BagBar

function BagBar.AlignTitle(window, header)
    window.title:ClearAllPoints()
    if window.forever then
        window.title:SetPoint("LEFT", window, "TOPLEFT", ns.Shared.Style.FOREVER_PORTRAIT_ROOM, -header / 2)
    else
        window.logo:ClearAllPoints()
        window.logo:SetPoint("LEFT", window, "TOPLEFT", C.BAG_PAD, -header / 2)
        window.title:SetPoint("LEFT", window.logo, "RIGHT", TITLE_GAP, 0)
    end
end

function BagBar.Arrow(window, summary, onClick)
    local arrow = CreateFrame("Button", nil, window)
    arrow:SetSize(C.BAR_ARROW_W, C.BAR_SLOT)
    arrow:SetPoint("RIGHT", summary, "LEFT")
    arrow.label = ns.Font(arrow, ARROW_SIZE, nil, WHITE)
    arrow.label:SetPoint("CENTER")
    arrow:SetScript("OnClick", onClick)
    return arrow
end

local function Menu(button)
    if button.size == 0 then return end
    local bag = button.bag
    ns.ContextMenu(button, function(_, root)
        root:CreateCheckbox(TEXT_IGNORE, function() return B.Sorter.Ignored(bag) end,
            function() B.Sorter.SetIgnored(bag, not B.Sorter.Ignored(bag)) end)
    end)
end

local function Holding()
    return GetCursorInfo() == "item"
end

local function Bagish(button)
    return button.kind == KIND_BAG or button.kind == KIND_REAGENT
end

local function Put(button)
    if button.kind == KIND_BACKPACK then
        PutItemInBackpack()
    elseif Bagish(button) then
        PutItemInBag(button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot then
        PickupContainerItem(BANK_SLOTS, button.bankSlot)
    end
end

local function Pickup(button)
    if Bagish(button) then
        PickupBagFromSlot(button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot then
        PickupContainerItem(BANK_SLOTS, button.bankSlot)
    end
end

local function OnClick(button, mouse)
    if Holding() then return Put(button) end
    if mouse == "RightButton" then return Menu(button) end
    button.bar.onPick(button.bag, button.kind)
end

local function OnEnter(button)
    if button.bar.enter then button.bar.enter() end
    GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
    if Bagish(button) and GetInventoryItemTexture("player", button.inv) then
        GameTooltip:SetInventoryItem("player", button.inv)
    elseif button.kind == KIND_BANK and button.bankSlot and GetContainerItemInfo(BANK_SLOTS, button.bankSlot) then
        GameTooltip:SetBagItem(BANK_SLOTS, button.bankSlot)
    elseif button.kind == KIND_BACKPACK then
        GameTooltip:SetText(TEXT_BACKPACK)
    elseif button.kind == KIND_KEYRING then
        GameTooltip:SetText(TEXT_KEYRING)
    elseif button.kind == KIND_TOGGLE then
        local free, total = button.bar.free()
        GameTooltip:SetText(total and TEXT_BANK or TEXT_TOGGLE)
        GameTooltip:AddLine(total and TEXT_CAPACITY:format(free, total) or TEXT_FREE:format(free), 1, 1, 1)
    elseif button.kind == KIND_BANK then
        GameTooltip:SetText(button.bought and TEXT_BANK or TEXT_UNBOUGHT)
    elseif button.kind == KIND_REAGENT then
        GameTooltip:SetText(TEXT_REAGENT_EMPTY)
        GameTooltip:AddLine(TEXT_REAGENT_TIP, 1, 1, 1, true)
    else
        GameTooltip:SetText(TEXT_EMPTY)
    end
    if button.kind == KIND_KEYRING then
        GameTooltip:AddLine(TEXT_KEYRING_TIP, 1, 1, 1, true)
    elseif button.kind == KIND_TOGGLE and not button.bar.empty then
        GameTooltip:AddLine(TEXT_TOGGLE_TIP, 1, 1, 1, true)
    elseif button.size > 0 then
        GameTooltip:AddLine(button.bar.only == button.bag and TEXT_SHOW_ALL or TEXT_SHOW_ONE, 1, 1, 1, true)
        GameTooltip:AddLine(TEXT_MENU_TIP, 1, 1, 1, true)
    end
    GameTooltip:Show()
    if button.size > 0 then button.bar.onHover(button.bag) end
end

local function OnLeave(button)
    if button.bar.leave then button.bar.leave() end
    GameTooltip:Hide()
    button.bar.onHover(nil)
end

local function New(bar)
    local button = CreateFrame("Button", nil, bar)
    button:SetSize(C.BAR_SLOT, C.BAR_SLOT)
    button.bar = bar
    ns.Solid(button, "BACKGROUND", T.panel, 1):SetAllPoints()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.count = ns.Font(button, S.Get("bagCountSize"), "OUTLINE", T.fg)
    button.count:SetPoint("BOTTOMRIGHT", -COUNT_INSET, COUNT_INSET)
    button.edge = CreateFrame("Frame", nil, button)
    button.edge:SetPoint("TOPLEFT", -EDGE_OUT, EDGE_OUT)
    button.edge:SetPoint("BOTTOMRIGHT", EDGE_OUT, -EDGE_OUT)
    ns.Border(button.edge, T.accent)
    button.reagent = CreateFrame("Frame", nil, button)
    button.reagent:SetAllPoints()
    ns.Border(button.reagent, REAGENT_RGB)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", OnClick)
    button:SetScript("OnEnter", OnEnter)
    button:SetScript("OnLeave", OnLeave)
    button:SetScript("OnDragStart", Pickup)
    button:SetScript("OnReceiveDrag", Put)
    return button
end

local function EnterBuy(buy)
    OnEnter(buy.slot)
end

local function LeaveBuy(buy)
    OnLeave(buy.slot)
end

local function SetBuy(button, index)
    local buying = button.kind == KIND_BANK and not button.bought
    button.padSkip = buying or nil
    if buying and not button.buy then
        local buy = CreateFrame("Button", BUY_NAME:format(index), button.bar, B.BuySlots.TEMPLATE)
        buy.slot = button
        buy:SetAllPoints(button)
        buy:SetFrameLevel(button.edge:GetFrameLevel() + 1)
        buy:SetScript("OnEnter", EnterBuy)
        buy:SetScript("OnLeave", LeaveBuy)
        button.buy = B.BuySlots.Wire(buy)
    end
    if button.buy then button.buy:SetShown(buying) end
end

local function EnterBar(bar)
    if bar.enter then bar.enter() end
end

local function LeaveBar(bar)
    if bar.leave then bar.leave() end
end

function BagBar.New(parent, onPick, onHover)
    local bar = CreateFrame("Frame", nil, parent)
    bar.buttons, bar.onPick, bar.onHover = {}, onPick, onHover
    bar:SetHeight(C.BAR_SLOT)
    bar:SetMouseMotionEnabled(true)
    bar:SetScript("OnEnter", EnterBar)
    bar:SetScript("OnLeave", LeaveBar)
    return bar
end

local function Icon(button)
    if button.kind == KIND_BACKPACK then return C.BACKPACK_ICON end
    if button.kind == KIND_KEYRING then return C.KEYRING_ICON end
    if button.kind == KIND_TOGGLE then return C.TOGGLE_ICON end
    if Bagish(button) then return GetInventoryItemTexture("player", button.inv) or C.EMPTY_BAG_ICON end
    local info = button.bankSlot and GetContainerItemInfo(BANK_SLOTS, button.bankSlot)
    if info then return info.iconFileID end
    return button.bankSlot and C.EMPTY_BAG_ICON or C.BANK_ICON
end

local function Quality(button)
    if Bagish(button) then return GetInventoryItemQuality("player", button.inv) end
    local info = button.bankSlot and GetContainerItemInfo(BANK_SLOTS, button.bankSlot)
    return info and info.quality
end

local function Square(button)
    local square = S.Get("squareIcons")
    local crop = square and button.kind ~= KIND_KEYRING and C.ICON_ZOOM or 0
    button.icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
    if square then
        local color = ITEM_QUALITY_COLORS[Quality(button)] or T.line
        button.rim = button.rim or ns.Border(button, color)
        button.rim:SetColor(color.r, color.g, color.b, 1)
    elseif button.rim then
        button.rim:SetColor(0, 0, 0, 0)
    end
end

local function Paint(button)
    local icon = Icon(button)
    local empty = icon == C.EMPTY_BAG_ICON
    button.icon:SetTexture(icon)
    button.icon:SetDesaturated(empty or (button.kind == KIND_BANK and not button.bought))
    button.icon:SetAlpha(empty and EMPTY_ALPHA or 1)
    if empty and button.kind == KIND_REAGENT then
        button.icon:SetVertexColor(REAGENT_RGB.r, REAGENT_RGB.g, REAGENT_RGB.b)
    else
        button.icon:SetVertexColor(1, 1, 1)
    end
    button.icon:SetBlendMode(button.kind == KIND_KEYRING and "ADD" or "BLEND")
    Square(button)
    button.reagent:SetShown(button.kind == KIND_REAGENT)
    local size = (button.kind == KIND_KEYRING or button.kind == KIND_TOGGLE) and 0 or GetContainerNumSlots(button.bag)
    button.size = size
    if button.kind == KIND_TOGGLE then
        local free, total = button.bar.free()
        if not total then
            button.count:SetText(free)
        elseif free ~= button.lastFree or total ~= button.lastTotal then
            button.lastFree, button.lastTotal = free, total
            button.count:SetScale(1)
            button.count:SetText(free .. "/" .. total)
            local room = C.BAR_SLOT - COUNT_INSET * 2
            local width = button.count:GetUnboundedStringWidth()
            if width > room then button.count:SetScale(room / width) end
        end
    elseif size > 0 then
        button.count:SetText(size - (GetContainerNumFreeSlots(button.bag) or 0) .. "/" .. size)
    else
        button.count:SetText("")
    end
    button.edge:SetShown(button.bar.only == button.bag or (button.kind == KIND_TOGGLE and button.bar.expanded == true))
end

local function Kind(bag)
    if bag == Enum.BagIndex.Backpack then return KIND_BACKPACK end
    if bag == C.KEYRING then return KIND_KEYRING end
    if bag == C.BAG_TOGGLE then return KIND_TOGGLE end
    if bag == C.REAGENT_BAG then return KIND_REAGENT end
    if bag >= Enum.BagIndex.CharacterBankTab_1 then return KIND_BANK end
    return KIND_BAG
end

function BagBar.Step(list, only, dir)
    local at = 0
    for i, bag in ipairs(list) do
        if bag == only then at = i end
    end
    return list[(at + dir) % (#list + 1)]
end

function BagBar.Width(bags)
    return math.max(0, #bags * (C.BAR_SLOT + C.BAR_GAP) - C.BAR_GAP)
end

function BagBar.Set(bar, bags, bought, deferPaint)
    for i, bag in ipairs(bags) do
        local button = bar.buttons[i] or New(bar)
        bar.buttons[i] = button
        ns.Shared.Parts.HudFont(button.count, S.Get("font"), S.Get("bagCountSize"), "OUTLINE")
        button.bag, button.kind = bag, Kind(bag)
        button.lastFree, button.lastTotal = nil, nil
        button.inv = Bagish(button) and ContainerIDToInventoryID(bag) or nil
        local bankSlot = bag - Enum.BagIndex.CharacterBankTab_1 + 1
        button.bankSlot = bag > Enum.BagIndex.CharacterBankTab_1 and bag <= Enum.BagIndex.CharacterBankTab_9
            and bankSlot or nil
        button.bought = not bought or bought[bag] == true
        SetBuy(button, i)
        button:ClearAllPoints()
        button:SetPoint("LEFT", bar, "LEFT", (i - 1) * (C.BAR_SLOT + C.BAR_GAP), 0)
        button:Show()
    end
    for i = #bags + 1, #bar.buttons do
        bar.buttons[i]:Hide()
        if bar.buttons[i].buy then bar.buttons[i].buy:Hide() end
    end
    bar:SetWidth(math.max(1, BagBar.Width(bags)))
    if not deferPaint then BagBar.Paint(bar) end
end

function BagBar.Paint(bar)
    for _, button in ipairs(bar.buttons) do
        if button:IsShown() then Paint(button) end
    end
end

