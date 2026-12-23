-- Bar.lua: the Raid Debuffs bar on Blizzard's AuraContainer, one aura slot over each picked debuff's missing icon, with its events and Unlock Mode.
local ns = _G.NaowhForever

local RD = ns.RaidDebuffs
local S = RD.Settings
local St = RD.Style
local UI = ns.UI
local SPELLS = ns.RaidDebuffSpells

local BORDER, ICON_CROP, ICON_GAP, BLACK = St.BORDER, St.ICON_CROP, St.ICON_GAP, St.BLACK
local SLOT_LIFT, MISSING_ALPHA, PRESENT_DIM, MISSING_RGB = St.SLOT_LIFT, St.MISSING_ALPHA, St.PRESENT_DIM, St.RED_RGB
local FILTER = "HARMFUL"
local UNIT = "target"
local FRAME_NAME = "NaowhForeverRaidDebuffs"
local MOVER_LABEL = "Raid Debuffs"
local CARD = RD.PAGE .. ":bar"
local FADES = { GROUP_ROSTER_UPDATE = true, UNIT_FACTION = true, UNIT_FLAGS = true,
    PLAYER_ENTERING_WORLD = true, ZONE_CHANGED_NEW_AREA = true }
local PVP = { pvp = true, arena = true }

local Icon = ns.Shared.AuraIcon(S, St)
RD.Icon = Icon

local holder, container, unlocked
local cells, slots = {}, {}
local events = CreateFrame("Frame")

local function InitButton(button)
    Icon.New(button)
    button.aura = true
    button:SetIcon(button.icon)
    button:SetDurationCooldown(button.swipe)
    button:SetApplicationCount(button.countText)
    button:EnableMouse(false)
end

local function NewCell(entry)
    local cell = CreateFrame("Frame", nil, holder)
    local ground = cell:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ground:SetColorTexture(BLACK.r, BLACK.g, BLACK.b, 1)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", BORDER, -BORDER)
    cell.icon:SetPoint("BOTTOMRIGHT", -BORDER, BORDER)
    cell.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    cell.icon:SetTexture(entry.icon)
    cell.edge = ns.Border(cell, BLACK)
    return cell
end

local function SavePosition(pos)
    S.Set("pos", pos)
end

local function Build()
    holder = CreateFrame("Frame", FRAME_NAME, UIParent)
    holder:SetMovable(true)
    holder:SetClampedToScreen(true)
    container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
    container:SetPoint("TOPLEFT")
    container:SetFrameLevel(holder:GetFrameLevel() + SLOT_LIFT)
    container:SetUnit(UNIT)
    for _, entry in ipairs(SPELLS) do
        local cell = NewCell(entry)
        local slot = container:AddAuraSlot(entry.key, FILTER, {
            candidateFilters = { includeSpellIDs = entry.ids }, initializeFrame = InitButton,
            sortMethod = AuraContainerSortMethod.ExpirationOnly, sortDirection = AuraContainerSortDirection.Reverse,
        })
        slot:SetAllPoints(cell)
        cells[entry.key], slots[entry.key] = cell, slot
    end
    holder.mover = UI.AttachMover(holder, MOVER_LABEL, SavePosition, RD.PAGE, CARD)
end

local fonts = {}

local function FontPath(name)
    return name and name ~= "" and UI.FontPath(name) or ns.UIFontPath()
end

local function TextSize(value, ratio)
    if type(value) == "number" and value > 0 then return value end
    return Icon.TextSize(ratio)
end

local function ResolveFonts()
    fonts.timerFont = FontPath(S.Get("timerFont"))
    fonts.stackFont = FontPath(S.Get("stackFont"))
    fonts.timerSize = TextSize(S.Get("timerSize"), St.TIME_SIZE)
    fonts.stackSize = TextSize(S.Get("stackSize"), St.COUNT_SIZE)
end

local function SetCountdownFont(slot)
    local countdown = slot.swipe:GetCountdownFontString()
    countdown:SetFont(fonts.timerFont, fonts.timerSize, St.OUTLINE)
end

local glowOptions, glowSize, glowAt

local function GlowOptions(size, at)
    if glowSize ~= size or glowAt ~= at then
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, CreateColor(1, 1, 1, 1))
        curve:AddPoint(at, CreateColor(1, 1, 1, 0))
        local side = math.floor(size * St.GLOW_SCALE)
        glowOptions = {
            textFormat = { formatString = St.GLOW_MARKUP:format(side, side), components = {} },
            textColor = { curve = curve, property = Enum.DurationTextBindingProperty.RemainingDuration },
        }
        glowSize, glowAt = size, at
    end
    return glowOptions
end

local function StyleText(slot, entry, size)
    local steady = S.Get("warnGlow") and S.Get("warn") and S.Get("timer")
    local glow = steady and (not S.Get("classGlow") or RD.MyClass(entry))
    if slot.glowText and not glow then
        slot.glowText:Hide()
        slot.swipe:SetHideCountdownNumbers(true)
    end
    Icon.Style(slot, steady, glow, fonts)
    slot.timeText:ClearAllPoints()
    slot.timeText:SetPoint("CENTER")
    local point, inset = S.Get("stackPoint"), St.TEXT_INSET
    if not RD.STACK_POINTS[point] then point = "TOPRIGHT" end
    local x = point:find("LEFT") and inset or point:find("RIGHT") and -inset or 0
    local y = point:find("BOTTOM") and inset or point:find("TOP") and -inset or 0
    slot.countText:ClearAllPoints()
    slot.countText:SetPoint(point, x, y)
    if not glow then return end
    if not slot.glowText then
        slot.glowText = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        slot.glowText:SetPoint("CENTER")
        slot.swipe:SetMinimumCountdownDuration(0)
        slot.swipe:SetCountdownFormatter(Icon.Formatter())
    end
    slot.timeText:Hide()
    slot.swipe:SetHideCountdownNumbers(false)
    SetCountdownFont(slot)
    slot.glowText:Show()
    local options = GlowOptions(size, S.Get("warnAt"))
    if slot.timerSignature ~= options then
        slot.timerSignature = options
        slot:SetDurationText(slot.glowText, options)
    end
end

local function PaintCell(cell, slot, entry, size, x, y, corner)
    local lit = S.Get("highlightMissing") or S.Get("missingOnly")
    local edge = lit and MISSING_RGB or BLACK
    cell:SetSize(size, size)
    cell:ClearAllPoints()
    cell:SetPoint(corner, holder, corner, x, y)
    cell.icon:SetDesaturated(not lit)
    cell.icon:SetAlpha(lit and 1 or MISSING_ALPHA)
    cell.edge:SetColor(edge.r, edge.g, edge.b, 1)
    StyleText(slot, entry, size)
    slot.icon:SetDesaturated(lit)
    slot.icon:SetAlpha(lit and PRESENT_DIM or 1)
end

local missingOnly, pending, byPlayer
local ordered, casters, expires = {}, {}, {}
local MAX_AURAS = 255

local spellsByID

local function IndexSpells()
    if spellsByID then return end
    spellsByID = {}
    for _, entry in ipairs(SPELLS) do
        for id in pairs(entry.ids) do
            local keys = spellsByID[id] or {}
            keys[#keys + 1] = entry.key
            spellsByID[id] = keys
        end
    end
end

local function ReadCasters()
    for _, entry in ipairs(ordered) do
        casters[entry.key], expires[entry.key] = nil, nil
    end
    if not UnitExists(UNIT) then return end
    for i = 1, MAX_AURAS do
        local aura = C_UnitAuras.GetAuraDataByIndex(UNIT, i, FILTER)
        if issecretvalue(aura) then return false end
        if not aura then break end
        local id = aura.spellId
        if issecretvalue(id) then return false end
        local keys = spellsByID[id]
        if keys then
            local source, expiration = aura.sourceUnit, aura.expirationTime
            if issecretvalue(expiration) then return false end
            local name = not issecretvalue(source) and source and UnitName(source)
            if issecretvalue(name) then name = nil end
            for _, key in ipairs(keys) do
                if not expires[key] or (expiration or 0) > expires[key] then
                    expires[key] = expiration or 0
                    casters[key] = name or nil
                end
            end
        end
    end
end

local function ByPlayer(a, b)
    local first, second = casters[a.key], casters[b.key]
    if first == second then return a.label < b.label end
    if not first then return false end
    return not second or first < second
end

local function Position(n, columns, left, size)
    local step = size + ICON_GAP
    return (left and -step or step) * (n % columns), -math.floor(n / columns) * step, left and "TOPRIGHT" or "TOPLEFT"
end

local function UpdatePlayers()
    if not byPlayer or InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then return end
    if ReadCasters() == false then return end
    table.sort(ordered, ByPlayer)
    local columns, left, size = math.max(1, S.Get("perRow")), S.Get("growLeft"), Icon.Size()
    for i, entry in ipairs(ordered) do
        local cell = cells[entry.key]
        if cell.index ~= i then
            local x, y, corner = Position(i - 1, columns, left, size)
            cell:ClearAllPoints()
            cell:SetPoint(corner, holder, corner, x, y)
            cell.index = i
        end
    end
end

local function SyncAuras()
    pending = false
    UpdatePlayers()
    if not missingOnly then return end
    if C_Secrets.ShouldAurasBeSecret() then
        container:SetAlpha(1)
        for _, cell in pairs(cells) do cell:SetAlpha(1) end
        return
    end
    container:SetAlpha(0)
    for key, slot in pairs(slots) do
        cells[key]:SetAlphaFromBoolean(slot:IsShown(), 0, 1)
    end
end

local function QueueSync()
    if not (missingOnly or byPlayer) or pending then return end
    pending = true
    C_Timer.After(0, SyncAuras)
end

local function Layout()
    ResolveFonts()
    local columns = math.max(1, S.Get("perRow"))
    local left = S.Get("growLeft")
    missingOnly = S.Get("missingOnly") and not unlocked
    container:SetAlpha(missingOnly and 0 or 1)
    local size, n = Icon.Size(), 0
    local sort, first = S.Get("sortBy"), S.Get("firstSpell")
    for i = #ordered, 1, -1 do ordered[i] = nil end
    for _, entry in ipairs(SPELLS) do
        local on = RD.Picked(entry)
        container:SetAuraSlotEnabled(entry.key, on)
        cells[entry.key]:SetShown(on)
        if on then
            n = n + 1
            ordered[n] = entry
        end
    end
    byPlayer = sort == "player" and n > 1
    if byPlayer then IndexSpells() end
    if sort == "class" or sort == "spell" then
        table.sort(ordered, function(a, b)
            if sort == "class" and a.group ~= b.group then return a.group < b.group end
            if sort == "spell" and a.key ~= b.key then
                if a.key == first then return true end
                if b.key == first then return false end
            end
            return a.label < b.label
        end)
    end
    for i, entry in ipairs(ordered) do
        local cell = cells[entry.key]
        cell.index = i
        cell:SetAlpha(1)
        PaintCell(cell, slots[entry.key], entry, size, Position(i - 1, columns, left, size))
    end
    n = math.max(n, 1)
    local rows, width = math.ceil(n / columns), math.min(n, columns)
    holder:SetSize(width * (size + ICON_GAP) - ICON_GAP, rows * (size + ICON_GAP) - ICON_GAP)
end

local function Place()
    local pos = S.Get("pos")
    holder:ClearAllPoints()
    holder:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

local function Wanted()
    if unlocked then return true end
    local show = S.Get("show")
    local _, kind = IsInInstance()
    if show == "raid" and kind ~= "raid" then return false end
    if show == "group" and (not IsInGroup() or PVP[kind]) then return false end
    if not UnitExists(UNIT) then return false end
    local hostile = UnitCanAttack("player", UNIT)
    if issecretvalue and issecretvalue(hostile) then return true end
    return hostile == true
end

local function Fade()
    holder:SetAlpha(Wanted() and 1 or 0)
end

local function Hide()
    if not holder then return end
    missingOnly, byPlayer = false, false
    container:SetEnabled(false)
    holder:Hide()
    holder.mover:Hide()
end

local function Apply()
    RD.Migrate()
    if not RD.On() and not holder then
        events:UnregisterAllEvents()
        return
    end
    if InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        return
    end
    events:UnregisterAllEvents()
    if not RD.On() then return Hide() end
    if not holder then Build() end
    Layout()
    Place()
    container:SetEnabled(true)
    holder:Show()
    if byPlayer then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    if missingOnly or byPlayer then
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        events:RegisterUnitEvent("UNIT_AURA", UNIT)
        QueueSync()
    end
    holder.mover:SetShown(unlocked == true)
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterUnitEvent("UNIT_FACTION", UNIT)
    events:RegisterUnitEvent("UNIT_FLAGS", UNIT)
    Fade()
end

local function OnEvent(_, event)
    if event == "UNIT_AURA" then
        if (missingOnly or not InCombatLockdown()) and not C_Secrets.ShouldAurasBeSecret() then QueueSync() end
        return
    end
    if event == "ADDON_RESTRICTION_STATE_CHANGED" and missingOnly then SyncAuras() end
    if event == "PLAYER_TARGET_CHANGED" then
        container:UpdateAllAuras()
        QueueSync()
        return Fade()
    end
    if FADES[event] then return Fade() end
    Apply()
end

local function OnSettingChanged(key)
    if key == "pos" then return end
    if not fonts[key] or not RD.On() or InCombatLockdown() or C_Secrets.ShouldAurasBeSecret() then
        return Apply()
    end
    ResolveFonts()
    for _, entry in ipairs(ordered) do
        local slot = slots[entry.key]
        Icon.SetFonts(slot, fonts)
        if slot.glowText and slot.glowText:IsShown() then SetCountdownFont(slot) end
    end
end

local function OnUnlock()
    unlocked = RD.On()
    Apply()
end

local function OnLock()
    unlocked = false
    Apply()
end

events:SetScript("OnEvent", OnEvent)
S.OnChange(OnSettingChanged)
ns.OnApply(Apply)
hooksecurefunc(ns, "ShowUnlockMode", OnUnlock)
hooksecurefunc(ns, "HideUnlockMode", OnLock)

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", Apply)
