-- Bags.lua: the Bags module's settings, its table (ns.Bags), and whether its window runs or steps aside.
local ns = _G.NaowhForever
local F = ns.FEATURES.bags

local S = ns.UI.ModuleSettings("bags", {
    enabled = F.enabled,
    columns = 10,
    barMode = "always", goldPosition = "bottom", mainFree = F.mainFree, squareIcons = F.squareIcons,
    specialtyColors = F.specialtyColors,
    reagentColor = { r = 0.2, g = 0.9, b = 0.6 },
    ammoColor = { r = 1, g = 0.72, b = 0.2 },
    soulColor = { r = 0.76, g = 0.45, b = 1 },
    otherColor = { r = 0.25, g = 0.6, b = 1 },
    font = "", stackSize = 0, markSize = 11, goldSize = 10, freeSize = 14, bagCountSize = 10, cooldownSize = 12,
    categories = true,
    reagentSection = true,
    keyringSection = true,
    bank = true,
    guildBank = true,
    scale = 1,
    slotSize = 37,
    spacing = 4,
    fillTopDown = true,
    foldEmpty = true,
    layout = "flow",
    sorter = "nf",
    sortOrder = "type",
    sortFromEnd = false,
    autoSort = false,
    markLevel = true,
    markBound = true,
    markJunk = true,
    markLock = true,
    theme = "nf",
    dock = true,
})
ns.BagsSettings = S

local B = { Settings = S }
ns.Bags = B

function B.Other()
    return ns.Shared.Bags.OtherAddon()
end

function B.On()
    return S.Get("enabled") == true and B.Other() == nil
end

function B.Table(key)
    local t = S.Raw(key)
    if type(t) ~= "table" then
        t = {}
        S.DB()[key] = t
    end
    return t
end

function B.Changed(key)
    S.Set(key, S.Raw(key))
end
