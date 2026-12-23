-- Run with Lua 5.1 from the repository root: Reset on the Profiles page (ns.ResetProfileNamed in Core/Core.lua) puts
-- every setting of the profile back to its default and applies it at once when the profile is in use here. What a setup
-- keeps stays: saved picks, lists and layouts, and the flags that let EllesmereUI's character panel come back when ours
-- is turned off later. Class macros go. Other profiles, the account's own data and who uses what are left alone.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end

local function Read(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a"):gsub("\r\n", "\n"); file:close()
    return text
end
local function Slice(path, from, to)
    local text = Read(path)
    local first = assert(text:find(from, 1, true))
    return text:sub(first, assert(text:find(to, first, true)) - 1)
end

local ME, ALT = "Main-Realm", "Alt-Realm"
local reapplied, reconciled, reloads = 0, 0, 0
local rewards, ignored, friends = { MAGE = { [123] = 456 } }, { [6948] = true }, { "Friend#1234" }
local camp, layouts, quests = { [1] = true }, { Raid = {} }, { [789] = true }
local LISTS = {
    qol = { "destroyCheapestIgnore", "watchListItems", "consumableBarItems", "consumableBarItemFlags",
        "consumableBarDeclined" },
    bags = { "catOrder", "catHidden", "catFolded", "catNames", "catCustom", "catPins", "catBreak", "catSpots",
        "bagSections", "bagPins" },
    professions = { "shopFavorites", "craftFavorites" },
}
local sv = {
    profiles = {
        Mine = {
            qol = { enabled = true, fastLoot = true, characterPanel = true, characterPanelAsked = true,
                characterPanelTookOver = true, inspectPanelAsked = true, inspectPanelTookOver = true,
                questRewards = rewards, bagSpaceIgnore = ignored, groupInvites = friends },
            bags = { enabled = true, slotSize = 50 },
            auraBuffs = { iconSize = 48, campHiddenBonuses = camp },
            unlockMode = { hidden = { Loot = true }, layouts = layouts },
            journal = { scale = 2, hiddenQuests = quests },
            tankReminder = { ttsVoiceID = 3, macros = { MAGE = {} } },
        },
        Other = { qol = { fastLoot = true }, tankReminder = { ttsVoiceID = 1 } },
        Third = { bags = { enabled = true }, qol = { characterPanel = false, questRewards = rewards } },
    },
    charActive = { [ME] = "Mine", [ALT] = "Mine" },
    account = { bisLists = { MAGE = {} } },
}
for db, keys in pairs(LISTS) do
    sv.profiles.Lists = sv.profiles.Lists or { macros = { food = true, barOnly = { drink = true } },
        unlockMode = { lootFeedOffAlerts = true, anchoredTo = { Alerts = {} } } }
    local values = { slotSize = 50 }
    for _, key in ipairs(keys) do values[key] = { key } end
    sv.profiles.Lists[db] = values
end
sv.profiles.Lists.qol.lootRollBarsEuiWas = { value = true }
sv.profiles.Lists.qol.consumableBarDockHeld = true
local DEFAULTS = { fastLoot = false, slotSize = 37, enabled = true, characterPanel = true, inspectPanel = true }

local ns = { L = function(text) return text end, PRESETS = {}, Shared = { Settings = { pages = {} } },
    QueueReapply = function() reapplied = reapplied + 1 end,
    ReconcileModules = function(quiet) assert(quiet, "the page asks for the reload"); reconciled = reconciled + 1 end,
    ConfirmReload = function() reloads = reloads + 1 end, GamepadStandDown = function() return false end }
local listeners = {}
local function Get(store, key)
    local values = ns.SettingsRoot()[store]
    local value = values and values[key]
    if value == nil then return DEFAULTS[key] end
    return value
end
local S = { Get = function(key) return Get("qol", key) end }
function S.OnChange(listener) listeners[#listeners + 1] = listener end
function S.Set(key, value)
    local root = ns.SettingsRoot()
    root.qol = root.qol or {}
    root.qol[key] = value
    for _, listener in ipairs(listeners) do listener(key, value) end
end
ns.QoLSettings = S

local theirs = { themedCharacterSheet = false, themedInspectSheet = false }
local EllesmereUI = { GetBlizzWindowStyle = function(window)
    return window == "charsheet" and theirs.themedCharacterSheet and "on" or "off"
end }
local env = setmetatable({ ns = ns, DB = function() return sv end, CharKey = function() return ME end,
    AssignedProfile = function() return sv.charActive[ME] end, UnitName = function() return "Main" end,
    UNKNOWNOBJECT = "Unknown", ERR_NO_PROFILE = "no such profile",
    _G = { NaowhForever = ns, EllesmereUI = EllesmereUI, EllesmereUIDB = theirs },
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
}, { __index = _G })
local function Run(code, name) setfenv(assert(loadstring(code, name)), env)() end
Run(Slice("Core/Core.lua", "function ns.SettingsRoot()", "function ns.DB()")
    .. Slice("Core/Core.lua", "function ns.ResetProfileNamed(", "local function CountProfiles("), "Core.lua")
Run(Slice("Core/Profiles/ProfileShare.lua", "local OWN = ", "local PARTS = ") .. "ns.PROFILE_OWN = OWN", "Share.lua")
Run(Read("Core/Profiles/Setups.lua"), "Setups.lua")
Run(Read("NaowhForever_BiS/CharacterPanel/CharacterPanel.lua"), "CharacterPanel.lua")

local function Saved(name, store, key)
    local values = sv.profiles[name][store]
    return values and values[key]
end
local function Keys(t)
    local list = {}
    for k in pairs(t or {}) do list[#list + 1] = k end
    table.sort(list)
    return table.concat(list, " ")
end

check("the profile in use reads its own settings", Get("qol", "fastLoot") == true and Get("bags", "slotSize") == 50)
check("Reset works on the profile in use", ns.ResetProfileNamed("Mine") == true)
check("every setting reads its default", Get("qol", "fastLoot") == false and Get("bags", "slotSize") == 37)
check("saved quest rewards, the Bag Space ignore list and invite friends stay",
    Saved("Mine", "qol", "questRewards") == rewards and Saved("Mine", "qol", "bagSpaceIgnore") == ignored
    and Saved("Mine", "qol", "groupInvites") == friends)
check("hidden campfire bonuses, HUD layouts and hidden journal quests stay",
    Saved("Mine", "auraBuffs", "campHiddenBonuses") == camp and Saved("Mine", "unlockMode", "layouts") == layouts
    and Saved("Mine", "journal", "hiddenQuests") == quests)
check("what you answered about EllesmereUI's panels stays",
    Saved("Mine", "qol", "characterPanelAsked") == true and Saved("Mine", "qol", "characterPanelTookOver") == true
    and Saved("Mine", "qol", "inspectPanelAsked") == true and Saved("Mine", "qol", "inspectPanelTookOver") == true)
local mine = sv.profiles.Mine
check("nothing else is left saved, class macros included", Keys(mine) == "auraBuffs journal qol unlockMode"
    and Keys(mine.qol) == "bagSpaceIgnore characterPanelAsked characterPanelTookOver groupInvites "
        .. "inspectPanelAsked inspectPanelTookOver questRewards"
    and Keys(mine.auraBuffs) == "campHiddenBonuses" and Keys(mine.unlockMode) == "layouts"
    and Keys(mine.journal) == "hiddenQuests")
check("it is applied at once, module switches too", reapplied == 1 and reconciled == 1)
check("both characters still use it", sv.charActive[ME] == "Mine" and sv.charActive[ALT] == "Mine")
check("other profiles and the account's lists stay", sv.profiles.Other.qol.fastLoot == true
    and sv.profiles.Other.tankReminder.ttsVoiceID == 1 and sv.account.bisLists.MAGE ~= nil)

check("our panel stays on, so EllesmereUI's stays off", theirs.themedCharacterSheet == false and reloads == 0)
S.Set("characterPanel", false)
check("turning ours off after a Reset brings EllesmereUI's back", theirs.themedCharacterSheet == true and reloads == 1)
check("Reset turns ours on again and it takes over, as with a setup", ns.ResetProfileNamed("Mine") == true
    and S.Get("characterPanel") == true and theirs.themedCharacterSheet == false
    and Saved("Mine", "qol", "characterPanelTookOver") == true and reloads == 2)

check("a profile not in use here is reset as well", ns.ResetProfileNamed("Third") == true
    and Keys(sv.profiles.Third) == "qol" and Keys(sv.profiles.Third.qol) == "questRewards")
check("with nothing to apply, and our panel here not touched", reapplied == 2 and reconciled == 2 and reloads == 2
    and theirs.themedCharacterSheet == false)

ns.ResetProfileNamed("Lists")
local lists = sv.profiles.Lists
for db, keys in pairs(LISTS) do
    for _, key in ipairs(keys) do
        check("a list you made stays: " .. db .. "." .. key, lists[db][key] and lists[db][key][1] == key)
    end
    check("a setting beside it goes: " .. db, lists[db].slotSize == nil)
end
check("Roll Bars can still give EllesmereUI's back", lists.qol.lootRollBarsEuiWas.value == true)
check("saved layouts are not moved again", lists.qol.consumableBarDockHeld == true
    and Keys(lists.unlockMode) == "lootFeedOffAlerts")
check("the Consumable Bar's own macros are still known", Keys(lists.macros) == "barOnly" and lists.macros.barOnly.drink)

local ok, err = ns.ResetProfileNamed("Gone")
check("a profile that is not there is refused", ok == false and err == "no such profile" and sv.profiles.Gone == nil)

print(("test-profile-reset: %d checks passed"):format(checks))
