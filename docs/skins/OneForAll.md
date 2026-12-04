# OneForAll

`Skins/OneForAll.lua` · tests: `oneforall_spec`, `oneforall_forever_spec`, `oneforall_ah_spec`

## Scope

OneForAll's main frame and its eight lazy sections, profile/confirm/bug-report/discord/craft-list/quest-chain/weight-editor/trainer/talent-code/welcome/what's-new/preview/quest-share windows, the Guild Games window and its turn/invite popups, tracker settings, TSM search, text box, Skill Up guide, Low Rank and World Map menu popups: shells, rarity borders, flat controls, pooled rows.
The "OFA" Auction House tab and its page get EUI's tab, buttons, inputs and scroll bar; the buy
question loses its Blizzard dialog border.

Not skinned on purpose (HUD elements, no window): minimap collector, buff reminder, loot feed, chat
hide button, dungeon map key, run tracker and its marks, info bar, flight timer, mini dungeon map.

Tab construction was inspected in the installed OneForAll 6.7.1 source. In-game visuals remain unchecked.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Namespace | `OneForAll.UI` (its widget constructors are post-hooked) |
| Windows | `OneForAllFrame` and the `OneForAll*` secondary windows (named list in the skin), inspected once on construction |
| Auction House | `OneForAll.AHTab` (`UI/AHTab.lua`): page = the `AuctionHouseFrame` child with `nav` and `listFrame`; tab = `OneForAllAHTab`, or LibAHTab's `OneForAll` button when Auctionator/TSM load the library. `OnShown`, `OnHidden`, `Show`, `Ask` post-hooked; one pass a frame after `AUCTION_HOUSE_SHOW` |

## Decisions

- Main navigation tabs retain the native icons, hover and active underline. The shared button style suppresses the extra outline on these tabs.

- Constructors are observed once; pooled widgets repaint through their own setters, so warm reopen/selection cycles create nothing and read no hierarchy (mock benchmark in `oneforall_spec`: 0 new objects, 0 discovery reads over 1000 cycles).

- The Auction House part has its own helper and the shared scan (plain Blizzard templates), so the
  OneForAll widget observer and its benchmark stay untouched. It does nothing until OneForAll has
  built the tab, and walks the page only while it is shown.

## Performance

16 hook sites; work deferred in combat is replayed once after it.

## Fixes

- **Combat-retry frame:** lint exceptions tagged on its own event frame (not a target frame). Code otherwise verbatim.

## Known limits

- Registers directly through `ns.RegisterModule`; it owns constructor-based discovery and scheduling, and uses `Engine/Menus.lua` plus the shared helpers.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.

## History

- 2.0.0: added.
- Unreleased: more named popups; the Auction House tab and page.
