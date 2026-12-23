-- Run with Lua 5.1 from the repository root: Raid Debuffs. Off, it builds no frame and listens to
-- nothing. On, it hands Blizzard's AuraContainer one HARMFUL slot per debuff, matched by every rank's
-- spell ID, over a missing icon of its own; picked debuffs get a slot in order and the rest are
-- disabled; Highlight Missing swaps which of the two looks is lit; the bar fades without an enemy
-- target or outside a raid instance (a battleground's raid group does not count); and nothing is
-- built or laid out while auras are secret or in combat.

local Load = dofile("Tools/regression/load_files.lua")
local TocFiles = dofile("Tools/regression/toc_files.lua")

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end

local none = function() end

local function Frame(kind)
    local f = { kind = kind, shown = true, events = {}, slots = {}, slotOrder = {} }
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:SetShown(on) self.shown = on and true or false end
    function f:SetSize(w, h) self.w, self.h = w, h end
    function f:SetPoint(point, _, _, x, y) self.point, self.x, self.y = point, x, y end
    function f:IsShown() return self.shown end
    function f:SetAlphaFromBoolean(b, yes, no) self.alpha = b and yes or no end
    function f:SetAllPoints(other) self.over = other end
    function f:SetScript(k, fn) self[k] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:RegisterUnitEvent(e, unit) self.events[e] = unit end
    function f:EnableMouse(on) self.mouse = on end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:UnregisterAllEvents() self.events = {} end
    function f:SetAlpha(a) self.alpha = a end
    function f:SetDesaturated(on) self.desaturated = on end
    function f:SetColor(r, g, b) self.color = { r, g, b } end
    function f:SetTexture(t) self.texture = t end
    function f:SetEnabled(on) self.enabled = on end
    function f:SetUnit(unit) self.unit = unit end
    function f:UpdateAllAuras() self.rebuilt = (self.rebuilt or 0) + 1 end
    function f:GetFrameLevel() return 1 end
    function f:SetFrameLevel(level) self.level = level end
    function f:CreateTexture() return Frame("Texture") end
    function f:CreateFontString() return Frame("FontString") end
    function f:SetDurationText(text, options)
        self.bindings = (self.bindings or 0) + 1
        self.bound, self.timerOptions = text, options
    end
    function f:SetFont(path, size) self.font, self.fontSize = path, size end
    function f:SetHideCountdownNumbers(hidden) self.hidden = hidden end
    function f:GetCountdownFontString() return self end
    function f:AddAuraSlot(key, filter, opts)
        local button = Frame("AuraButton")
        opts.initializeFrame(button)
        self.slots[key] = { filter = filter, ids = opts.candidateFilters.includeSpellIDs, enabled = true, frame = button,
            sortMethod = opts.sortMethod, sortDirection = opts.sortDirection }
        self.slotOrder[#self.slotOrder + 1] = key
        return button
    end
    function f:SetAuraSlotEnabled(key, on) self.slots[key].enabled = on end
    return setmetatable(f, { __index = function(_, key)
        if type(key) == "string" and key:find("^%u") then return none end
    end })
end

local function Store(values)
    local listeners = {}
    local S = { Get = function(k) return values[k] end, DB = function() return values end }
    function S.Set(k, v)
        values[k] = v
        for i = 1, #listeners do listeners[i](k, v) end
    end
    function S.OnChange(fn) listeners[#listeners + 1] = fn end
    return S
end

local function Fixture(saved)
    local env = { pairs = pairs, ipairs = ipairs, type = type, math = math, table = table, next = next,
        setmetatable = setmetatable, select = select, tostring = tostring, string = string }
    local frames = {}
    env.CreateFrame = function(kind, name, parent)
        local f = Frame(kind)
        f.frameName, f.parent = name, parent
        frames[#frames + 1] = f
        return f
    end
    env.C_Timer = { After = function(_, run) run() end }
    env.Frames = function() return #frames end
    env.Find = function(kind)
        for _, f in ipairs(frames) do
            if f.kind == kind then return f end
        end
    end
    env.Fire = function(event, ...)
        for _, f in ipairs(frames) do
            if f.events[event] and f.OnEvent then f.OnEvent(f, event, ...) end
        end
    end
    env.Listening = function()
        for _, f in ipairs(frames) do
            if next(f.events) and not f.events.PLAYER_LOGIN then return true end
        end
        return false
    end
    env.hooksecurefunc = function(t, key, fn)
        local orig = t[key]
        t[key] = function(...) orig(...); fn(...) end
    end
    env.AuraContainerSortMethod = { ExpirationOnly = "expiration" }
    env.AuraContainerSortDirection = { Reverse = "reverse" }
    env.combat, env.secret = false, false
    env.InCombatLockdown = function() return env.combat end
    env.C_Secrets = { ShouldAurasBeSecret = function() return env.secret end }
    env.instance, env.inGroup, env.hasTarget, env.hostile = "raid", true, true, true
    env.IsInInstance = function() return env.instance ~= "none", env.instance end
    env.IsInGroup = function() return env.inGroup end
    env.UnitExists = function() return env.hasTarget end
    env.UnitCanAttack = function() return env.hostile end
    env.issecretvalue = function(v) return v == "secret" end
    env.UnitClass = function() return "Warlock", "WARLOCK" end
    env.UnitName = function(unit) return unit end
    env.auras, env.auraReads = {}, 0
    env.C_UnitAuras = { GetAuraDataByIndex = function(_, index)
        assert(not env.secret and not env.combat)
        env.auraReads = env.auraReads + 1
        return env.auras[index]
    end }
    env.CreateColor = function(...) return { ... } end
    env.C_CurveUtil = { CreateColorCurve = function()
        return { SetType = none, AddPoint = function(self, at, rgba) self[at] = rgba end }
    end }
    env.UIParent = Frame("Frame")
    env.Enum = { SecondsFormatterAbbreviation = {}, SecondsFormatterIntervalWhitespace = {},
        SecondsFormatterInterval = {}, SecondsFormatterRounding = {}, LuaCurveType = {},
        DurationTextBindingProperty = {} }
    env.C_StringUtil = { CreateSecondsFormatter = function()
        return setmetatable({}, { __index = function() return none end })
    end }
    local ns = { L = dofile("Tools/regression/locale_stub.lua").L, Apply = none,
        ShowUnlockMode = none, HideUnlockMode = none }
    function ns.OnApply(fn) local was = ns.Apply ns.Apply = function(...) was(...) fn(...) end end
    ns.UIFontPath = function() return "font" end
    ns.Border = function() return Frame("Border") end
    env.pages = {}
    ns.UI = { AttachMover = function() return Frame("Mover") end,
        FontPath = function(name) return "custom/" .. name end,
        ModuleSettings = function(key, defaults)
            assert(key == "raidDebuffs", "Raid Debuffs' settings are its own")
            for k, v in pairs(defaults) do
                if saved[k] == nil then saved[k] = v end
            end
            return Store(saved)
        end }
    ns.Shared = { Style = dofile("Tools/regression/shared_style.lua"), Parts = { ClassCrop = none },
        Settings = { Group = function(title) return { group = title } end,
            Page = function(key)
                local page = { key = key, cards = {} }
                function page.Card(p, spec) p.cards[#p.cards + 1] = spec end
                env.pages[key] = page
                return page
            end } }
    env.NaowhForever = ns
    env._G = env
    Load({ "Core/Features.lua", "Shared/UI/AuraIcon.lua" }, env)
    Load(TocFiles("^NaowhForever_Combat/RaidDebuffs/.*%.lua$"), env)
    env.Fire("PLAYER_LOGIN")
    return env, ns
end

local function ByKey(spells)
    local out = {}
    for _, entry in ipairs(spells) do out[entry.key] = entry end
    return out
end

-- The spell list
do
    local _, ns = Fixture({})
    local spells = ByKey(ns.RaidDebuffSpells)
    Check(#ns.RaidDebuffSpells >= 15, "the raid debuffs are listed")
    Check(spells.sunderArmor.ids[11597] and spells.sunderArmor.ids[7386], "Sunder Armor has its first and last rank")
    Check(spells.sunderArmor.ids[11198] and spells.sunderArmor.ids[1334481],
        "Armor takes Expose Armor and 1.60.2's Sundered Armor too")
    Check(spells.demoralizingShout.ids[9898] and spells.demoralizingShout.ids[24579]
        and spells.thunderClap.ids[27648] and not spells.thunderClap.ids[21992] and spells.hitChance.ids[3043] and spells.hitChance.ids[24977]
        and spells.healingTaken.ids[21553] and spells.healingTaken.ids[13224]
        and spells.healingTaken.ids[1264933] and spells.demoralizingShout.ids[19285], "an effect takes each debuff that has it")
    Check(spells.faerieFire.icon == 136033 and spells.demoralizingShout.icon == 132366,
        "an effect shows its first debuff's icon")
    Check(spells.judgementOfWisdom.ids[20355] and spells.judgementOfLight.ids[20346]
        and spells.judgementOfTheCrusader.ids[20303], "the judgements have their last ranks")
    Check(spells.faerieFire.ids[770] and spells.faerieFire.ids[9907], "Faerie Fire has its ranks")
    for _, entry in ipairs(ns.RaidDebuffSpells) do
        Check(next(entry.ids) and type(entry.icon) == "number", entry.label .. " has spell IDs and an icon")
    end
end

-- Off: nothing is made or listened to.
do
    local env, ns = Fixture({})
    Check(ns.FEATURES.raidDebuffs.enabled == false, "off by default")
    Check(env.Find("AuraContainer") == nil, "off, no container is built")
    Check(not env.Listening(), "off, it listens to nothing")
    Check(env.pages["Raid Debuffs/Settings"] ~= nil, "its settings page is declared")
end

-- On: one slot per debuff, the picked ones in order over their missing icons.
do
    local env, ns = Fixture({ enabled = true })
    local container = env.Find("AuraContainer")
    Check(container and container.unit == "target", "on, a container follows the target")
    Check(#container.slotOrder == #ns.RaidDebuffSpells, "every debuff has a slot")
    local sunder = container.slots.sunderArmor
    Check(sunder.filter == "HARMFUL" and sunder.ids[11597], "a slot matches the debuff's spell IDs")
    Check(sunder.sortMethod == "expiration" and sunder.sortDirection == "reverse", "the longest left fills the slot")
    Check(sunder.frame.aura and sunder.frame.icon and sunder.frame.over, "its button is styled and laid over its cell")
    Check(sunder.frame.mouse == false, "its button lets the mouse through, faded or not")
    Check(sunder.enabled and not container.slots.huntersMark.enabled, "picked debuffs are on, the rest off")
    Check(not container.slots.healingTaken.enabled, "Healing Taken starts off")
    local cell = sunder.frame.over
    Check(cell.shown and cell.x == 0, "the first picked debuff sits at the start")
    Check(container.slots.faerieFire.frame.over.x > 0, "the next one sits after it")
    Check(cell.icon.desaturated == true and cell.icon.alpha < 1, "missing looks dimmed")
    Check(sunder.frame.icon.alpha == 1, "a debuff that is up looks bright")
    Check(not container.slots.huntersMark.frame.over.shown, "an unpicked debuff's cell is hidden")
    Check(env.Find("AuraContainer").enabled == true, "the container is on")
    Check(env.Listening(), "on, it listens")

    ns.RaidDebuffSettings.Set("highlightMissing", true)
    Check(cell.icon.desaturated == false and cell.icon.alpha == 1, "Highlight Missing lights the missing icon")
    Check(sunder.frame.icon.alpha < 1 and sunder.frame.icon.desaturated, "and fades a debuff that is up")

    ns.RaidDebuffSettings.Set("perRow", 2)
    ns.RaidDebuffSettings.Set("growLeft", true)
    Check(container.slots.faerieFire.frame.over.x < 0 and container.parent.h > cell.h, "wrap left")
    ns.RaidDebuffSettings.Set("missingOnly", true)
    sunder.frame.shown = true
    env.Fire("UNIT_AURA")
    Check(container.alpha == 0 and cell.alpha == 0, "hide active")
    local shown = sunder.frame.IsShown
    sunder.frame.IsShown = function() error("restricted slot read") end
    env.secret = true
    env.Fire("ADDON_RESTRICTION_STATE_CHANGED")
    env.Fire("UNIT_AURA")
    Check(container.alpha == 1 and cell.alpha == 1, "restricted auras use Highlight Missing")
    sunder.frame.IsShown = shown
    env.secret = false
    env.Fire("ADDON_RESTRICTION_STATE_CHANGED")
    Check(container.alpha == 0 and cell.alpha == 0, "restore hiding after restrictions")
    sunder.frame.shown = false
    env.Fire("UNIT_AURA")
    Check(cell.alpha == 1, "show missing")
    ns.RaidDebuffSettings.Set("debuff_huntersMark", true)
    Check(container.slots.huntersMark.enabled and container.slots.huntersMark.frame.over.shown,
        "picking a debuff turns its slot on")
end

-- Picks of debuffs now merged into an effect turn the effect on, once.
do
    local saved = { enabled = true, debuff_sunderArmor = false, debuff_exposeArmor = true,
        debuff_demoralizingShout = false, debuff_demoralizingRoar = false }
    local env, ns = Fixture(saved)
    local slots = env.Find("AuraContainer").slots
    Check(slots.sunderArmor.enabled and saved.debuff_exposeArmor == nil, "a pick of Expose Armor becomes Armor")
    Check(not slots.demoralizingShout.enabled, "an effect with none of its debuffs picked stays off")
    ns.RaidDebuffSettings.Set("debuff_sunderArmor", false)
    Check(not slots.sunderArmor.enabled, "and Armor can be turned off again")
end

-- The fade: an enemy target, in a raid.
do
    local env, ns = Fixture({ enabled = true })
    local holder = env.Find("AuraContainer").parent
    Check(holder.alpha == 1, "an enemy target in a raid shows the bar")
    env.hostile = false
    env.Fire("PLAYER_TARGET_CHANGED")
    Check(holder.alpha == 0, "a friendly target fades it")
    Check(env.Find("AuraContainer").rebuilt == 1, "a new target rebuilds the container")
    env.hostile = "secret"
    env.Fire("PLAYER_TARGET_CHANGED")
    Check(holder.alpha == 1, "a target the game will not say about keeps it")
    env.hostile = false
    env.Fire("UNIT_FACTION", "target")
    Check(holder.alpha == 0, "a target turning friendly fades it without a new target")
    env.hostile = true
    env.Fire("UNIT_FLAGS", "target")
    Check(holder.alpha == 1, "and turning hostile brings it back")
    env.hostile, env.instance = true, "none"
    env.Fire("ZONE_CHANGED_NEW_AREA")
    Check(holder.alpha == 0, "leaving the raid fades it")
    ns.RaidDebuffSettings.Set("show", "always")
    Check(holder.alpha == 1, "Show Always keeps it outside a raid")
end

-- In a Raid means a raid instance; In a Group leaves out battlegrounds and arenas.
do
    local env, ns = Fixture({ enabled = true })
    local holder = env.Find("AuraContainer").parent
    env.instance = "pvp"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 0, "a battleground's raid group does not show it")
    env.instance = "party"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 0, "nor does a dungeon")
    env.instance = "raid"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 1, "entering a raid shows it")
    ns.RaidDebuffSettings.Set("show", "group")
    env.instance = "party"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 1, "In a Group shows it in a dungeon")
    env.instance = "arena"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 0, "but not in an arena")
    env.instance = "none"
    env.Fire("PLAYER_ENTERING_WORLD")
    Check(holder.alpha == 1, "and still in a group out in the world")
    env.inGroup = false
    env.Fire("GROUP_ROSTER_UPDATE")
    Check(holder.alpha == 0, "leaving the group fades it")
end

-- Secret auras and combat: nothing is built or laid out until they end.
do
    local env, ns = Fixture({})
    env.secret = true
    ns.RaidDebuffSettings.Set("enabled", true)
    Check(env.Find("AuraContainer") == nil, "while auras are secret the bar is not built")
    env.Fire("PLAYER_REGEN_ENABLED")
    Check(env.Find("AuraContainer") == nil, "a fight ending with auras still secret builds nothing")
    env.secret = false
    env.Fire("ADDON_RESTRICTION_STATE_CHANGED")
    Check(env.Find("AuraContainer") ~= nil, "it is built once the restriction lifts")

    env.combat = true
    ns.RaidDebuffSettings.Set("debuff_huntersMark", true)
    Check(not env.Find("AuraContainer").slots.huntersMark.enabled, "a pick made in combat waits")
    env.combat = false
    env.Fire("PLAYER_REGEN_ENABLED")
    Check(env.Find("AuraContainer").slots.huntersMark.enabled, "and lands when combat ends")

    ns.RaidDebuffSettings.Set("enabled", false)
    local holder = env.Find("AuraContainer").parent
    Check(not holder.shown and env.Find("AuraContainer").enabled == false, "turned off, the bar goes")
    Check(not env.Listening(), "and stops listening")
end

do
    local env, ns = Fixture({ enabled = true, stackPoint = "BOTTOMLEFT", classOnly = true })
    local slots = env.Find("AuraContainer").slots
    local own, other = slots.curseOfElements.frame, slots.judgementOfLight.frame
    local set = ns.RaidDebuffSettings.Set
    Check(own.timeText.point == "CENTER" and own.countText.point == "BOTTOMLEFT", "independent timer and stack anchors")
    Check(slots.faerieFire.enabled and slots.curseOfElements.enabled and not slots.judgementOfLight.enabled,
        "class filter keeps shared and class effects from all casters")
    set("stackPoint", "invalid")
    Check(own.countText.point == "TOPRIGHT", "invalid imported stack position uses the default")
    set("classOnly", false)
    Check(slots.judgementOfLight.enabled, "class filtering preserves picks")
    set("sortBy", "class")
    Check(other.over.x < own.over.x, "class groups in alphabetical order")
    set("sortBy", "spell")
    set("firstSpell", "curseOfElements")
    Check(own.over.x == 0 and slots.sunderArmor.frame.over.x > 0, "first spell overrides alphabetical order")
    env.auras = { { spellId = 20185, sourceUnit = "Zed", expirationTime = 20 },
        { spellId = 402792, sourceUnit = "Alice", expirationTime = 5 },
        { spellId = 402791, sourceUnit = "Zoe", expirationTime = 10 } }
    set("sortBy", "player")
    Check(other.over.x == 0, "sort by the caster of the longest coverage")
    env.auras[3].sourceUnit = "Ana"
    env.secret = true
    env.Fire("UNIT_AURA")
    Check(other.over.x == 0, "no secret reordering")
    env.secret, env.combat = false, true
    env.Fire("PLAYER_TARGET_CHANGED")
    Check(other.over.x == 0, "no combat reordering")
    env.combat = false
    env.Fire("PLAYER_REGEN_ENABLED")
    Check(own.over.x == 0, "refresh names after combat")
    env.auras[3].spellId = "secret"
    env.auras[2].sourceUnit = "Zoe"
    env.Fire("UNIT_AURA")
    Check(own.over.x == 0, "a restricted ID cannot partially reorder the bar")
    env.auras[3].spellId = 402791
    env.auras[3].sourceUnit = "secret"
    env.Fire("UNIT_AURA")
    Check(other.over.x == 0, "unknown names go last")
    set("warn", true)
    set("warnBlink", true)
    set("warnGlow", true)
    set("classGlow", true)
    local curve = own.timerOptions.textColor.curve
    Check(own.bound == own.glowText and curve[0][4] == 1 and curve[3][4] == 0 and own.swipe.hidden == false,
        "glow binding and native countdown")
    Check(other.bound == other.timeText and not other.timerOptions.textColor.curve[0.5], "other classes stay steady")
    local bindings = own.bindings
    set("stackPoint", "TOP")
    Check(own.bindings == bindings, "no new glow binding when moving the count")
    set("warnAt", 5)
    Check(own.bindings == bindings + 1 and own.timerOptions.textColor.curve[5][4] == 0, "new threshold reaches glow")
    set("timer", false)
    Check(not own.timeText.shown and own.swipe.hidden and not own.glowText.shown, "timer off hides both clocks and the glow")
    for _, row in ipairs(env.pages["Raid Debuffs/Settings"].cards[1].rows) do
        if row.key == "warnGlow" or row.key == "classGlow" or row.key == "warnAt" then
            Check(not row.needs(), "timer off disables " .. row.key)
        end
    end
    set("timer", true)
    Check(own.bound == own.glowText and own.glowText.shown, "reenabling time restores glow")
    set("warnGlow", false)
    Check(own.bound == own.timeText and own.swipe.hidden and not own.glowText.shown
        and own.timerOptions.textColor.curve[0.5], "normal blink binding restored")
end

-- Countdown and stack text
do
    local env, ns = Fixture({ enabled = true })
    local set = ns.RaidDebuffSettings.Set
    local slot = env.Find("AuraContainer").slots.sunderArmor.frame
    local time, count = slot.timeText, slot.countText
    Check(time.font == "font" and time.fontSize == 11, "original countdown defaults")
    Check(count.font == "font" and count.fontSize == 10, "original stack defaults")
    set("sortBy", "player")
    local reads = env.auraReads
    set("timerFont", "First")
    set("timerSize", 19)
    Check(reads > 0 and env.auraReads == reads, "editing countdown text does not rescan player auras")
    set("size", 50)
    Check(time.font == "custom/First" and time.fontSize == 19, "fixed countdown size survives resizing")
    Check(count.font == "font" and count.fontSize == 15, "stacks still follow icon size")
    reads = env.auraReads
    set("stackFont", "Second")
    set("stackSize", 12)
    Check(env.auraReads == reads, "editing stack text preserves player sorting without a scan")
    set("warn", true)
    set("warnGlow", true)
    Check(slot.swipe.font == "custom/First" and slot.swipe.fontSize == 19, "glow uses the countdown style")
    Check(count.font == "custom/Second" and count.fontSize == 12, "distinct stack style")
    local bindings = slot.bindings
    set("timerSize", 0)
    set("timerFont", "")
    Check(slot.swipe.font == "font" and slot.swipe.fontSize == 17 and slot.bindings == bindings,
        "resetting the glow countdown restores scaling without rebinding")
    env.combat = true
    set("timerFont", "Third")
    Check(slot.swipe.font == "font", "font change waits for combat to end")
    env.combat = false
    env.Fire("PLAYER_REGEN_ENABLED")
    Check(slot.swipe.font == "custom/Third", "deferred font reaches the glow countdown")
    env.secret = true
    set("stackSize", 16)
    Check(count.fontSize == 12, "stack size waits while auras are restricted")
    env.secret = false
    env.Fire("ADDON_RESTRICTION_STATE_CHANGED")
    Check(count.fontSize == 16, "deferred stack size applied after restrictions")
    set("stackSize", 12)
    set("warnGlow", false)
    Check(time.font == "custom/Third" and time.fontSize == 17, "normal countdown keeps the new style")
    local rows = {}
    for _, row in ipairs(env.pages["Raid Debuffs/Settings"].cards[1].rows) do
        if row.key then rows[row.key] = row end
    end
    set("count", false)
    Check(not rows.stackFont.needs() and not rows.stackSize.needs(), "stack controls require stacks")
    Check(rows.timerFont.needs() and rows.timerSize.needs(), "countdown controls stay available")
    set("count", true)
    set("timer", false)
    Check(not rows.timerFont.needs() and not rows.timerSize.needs(), "countdown controls require time left")
    Check(rows.stackFont.needs() and rows.stackSize.needs() and count.font == "custom/Second"
        and count.fontSize == 12, "reenabling stacks preserves their style")
end

-- The settings page
do
    local env, ns = Fixture({})
    local page = env.pages["Raid Debuffs/Settings"]
    Check(#page.cards == 2 and page.cards[1].id == "bar" and page.cards[2].id == "debuffs", "two cards")
    local rows = page.cards[2].rows
    local toggles = 0
    for _, row in ipairs(rows) do
        if row.toggle then toggles = toggles + 1 end
    end
    Check(toggles == #ns.RaidDebuffSpells, "a switch per debuff")
    Check(page.cards[1].summary(ns.RaidDebuffSettings):find("^10 debuffs"), "the summary counts the picked debuffs")
end

print(("test-raid-debuffs: %d checks passed"):format(checks))
