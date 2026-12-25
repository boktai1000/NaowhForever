-- Run with Lua 5.1 from the repository root: a quest you can no longer take is closed, out of its zone's
-- count and off its giver's !: one of its exclusive group or its breadcrumb's target done or in your log,
-- a quest that needs it done or in your log, a profession you lack or are short of its rank in, a camp
-- recipe you know, a level or a reputation past what it is given to, a quest that closes it done or in
-- your log, or the one it is given until done, or one Forever does not offer yet. One needing more reputation
-- is "Needs reputation". A closed quest its giver offers is open for good. Taking a quest loses the breadcrumbs and the
-- quests it closes that you could still take, but no choice of one of two, no other lead-in once you have one, no
-- repeatable or reopened one, and a grey one only when asked for. What each quest loses is worked out on the first ask.
-- Then the shipped data's gates, with Season of Discovery's versions of classic quests left out, and the zone counts' cost.
local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local checks = 0
local function Check(ok, label) assert(ok, label); checks = checks + 1 end
local Measure = dofile("Tools/regression/measure.lua")(Check)

local ALCHEMY, SKINNING, BLACKSMITHING = 171, 393, 164
local MANA_WELL = 1230564
local ALCHEMY_INDEX = 1
local MAGRAM, RATCHET = 93, 470
local WARRIOR, PALADIN = 1, 2
local ORC = 2

local account, completed, inLog, professions, spells, standings = {}, {}, {}, {}, {}, {}
local logIDs = {}
local rank = 1
local class, level = WARRIOR, 10

local function Env(ns)
    return setmetatable({
        _G = { NaowhForever = ns },
        wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
        GetTime = function() return 0 end,
        UnitFactionGroup = function() return "Alliance" end,
        UnitRace = function() return "Human", "Human", 1 end,
        UnitClass = function() return "Class", "CLASS", class end,
        UnitLevel = function() return level end,
        GetProfessions = function() return professions[1], professions[2] end,
        GetProfessionInfo = function(index)
            return "Profession", nil, rank, 300, 0, 0, index == ALCHEMY_INDEX and ALCHEMY or SKINNING
        end,
        C_SpellBook = { IsSpellKnown = function(spell) return spells[spell] == true end },
        C_Reputation = { GetFactionDataByID = function(id) return standings[id] end },
        C_QuestLog = {
            GetAllCompletedQuestIDs = function()
                local ids = {}
                for id in pairs(completed) do ids[#ids + 1] = id end
                return ids
            end,
            GetLogIndexForQuestID = function(id) return inLog[id] and 1 or nil end,
            GetNumQuestLogEntries = function() return #logIDs end,
            GetQuestIDForLogIndex = function(i) return logIDs[i] end,
        },
    }, { __index = _G })
end

local function Quest(name) return { name, 6, 1, 1, 0, 0, 1429, 40.0, 50.0, "Sam" } end
local ns = { AccountSettings = function() return account end, Completo = { Holidays = { Read = function() end, On = function() return false end }, CharKey = function() return "Me-Realm" end },
    Shared = { Places = dofile("Tools/regression/shared_places.lua") } }
ns.CompletoQuestData = {
    Zones = { { map = 1429, name = "Elwynn Forest", quests = { 1, 2, 3, 4, 5, 6, 7, 8, 9 } },
        { map = 1411, name = "Durotar", quests = { 10, 11, 12, 13, 14, 15, 16, 17 } } },
    Quests = { [1] = Quest("The Great Outdoors"), [2] = Quest("The Great Outdoors"), [3] = Quest("The Adventurer"),
        [4] = Quest("The Great Outdoors"), [5] = Quest("Nibbled-On Book"), [6] = Quest("Book Inventory"),
        [7] = Quest("Rough Wolf Pelts"), [8] = Quest("Camping 101: Alchemy"), [9] = Quest("Kobold Camp Cleanup"),
        [10] = Quest("Elixirs for the Bladeleafs"), [11] = Quest("Broken Tears"), [12] = Quest("Mending Old Wounds"),
        [13] = Quest("Fight for Warsong Gulch"), [14] = Quest("Journey to the Crossroads"),
        [15] = Quest("Plainstrider Menace"), [16] = Quest("Earth Sapta"), [17] = Quest("Attunement to the Core"),
        [18] = Quest("Candles of Beckoning"), [19] = { "Your Place in the World", 6, 1, 1, ORC, 0, 1429, 40.0, 50.0, "Sam" } },
    Repeatable = { [18] = true }, Dungeon = {},
    Requires = { [6] = { 5 } },
    Chains = {}, Events = {}, Holidays = {}, FaireSpots = {},
    Exclusive = { { 1, 2, 4 } },
    Breadcrumb = { [3] = 4, [19] = 9 },
    Profession = { [7] = SKINNING, [8] = ALCHEMY, [10] = ALCHEMY },
    Recipe = { [8] = MANA_WELL },
    SkillRank = { [10] = 20 },
    MinReputation = { [11] = { MAGRAM, 3000 } },
    MaxReputation = { [12] = { RATCHET, 0 } },
    MaxLevel = { [13] = 9 },
    ClosedBy = { [14] = { 15 }, [18] = { 15 }, [11] = { 12 }, [12] = { 11 }, [4] = { 1 } },
    Until = { [16] = 15 },
    Unavailable = { [17] = true },
}
local chunk = assert(loadstring(Read("NaowhForever_Discovery/QuestList/Quests.lua")))
setfenv(chunk, Env(ns))
chunk()
local Q = ns.Completo.Quests
local zone = ns.CompletoQuestData.Zones[1]

local function Fresh(done, logged)
    completed, inLog, logIDs = {}, {}, {}
    for _, id in ipairs(done or {}) do completed[id] = true end
    for _, id in ipairs(logged or {}) do
        inLog[id] = true
        logIDs[#logIDs + 1] = id
    end
    Q.Refresh()
end

local function Pinned(id)
    for _, giver in ipairs(Q.Givers(1429, true, false)) do
        for _, quest in ipairs(giver.quests) do
            if quest == id then return true end
        end
    end
    return false
end

Fresh()
Check(Q.State(1) == "open" and Q.State(2) == "open" and Q.State(3) == "open", "nothing taken, every version is open")
Check(Q.State(7) == "skill" and Q.State(8) == "skill", "a profession you lack keeps its quests closed")
local _, total = Q.ZoneProgress(zone)
Check(total == 7, "quests needing a profession you lack are out of the zone's count")
Fresh(nil, { 7 })
_, total = Q.ZoneProgress(zone)
Check(Q.State(7) == "log" and total == 8, "a quest in your log counts as its row shows it, closed or not")

Fresh({ 1 })
Check(Q.State(2) == "closed" and Q.State(4) == "closed", "one of an exclusive group done closes the rest")
Check(Q.State(3) == "closed", "a breadcrumb closes once its target can no longer be taken")
Check(not Pinned(2) and not Pinned(3) and Pinned(9), "a closed quest gets no !")
local n
n, total = Q.ZoneProgress(zone)
Check(n == 1 and total == 4, "closed quests are out of the zone's count, the done one in it")

Fresh(nil, { 4 })
Check(Q.State(3) == "closed" and Q.State(1) == "closed", "the breadcrumb's target or a version in your log closes them")

Fresh(nil, { 6 })
Check(Q.State(5) == "closed", "a quest whose next quest is in your log is closed")
Fresh({ 6 })
Check(Q.State(5) == "closed", "and once that one is done")

professions = { nil, ALCHEMY_INDEX }
Fresh()
Check(Q.State(8) == "open" and Q.State(7) == "skill", "your profession's quest opens, another's stays closed")
spells[MANA_WELL] = true
Fresh()
Check(Q.State(8) == "closed", "a Camping 101 quest closes once you know its camp recipe")

Fresh({ 1 })
Q.SetOpened(2)
Check(Q.State(2) == "closed", "opening a quest past a requirement does not reopen it")
Q.SetReopened(2)
Check(Q.State(2) == "open", "a closed quest its giver offered is open for good")

rank = 19
Fresh()
Check(Q.State(10) == "skill", "a profession short of the rank its quest needs keeps it closed")
rank = 20
Fresh()
Check(Q.State(10) == "open", "and it opens at that rank")

local durotar = ns.CompletoQuestData.Zones[2]
standings[MAGRAM] = { currentStanding = 2999 }
Fresh()
_, total = Q.ZoneProgress(durotar)
Check(Q.State(11) == "rep" and not Pinned(11), "a reputation short of what a quest needs: Needs reputation, no !")
Check(total == 5, "out of its zone's count, as is the one past its level")
standings[MAGRAM].currentStanding = 3000
Fresh()
Check(Q.State(11) == "open" and Pinned(11), "open once the standing is reached")
standings[MAGRAM] = nil
Fresh()
Check(Q.State(11) == "open", "a faction the game gives nothing for holds nothing back")
standings[MAGRAM] = { currentStanding = 0 }
Fresh()
Q.SetReopened(11)
Check(Q.State(11) == "open", "one its giver offers is open for good")

standings[RATCHET] = { currentStanding = 0 }
Fresh()
Check(Q.State(12) == "closed", "a quest given only below a standing is closed at it")
standings[RATCHET].currentStanding = -1
Fresh()
Check(Q.State(12) == "open", "and open below it")
Check(Q.State(13) == "closed" and not Pinned(13), "a quest given up to a level is closed past it")

Fresh(nil, { 15 })
Check(Q.State(14) == "closed" and Q.State(16) == "open",
    "a quest that closes another does so from your log; one given until another is done stays meanwhile")
Fresh({ 15 })
Check(Q.State(14) == "closed" and Q.State(16) == "closed", "and once it is done, both are closed")

Fresh()
Check(Q.State(17) == "unavailable" and not Pinned(17), "a quest Forever does not offer yet says so and gets no !")
Fresh({ 17 })
Check(Q.State(17) == "done", "one handed in all the same is done")
Fresh()
Q.SetReopened(17)
Check(Q.State(17) == "open" and Pinned(17), "one its giver offers is open")

local function Loses(id, ...)
    local lost, wanted = Q.LostTo(id), { ... }
    if #lost ~= #wanted then return false end
    for i, other in ipairs(wanted) do
        if lost[i] ~= other then return false end
    end
    return true
end
local function Indexed()
    for i = 1, math.huge do
        local name, value = debug.getupvalue(Q.LostTo, i)
        assert(name, "Q.LostTo keeps what each quest loses in loses")
        if name == "loses" then return value ~= nil end
    end
end
Fresh(nil, { 4 })
Check(not Indexed(), "what each quest loses is not worked out until it is asked for")
Check(Q.State(3) == "closed" and Loses(4, 3), "taking a breadcrumb's target loses the breadcrumb you could still take")
Fresh(nil, { 1 })
Check(Loses(1, 3), "and so does taking another version of the target")
Fresh()
Check(Loses(4, 3), "it is known before the quest is taken too")
Fresh(nil, { 15 })
Check(Loses(15, 14) and Q.Expected(18, 15) == "open", "a quest that closes another loses it, but not a repeatable one")
Fresh({ 3 }, { 4 })
Check(Loses(4), "a breadcrumb you did is not lost")
Fresh(nil, { 3, 4 })
Check(Loses(4), "nor is one in your log")
Fresh({ 1 }, { 4 })
Check(Loses(4), "nor one that was closed already")
Fresh(nil, { 6 })
Check(Loses(6), "a quest that needs another does not lose it")
Fresh(nil, { 11 })
Check(Q.Expected(12, 11) == "open" and Loses(11), "two quests that close each other are a choice, neither is lost")
Fresh(nil, { 1 })
Check(Q.State(4) == "closed" and Loses(1, 3), "nor is one of the same exclusive group, though it still closes")
Fresh(nil, { 4 })
Q.SetOffered(3, false)
Check(Loses(4), "one its giver does not offer is not lost")
Q.SetOffered(3, true)
Q.SetHidden(3, true)
Check(Loses(4), "nor one hidden from the map")
Q.SetHidden(3, false)
Check(Loses(4, 3), "until it is shown again")
level = 30
Check(Loses(4) and Q.LostTo(4, true)[1] == 3, "a grey one is lost only when grey ones are asked for")
level = 10
Q.SetReopened(3)
Check(Q.State(3) == "open" and Loses(4), "one its giver offers all the same is not lost")
Fresh()
Check(Loses(4), "nor before the quest is taken")
Check(Indexed() and Loses(9), "a quest that is not yours is not lost")
Q.SetMine({ [19] = true })
Check(not Indexed(), "a quest made yours has it worked out again")
Fresh()
Check(Loses(9, 19), "and is lost from then on")

local real = setmetatable({ _G = { NaowhForever = { CompletoQuestData = {} } } }, { __index = _G })
local data = assert(loadstring(Read("NaowhForever_DiscoveryData/Quests.lua")))
setfenv(data, real)
data()
local D = real._G.NaowhForever.CompletoQuestData
local function GroupOf(id)
    for _, group in ipairs(D.Exclusive) do
        for _, other in ipairs(group) do
            if other == id then return group end
        end
    end
end
Check(#GroupOf(95998) == 7 and GroupOf(96604) == GroupOf(95998), "The Great Outdoors: one per starting area, take one")
Check(#GroupOf(97915) == 7 and #GroupOf(96626) == 7, "each Camping 101 is one quest in seven places")
Check(GroupOf(324) and GroupOf(526) == GroupOf(324) and GroupOf(1516) == GroupOf(92466), "the other exclusive pairs")
Check(D.Breadcrumb[96627] == 95998 and D.Breadcrumb[96659] == 96605 and D.Breadcrumb[97894] == 982,
    "The Adventurer and the other breadcrumbs lead to their quest")
Check(D.Profession[97915] == ALCHEMY and D.Recipe[97915] == MANA_WELL and D.Profession[91751] == SKINNING,
    "Camping 101 needs its profession and closes on its recipe")
Check(D.Recipe[97925] ~= D.Recipe[96102] and D.Profession[96626] == nil,
    "each faction's Faction Banner; Camping 101: Cooking teaches cooking, so needs none")
Check(D.Profession[92109] == nil and D.Profession[92110] == nil, "a quest that introduces a profession needs none")
Check(D.Profession[95217] == BLACKSMITHING and D.Profession[96874] == BLACKSMITHING and D.SkillRank[3526] == 200,
    "the catalog's skills: The Quarry's Smith needs Blacksmithing, Goblin Engineering Engineering at 200")
Check(D.MinReputation[1369][1] == 93 and D.MinReputation[1369][2] == 3000 and D.MaxReputation[1036][2] == -6000,
    "Broken Tears needs Friendly with the Magram; Avast Ye, Scallywag is given below Hostile with Booty Bay")
for id, rep in pairs(D.MinReputation) do
    Check(rep[1] > 0, "the reputation quest " .. id .. " needs names its faction")
end
Check(D.MinReputation[98911][1] == 2798 and D.MinReputation[98913][1] == 2799 and D.MaxLevel[98913] == 39,
    "Darkspear's Care Packages need the Darkspear, Theramore's Theramore, the Basic ones up to level 39")
Check(D.MaxLevel[8368] == 19 and D.Breadcrumb[163] == 5 and D.Until[1462] == 1521,
    "Warsong Gulch's first bracket, Raven Hill to Jitters' Growling Gut, Earth Sapta until Call of Earth")
Check(D.ClosedBy[282][1] == 287 and D.ClosedBy[805][1] == 808,
    "Senir's Observations closes with Frostmane Hold, and the breadcrumb disabledByQuest names with its quest")
Check(D.Quests[1203] and D.Quests[8769] and D.Quests[81570] == nil and D.Quests[79637] == nil and not GroupOf(1203),
    "Jarl Needs a Blade and A Ticking Present are the classic ones, not Season of Discovery's")

ns.CompletoQuestData = D
local function Shipped(asClass, atLevel)
    class, level, account = asClass, atLevel, {}
    local quests = assert(loadstring(Read("NaowhForever_Discovery/QuestList/Quests.lua")))
    setfenv(quests, Env(ns))
    quests()
    Q = ns.Completo.Quests
end
Shipped(WARRIOR, 10)
Fresh({ 76 }, { 11 })
Check(Loses(11, 239), "Riverpaw Gnoll Bounty loses Westbrook Garrison Needs Help!")
Fresh(nil, { 1639 })
Check(#Q.LostTo(1639) > 1, "Bartleby the Drunk has a lead-in in each city")
Fresh({ 1638 }, { 1639 })
Check(Loses(1639), "with one of them done the other cities' are not lost")
Fresh(nil, { 1638, 1639 })
Check(Loses(1639), "nor with one in your log")
Fresh({ 95998, 96627 }, { 97915 })
Measure("every zone's count", 15, Q.Progress)

Fresh({ 76 })
Check(Loses(11, 239), "Westbrook Garrison Needs Help! is known to be lost before Riverpaw Gnoll Bounty is taken")
Q.SetReopened(239)
Check(Loses(11), "not once Marshal Dughan has offered it all the same")
Fresh({ 76 }, { 11 })
Check(Q.State(239) == "open" and Loses(11), "and it stays open with Riverpaw Gnoll Bounty in your log")
Shipped(WARRIOR, 60)
Fresh({ 76 }, { 11 })
Check(Q.Trivial(239) and Loses(11) and Q.LostTo(11, true)[1] == 239, "grey at 60, it is lost only when grey ones are asked for")
Shipped(WARRIOR, 30)
Fresh({ 321 }, { 324 })
Check(Q.State(526) == "closed" and Q.Expected(526, 324) == "open" and Loses(324),
    "The Lost Ingots or Lightforge Ingots is a choice: one closes the other, neither is lost")
Shipped(PALADIN, 60)
Fresh(nil, { 7638 })
Check(Q.State(7670) == "closed" and Q.Expected(7670, 7638) == "open" and Loses(7638),
    "and so is Lord Grayson Shadowbreaker from Stormwind or Ironforge")
Shipped(PALADIN, 13)
Fresh({ 1781, 1786 }, { 1787 })
Check(Q.Expected(1790, 1787) == "open" and Loses(1787), "a spare Symbol of Life is no breadcrumb")

print(("test-completo-quest-gating: %d checks passed"):format(checks))
