-- Button.lua: one item button, made from the game's bag button so a click uses the item as the game's own would, with its marks, and which button an item was dragged from and to.
local ns = _G.NaowhForever

local GetContainerItemInfo = C_Container.GetContainerItemInfo
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo

local B = ns.Bags
local S = B.Settings
local C = B.C
local T = ns.THEME
local St = ns.Shared.Style
local Items, Themes = B.Items, B.Themes

local TEMPLATE = "ContainerFrameItemButtonTemplate"
local NAME = "NaowhForeverBagsSlot%d_%d"
local SLOT_ALPHA = 0.6
local AMMO, SOUL = 3, 4
local COOLDOWN_FONT = "NaowhForeverBagsCooldownFont"
local NORMAL_RATIO = 64 / C.SLOT
local OVERLAYS = { "IconBorder", "IconOverlay", "IconOverlay2", "IconQuestTexture", "Highlight",
    "PushedTexture", "HighlightTexture", "NewItemTexture", "flash" }
local MARK_LEVEL = 6
local TEXT_BOE = ns.L("BoE")
local PAD_KEYS = { PAD1 = "LeftButton", PAD3 = "RightButton" }
local PAD_HINTS = {
    { keys = { "DIRPAD" }, text = ns.L("Move") },
    { keys = { "PAD1" }, text = ns.L("Pick Up") },
    { keys = { "PAD3" }, text = ns.L("Use") },
    { keys = { "PAD4" }, text = ns.L("Menu") },
    { keys = { "PADLSHOULDER", "PADRSHOULDER" }, text = ns.L("Bags") },
    { keys = { "PAD2" }, text = ns.L("Back") },
}

local onMenu, onDrop, held, cooldownFont

local Button = {}
B.Button = Button

local function Moved(button)
    local kind, itemID = GetCursorInfo()
    if kind == "item" then
        held = button.facts and button.facts.id == itemID and button or nil
        return
    end
    local from = held
    held = nil
    if from and from ~= button and onDrop and not IsModifierKeyDown() then onDrop(from, button) end
end

local function OnClick(button, mouse)
    if mouse == "RightButton" and IsAltKeyDown() and onMenu and button.facts then onMenu(button) end
    if mouse == "LeftButton" then Moved(button) end
end

local function PadMenu(button)
    if onMenu and button.facts then onMenu(button) end
end

function Button.OnMenu(fn)
    onMenu = fn
end

function Button.OnDrop(fn)
    onDrop = fn
end

function Button.Take()
    local from = held
    held = nil
    return from
end

local function Marks(button)
    local set = CreateFrame("Frame", nil, button)
    set:SetAllPoints()
    set:SetFrameLevel(button:GetFrameLevel() + MARK_LEVEL)
    set.level = ns.Font(set, C.MARK_SIZE, "OUTLINE", T.fg)
    set.level:SetPoint("BOTTOMRIGHT", -C.MARK_IN, C.MARK_IN)
    set.bind = ns.Font(set, C.MARK_SIZE, "OUTLINE", T.accent)
    set.bind:SetPoint("TOPLEFT", C.MARK_IN, -C.MARK_IN)
    set.bind:SetText(TEXT_BOE)
    set.junk = set:CreateTexture(nil, "OVERLAY")
    set.junk:SetAtlas(St.SCRAP_ATLAS)
    set.junk:SetSize(C.MARK_ICON, C.MARK_ICON)
    set.junk:SetPoint("TOPRIGHT", -C.MARK_IN, -C.MARK_IN)
    set.lock = set:CreateTexture(nil, "OVERLAY")
    set.lock:SetTexture(St.LOCK)
    set.lock:SetSize(C.MARK_ICON, C.MARK_ICON)
    set.lock:SetPoint("BOTTOMLEFT", C.MARK_IN, C.MARK_IN)
    return set
end

function Button.Theme(button)
    local c = Themes.Slot()
    button.bg:SetColorTexture(c.r, c.g, c.b, SLOT_ALPHA)
end

local function Specialty(bag)
    if not S.Get("specialtyColors") then return end
    if bag == C.REAGENT_BAG then return S.Get("reagentColor") end
    local _, family = C_Container.GetContainerNumFreeSlots(bag)
    if not family or family == 0 then return end
    if bit.band(family, AMMO) ~= 0 then return S.Get("ammoColor") end
    return S.Get(family == SOUL and "soulColor" or "otherColor")
end

function Button.Edge(button, quality, color)
    if S.Get("squareIcons") then
        button.IconBorder:Hide()
        color = color or ITEM_QUALITY_COLORS[quality] or T.line
    end
    if color then
        button.rim = button.rim or ns.Border(button, color)
        button.rim:SetColor(color.r, color.g, color.b, 1)
    elseif button.rim then
        button.rim:SetColor(0, 0, 0, 0)
    end
end

local function Crop(texture, crop)
    texture:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
end

function Button.Texture(button, texture)
    SetItemButtonTexture(button, texture)
    if button.square then Crop(button.icon, C.ICON_ZOOM) end
end

function Button.LevelFont(text)
    ns.Shared.Parts.HudFont(text, S.Get("font"), S.Get("markSize"), "OUTLINE")
end

local function CooldownFont(cooldown)
    cooldownFont = cooldownFont or CreateFont(COOLDOWN_FONT)
    cooldownFont:SetFont(ns.UI.FontPath(S.Get("font")), S.Get("cooldownSize"), "OUTLINE")
    cooldown:SetCountdownFont(COOLDOWN_FONT)
end

function Button.Size(button)
    local size = S.Get("slotSize")
    button:SetSize(size, size)
    local square = S.Get("squareIcons")
    button.NormalTexture:SetSize(size * NORMAL_RATIO, size * NORMAL_RATIO)
    if square ~= button.square then
        local change = square and "RemoveMaskTexture" or "AddMaskTexture"
        button.icon[change](button.icon, button.Mask)
        button.NormalTexture[change](button.NormalTexture, button.Mask)
        button.PushedTexture[change](button.PushedTexture, button.Mask)
        button.square = square
    end
    button.NormalTexture:SetAlpha(square and 0 or 1)
    local font, stack = S.Get("font"), S.Get("stackSize")
    local path, height, flags = unpack(button.stackFont)
    button.Count:SetFont(font ~= "" and ns.UI.FontPath(font) or path, stack > 0 and stack or height, flags)
    if not button.marks then return end
    Crop(button.IconQuestTexture, square and C.ICON_ZOOM or 0)
    Button.LevelFont(button.marks.level)
    Button.LevelFont(button.marks.bind)
    CooldownFont(button.Cooldown)
end

function Button.Dress(button)
    button.stackFont = { button.Count:GetFont() }
    button.square = false
    button.Count:ClearAllPoints()
    button.Count:SetPoint("BOTTOMRIGHT", -C.MARK_IN, C.MARK_IN)
    for _, key in ipairs(OVERLAYS) do
        local region = button[key]
        if region then
            region:ClearAllPoints()
            region:SetAllPoints(button)
        end
    end
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    Button.Theme(button)
end

function Button.New(holder, bag, slot)
    local button = CreateFrame("ItemButton", NAME:format(bag, slot), holder, TEMPLATE)
    button:SetID(slot)
    Button.Dress(button)
    button.padSecure, button.padHints, button.padMenu = PAD_KEYS, PAD_HINTS, PadMenu
    button.marks = Marks(button)
    button:HookScript("OnClick", OnClick)
    button:HookScript("OnDragStart", Moved)
    button:HookScript("OnReceiveDrag", Moved)
    Button.Size(button)
    return button
end

local function TheyDrawLevel()
    return ns.BiS ~= nil and ns.BiS.On() and ns.QoLSettings.Get("bisBagMarks") == true
end

local function TheyDrawJunk()
    return ns.ScrapMarker ~= nil and ns.ScrapMarker.On() and ns.QoLSettings.Get("scrapMarkerShow") == true
end

function Button.Mark(button, f)
    local set = button.marks
    if not f then return set:Hide() end
    set:Show()
    local level = S.Get("markLevel") and f.ilvl and f.ilvl > 1 and not TheyDrawLevel()
    set.level:SetText(level and f.ilvl or "")
    if level then
        local c = f.quality and ITEM_QUALITY_COLORS[f.quality] or T.fg
        set.level:SetTextColor(c.r, c.g, c.b)
    end
    set.bind:SetShown(S.Get("markBound") and f.boe == true)
    set.junk:SetShown(S.Get("markJunk") and f.junk == true and not TheyDrawJunk())
    set.lock:SetShown(S.Get("markLock") and f.locked == true)
end

function Button.Draw(button)
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local info = GetContainerItemInfo(bag, slot)
    local quality = info and info.quality
    Button.Texture(button, info and info.iconFileID)
    SetItemButtonCount(button, info and info.stackCount or 0)
    SetItemButtonDesaturated(button, info and info.isLocked)
    button:SetItemButtonQuality(quality, info and info.hyperlink)
    local quest = info and GetContainerItemQuestInfo(bag, slot)
    local wanted = quest and (quest.isQuestItem or quest.questID)
    Button.Edge(button, quality, wanted and S.Get("squareIcons") and St.FOREVER_GOLD_RGB or Specialty(bag))
    button:UpdateCooldown(info ~= nil)
    button:UpdateNewItem(quality)
    button:UpdateJunkItem(quality, info and info.hasNoValue)
    button:UpdateQuestItem(quest and quest.isQuestItem, quest and quest.questID, quest and quest.isActive)
    button.facts = info and Items.Facts(bag, slot) or nil
    Button.Mark(button, button.facts)
    return info ~= nil
end

function Button.Free(button, n)
    local text = button.freeText
    if not n then
        if text then text:Hide() end
        return
    end
    if not text then
        text = ns.Font(button, S.Get("freeSize"), "OUTLINE", T.muted)
        text:SetPoint("CENTER")
        button.freeText = text
    end
    ns.Shared.Parts.HudFont(text, S.Get("font"), S.Get("freeSize"), "OUTLINE")
    text:SetText(n)
    text:Show()
end

function Button.Dim(button, dim)
    button:SetAlpha(dim and (Themes.Dim() or C.DIM_ALPHA) or 1)
end

function Button.Cooldown(button)
    button:UpdateCooldown(button:HasItem())
end

function Button.Locked(button)
    local info = GetContainerItemInfo(button:GetParent():GetID(), button:GetID())
    SetItemButtonDesaturated(button, info and info.isLocked)
end
