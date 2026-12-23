-- Run with Lua 5.1 from the repository root: no addon file uses a name the game now keeps only in its Blizzard_Deprecated
-- addons (CONTRIBUTING, Forever only). Each is listed with the call that replaced it.
local TocFiles = dofile("Tools/regression/toc_files.lua")

local OLD = {
    ChatEdit_InsertLink = "ChatFrameUtil.InsertLink",
    DoReadyCheck = "C_PartyInfo.DoReadyCheck",
    GetActionText = "C_ActionBar.GetActionText",
    GetActionTexture = "C_ActionBar.GetActionTexture",
    IsPlayerSpell = "C_SpellBook.IsSpellKnown",
    SendChatMessage = "C_ChatInfo.SendChatMessage",
}

local function Find(line)
    for from, name in line:gmatch("()([%a_][%w_]*)") do
        if OLD[name] and not line:sub(1, from - 1):find("[%.:]$") then return name end
    end
end

assert(Find("if IsPlayerSpell(id) then") == "IsPlayerSpell", "the scan finds an old name")
assert(not Find("if C_ActionBar.GetActionText(slot) then"), "and leaves the current call alone")

local found, files = {}, TocFiles("%.lua$")
for _, path in ipairs(files) do
    if not path:find("^Libs/") then
        local at = 0
        for line in io.lines(path) do
            at = at + 1
            local name = not line:find("^%s*%-%-") and Find(line)
            if name then found[#found + 1] = ("%s:%d: %s, use %s"):format(path, at, name, OLD[name]) end
        end
    end
end
assert(#found == 0, "old names in the addon:\n" .. table.concat(found, "\n"))
print(("test-current-api: %d files use the game's current names"):format(#files))
