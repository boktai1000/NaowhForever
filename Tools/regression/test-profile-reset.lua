-- Run with Lua 5.1 from the repository root: Reset on the Profiles page (ns.ResetProfileNamed in Core/Core.lua) puts
-- every setting of the profile back to its default, by leaving nothing saved in it, and applies the change at once
-- when the profile is in use here. Other profiles, the account's own data and who uses what are left alone.
local checks = 0
local function check(label, ok) assert(ok, label); checks = checks + 1 end

local file = assert(io.open("Core/Core.lua", "rb"))
local core = file:read("*a"):gsub("\r\n", "\n"); file:close()
local function Slice(from, to)
    local first = assert(core:find(from, 1, true))
    return core:sub(first, assert(core:find(to, first, true)) - 1)
end

local ME, ALT = "Main-Realm", "Alt-Realm"
local reapplied, reconciled = 0, 0
local sv = {
    profiles = {
        Mine = { qol = { enabled = true, fastLoot = true }, bags = { enabled = true, slotSize = 50 },
            tankReminder = { ttsVoiceID = 3 } },
        Other = { qol = { fastLoot = true }, tankReminder = { ttsVoiceID = 1 } },
        Third = { bags = { enabled = true } },
    },
    charActive = { [ME] = "Mine", [ALT] = "Mine" },
    account = { bisLists = { MAGE = {} } },
}
local ns = { L = function(text) return text end, QueueReapply = function() reapplied = reapplied + 1 end,
    ReconcileModules = function() reconciled = reconciled + 1 end }
local env = setmetatable({ ns = ns, DB = function() return sv end, CharKey = function() return ME end,
    AssignedProfile = function() return sv.charActive[ME] end, UnitName = function() return "Main" end,
    UNKNOWNOBJECT = "Unknown", ERR_NO_PROFILE = "no such profile" }, { __index = _G })
local chunk = assert(loadstring(Slice("function ns.SettingsRoot()", "function ns.DB()")
    .. Slice("function ns.ResetProfileNamed(", "local function CountProfiles(")))
setfenv(chunk, env)
chunk()

local DEFAULTS = { fastLoot = false, slotSize = 37 }
local function Get(store, key)
    local values = ns.SettingsRoot()[store]
    local value = values and values[key]
    if value == nil then return DEFAULTS[key] end
    return value
end

check("the profile in use reads its own settings", Get("qol", "fastLoot") == true and Get("bags", "slotSize") == 50)
check("Reset works on the profile in use", ns.ResetProfileNamed("Mine") == true)
check("every setting reads its default", Get("qol", "fastLoot") == false and Get("bags", "slotSize") == 37)
check("nothing is left saved in it", next(sv.profiles.Mine) == nil)
check("it is applied at once, module switches too", reapplied == 1 and reconciled == 1)
check("both characters still use it", sv.charActive[ME] == "Mine" and sv.charActive[ALT] == "Mine")
check("other profiles and the account's lists stay", sv.profiles.Other.qol.fastLoot == true
    and sv.profiles.Other.tankReminder.ttsVoiceID == 1 and sv.account.bisLists.MAGE ~= nil)

check("a profile not in use here is reset as well", ns.ResetProfileNamed("Third") == true
    and next(sv.profiles.Third) == nil)
check("with nothing to apply", reapplied == 1 and reconciled == 1)

local ok, err = ns.ResetProfileNamed("Gone")
check("a profile that is not there is refused", ok == false and err == "no such profile" and sv.profiles.Gone == nil)

print(("test-profile-reset: %d checks passed"):format(checks))
