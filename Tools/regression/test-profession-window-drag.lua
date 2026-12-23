-- Run with Lua 5.1 from the repository root: the Professions window can be dragged. Until it
-- has been, it opens on Blizzard's window as before; once it has, Blizzard's invisible window is
-- moved to where it was left, never in combat, and this one sits on it. Blizzard's window is never
-- anchored to this one, which would make it protected. What hangs off its edges, the profession tabs
-- on either side and the docked Shopping List, is brought back on screen.
local checks = 0
local function check(label, value) assert(value, label); checks = checks + 1 end

local function Read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a"):gsub("\r\n", "\n"); f:close()
    return s
end

local source = Read("NaowhForever_Professions/UI/Takeover.lua")
local first = assert(source:find("local function ScaleBlizzard(", 1, true))
local save = assert(source:find("function Drag.Save(", first, true))
local last = assert(source:find("\nend\n", save, true))
local chunk = "local win\n" .. source:sub(first, last + 4)
    .. "return function(w) win = w end, Drag"

local function Frame(name)
    local f = { name = name, points = {}, shown = true }
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function f:IsShown() return self.shown end
    function f:IsProtected() return self.protected end
    function f:GetLeft() return self.left end
    function f:GetTop() return self.top end
    function f:GetBottom() return self.bottom end
    function f:GetRight() return self.right end
    function f:GetEffectiveScale() return self.scale or 1 end
    function f:GetScale() return self.scale or 1 end
    function f:SetScale(scale) self.scale = scale end
    return f
end

-- Methods on the metatable, as on a real widget, so a hook set on the frame itself can be told apart.
local function Widget(name)
    local f = Frame(name)
    local methods = { SetPoint = f.SetPoint, SetScale = f.SetScale }
    f.SetPoint, f.SetScale = nil, nil
    return setmetatable(f, { __index = methods })
end

local settings, combat, docked = {}, false, nil
local pf, ui, win = Widget("pf"), Frame("UIParent"), Frame("win")
local env = {
    S = { Get = function(k) return settings[k] end, Set = function(k, v) settings[k] = v end },
    InCombatLockdown = function() return combat end,
    ProfessionsFrame = pf,
    UIParent = ui,
    EMPTY = {},
    Points = function(f)
        local points = {}
        for i, pt in ipairs(f.points) do points[i] = pt end
        return points
    end,
    SCALE_SLACK = tonumber(assert(source:match("local SCALE_SLACK = ([%d.]+)"))),
    ns = { DockedShoppingList = function() return docked end },
}
env._G = env
local fn = assert(loadstring(chunk))
setfenv(fn, setmetatable(env, { __index = _G }))
local SetWin, Drag = fn()
SetWin(win)
local Follow, PlaceWindow, SavePosition = Drag.Follow, Drag.Place, Drag.Save
local function Pending() return Drag.pending end

-- Never dragged: on Blizzard's window, and Blizzard's window is left to the panel manager.
PlaceWindow()
check("undragged window sits on Blizzard's", win.points[1][2] == pf and win.points[1][1] == "TOPLEFT")
Follow()
check("undragged leaves Blizzard's window alone", #pf.points == 0)

-- Dragged: the position is kept, Blizzard's window moves there and the window sits on it.
win.left, win.top = 300, 700
SavePosition()
check("position saved", settings.windowPos.x == 300 and settings.windowPos.y == 700)
Follow()
check("Blizzard's window moved to the position",
    #pf.points == 1 and pf.points[1][2] == ui and pf.points[1][4] == 300 and pf.points[1][5] == 700)
check("window sits on Blizzard's", #win.points == 1 and win.points[1][2] == pf)

-- Blizzard's window at another scale is placed in its own units.
pf.scale, win.scale = 0.5, 1
Follow()
check("scaled position", pf.points[1][4] == 600 and pf.points[1][5] == 1400)
pf.scale = nil

-- In combat nothing moves; the pin waits for combat to end.
pf.points = { { "TOPLEFT", ui, "TOPLEFT", 16, -116 } }
combat = true
Follow()
check("no move in combat", pf.points[1][2] == ui)
check("move queued", Pending())
combat = false
Follow()
check("moved after combat", pf.points[1][4] == 300 and not Pending())
check("window back on Blizzard's after combat", win.points[1][2] == pf)

-- BlizzMove and MoveAny hook SetPoint on Blizzard's window and put it back at their own spot;
-- the dragged spot is not handed to that hook.
local moverRan = false
pf.SetPoint = function(self, ...)
    getmetatable(self).__index.SetPoint(self, ...)
    moverRan = true
    self.points = { { "CENTER", ui, "CENTER", 0, 0 } }
end
Follow()
check("a window mover's SetPoint hook does not pull Blizzard's window back",
    not moverRan and pf.points[1][2] == ui and pf.points[1][4] == 300 and pf.points[1][5] == 700)
pf.SetPoint = nil

-- EllesmereUI's Shifter re-places Blizzard's window at its saved spot on every SetPoint, so the
-- dragged spot is written there too; with Shifter off its positions are left alone.
env.EllesmereUIDB = { shifterEnabled = false }
Follow()
check("Shifter off untouched", env.EllesmereUIDB.shifterPositions == nil)
env.EllesmereUIDB = { shifterEnabled = true, shifterPositions = { ProfessionsFrame = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 } } }
Follow()
local shifted = env.EllesmereUIDB.shifterPositions.ProfessionsFrame
check("Shifter spot follows the drag", shifted.point == "TOPLEFT" and shifted.relPoint == "BOTTOMLEFT"
    and shifted.x == 300 and shifted.y == 700)
env.EllesmereUIDB = { shifterEnabled = true }
Follow()
check("Shifter spot written when it had none", env.EllesmereUIDB.shifterPositions.ProfessionsFrame.x == 300)
env.EllesmereUIDB = nil

-- A hidden window (module off, or a profession it does not show) does not pull Blizzard's.
pf.points = { { "TOPLEFT", ui, "TOPLEFT", 16, -116 } }
win.shown = false
Follow()
check("hidden window leaves Blizzard's alone", pf.points[1][2] == ui)

-- With the overview docked the window is protected, so StopMovingOrSizing is blocked in combat.
-- A drag tried in combat is neither started nor stopped, and one still going on the protected
-- window when combat starts is ended on PLAYER_REGEN_DISABLED, which fires before the lockdown.
local stop = assert(source:find("local function OnDragStop(self)", first, true))
local stopEnd = assert(source:find("\nend\n", stop, true))
local dragFn = assert(loadstring("local win, tabsLeft\n" .. source:sub(first, stopEnd + 4)
    .. "return function(w) win = w end, Drag, OnDragStart, OnDragStop"))
setfenv(dragFn, getfenv(fn))
local SetDragWin, DragState, OnDragStart, OnDragStop = dragFn()
local moves, stops = 0, 0
function win:StartMoving() moves = moves + 1 end
function win:StopMovingOrSizing() stops = stops + 1 end
SetDragWin(win)
win.shown = true
combat = true
OnDragStart(win)
OnDragStop(win)
check("a drag tried in combat is not started", moves == 0)
check("a drag tried in combat is not stopped", stops == 0)
combat = false
OnDragStart(win)
check("a drag out of combat starts", moves == 1 and DragState.moving)
OnDragStop(win)
check("the drag is stopped once", stops == 1 and not DragState.moving)
OnDragStop(win)
check("a second stop does nothing", stops == 1)
check("combat start is listened for", source:match("local EVENTS = (%b{})"):find('"PLAYER_REGEN_DISABLED"', 1, true))

local onEvent = assert(source:find("local function OnEvent(", 1, true))
local onEventEnd = assert(source:find("\nend\n", onEvent, true))
local eventFn = assert(loadstring(source:sub(onEvent, onEventEnd + 4) .. "return OnEvent"))
local protected, ended, queued = true, 0, 0
local gripShown = true
setfenv(eventFn, setmetatable({
    ns = { ProfBagChanges = 0 }, waiting = {}, QUIET = {}, REREAD = {}, W = {}, hooked = true,
    win = { IsShown = function() return true end, IsProtected = function() return protected end,
        resizeGrip = { Show = function() gripShown = true end, Hide = function() gripShown = false end } },
    Drag = { moving = true },
    OnDragStop = function() ended = ended + 1 end,
    Queue = function() queued = queued + 1 end,
}, { __index = _G }))
local OnEvent = eventFn()
OnEvent(nil, "PLAYER_REGEN_DISABLED")
check("combat start ends a drag on the protected window", ended == 1 and queued == 0)
protected = false
OnEvent(nil, "PLAYER_REGEN_DISABLED")
check("a drag on an unprotected window carries on into combat", ended == 1 and queued == 0)
check("the resize grip is hidden in combat", not gripShown)

-- Fitting to the screen: the profession tabs (on either edge) and the docked Shopping List are kept on
-- a 1920 by 1080 screen by moving the window, and Blizzard's with it, just enough.
local fitEnd = assert(source:find("\nend\n", assert(source:find("function Drag.Fit()", first, true)), true))
local fitFn = assert(loadstring("local win\n" .. source:sub(first, fitEnd + 4)
    .. "return function(w) win = w end, Drag"))
local function Box(left, bottom, w, h, scale)
    local box = Frame("box")
    box.left, box.top, box.scale = left, bottom + h, scale
    function box:GetRight() return self.left + w end
    function box:GetBottom() return self.top - h end
    return box
end
function ui:GetWidth() return 1920 end
function ui:GetHeight() return 1080 end
setfenv(fitFn, getfenv(fn))
local SetFitWin, FitDrag = fitFn()
env.savedTabPoints = {}
env.FIT_SLACK = tonumber(assert(source:match("local FIT_SLACK = (%d+)")))
local function Fit(winLeft, winBottom, tabLeft, tabBottom, tabScale)
    settings.windowPos = nil
    local w = Box(winLeft, winBottom, 800, 600)
    w.ClearAllPoints, w.SetPoint = pf.ClearAllPoints, pf.SetPoint
    pf.ProfessionsOverviewTab = Box(tabLeft, tabBottom, 50, 50, tabScale)
    pf.rightProfessionTabs = { Box(tabLeft, tabBottom - 50, 50, 50, tabScale) }
    SetFitWin(w)
    FitDrag.Fit()
    return settings.windowPos
end

check("all on screen: nothing moves", Fit(500, 300, 1300, 750) == nil)
local pos = Fit(1100, 300, 1900, 750)
check("tabs on the right edge past the screen: moved left until they show", pos and pos.x == 1070 and pos.y == 900)
check("and Blizzard's window moved with it", pf.points[#pf.points][4] == 1070)
pos = Fit(20, 300, -30, 750)
check("tabs on the left edge past the screen: moved right until they show", pos and pos.x == 50 and pos.y == 900)
check("the window itself may stay part off screen while its tabs show", Fit(-600, 300, 150, 750) == nil)
pos = Fit(500, -400, 1300, -60)
check("dragged down: moved up until the lowest tab shows", pos and pos.x == 500 and pos.y == 310)
docked = Box(2102, 300, 380, 600)
pos = Fit(1300, 300, 1250, 750)
check("the docked Shopping List past the right edge: moved left until it shows", pos and pos.x == 738)
docked = Box(1302, 300, 900, 600)
pos = Fit(500, 300, 10, 750)
check("too wide for the screen: the left edge wins", pos and pos.x == 490)
docked = nil
pf.rightProfessionTabs = nil
check("hidden tabs do not count", (function()
    settings.windowPos = nil
    local w = Box(500, 300, 800, 600)
    w.ClearAllPoints, w.SetPoint = pf.ClearAllPoints, pf.SetPoint
    local hiddenTab = Box(1900, 750, 50, 50)
    hiddenTab.shown = false
    pf.ProfessionsOverviewTab = hiddenTab
    SetFitWin(w)
    FitDrag.Fit()
    return settings.windowPos == nil
end)())
pos = Fit(20, 300, -15, 375, 2)
check("a tab at another scale is measured in the window's units", pos and pos.x == 50)
ui.scale = 0.5
pos = Fit(100, 300, 930, 400)
check("and the screen in them too, at another UI scale", pos and pos.x == 80 and pos.y == 900)
ui.scale = nil
check("less than a pixel past the edge, from rounding, moves nothing", Fit(1100, 300, 1870.4, 750) == nil)
env.savedTabPoints = nil
check("tabs not yet docked on the window, while it is still opening: nothing moves",
    Fit(1100, 300, 1900, 750) == nil)
env.savedTabPoints = {}
FitDrag.pending = true
check("a move waiting for combat to end: nothing is saved from the spot it has not left yet",
    Fit(1100, 300, 1900, 750) == nil)
FitDrag.pending = nil
check("after combat the queued move is made, then the window fit", source:find(
    "if Drag.pending then\n            Drag.Follow()\n            Drag.Fit()\n        end", 1, true))

docked = nil
check("a full-size window below the screen's edge is left there", Fit(500, -200, 1300, 200) == nil)
do
    local w = Box(500, -200, 800, 600)
    w.ClearAllPoints, w.SetPoint, w.nfZoom = pf.ClearAllPoints, pf.SetPoint, 1
    settings.windowPos = nil
    SetFitWin(w)
    FitDrag.Fit()
    check("one resized on another profile, with no place on this one, is brought up", settings.windowPos
        and settings.windowPos.y == 600)
end

settings.windowPos = { x = 300, y = 700 }
win.shown, combat = true, false
Drag.moving = true
pf.points, win.points = {}, { { "TOPLEFT", ui, "BOTTOMLEFT", 500, 600 } }
Follow()
check("while it is being dragged, Blizzard placing its window does not pull ours back to it",
    #pf.points == 0 and win.points[1][2] == ui and win.points[1][4] == 500)
Drag.moving = false
Follow()
check("once let go it follows again", #pf.points > 0 and win.points[1][2] == pf)
check("letting go clears the drag before following", source:find(
    "    Drag.moving = false\n    self:StopMovingOrSizing()\n    Drag.Save()\n    Drag.Follow()", 1, true))

-- Resizing: the grip scales our window from its top left. Letting go gives Blizzard's window the same scale, so
-- it does not reach out, invisible, past a smaller one, and docks the tabs again at that scale.
local gripStart = assert(source:find("local function OnGripUp()", 1, true))
local gripEnd = assert(source:find("\nend\n", assert(source:find("local function BuildGrip()", gripStart, true)), true))
local zoomFn = assert(loadstring("local win, tabsLeft\n" .. source:sub(first, stopEnd + 4) .. source:sub(gripStart, gripEnd + 4)
    .. "return function(w) win = w end, Drag, BuildGrip, RestoreScale"))
setfenv(zoomFn, getfenv(fn))
local SetZoomWin, ZoomDrag, BuildGrip, RestoreScale = zoomFn()
local begun
local grip, tabDocks = { scripts = { OnMouseDown = function() begun = win.points[1][2] end } }, 0
function grip:HookScript(name, run) self.scripts[name] = run end
function grip:GetScript(name) return self.scripts[name] end
function grip:SetScript(name, run) self.scripts[name] = run end
env.ZOOM_KEY = "professions"
env.ns.Shared = { Parts = { ZoomGrip = function(w) w.resizeGrip = grip return grip end } }
env.DockTabs = function(on) if on then tabDocks = tabDocks + 1 end end
env.savedTabPoints = {}
pf.ProfessionsOverviewTab, pf.rightProfessionTabs, pf.scale = nil, nil, nil
win.scale, win.left, win.top, win.bottom, win.right = 1, 300, 700, 100, 1100
settings.windowPos = { x = 300, y = 700 }
SetZoomWin(win)
BuildGrip()
check("the grip is hidden whenever the window updates in combat", source:find(
    "    win.resizeGrip:SetShown(not InCombatLockdown())", 1, true))
ZoomDrag.Follow()
check("a window never resized leaves the scale of Blizzard's alone", pf.scale == nil)
grip.scripts.OnMouseDown(grip, "LeftButton")
win.scale, win.nfZoom, win.left, win.top = 0.8, 0.8, 375, 875
ZoomDrag.Follow()
check("while it is being resized, Blizzard's window stays put", pf.scale == nil)
check("ours is off it before the resize begins, so the game placing it does not pull ours along", begun == ui)
grip.scripts.OnMouseUp(grip, "LeftButton")
check("let go, Blizzard's window has its scale", pf.scale == 0.8 and tabDocks == 1)
check("and the top left corner has not moved", settings.windowPos.x == 300 and settings.windowPos.y == 700
    and pf.points[1][4] == 375 and pf.points[1][5] == 875)
pf.scale = 1
ZoomDrag.Follow()
check("Blizzard fitting its window again does not undo it", pf.scale == 0.8 and tabDocks == 2)
settings.windowPos, pf.scale, combat = nil, 1, true
pf.points = { { "TOPLEFT", ui, "TOPLEFT", 16, -116 } }
ZoomDrag.Follow()
check("in combat Blizzard's keeps its scale, and ours covers it", pf.scale == 1 and win.scale == 1 and ZoomDrag.pending)
win.protected = true
win.scale = 0.8
ZoomDrag.Follow()
check("a protected window is not scaled in combat", win.scale == 0.8)
win.protected, win.scale = nil, 1
combat = false
ZoomDrag.Follow()
check("once it ends both are scaled", pf.scale == 0.8 and win.scale == 0.8 and not ZoomDrag.pending)
check("a window never dragged stays where the game put it", #pf.points == 1 and pf.points[1][3] == "TOPLEFT"
    and pf.points[1][4] == 20 and pf.points[1][5] == -145)
combat = true
RestoreScale()
check("stepping aside in combat waits for its end to put Blizzard's back", pf.scale == 0.8 and env.tabsPending)
combat, env.tabsPending = false, nil
RestoreScale()
check("stepping aside gives Blizzard's window its scale and place back", pf.scale == 1
    and pf.points[1][4] == 16 and pf.points[1][5] == -116)
pf.scale = 1.2
ZoomDrag.Follow()
grip.scripts.OnMouseDown(grip, "LeftButton")
win.scale, win.nfZoom = 0.7, 0.7
grip.scripts.OnMouseUp(grip, "LeftButton")
check("resized twice", pf.scale == 0.7)
RestoreScale()
check("still the game's own scale comes back, not the first resize's", pf.scale == 1.2)
settings.windowPos = { x = 300, y = 700 }
grip.scripts.OnMouseDown(grip, "RightButton")
win.scale, win.nfZoom, win.left, win.top = 1, 1, 300, 700
grip.scripts.OnMouseUp(grip, "RightButton")
check("a right-click puts both back to full size", pf.scale == 1 and pf.points[1][4] == 300)
env.savedTabPoints = nil

-- Raising: the auction house shares the window's strata, so opening or clicking the window raises it, and
-- the docked Shopping List, tabs and book cards are levelled again on top of it.
local lift = assert(source:find("local function Lift()", 1, true))
local liftEnd = assert(source:find("\nend\n", lift, true))
local liftFn = assert(loadstring(source:sub(lift, liftEnd + 4) .. "return Lift"))
local calls, liftProtected, liftCombat, booked, liftShown = {}, false, false, false, true
local list = { Raise = function() calls[#calls + 1] = "list" end }
local liftEnv = {
    win = { GetAlpha = function() return 1 end, Raise = function() calls[#calls + 1] = "win" end, IsProtected = function() return liftProtected end,
        IsShown = function() return liftShown end },
    ns = { DockedShoppingList = function() return list end },
    InCombatLockdown = function() return liftCombat end,
    DockTabs = function(on) if on then calls[#calls + 1] = "tabs" end end,
    DockCards = function() calls[#calls + 1] = "cards" end,
    ProfessionsFrame = { BookPage = {} },
}
setfenv(liftFn, setmetatable(liftEnv, { __index = function(_, k) if k == "bookDocked" then return booked end end }))
local Lift = liftFn()
Lift()
check("the window is raised first, then the Shopping List and the tabs", table.concat(calls, ",") == "win,list,tabs")
calls, booked = {}, true
Lift()
check("on the book page the cards are docked again too", table.concat(calls, ",") == "win,list,tabs,cards")
calls, liftCombat, liftProtected = {}, true, true
Lift()
check("a protected window is left alone in combat", #calls == 0)
calls, liftProtected = {}, false
Lift()
check("an unprotected one is still raised in combat", calls[1] == "win")
calls, liftCombat, liftShown = {}, false, false
Lift()
check("a lift queued before the window closed leaves the tabs on Blizzard's window", #calls == 0)
check("opening it raises it, and again on the next frame", source:find("win:Show()\n        Lift()\n        LiftSoon()", 1, true))
check("only a press counts: a release opens windows from our buttons, and a lift after it put them behind ours",
    source:find('local CLICKS = { "GLOBAL_MOUSE_DOWN" }', 1, true))
check("it is toplevel, as every other window is, so a click brings it to the front",
    source:find("win:SetToplevel(true)", 1, true))

-- Only a click on the window or its parts raises it, on the next frame, after the game's own raise; a
-- click on a window lying over it (the Bags, the Crafting Queue) leaves that one in front.
local owns = assert(source:find("local function Owns(frame)", 1, true))
local downEnd = assert(source:find("\nend\n", assert(source:find("local function OnClick()", owns, true)), true))
local downFn = assert(loadstring(source:sub(owns, downEnd + 4) .. "return OnClick"))
local function Child(parent) return { GetParent = function() return parent end } end
local pwin, plist, ptab, pcard = Child(nil), Child(nil), Child(nil), Child(nil)
local focus, later, raises = nil, {}, 0
setfenv(downFn, {
    win = pwin, tabLayers = { [ptab] = true }, docked = { [pcard] = true }, Lift = function() raises = raises + 1 end, NEXT_FRAME = 0,
    ns = { DockedShoppingList = function() return plist end },
    GetMouseFoci = function() return { focus } end,
    C_Timer = { After = function(delay, run) later[#later + 1] = delay == 0 and run end },
})
local OnMouseDown = downFn()
local function Clicked(frame)
    focus, later, raises = frame, {}, 0
    OnMouseDown()
    for _, run in ipairs(later) do run() end
    return raises == 1
end
check("a click on the window raises it next frame", Clicked(pwin))
check("so does one on its parts", Clicked(Child(Child(pwin))))
check("on the docked Shopping List", Clicked(Child(plist)))
check("on a profession tab", Clicked(ptab))
check("on a book card's button", Clicked(pcard))
check("a click on a window over it does not", not Clicked(Child(Child(nil))))
check("nor one on nothing", not Clicked(nil))

-- A recipe's tooltip hangs off the window's edge, not the row's, whatever size the window is.
local recipes = Read("NaowhForever_Professions/UI/RecipeList.lua")
local tip = assert(recipes:find("local function PlaceTip(row)", 1, true))
local tipFn = assert(loadstring(recipes:sub(tip, assert(recipes:find("\nend\n", tip, true)) + 4) .. "return PlaceTip"))
local tooltip, tipWin, tipRow = Frame("tip"), Frame("win"), Frame("row")
function tooltip:Show() end
function tooltip:GetWidth() return 300 end
setfenv(tipFn, { GameTooltip = tooltip, win = tipWin })
tipWin.scale, tipWin.left, tipWin.right, tipRow.left, tipRow.right = 1.5, 10, 766, 18, 340
tipFn()(tipRow)
check("right of an enlarged window", tooltip.points[1][3] == "TOPRIGHT" and tooltip.points[1][4] == 426 * 1.5)
tipWin.left, tipRow.left = 400, 408
tipFn()(tipRow)
check("left of it where there is room", tooltip.points[1][3] == "TOPLEFT" and tooltip.points[1][4] == -12)

print(("profession window drag: %d checks passed"):format(checks))
