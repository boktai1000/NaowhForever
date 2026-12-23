-- RaidDebuffs.lua: the Raid Debuffs settings (ns.RaidDebuffSettings) and the module table (ns.RaidDebuffs).
local ns = _G.NaowhForever

local F = ns.FEATURES.raidDebuffs
local SPELLS = ns.RaidDebuffSpells

local PREFIX = "debuff_"
local PICKED = { sunderArmor = true, faerieFire = true, demoralizingShout = true, thunderClap = true,
    hitChance = true, curseOfRecklessness = true, curseOfElements = true,
    judgementOfLight = true, judgementOfWisdom = true, judgementOfTheCrusader = true }
local MERGED = { exposeArmor = "sunderArmor", demoralizingRoar = "demoralizingShout",
    curseOfShadow = "curseOfElements" }

local DEFAULTS = {
    enabled = F.enabled, missingOnly = F.missingOnly, growLeft = F.growLeft, perRow = #SPELLS,
    show = "raid", highlightMissing = false, stackPoint = "TOPRIGHT",
    sortBy = "default", firstSpell = "none", classOnly = F.classOnly,
    warnGlow = F.warnGlow, classGlow = F.classGlow,
    timerFont = "", timerSize = 0, stackFont = "", stackSize = 0,
    size = 32, timer = true, count = true, warn = false, warnAt = 3, warnBlink = false,
    pos = { point = "CENTER", relPoint = "CENTER", x = 0, y = 220 },
}
for _, entry in ipairs(SPELLS) do DEFAULTS[PREFIX .. entry.key] = PICKED[entry.key] == true end

local S = ns.UI.ModuleSettings("raidDebuffs", DEFAULTS)
ns.RaidDebuffSettings = S

local RD = {
    Settings = S,
    PREFIX = PREFIX,
    STACK_POINTS = { TOPLEFT = "Top Left", TOP = "Top", TOPRIGHT = "Top Right", RIGHT = "Right",
        BOTTOMRIGHT = "Bottom Right", BOTTOM = "Bottom", BOTTOMLEFT = "Bottom Left", LEFT = "Left" },
    PAGE = "Raid Debuffs/Settings",
}
ns.RaidDebuffs = RD

function RD.On()
    return S.Get("enabled") == true
end

function RD.Migrate()
    local db = S.DB()
    for old, key in pairs(MERGED) do
        if db[PREFIX .. old] then db[PREFIX .. key] = true end
        db[PREFIX .. old] = nil
    end
end

local PROVIDERS = {
    sunderArmor = { WARRIOR = true, ROGUE = true },
    faerieFire = { DRUID = true, WARLOCK = true, HUNTER = true },
    demoralizingShout = { WARRIOR = true, DRUID = true, HUNTER = true, PALADIN = true, PRIEST = true },
    thunderClap = { WARRIOR = true, DRUID = true },
    hitChance = { HUNTER = true, DRUID = true },
    healingTaken = { WARRIOR = true, ROGUE = true, PRIEST = true, HUNTER = true },
}

function RD.MyClass(entry)
    local _, class = UnitClass("player")
    local providers = PROVIDERS[entry.key]
    if providers then return providers[class] == true end
    return entry.group:upper() == class
end

function RD.Picked(entry, store)
    store = store or S
    return store.Get(PREFIX .. entry.key) == true and (not store.Get("classOnly") or RD.MyClass(entry))
end
