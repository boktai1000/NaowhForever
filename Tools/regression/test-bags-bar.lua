-- Loads the Bags module's bag bar (NaowhForever_Bags/View/BagBar.lua) against stub frames and checks: every slot, the
-- reagent bag and keyring included, has the same gap; square icons zoom and edge every icon but the keyring's, whose
-- black art is drawn with ADD; and the button that shows the bag slots reports itself and lights while they show.
-- Run from the repo root: lua Tools/regression/test-bags-bar.lua
local settings = { squareIcons = false, bagCountSize = 10, font = "" }
local Region = {}
Region.__index = function(_, key)
    return Region[key] or (type(key) == "string" and key:find("^%u") and function() end) or nil
end
local function New() return setmetatable({ scripts = {} }, Region) end
function Region:CreateTexture() return New() end
function Region:SetPoint(_, _, _, x) self.x = x end
function Region:SetText(text) self.value = text end
function Region:GetUnboundedStringWidth() self.measured = (self.measured or 0) + 1 return #self.value * 6 end
function Region:SetScale(scale) self.scale = scale end
function Region:SetWidth(w) self.w = w end
function Region:SetTexCoord(c) self.crop = c end
function Region:SetBlendMode(mode) self.blend = mode end
function Region:SetShown(on) self.shown = on end
function Region:Show() self.shown = true end
function Region:Hide() self.shown = false end
function Region:IsShown() return self.shown end
function Region:SetScript(name, fn) self.scripts[name] = fn end

local BAG, REAGENT, KEYRING, TOGGLE = 1, 5, -1, -100
local B = { Settings = { Get = function(key) return settings[key] end },
    C = { BAR_SLOT = 30, BAR_GAP = 4, ICON_ZOOM = 0.12, REAGENT_BAG = REAGENT, KEYRING = KEYRING, BAG_TOGGLE = TOGGLE } }
local env = setmetatable({
    NaowhForever = { Bags = B, L = tostring, THEME = { line = { r = 9 } }, Font = New, Solid = New,
        Shared = { Parts = { HudFont = function() end } },
        Border = function(owner) return { SetColor = function(_, r, _, _, a) owner.edgeRed, owner.edgeAlpha = r, a end } end },
    C_Container = { GetContainerNumSlots = function() return 8 end, GetContainerNumFreeSlots = function() return 2 end,
        ContainerIDToInventoryID = function(bag) return bag end },
    Enum = { BagIndex = { Backpack = 0, CharacterBankTab_1 = 6, CharacterBankTab_9 = 14, Characterbanktab = -2 } },
    ITEM_QUALITY_COLORS = { [2] = { r = 5 } },
    GetInventoryItemQuality = function(_, inv) return inv == BAG and 2 or nil end,
    GetInventoryItemTexture = function() return 1 end,
    GetCursorInfo = function() end,
    CreateFrame = New,
}, { __index = _G })
env._G = env
setfenv(assert(loadfile("NaowhForever_Bags/View/BagBar.lua")), env)()

local picked
local bar = B.BagBar.New(New(), function(_, kind) picked = kind end)
bar.free = function() return 63 end
local list = { 0, BAG, REAGENT, TOGGLE, KEYRING }
B.BagBar.Set(bar, list)
for i, button in ipairs(bar.buttons) do assert(button.x == (i - 1) * 34, "every slot has the same gap") end
assert(bar.w == 166 and B.BagBar.Width(list) == 166 and B.BagBar.Width({}) == 0)
local bag, toggle, keyring = bar.buttons[2], bar.buttons[4], bar.buttons[5]
assert(toggle.count.value == 63 and bag.count.value == "6/8", "total free slots and each bag's own count")
assert(bag.icon.crop == 0 and bag.edgeAlpha == nil and keyring.icon.blend == "ADD" and bag.icon.blend == "BLEND")

settings.squareIcons = true
B.BagBar.Paint(bar)
assert(bag.icon.crop == 0.12 and bag.edgeRed == 5 and bag.edgeAlpha == 1, "a bag's icon zooms, edged in its quality")
assert(toggle.icon.crop == 0.12 and toggle.edgeRed == 9 and keyring.icon.crop == 0)
settings.squareIcons = false
B.BagBar.Paint(bar)
assert(bag.icon.crop == 0 and bag.edgeAlpha == 0, "and goes back")

toggle.scripts.OnClick(toggle, "LeftButton")
assert(picked == "toggle" and toggle.edge.shown == false)
bar.expanded = true
B.BagBar.Paint(bar)
assert(toggle.edge.shown == true and bag.edge.shown == false)
bar.free = function() return 101, 144 end
B.BagBar.Paint(bar)
assert(toggle.count.value == "101/144" and toggle.count.scale < 1, "large bank totals fit the button")
B.BagBar.Paint(bar)
assert(toggle.count.measured == 1, "unchanged totals do not remeasure the font")
bar.free = function() return 1, 8 end
B.BagBar.Paint(bar)
assert(toggle.count.scale == 1 and toggle.count.value == "1/8", "short labels regain full size")
local hit = false
local arrow = B.BagBar.Arrow(New(), bar, function() hit = true end)
arrow.scripts.OnClick()
assert(hit, "the arrow invokes its row's toggle")
print("PASS bags bar")
