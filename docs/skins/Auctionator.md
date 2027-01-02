# Auctionator

`Skins/Auctionator.lua` · tests: `auctionator_modern_spec`, `auctionator_controls_spec`,
`auctionator_integration_spec` · benchmark: `benchmarks/auctionator.lua`

Skins Auctionator inside the auction house so it reads as part of EUI's own auction house skin
(the "pack" in EllesmereUI Blizzard Skins+), on both auction house generations.

## Scope

| Auction house | Look |
| --- | --- |
| Modern (`AuctionHouseFrame`) | Matches EUI's pack: bordered controls, one EllesmereUI backdrop, Auctionator's tabs in the native tab row, gold form labels. |
| Under the Blizzard or Classic look | Stock. EUI leaves the auction house on Blizzard art, so Auctionator does too. |

It loads lazily once Auctionator is enabled and loaded.

## Frame map

| What | Where |
| --- | --- |
| Tab panels | `_G[details.tabFrameName]` for each `Auctionator.Tabs.State.knownTabs` entry (Shopping, Selling, Cancelling, Auctionator) |
| Modern tab buttons | `AuctionatorAHTabsContainer.Tabs` (LibAHTab buttons); `tab.frameRef` is the panel |
| Results tables | Listings with `HeaderContainer` and `ScrollArea.ScrollBox` (rows have `.cells`) |
| Sell form | `AuctionatorSellingFrame.SaleItemFrame`: money input (`GoldBox`, `SilverBox`, `CopperBox`), `Quantity`, radio duration widgets (`isAuctionatorRadio`) |
| Selling price tabs | Container with `CurrentPricesTab`, `PriceHistoryTab`, `YourHistoryTab`; table `CurrentPricesListing` |
| Shopping | `SearchOptions` (`SearchString`), `ContainerTabs` (`ListsTab`, `RecentsTab`), `ListsContainer`, `NewListButton`, `ImportButton`, `ExportButton` |
| Refresh buttons | Keyed `RefreshButton`, or icon-only buttons directly on Cancelling, the sale form and the two buy views |
| Bag items | Standard item slots use `S.ItemButton`. Custom buttons with `IconBorder`, `EmptySlot` or `IconSelectedHighlight` keep their existing styling. |
| Option widgets | Frames with `DropDown` (arrow on a child button) and `ResetButton` (`.texture`) |
| Popups | `AuctionatorShoppingTabItemFrame` (Extended Search Options), export/import/item history dialogs, numbered `AuctionatorDialog<n>` |
| Elsewhere | `AuctionatorConfig*Frame` options panels; crafting price frames on the profession windows |
| Created later | Mixins hooked on `OnLoad`; `Auctionator.Dialogs.Show*`; `Auctionator.CraftingInfo.Initialize*`; LibAHTab `CreateTab` |

## Decisions

**Following EUI's style.** `Stock()` asks `ns.EUI.StockWindowStyle("auctionhouse")`.
Under `off`, `blizzard` or `classic` the skin does nothing. EllesmereUI's style call sits outside the
`S` facade, so it is guarded there. Switching away from a skinned style needs a reload, as with EUI's own skins.

**Controls.** The `style` proxy hands out EUI's bordered primitives, matching the pack's buttons
and inputs; it only holds back `S.SortHeaderBar` so each list can pick its header. Standard
modern lists use the public `S.SortHeaderBar` primitive.

**No legacy auction house.** WoW Forever has only `AuctionHouseFrame` (checked in game: the old
`AuctionFrame` is nil with the auction house open), so the skin has no `AuctionFrame` layout and
leaves Auctionator's legacy tab buttons (`AuctionatorTabs_<name>`) alone. Auctionator panels met
before the auction house window loads still get shells, panels and controls
(`auctionator_controls_spec`).

**Tab row.**
- Auctionator's tabs are chained after the last Blizzard tab, one physical pixel apart and 2px
  shorter, as the pack's tab rows are.
- The visible `tab.frameRef` lights one Auctionator tab. The native pack skips its selection
  update while the native display mode is unset, so the adapter uses `S.SetTabSelection` to clear
  the stale native highlight. EllesmereUI selects the native tab when the player returns to it.

**Panels and tables.**
- Auctionator's tab panels and results areas expose the auction house's own backdrop. Insets
  are stripped (`H.Strip`), leaving headers, list rows and their hover and selection states.
- The native pack's zone layer draws the split, including its wash and rules. The adapter fades
  only that layer while an Auctionator panel is visible and restores its previous alpha on return.
- Standard modern lists use `S.SortHeaderBar` when the scroll area follows the list's width and
  the header is deep enough for the native strip. The strip is reapplied when the layout changes
  or a new column arrives. The fitted strip is the palette's `strip` shade of the panel at half
  opacity. Resizing can switch between the native and fitted strips without
  showing both. Offset and short headers use a strip fitted to their own scroll area.
- Rows use the pack's white hover (0.1) and selection (0.15) washes and are restyled per
  `ScrollBox:Update` (`H.Pooled`).

**Bag icons.** Auctionator re-masks and re-crops its pooled bag icons on every refill, so
`H.Squared` re-squares them from the icon's own setters. Quality rings hug the inset icon, and grey
or white rings (poor, common) fall back to the black edge, as in the pack.

**Sell form.**
- **Coins and edges:** money boxes keep their coin icons (small square textures) and lose their
  edge art (global `<name>Left/Middle/Right` too).
- **Height:** the money boxes are 5px shorter, like the pack's sell inputs.
- **Copper and Post:** the copper box keeps 4px from the button right of it (Post). The gap is
  measured after the walk (`Clear`), because Auctionator anchors it differently between builds.
- **Quantity:** centred.
- **Labels:** gold, as on Blizzard's Sell tab. A label has letters and no digits, so values
  (deposit, coins, hours) keep their colour.

**Refresh buttons.** These become EUI's white refresh glyph (`H.Glyph`). Some are found by icon
name. Cancelling's icon is set by file ID, so icon-only buttons directly on a known panel count
too, the approach Luckyone's Auctionator skin uses. Without the `UI-RefreshButton` atlas the native
button stays.

**Inner tabs.** Lists/Recents use the pack's dark-active tabs. Selling's price tabs sit just above
the main tab row, so they're flat (no plate), and the row is aligned to the current prices table.

**Layout fixes, measured once the layout exists:**
- the Shopping search row is lifted until 6px clear of the list tabs;
- New List / Import / Export become three equal buttons, 4px apart, inside the lists column.

**Option widgets.** Wrapped dropdowns get `S.Dropdown`, and their arrow button's art is faded.
Reset buttons stay a bare icon with a hover wash, because a block around each one read as a stray
empty box wherever Auctionator hides the icon. Popups' insets stay clear, so their form sits
plainly on the window, like the Auctionator (Info) tab.

## Performance

- Constant key lists live outside `Visit`, and refresh detection is cached per button.
- The header strip is only re-anchored when it moves.
- Hidden panels aren't walked after their first pass (framework).
- Config discovery searches `_G` only after an Auctionator-prefixed `ADDON_LOADED` or Auctionator's
  own initialiser. The few Blizzard modules that can add Auctionator surfaces still refresh the
  visible tree, while unrelated addon-load events are ignored.

`benchmarks/auctionator.lua` (about 650 frames, Selling open): about 2.3 ms and 80 KiB per warm
refresh on the Lua 5.4 host.

## In-game check

- [ ] Open and resize a modern Auctionator results list. Check the header, hover and first row
  at the same width, including after switching tabs and adding or removing columns.
- [ ] Switch from Auctions through Shopping, Selling, Cancelling and Auctionator Info, then back
  through Buy, Sell and Auctions. Check for one active tab and a continuous backdrop on the four
  Auctionator tabs. Verify the native pane dividers return on each built-in tab.
- [ ] Check the selling price table with its offset scroll area.

## Known limits

- The zone layer and detection of already-skinned native tabs use guarded window-engine state.
- The adaptive sort-header layout uses guarded engine texture access on Auctionator headers.
  The public sort-header primitive does not provide handles to its textures.
- Measured fixes (copper gap, tab alignment, search gap) are decided once per frame and are not
  re-measured if Auctionator rebuilds its layout mid-session.
- Refresh detection is decided the first time a button is seen.

## History

- 2.0.0: the quantity input
  inside Auctionator 341+'s `Quantity.InputBox` wrapper is centered with its number text
  (`81ba5d0`); number inputs use EUI's font (`9e6cd0b`, font only); Auctionator settings inputs
  are styled without the walk's padding, which moved their hit rectangle (`04215f6`).
- 3.3.0: stays stock while EllesmereUI's auction house window is set to Classic.
- 3.4.0: inner tab names no longer doubled; the Shopping tab checks the auction house style too.

## Shopping and Selling tab labels

Shopping's ListsTab and RecentsTab and Selling's CurrentPricesTab,
PriceHistoryTab and YourHistoryTab already receive the EUI tab treatment
when their parent is visited. Claim these buttons during the child walk
so the generic button contrast overlay cannot draw another caption.
Keep the original FontString available for text synchronization. Fade it
only when the tab has a matching visible replacement. Shopping also registers through OnLoad, which must check the auction house style before adding a persistent root. The stock window
path stays unchanged.

To verify, switch between both Shopping views and all three Selling price
views, then reopen the auction house and check selected and idle captions.
