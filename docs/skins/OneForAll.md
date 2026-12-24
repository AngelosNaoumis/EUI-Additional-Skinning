# OneForAll

`Skins/OneForAll.lua` · tests: `oneforall_spec`, `oneforall_forever_spec`, `oneforall_ah_spec`

## Scope

OneForAll's main frame and its eight lazy sections, profile/confirm/bug-report/discord/craft-list/quest-chain/weight-editor/trainer/talent-code/welcome/what's-new/news-shot/preview/quest-share/library-info windows, the Guild Games window and its turn/invite popups, tracker settings, TSM search, text box, Skill Up guide, Low Rank and World Map menu popups: shells (`"window"` border domain), rarity borders, flat controls, pooled rows.
The "OFA" Auction House tab and its page get EUI's tab, buttons, inputs and scroll bar; the buy
question loses its Blizzard dialog border.
HUD elements follow the configured `"hud"` border domain: `OneForAllBagsFull`, `OneForAllNearbyAlert`, `OneForAllRunTracker` (plus `LootRolls` and `OneForAllTrackerMarks`), `OneForAllInfoBar`, `OneForAllBuffReminder` cards, `OneForAllFlightTimer`, and `OneForAllMiniDungeonMap`.
`OneForAllTrackerMarks` is protected, so its border sits on a host beside it on `UIParent`; the host follows the marks through plain `HookScript` post-hooks (`H.Script` skips protected frames) and only shows or hides our own host.

Not skinned on purpose: minimap collector (`OneForAllMinimapCollector` / `OneForAllMinimapCollectorBar`), loot feed (`OneForAllLootFeed`), chat hide button (`OneForAllChatHideButton`), dungeon map key (`OneForAllDungeonMapKey`), and `SecureActionButtonTemplate` overlays (`OneForAllTrackerTarget*`, `OneForAllBuffReminderCast*`, `OneForAllInfoBarUse*`).

Tab construction was inspected in the installed OneForAll 6.7.1 source. Against 6.14.0 every wrapped factory and `paintSlots` still exist; the art names `gem_rim` and `icon_chat`, gone in 6.14.0, were dropped from the art rules. Art 6.14.0 added (new icons, gem fills, info bar and logo art) is left as OneForAll draws it. In-game visuals remain unchecked.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Namespace | `OneForAll.UI` (its widget constructors are post-hooked) |
| Windows | `OneForAllFrame` and the `OneForAll*` secondary windows (named list in the skin), inspected once on construction |
| Auction House | `OneForAll.AHTab` (`UI/AHTab.lua`): page = the `AuctionHouseFrame` child with `nav` and `listFrame`; tab = `OneForAllAHTab`, or LibAHTab's `OneForAll` button when Auctionator/TSM load the library. `OnShown`, `OnHidden`, `Show`, `Ask` post-hooked; one pass a frame after `AUCTION_HOUSE_SHOW` |
| HUDs & Alerts | `OneForAllBagsFull`, `OneForAllNearbyAlert`, `OneForAllFlightTimer`, `OneForAllMiniDungeonMap`, `OneForAllRunTracker` (+ `A.LootRolls._panel()`, `OneForAllTrackerMarks`), `OneForAllInfoBar` (`A.InfoBar`), `OneForAllBuffReminder` cards (`A.QoL` hooks + card `OnShow`); live `"hud"` updates via `ns.OnBorderStyleChanged` |

## Decisions

- **Button Style** starts on EllesmereUI windows (catalog `buttonStyle`); its **Default** follows
  the Skins page's default button style (Game Menu unless changed).
- Buff Reminder cards queue their skin under their own key (`"buffReminder"`), not the shared
  `module` key: a card's `NewFS` calls queue the factory flush under `module` in the same frame and
  replaced it, so the cards OneForAll builds at login (its local check, 2 s after entering the
  world, no hooked `A.QoL` call) stayed unskinned.
- Main navigation tabs retain the native icons, hover and active underline. The shared button style suppresses the extra outline on these tabs.

- Constructors are observed once; pooled widgets repaint through their own setters, so warm reopen/selection cycles create nothing and read no hierarchy (mock benchmark in `oneforall_spec`: 0 new objects, 0 discovery reads over 1000 cycles).

- The Auction House part uses the skin's session helpers and the shared scan (plain Blizzard
  templates), with its own small queue, so the OneForAll widget observer and its benchmark stay
  untouched. It does nothing until OneForAll has built the tab, and walks the page only while it
  is shown. A paint asked for in combat waits on `C.Defer` and runs once combat ends.
  The page's navigation buttons are filled with EllesmereUI's raised panel shade
  (`Palette.Shade(S, "raised")`) at 70%, painted once.

## Performance

16 hook sites; work deferred in combat is replayed once after it.

## Fixes

- **Gear planner quality (an exception to post-hooks only):** OneForAll's quality lookup sometimes
  returns nil for worn gear, and the slot loses its rarity border. `GearQuality` wraps
  `paintSlots` and, before the native paint, restores a quality OneForAll gave earlier for the
  same item ID (cleared when the item changes). Off and in combat it reads nothing.
- **Combat-retry frame:** lint exceptions tagged on its own event frame (not a target frame). Code otherwise verbatim.

## Known limits

- Runs on `ns.SkinModule` (with `looks` for palette changes); it owns constructor-based discovery, and factories found in combat resume through `C.Defer`. It and uses `Engine/Menus.lua` plus the shared helpers.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.

## History

- 2.0.0: added.
- Unreleased: more named popups; the Auction House tab and page; independent `"hud"` border styling across OneForAll's HUD elements (`RunTracker`, `LootRolls`, `TrackerMarks`, `InfoBar`, `BuffReminder` cards, `FlightTimer`, `MiniDungeonMap`, `BagsFull`, `NearbyAlert`).
- Unreleased: new work always queues a flush for the next frame, which also clears a call depth left by an error in one of OneForAll's constructors.
