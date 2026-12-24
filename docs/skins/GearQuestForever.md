# GearQuest Forever

`Skins/GearQuestForever.lua`, `Integrations/GearQuest/Kit.lua`, `Integrations/GearQuest/Arrow.lua`, `Media/GearQuest/*.tga` · tests: `gearquestforever_spec`, `gearquestforever_hud_spec`

A port of BeautifulSkins_Extras' GearQuest skin (MIT, Copyright (c) 2026 HeartOfD2; the notice is
in `Integrations/GearQuest/Kit.lua`). Their modules `GearQuestWindow.lua` and `GearQuestTracker.lua` are adapted here without polling tickers. Their arrow (`UI/Arrow.lua`, `Modules/GearQuestArrow.lua`) is in `Integrations/GearQuest/Arrow.lua`,
with its eight art files in `Media/GearQuest`. Their helpers (`UI/Skin.lua`,
`UI/Theme.lua`, `UI/TrackerStyle.lua`) are in `Integrations/GearQuest/Kit.lua`, with these changes:

- Buttons are theirs: a flat fill and four 1px black lines on the button's own edges, where
  GearQuest's own edge lines also sit. EllesmereUI's button draws its own pixel-perfect border,
  which did not line up with those. With the Game Menu button style, buttons go through our facade
  (`S.Button`). The style is read once: changing it offers a reload.
- Check boxes, close buttons, scroll bars and edit boxes go through our EllesmereUI facade
  (`S.Checkbox`, `S.CloseButton`, `H.ScrollBar`, `S.EditBox`).
- The window gets EllesmereUI's window border via `WSkin.AtlasBorder` when available (with a child border host `S.Shell` fallback) in place of their 1px black window edge, preserving `Skin.Flat`'s dark panel background and GearQuest's own `gqLogScene` class backdrop art. The border frame is ours and is not walked.
- The side tabs (our addition): GearQuest puts its tab rail (`frame.sideTabRail`) on `UIParent` at
  the window's strata, 8px over the window. After each `Log:LayoutSideTabs` the rail moves 3px
  right and one strata under the window (`DIALOG` to `HIGH`). After `Log:ReleaseMouseForGameUI`,
  which drops the window to `MEDIUM`, it goes to `LOW`. The 5px that still overlap sit behind the
  window. The tabs' art, scripts and levels stay GearQuest's.
- The accent and font come from the facade (`S.GetAccentColor`, `S.GetFont`).
- Their font calls are kept: the window title in the EUI font at its own size, button state
  colours as font objects, the tracker in EllesmereUI Quest Tracker's font and sizes.

**Not yet checked in game.**

## Scope

| Window | Look |
| --- | --- |
| `GearQuestLogFrame` | Metal frame, background, title art and portrait hidden; flat dark panel with EllesmereUI's window border; title in the EUI font |
| Panels in it (`gqParchment`, `blackBg`, `gqFill`, `gqOpenCover`, gold edges) | Parchment and fills become dark greys, light fills a faint accent; gold edges black lines |
| `GearQuestSlotRankPanel`, `GearQuestSimulateDialog`, `GearQuestSourceFilterMenu` | Walked with the window while shown |
| Backdrop frames and buttons | Flat backdrop: GearQuest's fill mapped to our greys (light fills a faint accent), black edge; backdrop buttons get an accent hover |
| Template buttons | Flat fill, 1px black lines, accent hover (Game Menu style: the facade's button) |
| Checkboxes, edit boxes, scroll bars, the X | EUI controls through the facade |
| Text | Dark text (parchment ink) becomes light grey; the classic gold becomes an accent tint; quality colours stay |
| `GearQuestObtainToast`, `GearQuestUpgradeBar`, `GearQuestPortraitGuide`, `GearQuestCustomSpecPanel`; 1.4.8's `GearQuestLanguageMenu`, `GearQuestUnitGearSourcesMenu`, `GearQuestCopyName`, `GearQuestOrderNotice` | Walked when shown; the bubble's tail hidden |
| Tracker (`GearQuest.Tracker`) | Background at the set opacity, configured HUD border around `deco.bg`, accent title and divider, hunt names and descriptions in the quest tracker's fonts and colours, accent guide labels and row highlights, EUI checkboxes |
| Side tabs (`frame.sideTabRail`) | GearQuest's art; 3px further right, one strata under the window |
| Guide arrow (`GearQuest.Guide.frame`) | Their arrow (Chevron, Ring, Pill or Classic) with the distance and the hunt's name; GearQuest's own sheet and distance text faded; its X a soft-grey multiplication sign with an accent hover |

## Settings (the row's three-dot menu)

| Setting | Default | Applies |
| --- | --- | --- |
| Hide Portrait | On | After `/reload` |
| Background Opacity (tracker) | 60 % | At once |
| Arrow Style: Chevron, Ring, Pill, Classic | Chevron | At once |
| Arrow Color: Accent, By Direction (Classic is always by direction) | Accent | At once |
| Arrow Size | 80 % | At once |
| Distance Unit: Yards, Meters | Yards | At once |
| Show Distance, Show Name | On | At once |
| Free Arrow (its own movable frame instead of above the tracker) | Off | At once |
| Lock Free Arrow (clicks pass through while locked) | On | At once |
| Reset Arrow Position | - | At once |

## Frame map

| What | Where |
| --- | --- |
| Namespace | `_G.GearQuest`; the window's methods on `GearQuest.Log` |
| Main window | `GearQuestLogFrame`: `NineSlice`, `gqOuterBorder`, `Bg`, `TitleBg`, `TopTileStreaks`, `PortraitContainer`, `gqPortraitHolder`, `portrait`, `TitleContainer.TitleText`, `CloseButton`, `listInset`, `detailBg` |
| Hooked methods | Every function of `GearQuest.Log`, `.Toast`, `.Popup`, `.PortraitGuide` whose name starts with Show, Select, Refresh, Build, Create, Toggle, Layout, Render, Populate, Update, Ensure, Open or Set, except names with Tooltip, Mouse, Scroll, Hover or Pulse |
| Tracker | `GearQuest.Tracker`: `frame`, `title`, `collapseBtn`, `entryRows[i]` (`name`, `desc`, `guideLabel`, `guideCheck`); hooks `Refresh`, `UpdateCollapseButton` |
| Guide | `GearQuest.Guide.frame`, a Button child with an "X" FontString; hook `Guide:Init` |

## Performance

No polling: BeautifulSkins' two timers (a pass every 0.5 s while the window is shown, and a popup
search every 2 s for a minute) are not ported. A pass is queued instead by:

- post-hooks on GearQuest's building and refreshing methods (see Frame map);
- `OnShow` of the window, its panels and the popups. Each pass hooks any popup that GearQuest has
  created since, once (`HookPopups`).

The skin runs on `ns.SkinModule` with `runInCombat`; its session pass refreshes the theme, the
tracker and the arrow and queues the window pass. That pass runs on the next frame (`C_Timer.After(0)`), coalesced while one is queued; GearQuest's staged builds end in one `Refresh`, so no longer wait is needed. Every object is skinned
once (`Skin.done`), so a pass over an unchanged window only walks it. Fonts are compared by signature before writing. The tracker's
two textures are created once.

**Tracker relayout (an exception to post-hooks only):** the tracker rows are restyled in a post-hook
on `Tracker:Refresh`, after GearQuest measured them with its own font. When a row's font or size
actually changed, the skin calls `pcall(tracker.Refresh, tracker)` once on the next frame so
GearQuest lays the rows out with the new font. The `relayout` flag skips our restyle on that pass,
so it cannot loop. It runs on the first open and after an EllesmereUI font change, never on an
unchanged tracker (`gearquestforever_hud_spec.lua` checks it runs once).

## The arrow

GearQuest picks one of 32 cells of its arrow sheet every frame (`SetTexCoord`). A post-hook on that
call turns the cell into an angle for our arrow: it rotates only when the cell changes, and the
text rows are written only when their text changes. GearQuest's sheet and distance text are kept
at alpha 0, never removed. In free mode GearQuest's guide frame stays at alpha 0 without the mouse;
its show and hide drive ours. The free arrow's position is saved as `arrowPoint`.

## Not ported

- The arrow's Custom colour (it needs a colour picker in the three-dot menu) and its sharing with
  BeautifulSkins' RestedXP pack.
- The "Forever tracker column" option (`GearQuestColumn.lua`) needs Shortest Path Forever or
  SkillUp Forever.

## History

- 2.2.0: added.
- Unreleased: replaced by the BeautifulSkins port.
- Unreleased: a hunt name GearQuest doesn't have yet is asked for again, at most once a second while the arrow draws; passes resume after skinning is switched off and on.
