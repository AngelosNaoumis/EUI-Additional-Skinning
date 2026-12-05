# Forever Dungeon Journal

`Skins/ForeverDungeonJournal.lua` · tests: `foreverdungeonjournal_spec`

## Scope

The ForeverDungeonJournal addon's journal, settings, notice, loot filter, favourites and bug-report windows: soft shells, flat tabs and controls, its own palette for headings, cached font writes. Also the dungeon run tracker (look only).

Inspected against the installed Forever Dungeon Journal 3.0.0 source. In-game visuals remain unchecked.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Namespace | `ForeverDungeonJournal_NS` (needs `ToggleJournal`) |
| Exports hooked | `ToggleJournal`, `ShowUpdateNotice`, `ToggleSettingsPanel`, the loot-filter and favourites functions, quest renderers, ... |
| Run tracker | `ForeverDungeonJournalRunTracker`; post-hooks `UpdateRunTracker` and `TrackerLootToggle` (with the skin's session helpers) |
| Windows | `ForeverDungeonJournalSettings`, `...Notice`, `...OptionsPanel` (controls only), `...LootFilter`, `...LootFilterResults`, `...Favourites`, `...FavouriteContextMenu` |

## Decisions

- The settings cog and the WoW logo keep their native icon, hover and actions. Generic icon squaring skips these two controls.

- The header's map, LFG and route icon buttons keep their art without the 1px square-icon edge.
- The run tracker gets an EUI panel (`noBorder = true` with configured HUD border host on `ForeverDungeonJournalRunTracker`, `groupRow`, and `lootRow`), a header band, two thin separators, an accent progress line for killed bosses, uppercase stat labels, ringed boss portraits with a ready-check badge instead of the red X, and a flat reset button. It does not mark raid targets or touch the secure boss buttons. FDJ redraws the tracker every second, so a pass creates nothing after the first and compares before every write.
- Fonts are cached per FontString and rewritten only when the font, size or flags changed.
- The Blizzard Settings category is embedded, so only its controls are styled.

## Performance

23 hook sites. Legacy journals without exported quest renderers repaint once when their one-shot quest worker hides (see Fixes).

## Fixes

- **Quest worker:** Forever Dungeon Journal 3.0.0 renders its quest list and detail privately (not on its table), through a one-shot worker frame. Hooking the worker's `OnUpdate` would queue a refresh every frame it was shown; it hides itself after rendering, so this hooks `OnHide` instead: one refresh, after rendering. Only methods 3.0.0 has are hooked (the quest-list, mode, theme and locale names an earlier version of this skin listed are not on its table).
- **Combat-retry frame:** lint exceptions tagged on its own event frame (not a target frame).

## Known limits

- Runs on `ns.SkinModule` (soft skin via `style`); the session queues its full pass and holds it through combat, and late controls found in combat wait on `C.Defer`. It derives palette tones from `S.GetPanelColor()`, and uses `Engine/Menus.lua` plus the shared helpers.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.

## History

- 2.0.0: added.
