-- SettingsPage.lua: the Raid Debuffs settings page (Raid Debuffs/Settings), declared as cards.
local ns = _G.NaowhForever

local RD = ns.RaidDebuffs
local S = RD.Settings
local SPELLS = ns.RaidDebuffSpells
local Settings = ns.Shared.Settings
local Group = Settings.Group

local OFF = ns.L("Turn on Raid Debuffs")
local NEEDS_STACKS = ns.L("Needs Show Stacks")
local NEEDS_TIMER = ns.L("Needs Show Time Left")
local NEEDS_WARN = ns.L("Needs Warn Before It Ends")
local TEXT_SUMMARY = ns.L("%d debuffs, %s")
local TEXT_LIT, TEXT_DIMMED = ns.L("missing ones lit"), ns.L("missing ones dimmed")
local COVERS = {
    sunderArmor = ns.L("Sunder Armor or Expose Armor."),
    faerieFire = ns.L("Faerie Fire, Curse of Recklessness or a tallstrider's Dust Cloud."),
    demoralizingShout = ns.L("Demoralizing Shout, Roar or Screech, Vindication, or a priest's Hex or Touch of Weakness."),
    thunderClap = ns.L("Thunder Clap, Thunderfury or Hurricane."),
    hitChance = ns.L("Scorpid Sting or Insect Swarm."),
    healingTaken = ns.L("Mortal Strike, Wound Poison, Hex of Weakness or a crocolisk's Dismember."),
}
local TEXT_RANGE = { 0, 32, 1 }
local SIZE_RANGE, WARN_RANGE = { 20, 64, 1 }, { 1, 10, 1 }
local ORDER_BAR, ORDER_DEBUFFS = 10, 20
local SHOW = { { raid = "In a Raid", group = "In a Group", always = "Always" }, { "raid", "group", "always" } }

local SORT = { { default = "Default", class = "Class", spell = "Spell", player = "Player" },
    { "default", "class", "spell", "player" } }
local STACK = { RD.STACK_POINTS,
    { "TOPLEFT", "TOP", "TOPRIGHT", "RIGHT", "BOTTOMRIGHT", "BOTTOM", "BOTTOMLEFT", "LEFT" } }
local FIRST = { { none = "Alphabetical" }, { "none" } }
for _, entry in ipairs(SPELLS) do
    FIRST[1][entry.key] = entry.label
    FIRST[2][#FIRST[2] + 1] = entry.key
end

local function Enabled()
    return RD.On()
end

local function Needs(key)
    return function() return RD.On() and S.Get(key) == true end
end

local function Warning()
    return RD.On() and S.Get("timer") and S.Get("warn")
end

local function Summary(store)
    local n = 0
    for _, entry in ipairs(SPELLS) do
        if RD.Picked(entry, store) then n = n + 1 end
    end
    return TEXT_SUMMARY:format(n, store.Get("highlightMissing") and TEXT_LIT or TEXT_DIMMED)
end

local function DebuffRows()
    local rows, group = {}, nil
    for _, entry in ipairs(SPELLS) do
        if entry.group ~= group then
            group = entry.group
            rows[#rows + 1] = Group(group)
        end
        rows[#rows + 1] = { key = RD.PREFIX .. entry.key, label = entry.label, toggle = true, needs = Enabled, why = OFF,
            help = COVERS[entry.key] }
    end
    return rows
end

local page = Settings.Page(RD.PAGE, S)

page:Card({
    id = "bar", name = "Debuff Bar", order = ORDER_BAR,
    help = "One icon per raid debuff on your target, dimmed while it is missing, and it keeps working in combat.",
    summary = Summary,
    rows = {
        { key = "show", label = "Show", choice = SHOW, needs = Enabled, why = OFF,
          help = "When the bar shows, while you target an enemy." },
        { key = "highlightMissing", label = "Highlight Missing", toggle = true, needs = Enabled, why = OFF,
          help = "Light up the missing debuffs and fade the ones already on your target." },
        { key = "missingOnly", label = "Only Show Missing", toggle = true, needs = Enabled, why = OFF,
          help = "Hide active debuffs when readable and highlight missing ones when the game restricts auras." },
        { key = "classOnly", label = "Only My Class", toggle = true, needs = Enabled, why = OFF,
          help = "Show selected effects your class can provide, including casts by other players." },
        { key = "sortBy", label = "Sort By", choice = SORT, needs = Enabled, why = OFF,
          help = "Player sorts by caster name and holds the order in combat or while auras are restricted." },
        { key = "firstSpell", label = "First Spell", choice = FIRST,
          needs = function() return RD.On() and S.Get("sortBy") == "spell" end, why = ns.L("Sort by Spell"),
          help = "Put this spell first when selected, then show the rest alphabetically." },
        Group("Look"),
        { key = "perRow", label = "Debuffs per Row", slider = { 1, #SPELLS, 1 }, needs = Enabled, why = OFF },
        { key = "growLeft", label = "Grow Left", toggle = true, needs = Enabled, why = OFF },
        { key = "size", label = "Icon Size", slider = SIZE_RANGE, needs = Enabled, why = OFF },
        Group("Stacks"),
        { key = "count", label = "Show Stacks", toggle = true, needs = Enabled, why = OFF },
        { key = "stackPoint", label = "Stack Position", choice = STACK, needs = Needs("count"), why = NEEDS_STACKS },
        { key = "stackFont", label = "Stack Font", font = true, needs = Needs("count"), why = NEEDS_STACKS },
        { key = "stackSize", label = "Stack Text Size", slider = TEXT_RANGE, needs = Needs("count"), why = NEEDS_STACKS,
          help = "Set to 0 to scale the stack count with the icon." },
        Group("Time Left"),
        { key = "timer", label = "Show Time Left", toggle = true, needs = Enabled, why = OFF },
        { key = "warn", label = "Warn Before It Ends", toggle = true, needs = Needs("timer"), why = NEEDS_TIMER,
          help = "The time left turns yellow, then red near the end, so you see a debuff about to drop." },
        { key = "timerFont", label = "Countdown Font", font = true, needs = Needs("timer"), why = NEEDS_TIMER },
        { key = "timerSize", label = "Countdown Text Size", slider = TEXT_RANGE, needs = Needs("timer"), why = NEEDS_TIMER,
          help = "Set to 0 to scale the countdown with the icon." },
        { key = "warnAt", label = "Red Under", slider = WARN_RANGE, unit = "s", needs = Warning,
          why = NEEDS_WARN, help = "The seconds left when the time turns red; it turns yellow at twice that." },
        { key = "warnGlow", label = "Glow When Red", toggle = true, needs = Warning, why = NEEDS_WARN,
          help = "Light up the icon border in the red warning window instead of blinking the countdown." },
        { key = "classGlow", label = "Glow Only for My Class", toggle = true,
          needs = function() return Warning() and S.Get("warnGlow") end, why = ns.L("Needs Glow When Red"),
          help = "Limit the glow to effects your class can maintain while keeping other icons visible." },
        { key = "warnBlink", label = "Blink When Red", toggle = true,
          needs = function() return Warning() and not S.Get("warnGlow") end,
          why = ns.L("Needs warnings without glow"), help = "The red time left blinks, to catch your eye." },
    },
})

page:Card({
    id = "debuffs", name = "Debuffs", order = ORDER_DEBUFFS,
    help = "Which debuffs get an icon on the bar: every rank, from any caster.",
    rows = DebuffRows(),
})
