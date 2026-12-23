-- Menus.lua: the right-click menu on a section's name, By Type's or By Bag's, and the Alt-right-click menu on an item: move, fold, hide, rename, pin, Ignore Sort and lock.
local ns = _G.NaowhForever

local B = ns.Bags
local S = B.Settings
local Categories, Sections, Lock, Button = B.Categories, B.Sections, B.Lock, B.Button

local NAME_LETTERS = 40
local RULE_LETTERS = 200
local TEXT_TOP = ns.L("Move to Top")
local TEXT_UP = ns.L("Move Up")
local TEXT_DOWN = ns.L("Move Down")
local TEXT_BOTTOM = ns.L("Move to Bottom")
local TEXT_FOLD = ns.L("Fold")
local TEXT_BREAK = ns.L("Start a New Row")
local TEXT_HIDE = ns.L("Hide (items go to the next section)")
local TEXT_SHOW = ns.L("Hidden Sections")
local TEXT_RENAME = ns.L("Rename")
local TEXT_RENAME_ASK = ns.L("Name this section")
local TEXT_RULE = ns.L("Edit Search Rule")
local TEXT_SKIP = ns.L("Skip")
local TEXT_RULE_ASK = ns.L("Items matching this search land here, e.g. trade goods & herb or ilvl>40 & boe")
local TEXT_NEW = ns.L("New Section")
local TEXT_NEW_ASK = ns.L("Name the new section")
local TEXT_DELETE = ns.L("Delete Section")
local TEXT_DELETE_ASK = ns.L("Delete the %s section? Its items go back where they were.")
local TEXT_UNPIN = ns.L("Unpin %d Items")
local TEXT_RESET = ns.L("Reset Sections")
local TEXT_RESET_ASK = ns.L("Put every built-in section back in its first order, name and fold?")
local TEXT_LOCK = ns.L("Lock")
local TEXT_UNLOCK = ns.L("Unlock")
local TEXT_PIN = ns.L("Pin to Section")
local TEXT_UNPIN_ONE = ns.L("Unpin")
local TEXT_JUNK = ns.L("Mark as Junk")
local TEXT_NOT_JUNK = ns.L("Not Junk")
local TEXT_IGNORE_SORT = ns.L("Ignore Sort")
local TEXT_IGNORE_SORT_TIP = ns.L("Sort leaves this section's items where you put them.")
local TEXT_NEEDS_NF_SORT = ns.L("Needs the Sorter setting in Bags set to NF.")
local TEXT_ACCOUNT_SORT = ns.L("The account bank always uses the game's sort, which can't leave items in place.")
local TEXT_SECTION = ns.L("Section")
local TEXT_NEW_DOTS = ns.L("New Section...")
local TEXT_LEAVE = ns.L("Remove from Section")

local function NewSection(rule)
    ns.PromptText(TEXT_NEW_ASK, "", NAME_LETTERS, function(name)
        name = name and name:match("^%s*(.-)%s*$") or ""
        if name == "" then return end
        local id = Categories.Add(name, rule or "")
        if not rule then
            ns.PromptText(TEXT_RULE_ASK, "", RULE_LETTERS, function(text) Categories.SetRule(id, text or "") end,
                nil, nil, nil, TEXT_SKIP)
        end
    end)
end

local function Hidden(root)
    local menu
    for _, cat in ipairs(Categories.Ordered()) do
        if Categories.Hidden(cat.id) then
            menu = menu or root:CreateButton(TEXT_SHOW)
            local id = cat.id
            menu:CreateButton(Categories.Name(id), function() Categories.SetHidden(id, false) end)
        end
    end
end

function B.SectionMenu(owner, id)
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(Categories.Name(id))
        root:CreateButton(TEXT_TOP, function() Categories.MoveTo(id, 1) end)
        root:CreateButton(TEXT_UP, function() Categories.MoveBy(id, -1) end)
        root:CreateButton(TEXT_DOWN, function() Categories.MoveBy(id, 1) end)
        root:CreateButton(TEXT_BOTTOM, function() Categories.MoveTo(id, #Categories.Ordered()) end)
        root:CreateDivider()
        root:CreateCheckbox(TEXT_FOLD, function() return Categories.Folded(id) end,
            function() Categories.SetFolded(id, not Categories.Folded(id)) end)
        if S.Get("layout") == "flow" then
            root:CreateCheckbox(TEXT_BREAK, function() return Categories.Breaks(id) end,
                function() Categories.SetBreak(id, not Categories.Breaks(id)) end)
        end
        if id ~= "other" then root:CreateButton(TEXT_HIDE, function() Categories.SetHidden(id, true) end) end
        root:CreateButton(TEXT_RENAME, function()
            ns.PromptText(TEXT_RENAME_ASK, Categories.Name(id), NAME_LETTERS, function(name)
                Categories.Rename(id, name)
            end)
        end)
        local pins = Categories.Pins(id)
        if pins > 0 then root:CreateButton(TEXT_UNPIN:format(pins), function() Categories.ClearPins(id) end) end
        if Categories.IsCustom(id) then
            root:CreateButton(TEXT_RULE, function()
                ns.PromptText(TEXT_RULE_ASK, Categories.Rule(id) or "", RULE_LETTERS, function(text)
                    Categories.SetRule(id, text or "")
                end)
            end)
            root:CreateButton(TEXT_DELETE, function()
                ns.Confirm(TEXT_DELETE_ASK:format(Categories.Name(id)), function() Categories.Remove(id) end)
            end)
        end
        root:CreateDivider()
        root:CreateButton(TEXT_NEW, function() NewSection() end)
        Hidden(root)
        root:CreateButton(TEXT_RESET, function() ns.Confirm(TEXT_RESET_ASK, Categories.Reset) end)
    end)
end

function B.NoSortReason(kind)
    if kind == "bank" and B.BankWindow.Account() then return TEXT_ACCOUNT_SORT end
    if S.Get("sorter") == "blizzard" then return TEXT_NEEDS_NF_SORT end
    return nil
end

local function NewBagSection(kind, itemID)
    ns.PromptText(TEXT_NEW_ASK, "", NAME_LETTERS, function(name)
        name = name and name:match("^%s*(.-)%s*$") or ""
        if name == "" then return end
        local id = Sections.Add(kind, name, "")
        if itemID then return Sections.Pin(kind, itemID, id) end
        ns.PromptText(TEXT_RULE_ASK, "", RULE_LETTERS, function(text) Sections.SetRule(kind, id, text or "") end,
            nil, nil, nil, TEXT_SKIP)
    end)
end

local function IgnoreSort(root, kind, id)
    local reason = B.NoSortReason(kind)
    local box = root:CreateCheckbox(TEXT_IGNORE_SORT, function() return Sections.NoSort(kind, id) end,
        function() Sections.SetNoSort(kind, id, not Sections.NoSort(kind, id)) end)
    box:SetEnabled(reason == nil)
    box:SetTooltip(function(tip)
        tip:SetText(TEXT_IGNORE_SORT)
        tip:AddLine(reason or TEXT_IGNORE_SORT_TIP, 1, 1, 1, true)
    end)
end

function B.BagSectionMenu(owner, kind, id)
    ns.ContextMenu(owner, function(_, root)
        root:CreateTitle(Sections.Name(kind, id))
        root:CreateButton(TEXT_TOP, function() Sections.MoveTo(kind, id, 1) end)
        root:CreateButton(TEXT_UP, function() Sections.MoveBy(kind, id, -1) end)
        root:CreateButton(TEXT_DOWN, function() Sections.MoveBy(kind, id, 1) end)
        root:CreateButton(TEXT_BOTTOM, function() Sections.MoveTo(kind, id, #Sections.Ordered(kind)) end)
        root:CreateDivider()
        root:CreateCheckbox(TEXT_FOLD, function() return Sections.Folded(kind, id) end,
            function() Sections.SetFolded(kind, id, not Sections.Folded(kind, id)) end)
        IgnoreSort(root, kind, id)
        root:CreateButton(TEXT_RENAME, function()
            ns.PromptText(TEXT_RENAME_ASK, Sections.Name(kind, id), NAME_LETTERS, function(name)
                Sections.Rename(kind, id, name)
            end)
        end)
        root:CreateButton(TEXT_RULE, function()
            ns.PromptText(TEXT_RULE_ASK, Sections.Rule(kind, id) or "", RULE_LETTERS, function(text)
                Sections.SetRule(kind, id, text or "")
            end)
        end)
        local pins = Sections.Pins(kind, id)
        if pins > 0 then root:CreateButton(TEXT_UNPIN:format(pins), function() Sections.ClearPins(kind, id) end) end
        root:CreateButton(TEXT_DELETE, function()
            ns.Confirm(TEXT_DELETE_ASK:format(Sections.Name(kind, id)), function() Sections.Remove(kind, id) end)
        end)
        root:CreateDivider()
        root:CreateButton(TEXT_NEW, function() NewBagSection(kind) end)
    end)
end

local function CategoryPick(root, f)
    local pin = root:CreateButton(TEXT_PIN)
    for _, cat in ipairs(Categories.Ordered()) do
        if not Categories.Hidden(cat.id) then
            local id = cat.id
            pin:CreateRadio(Categories.Name(id), function() return Categories.PinOf(f.id) == id end,
                function() Categories.Pin(f.id, id) end)
        end
    end
    pin:CreateDivider()
    pin:CreateButton(TEXT_NEW, function()
        ns.PromptText(TEXT_NEW_ASK, "", NAME_LETTERS, function(name)
            name = name and name:match("^%s*(.-)%s*$") or ""
            if name ~= "" then Categories.Pin(f.id, Categories.Add(name, "")) end
        end)
    end)
    if Categories.PinOf(f.id) then
        root:CreateButton(TEXT_UNPIN_ONE, function() Categories.Pin(f.id, nil) end)
    end
end

local function Junk(root, f, bag, slot)
    local scrap = ns.ScrapMarker
    if not (scrap and scrap.On()) or f.locked then return end
    local marked = scrap.IsScrap(f.id)
    root:CreateButton(marked and TEXT_NOT_JUNK or TEXT_JUNK, function()
        if marked then scrap.Unscrap(f.id, f.link) else scrap.Mark(f.id, f.link, bag, slot) end
    end)
end

local function SectionPick(root, f, kind)
    local menu = root:CreateButton(TEXT_SECTION)
    for _, section in ipairs(Sections.Ordered(kind)) do
        local id = section.id
        menu:CreateRadio(section.name, function() return Sections.PinOf(kind, f.id) == id end,
            function() Sections.Pin(kind, f.id, id) end)
    end
    menu:CreateDivider()
    menu:CreateButton(TEXT_NEW_DOTS, function() NewBagSection(kind, f.id) end)
    if Sections.PinOf(kind, f.id) then
        menu:CreateButton(TEXT_LEAVE, function() Sections.Pin(kind, f.id, nil) end)
    end
end

local function ItemMenu(button)
    local f = button.facts
    local bag, slot = button:GetParent():GetID(), button:GetID()
    local kind = not S.Get("categories") and button.view and button.view.kind
    ns.ContextMenu(button, function(_, root)
        root:CreateTitle(f.link or "")
        root:CreateButton(Lock.Is(f.id) and TEXT_UNLOCK or TEXT_LOCK, function() Lock.Toggle(f.id) end)
        if kind then
            SectionPick(root, f, kind)
        elseif S.Get("categories") then
            CategoryPick(root, f)
        end
        Junk(root, f, bag, slot)
    end)
end

Button.OnMenu(ItemMenu)
