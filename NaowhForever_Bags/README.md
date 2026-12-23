# Bags

NF's own bag window: your backpack, bags and reagent bag in one window, searchable, as one grid or in sections
you order, fold, rename, hide and pin items to, with a bag bar, the keyring beside it, its own sort with Undo,
item marks and Lock, and Sell Junk and Move Matches at a vendor, bank or mailbox. Your bank and guild bank in
the same style, every character's bags, bank and mail to look through offline and search, and themes. Opened by
the game's bag keys. Off by default, and it steps aside when another bag addon is loaded.

## Layout

```
NaowhForever_Bags/
  NaowhForever_Bags.toc   its metadata, and one file line: Bags.xml
  Bags.xml                every file, in load order
  Bags.lua                its settings (UI.ModuleSettings "bags"), the module table (ns.Bags), and whether it runs
  Constants.lua           the sizes and bag IDs its files share (Bags.C)
  Rules/
    Lock.lua              items locked against selling, junking, sorting and deleting, account-wide (Bags.Lock,
                          ns.ItemLocked for QoL)
    Items.lua             one slot's item facts for search and categories, read once per item (Bags.Items)
    Categories.lua        the sections: built-in, your own by search rule, pins; order, names, folds (Bags.Categories)
    Sections.lua          your own By Bag sections, one set for the bags and one for the bank: order, rules, pins,
                          folds, Ignore Sort (Bags.Sections)
    Sorter.lua            NF's sort: merges stacks, special bags first, ignored bags, Undo (Bags.Sorter)
    Mover.lua             many items moved at a pace: Sell Junk, Move Matches, deposit and withdraw (Bags.Mover)
    Saved.lua             each character's slots, gold and guild banks in the inventory store (Bags.Saved)
    Themes.lua            the looks, NF, Blizzard-like, Flat Dark and paid ones locked (Bags.Themes)
    Takeover.lua          the game's bag keys open the window; the game's bag and bank frames are faded and let
                          clicks through
  View/
    Button.lua            one item button on the game's bag button template, drawing it, its free-slots count
    Grid.lua              every bag's buttons, made once per slot, placed by the layouts (Bags.Grid)
    Layout.lua            a set of bags drawn as one grid under your By Bag sections or as category sections, and
                          dimmed by search
    BuySlots.lua          Buy Slots passed to the game's own purchase button, and its question in the NF look
    BagBar.lua            the bag row: how full each bag is, hover lights it, click shows only it, drag to swap
  UI/
    Window.lua            the bag window: search, bag bar, the grid or sections, the keyring flyout, Sort (right-click undoes),
                          vendor, bank and mail actions, gold
    BankWindow.lua        the bank window over the game's faded bank, its tools, and the account bank when open
    Menus.lua             the section menu (right-click a section's name) and item menu (Alt-right-click)
    Dock.lua              Bag Space against the bag window while it is open
    Alts.lua              the Characters window: any character or guild bank offline, search everything, gold
    GuildBank.lua         the guild bank window over the game's faded one: tabs, search, log, paced tab sort
    SettingsPage.lua      its settings page, declared as cards
  README.md               Layout and Why
```

## Why

- It steps aside for another bag addon (`Shared.Bags.OtherAddon`): with one loaded the window never builds and the
  bag keys are left alone, and NF's marks keep drawing on that addon as before.
- The bag keys are followed, not replaced: `ToggleAllBags`, `OpenAllBags`, `CloseAllBags`, `ToggleBackpack`,
  `OpenBackpack`, `ToggleBag` and `OpenBag` are post-hooked with `hooksecurefunc`. The game calls some of these
  from inside others (the Gamepad UI's `ToggleAllBags` opens through `OpenBackpack`), and the outermost call's
  hook runs last, so each hook only notes what it asks for and the last ask is carried out a frame later.
- The window keeps its own record of which frame opened it: `CloseAllBags(frame)` from a vendor, bank or
  mailbox closes it only when that frame opened it, as the game's own bags behave. It never reads or writes the
  game's `FRAME_THAT_OPENED_BAGS`.
- The game's bag frames are faded with `SetAlpha(0)`, never hidden or closed (CONTRIBUTING). A faded frame still
  takes clicks and tooltips, so its frames and buttons have their mouse turned off as they show and after each
  `UpdateItems`, and turned back on when the module goes off. None of them are protected frames, so this works
  in combat. The game's bags are never closed from this addon's code: `CloseAllBags()` called by an addon writes
  the game's `FRAME_THAT_OPENED_BAGS` tainted, the bank frame reads it as it opens, and its free purchase of the
  first bank tab (`C_Bank.PurchaseBankTab`, allowed only untainted) then fails, leaving the bank with no slots.
- Item buttons are made from the game's `ContainerFrameItemButtonTemplate`, parented to one holder frame per
  bag. The bag is the holder's ID and the slot the button's ID, both kept on the C side, so the game's own click
  code reads nothing this addon wrote and an item used from the window is used as from the game's own bags, in
  combat too. The module never sets `bagID` or any other field that click code reads.
- The window and a button for every slot are made at login (`Window.Apply`, `Grid.Ready`), and for a bigger bag
  once you are out of combat. On a button an addon makes in combat the game forbids using items
  (`UseContainerItem`) until a reload, so a window first opened in a fight could not use any. Only a slot first
  drawn during a fight, such as a bigger bag equipped with the window open, still has that.
- `ICON_ZOOM` is 0.08: the frame drawn into the game's 64px icons, its quest border and the empty slot's art ends 5px
  in at the rounded corners (5/64), so this takes it off and no more of the picture.
  With the quest border's frame gone, a quest item's own border is gold instead.
- With Square Icons on, the game's `IconBorder` is hidden after each `SetItemButtonQuality`, which shows it. Setting
  its alpha doesn't last: an item button's own `SetAlpha`, which dims it in a search, sets the border's alpha too.
- The keyring's bar icon is a solid black square with no frame, so it is drawn with `ADD`, which drops the black,
  and is never zoomed.
- The bag button beside the keyring shows total free space. Clicking it or the arrow expands the
  individual bags to the left and shortens search. Collapsed starts closed and Mouseover opens on hover.
- Gold Position defaults to Bottom Right. Header puts the same money tooltip beside Characters
  and removes the footer. The main grid and search use an eight-pixel inset.
- The BiS List's Bag Marks draw the item level when they are on, so the window hands them its own text size
  (`LevelFont` on the frame given to `Shared.Bags.AddOwn`).
- None of the window's frames are protected, so it opens, lays out and grows in combat.
- Main Bags Only is on by default: the reagent bag takes only reagents, so counting its slots as free made a
  full backpack look like it had room.
- Sort is NF's own (`Rules/Sorter.lua`): it merges part stacks (splitting off just enough when two won't fit in
  one, as the game swaps them otherwise), packs the plain bags to the front (from the last slot
  back with Start From the Last Bag on), then fills each special bag with what
  its type takes (`C_Item.GetItemFamily` against the bag's family; the reagent bag takes crafting reagents) and the
  plain bags with the rest in order. What is in the reagent bag stays there, sorted among itself, even an item
  the game doesn't flag as a crafting reagent (soul shards); from outside, only crafting reagents fill its free slots. Each pass sends every move whose slots no other move touches, then waits for
  `BAG_UPDATE_DELAYED` and the locks to clear before reading the bags again, as the bags still show the old
  layout until then. A pass that changes nothing three times running stops it and names the item. It never moves an item into a bag that refuses it,
  never moves an item you locked (its slot is left out, like an ignored bag's), skips bags you set to Ignore in
  Sort, and stops on combat, a vendor, mailbox or trade window, or something on the cursor. Before each sort it
  keeps where every item was, per character and by bag and slot, and right-clicking Sort moves them back;
  merged stacks stay merged. The setting "The Game's" uses `C_Container.SortBags` and `SortBank` instead, still
  with undo, and the game's sort does move locked items. The account bank always uses the game's sort.
- Sections: the order, names, folds, hidden ones, your own sections and pins are profile settings
  (`catOrder`, `catNames`, `catFolded`, `catHidden`, `catCustom`, `catPins`, `catBreak`). A pin beats your
  rules, your rules beat the built-ins, and a hidden section's items go to the next section that fits, so an
  item is never out of sight. Dragging a section's name onto another moves it there; dropping an item on a
  section's name pins it; one dropped from the other window (bank or bags) also moves into the first free slot
  there that takes it. Inside a section, items follow the Sort Order setting, as Sort does in your bags;
  ties fall back to type, then name, so stacks of one item sit together. Value is the price of one item, not the
  stack, for the same reason.
  Built-in sections show only with items in them; your own show even when empty, as "Name (0)", so you can
  still edit or delete them.
- By Bag sections are a separate store from By Type's (`bagSections` and `bagPins`, each split into `bags` and
  `bank`), so pinning an item in one view, or in one window, never moves it in another. A pin beats the rules, and
  the rules go in section order; anything left over stays in the main grid. Dragging a pinned item out of its
  section, into another or onto the main grid, drops the pin, so it lands wherever its rules put it. Sections
  claim items from every bag the window shows except the keyring, the reagent bag included, so an item Sort moves
  to another bag stays in its section; the reagent bag's rows, right below the main grid, show only what no
  section claimed. With no
  sections, By Bag is the one grid it always was. While the window is open the layout stays still: a used-up item
  leaves its slot where it is, and the layout is placed again only when a changed slot's item belongs to a
  different section than the one it is drawn in, or when you drag an item out of its section, so no empty slot
  is left behind. A slot that joins the main grid then goes at its end, or, when it holds another stack of an item
  already there, in the first empty slot after that item, so nothing already there moves, whichever way it fills;
  opening the window or sorting puts it back in bag order.
- Ignore Sort on a By Bag section leaves its slots out of NF's sort the way a locked item's are, and Undo works
  around them. The game's sort (the Sort setting "The Game's", and always the account bank) can't leave slots out,
  so there the option is greyed out and says why.
- Panels are placed by three layouts, Flow, Columns and Rows, plus a per-section "Start a New Row" (offered in
  Flow only, the one layout where sections share a row), rather than dragged and sized freely on a grid.
- Lock is account-wide (`bagsLocked` in the account settings), so a locked item holds on every character. QoL's
  Junk Marker, Bag Space and Destroy Cheapest read it through `ns.ItemLocked`, guarded, so they behave as before
  when Bags isn't loaded.
- In sections, a locked item dragged onto another item in the same section keeps that spot (`catSpots`, item ID
  to its place in the section) as other items come and go; the rest fill around it by quality. The drag itself
  is the game's: the two items swap slots in your bags. Which button it came from is noted by post-hooks on the
  button's `OnClick`, `OnDragStart` and `OnReceiveDrag`. Unlocking an item forgets its spot.
- NF's other bag marks (BiS Bag Marks, the Junk Marker, Bag Worth) paint the window's buttons through
  `Shared.Bags.AddOwn`. The window's own item level and junk coin step back when those modules already draw
  them. The game's own junk coin shows only at a vendor, so the window draws its own.
- Escape: while the game's faded bag frame counts as open, the window lets Escape through, so the game closes
  its bags and the `CloseAllBags` hook closes the window with them in one press. Otherwise the window closes
  on its own. The close button closes only the window; the game's faded frame may still count as open, and the
  next bag key then closes it and opens the window, which is what the key should do. On a gamepad B does as
  Escape does (`padPassBack`).
- Sell Junk, Move Matches and the bank's deposit and withdraw tools use the game's `C_Container.UseContainerItem`,
  six items every quarter second, and stop when the vendor, bank or mailbox closes. Locked items are never
  moved. Deposit All from the game (`C_Bank.AutoDepositItemsIntoBank`) is not used: what it moves isn't clear
  from the game's code.
- Saved copies (`Rules/Saved.lua`) are kept only while Bags is on, in the shared inventory store's records
  (`slots`, `money`, `guild`) and its `guilds`, as item strings with counts. The Characters window reads them
  with `Items.FromLink`, so offline items land in the same sections.
- The guild bank opens on the game's guild banker interaction, fades `GuildBankFrame` like the bank, and
  closes it through `CloseGuildBankFrame`. Its tab sort moves one item every 0.4 seconds with
  `PickupGuildBankItem`, needs unlimited withdrawals on the tab (or guild leader), and stops on combat, a
  tab change or the Stop button. The title shows the tab's name and the withdrawals left today, as the game's
  window does. Deposit and Withdraw ask for gold in NF's own prompt and call `DepositGuildBankMoney` and
  `WithdrawGuildBankMoney`, never the game's money popups; Withdraw offers at most what `CanTake` allows (the
  rank's daily limit and the bank's money). The Log shows the tab's item log, then the money log.
- Themes only set colours and textures (`Rules/Themes.lua`), never layout. A theme with `paid = true` can't be
  used until `ns.BagsThemeUnlocked(id)` says so; that rule is the maintainer's to write, and until it is, paid
  themes stay locked for everyone.
- Only the bags that changed are redrawn: `BAG_UPDATE` notes the bag, `BAG_UPDATE_DELAYED` redraws a frame
  later. In categories the layout is placed again, but only changed bags' buttons are read. The game's faded
  frames are walked for their mouse once per frame, not on every update.
- The bank opens on `BANKFRAME_OPENED` and closes on `BANKFRAME_CLOSED`. The game's `BankFrame` must stay shown
  or the game closes the bank (`BankFrameTemplates.lua`), so it is faded like the bags, and this window's close
  button and Escape close the bank through `C_Bank.CloseBankFrame`. Right-click deposits and withdraws through
  the game's own item click. The account bank button shows only while `C_Bank.CanViewBank` says it is open.
- The bank opens with a single bag showing free slots over total capacity. The white arrow or
  the count expands the row to the left, keeping the search and the window width. Collapsing
  clears a single-bag filter. Buy Slots sits next to Sort when Account is unavailable.
- Bank bag slots on the bar drag and drop through the game's bank bag container
  (`Enum.BagIndex.Characterbanktab`), as the game's bank does; unbought ones show grey.
  `C_Bank.PurchaseBankTab` is refused from addon code, so Buy Slots and a click on a grey slot are
  `InsecureActionButtonTemplate` buttons whose secure click presses the game's own purchase button in the faded
  bank. The game then asks its own question (`CONFIRM_BUY_BANK_TAB`) with the price, and its Yes buys the slot.
  Their `useOnKeyDown` is off, or the game's cast-on-key-down setting would drop the click. The template is not a
  protected frame, so the window still opens and grows in combat. That question is drawn in the NF look while the
  bank window is open: the game's art is faded and NF's parts sit on its `BG` and buttons, never on the dialog,
  whose layout reads its children; both are put back as it hides, as the game reuses the dialog. The Forever look
  leaves it as the game's. When the game's bank is on the other bank type than the window (the account bank), the
  click hands the visit back to the game's bank, as buying there would buy for the wrong bank. It does the same while
  the game hides its purchase button. The bank and bag searches share one filter.
- Items get `padSecure`, so under the Gamepad interface style A picks up or places and X uses, as real presses
  (`Shared/UI/GamepadNav.lua`). Y opens the item menu (`padMenu`), and LB and RB step the window through each
  bag and back to all of them, or the guild bank through the tabs you can see (`padPage`). The search box takes
  A to start typing. LT and RT switch between the bank and the bags, and to one of the game's windows open as
  well (a mailbox, a vendor), so an item picked up with A in one can be put down in another. Guild bank slots
  get `padSecure` too and a global name, so A picks up and X takes to your bags as real presses.
- Search and categories read each slot's facts once and keep them until the slot's item or count changes
  (`Rules/Items.lua`), using `Shared.Search` for the language.
- `GET_ITEM_INFO_RECEIVED` comes for every item any window or addon asks about, a stream of them while you
  browse the auction house. Only one a bag slot was drawn without (`Items.Waiting`) redraws the open window.
