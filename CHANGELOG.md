# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [3.4.0] - 2027-01-02

### Added

- Deadly Boss Mods: the options window, raid checks, update reminder and notes editor in
  EllesmereUI's look, and a panel with the HUD border on the info frame, range list and range radar.
  Two new switches: Windows, and Info and range frames.
- Zygor Guides Viewer: the guide menu with its settings, Gear Finder, gold guide, auction tools,
  report windows, popups, toasts and menus. New switch: Other windows.
- Naowh Forever: the pet XP bar shows the pet's level at its left when there is room (Show pet level).

### Fixed

- Naowh Forever: the text in the Training Planner's Beasts list sat too low beside its icon, and the
  quest counts on the Dungeon Journal's cards were out of line with each other.
- Auctionator: the Shopping tab's Shopping Lists and Recent Searches, and the Selling tab's Current
  Prices, Price History and Your History, showed their names twice, one over the other.
- Auctionator: the Shopping tab could still be skinned while EllesmereUI's auction house window was
  set to Off, Blizzard or Classic. It now keeps Blizzard's look there.
- RestedXP and Disenchantry: with EllesmereUI's Blizzard look, auction house tabs that would run past
  the window's edge are now narrowed to fit, as with Classic.

  Contributed by gigio-santin ([pull request 2](https://github.com/AngelosNaoumis/EUI-Additional-Skinning/pull/2)).

## [3.3.0] - 2026-12-24

### Added

- RestedXP and Disenchantry: their auction house tabs and panel controls, each with its own switch.
  Tabs that would run past the window's edge are narrowed to fit.
- RestedXP Guides: the guide window, step list and current step panels (classic guide layout).
- Profession Planner: the profession window's toggle button, the planner window, its controls and tabs.

  These follow EllesmereUI's look for Blizzard's matching window and stay stock where it is stock.
  Contributed by gigio-santin ([pull request 1](https://github.com/AngelosNaoumis/EUI-Additional-Skinning/pull/1)).

### Fixed

- Auctionator was skinned while EllesmereUI's auction house window was set to Classic. It now keeps
  Blizzard's look there, as under Off and Blizzard.
- Attune 52: the chain's title and icon were drawn twice, Attune's own over the skin's header.
- Naowh Forever 2.9.0: the settings window's sidebar and the Home page's rows and cards kept Naowh's
  blue instead of EllesmereUI's panel colour.

### Removed

- Internal cleanup with no change in the game: menu styling that no skin used, unused helpers, and
  fallbacks for this addon's own functions that could never run.

## [3.2.1] - 2026-12-24

### Changed

- Whisper Messenger: while its own button is hidden, its whisper pop-up now shows beside the chat
  button, at Whisper Messenger's pop-up position, with its reply and dismiss controls.
- Whisper Messenger: Shift-click the chat button to mark every whisper as read, as on Whisper
  Messenger's own button.

### Fixed

- Whisper Messenger: the chat button's glyph sat right of and smaller than EllesmereUI's sidebar
  icons. It is now centred and the same size.
- Naowh Forever's pet experience bar: with a textured HUD border, a dark strip showed between the
  border and the bar, so the border's line looked set in on the empty right side. The fill now runs
  under the border from the bar's edge, as on the XP bar, and the border stays drawn above it.
- Border settings changed or reset in combat were not drawn on open windows and HUD elements. They
  are now drawn when combat ends.
- Reset to Defaults left a skin's changed settings on screen (Whisper Messenger's button position,
  Attune's window scale and others). The defaults now apply at once. Attune's **Status Colors** also
  repaint at once when picked.
- OneForAll: after an error inside one of OneForAll's own window builders, windows it built later in
  the session were not styled as they were built.
- GearQuest Forever: the window and pop-ups could stop being styled until a reload after skinning was
  switched off and on. The guide arrow keeps asking for a hunt's name that isn't known yet, instead
  of showing none for the rest of the session.
- BattlegroundEnemiesFixed: with **HUD Border** switched on from Off, power dividers and icon borders
  first met while it was off stayed hidden. The border of a replaced icon now follows its container.
- Forever Dungeon Journal: every HUD border change added another border frame to the run tracker.
- Naowh Forever: divider lines ignored the HUD border's colour. A protected element first shown in
  combat got no border for the session; it now gets one when combat ends.
- What's Training?: the minus toggle of expanded recipe headers was cropped like a spell icon.
- Attune: the search's "+N more" row stayed, and did nothing, after its group was expanded.

## [3.2.0] - 2026-12-12

### Added

- Forever Dungeon Journal 3.0.7: the Run Log, its menus, the mode chooser, the RPG mode dialogs, the
  reset dialogs, the crate contents, the live position popup, the run tracker's menu, the quest row
  menu and the Onyxia, Sleeping Bag, LFG, Tier, PvP, View and Order menus are now skinned, and the
  new quest description, warning and note texts are readable.
- GearQuest Forever 1.4.8: the language menu, the gear sources menu, the copy-name box and the
  order notice are now skinned.
- What's Training? 12.0.0: its recipe pages in the Professions and Skills windows and its Train All
  button at class trainers are now skinned.
- Developer tools (not in the addon package): `tests/run.py --spec` runs chosen specs only;
  `scripts/mutations.py` checks that each break listed in `tests/mutations.json` makes its spec
  fail; `scripts/targets.py` lists installed target addons whose version differs from the one
  their skin was checked against (`docs/targets.json`); a `hotpaths` benchmark for GearQuest's
  guide arrow and Forever Dungeon Journal's run tracker. The `scan` and `auctionator` benchmarks
  run again (their Core stand-in lacked `ValidFrame`).
- Spec checks that Naowh Forever's pet XP bar does not repaint its edges with an unchanged colour.

### Changed

- Zygor Guides Viewer: a Zygor redraw while its guide viewer is hidden no longer dresses step rows
  or queues a skin pass.
- Forever Dungeon Journal: a skin pass no longer makes new tables, and its inset edges, home-page
  lines and report icon size are written only when they change. Naowh Forever's pet experience bar
  writes its colours and fill width only when they change. Auctionator's list tabs no longer make a
  table on each pass.
- Forever Dungeon Journal and What's Training: the skins keep their own state in weak tables instead
  of on the addons' frames. The lint `state` check now also flags `euias*` and `<name>Skin*` fields.
- Window skins no longer walk into the frames EllesmereUI adds to a styled control or window
  (borders, fills, hover frames): fewer frames visited per pass, and such a frame can't be
  painted as a panel if a future EllesmereUI gives it a background. A backdrop whose background
  file is blank is no longer painted as a panel either.
- CI actions are pinned to commit SHAs.

### Fixed

- BugSack: the skin is rewritten for BugSack v12.1.12's window. The search box no longer drops
  into the bottom row over the Previous button, and the title shows in full. The skin moves none of
  BugSack's frames. The "Send bugs" button in the title bar gets an EllesmereUI icon and an accent
  tint while it is held down, and the "Send bugs" dialog gets EllesmereUI's window shell, a square
  portrait, a styled recipient box and flat Send and Close buttons. A new error arriving while the
  window is open no longer starts a skin pass. The bottom buttons and tabs still show some of
  BugSack's red art; a fix follows.
- EllesmereUI Bags borders: the keyring window now gets its border. EllesmereUI Bags builds it on
  the first click of its Keyring Icon, after the bag windows were bordered at login, so it was missed.
- EllesmereUI Bags borders: changing the bag border source while a bag is open now updates every
  open bag window, not only those already drawn in Manual mode.

### Removed

- Menu styling for LibUIDropDownMenu and Questie's copy of it: no supported addon uses them. WoW's
  own dropdown menus are styled as before.
- Unused code: two skin options nobody set (`preserveTextColors`, `font`) and the `borderlessButtons`
  option, two unused greys in the palette, a second copy of an Attune text helper, the `H.Toggle`
  helper, Attune's search and graph timing counters (nothing read them; searches and graph redraws
  no longer read the clock), and values exported or stored but never read (`ns.sharedMediaFonts`,
  `ns.ResolveManualBorderStyle`, Attune's `A.Report` and a few Attune, Damage Meter Card and Naowh
  Forever fields).

## [3.1.0] - 2026-12-06

### Added

- **EAS Adobe Blank 2** font (`Media/Fonts/AdobeBlank2.ttf`, Adobe, SIL Open Font License 1.1),
  registered with SharedMedia like the other bundled fonts. It has no visible glyphs, so text set
  in it draws nothing: a way to hide a text element.
- Naowh Forever: **Pet experience bar** (PET EXPERIENCE BAR in its settings, on by default). The
  Hunter Pet XP line under Naowh's XP bar becomes its own bar, centred below the XP bar, with the
  XP bar's border on its left, right and bottom edges and the pet's XP percent inside. Shown on
  mouseover of the XP bar or the pet bar by default; its width, height and text size are
  settings.
- Damage Meter Card: **Anchor Point** (As Placed by default): pin one corner (Top Left, Top Right,
  Bottom Left or Bottom Right) and the card grows away from it; Bottom Right grows up and to the left.
- Damage Meter Card: **Match EllesmereUI Meter Width** (off by default) gives the card the width of
  EllesmereUI's first damage meter window and follows it when that window is resized.
- Damage Meter Card: **ATTACHED ELEMENTS**, two switches, both off by default. **Hide With
  EllesmereUI's Meter** and **Hide With the Card** hide other addons' frames attached to that meter
  (anchored to it, anchored to it in EllesmereUI's Unlock Mode, or to frames attached to it) when it
  hides, and show them again with it. A frame with a secure button inside (EllesmereUI's data bars,
  such as Gold or Durability with a Hearth button) changes only out of combat; combat's end catches up.
  Each meter's attached frames are found once at login, so hiding and showing a meter costs almost
  nothing; a frame anchored to a meter later is found by `/eas attached` or a `/reload`.
- Zygor Guides Viewer: **Hide Quest Tracker** (off by default), a checkbox on the guide viewer's
  toolbar, left of the share button, and the same setting under TRACKER. While ticked, WoW's quest
  tracker is hidden whenever the guide viewer shows and comes back when the viewer closes. With
  EllesmereUI Quest Tracker it uses that addon's own hide call (its custom tracker too); without it,
  Blizzard's tracker changes only out of combat.
- `/eas attached` (Debug Mode): lists the watched meters and the frames attached to each, with
  what was done with them; it scans again and hides any still shown while their meter is hidden.

### Changed

- `/eas perf` (Debug Mode) also times the Damage Meter Card's reads of the game's damage meter
  and its draws (in a fight and after it), the threat meter's draws and Attached Elements' scans.
- `LICENSE` now carries the SIL Open Font License 1.1 notice for the bundled Quicksand, Outfit and
  Adobe Blank 2 fonts.

### Removed

- `EllesmereUIActionBars` from the TOC's optional dependencies: nothing reads it since the border
  settings stopped following Action Bar 1.

### Fixed

- Naowh Forever: `/easnf debug` stopped with an error at its EllesmereUI bag borders line (it read a
  count that moved out with the bag borders). It now shows whether the bag borders are on.
- Damage Meter Card: after the threat meter had been hidden once (after a fight), it could come
  back with its rows but no background or border. Each time it comes out, its background and border
  are put back.
- `/eas probe mouse` showed only its usage line when the cursor was over art on a frame that
  doesn't take the mouse (a HUD panel, the world): it now probes the whole screen at the cursor.
- `/eas dump mouse` over a restricted frame could stop with an error: it read the frame's name
  directly. The name is now read safely, and the dump is saved as `mouse` when it is unknown.
- `/easnf debug` named EllesmereUI's skin module by its old title (Blizz UI Enhanced); it now says
  Blizzard Skins+ and names the Skin Third-Party Addons switch. The Debug Mode tooltip now lists
  `/eas attached` too.

## [3.0.0] - 2026-12-05

Upgrade notes: EllesmereUI 10.0 or newer with skin API 4 is now required. The addon is now
GPL-2.0. Border choices saved before the Window/HUD border split go back to Default, and other
settings saved in an older shape start from their defaults.

### Added

- **Zygor Guides Viewer** skin (`Skins/ZygorGuidesViewerForever.lua`,
  [docs/skins/ZygorGuidesViewerForever.md](docs/skins/ZygorGuidesViewerForever.md)), with ideas and
  media from Zygor Bridge (MIT): the guide viewer on EllesmereUI's panel colour (Background Opacity)
  with the HUD border, EllesmereUI's font and accent, goal rows in our tones on `goal.tga`, Font
  Awesome icons with accent hover and an accent line under the selected tab; the arrow in
  EllesmereUI colours (or Zygor's) as a Questward picture by default (Waypoint Tracker or Zygor's
  own as options), no border; Zygor's action buttons squared with the HUD border. **Hide Map
  Button** and **Hide Auction House Button** (both on by default). Zygor's settings and guide menu
  are left alone.
- **Damage Meter Card** (`Integrations/DamageMeter/`, [docs/DamageMeter.md](docs/DamageMeter.md)):
  a card with your own side of the fight, ported from the author's Daylight UI plugin (AUI) in
  EllesmereUI's damage meter look. Show Solo or Show Everywhere, the AUI options under its three
  dots (no docking to other frames), positioned in EllesmereUI's Unlock Mode. Off by default; off
  costs nothing. Redraws come from the game's damage meter events, coalesced, with no ticker.
  - **Hide EllesmereUI Damage Meters** beside it hides their windows where the card shows, through
    their own hide-all toggle (runtime only). On by default; it takes effect once the card is
    switched on and is locked while the card is off.
  - **Show Threat Meter** with a **Position** (Top by default): Bottom, Top, Left Top, Right Top,
    Left Bottom or Right Bottom (side positions line up the threat meter's top or bottom edge with
    the card's). **Show on Combat** opens it in every fight and restores its earlier state after;
    off, only the tab shows or hides it. The threat settings have their own THREAT METER CARD
    section, and the tab follows the threat meter's Position.
- **Bundled SharedMedia fonts** (`Core/Media.lua`, `Media/Fonts/`): EAS Gilroy Medium, EAS Gilroy
  SemiBold, EAS Quicksand SemiBold and SEUI Outfit Semibold, registered with `LibSharedMedia-3.0`
  while the addon is switched on. When `SharedMedia_SyntaxErrorUI` is loaded, the font it owns
  (`Outfit Semibold`) is skipped and the rest still register.
- **Default Window Border** and **Default HUD Border** (`EllesmereUI Windows`, `Manual` or `Off`)
  replace the single global border setting (`Engine/Borders.lua`, `Core/Options.lua`).
- Per-skin **Window Border** and **HUD Border** sections (`Default` / `EllesmereUI Windows` /
  `Manual` / `Off`, each with its own reset), driven by the catalog and shown only where they apply
  (Naowh Forever included; none on borderless Whisper Messenger).
- HUD borders on `Attune_NextFrame`, `ForeverDungeonJournalRunTracker` (with its loot and group
  rows), `GearQuestTracker`, `AnglerGuideToast`, `FieldGuideToast`, `FieldGuideTargetPanel`,
  `OneForAllRunTracker` (with loot rolls and marks), `OneForAllInfoBar`, `OneForAllBuffReminder`
  cards, `OneForAllFlightTimer`, `OneForAllMiniDungeonMap`, Naowh `Parts.Panel` HUDs
  (`DestroyCheapestPopup`, trackers, zone info) and protected item and trinket buttons.
  `OneForAllBagsFull`, `OneForAllNearbyAlert` and `OneForAllNewsShot` now count as windows.
- Naowh Forever: `Parts.Tabs` segmented switches on Blizzard frames (Character and Inspect
  `Beast | All Stats`) get one outer border and vertical dividers between tabs instead of
  per-tab borders. A **Button Style** in its settings, on EllesmereUI windows by default.
- Field Guides: action buttons get 1px grey lines inside their edges (the palette's control-edge
  shade, following EllesmereUI's panel colour), drawn on a host frame above the button's children.
- `/eas` reports a missing `PP.GetBorders` and, while EllesmereUIOptions is loaded, missing
  manual border controls; it reports a missing internal only while the addon that owns it is
  loaded.
- Benchmarks: `benchmarks/core.lua` lets `scripts/benchmark.py --before` measure any copy of the
  addon, releases in either file layout included. New workloads `dbm` (Deadly Boss Mods timers),
  `naowh` (Naowh Forever's tab switches, HUD backdrops and border style changes) and `skins`
  (BugSack, What's Training?, Whisper Messenger), each with a skin-off baseline. Release comparison
  in TESTING.md "Other tests".
- Tests: new checks for OneForAll's HUD borders, the Default Window/HUD Border cogs and their
  Reset buttons, a skin's saved setting, `/eas euibags`, the window engine's button edge alpha,
  the status bar fill, the Naowh cast bar divider, accent tint and no-thickness border, a hidden
  menu refresh, a hidden switch segment and the Deadly Boss Mods hull level.

### Changed

- **EllesmereUI 10.0 or newer is required**, with skin API 4: with an older EllesmereUI or skin
  facade no skin loads; chat says so once, and `/eas` names it and shows each skin as not loaded
  (`EUI.MIN_VERSION`, `EUI.IsSupportedVersion`, `EUI.MIN_SKIN_API`, `EUI.IsSupportedSkinAPI`).
  `/eas` no longer calls versions other than 10.0.7 untested; it still names missing internals.
- **Licence:** the addon is now GPL-2.0 (it was MIT). Code from earlier releases keeps its MIT
  notice at the end of `LICENSE`. The Gilroy fonts (the author's own licence) and the Font Awesome
  Free icons used by the Zygor skin (CC BY 4.0) are the only exceptions; their notices and the MIT
  notices of Zygor Bridge, Fluent and Waypoint Tracker are in `LICENSE`.
- **Saved settings:** no more migrations from earlier versions. Settings saved in the current shape
  are read as they are; anything else starts from its default. Border choices saved before the
  Window/HUD split (Naowh Forever's old border source and manual border, Deadly Boss Mods' and
  BattlegroundEnemiesFixed's border source) go back to Default.
- **Button style defaults:** **Default button style** (Skins page) is now **Game Menu**; choosing
  EllesmereUI windows is saved. OneForAll starts on **EllesmereUI windows** of its own (its
  **Default** follows the main page). Players who had kept the old default (EllesmereUI windows)
  see Game Menu buttons in the other skins until they choose windows again.
- Colours: every skin uses the same shades of the EllesmereUI panel (raised, control, track,
  inset, canvas, line, strip, selected). Attune, GearQuest Forever, Forever Dungeon Journal, Ace
  check boxes and scroll tracks shift slightly to match each other.
- Colours that were fixed now follow EllesmereUI: OneForAll's Auction House navigation buttons use
  the raised panel shade; Whisper Messenger's unread badge and Attune's done badge pick dark or
  white text, whichever reads better; fallbacks for an EllesmereUI without its colours use the
  palette's defaults. Button-label contrast measures brightness like the rest, which may shift a
  few strongly coloured labels slightly.
- Thin lines are exactly one screen pixel at any UI scale, like EllesmereUI's own borders (they
  were one UI unit, which could blur, look uneven or round away): edges and dividers in
  Auctionator, OneForAll, the Dungeon Journal, GearQuest, Attune and Ace check boxes. `ns.OnePixel`
  uses Blizzard's `PixelUtil`; line textures have pixel-grid snapping off (`ns.PixelLine`). A line
  in a window you rescale live (Attune's window scale) is exact again after `/reload`.
- Field Guides (Hunter's and Angler's): action buttons keep their own 22px height.
- Naowh Forever settings: **Divider strength** and **Button-border strength** moved under
  **APPEARANCE**; dividers stay visible when **HUD Border** is **Off**.
- Forever Dungeon Journal: its quest worker is always hooked on hide (the path journal 3.0.0 uses).
- Performance: button labels no longer repaint on every hover or mouse-up (only buttons with a
  highlight font repaint on hover), three duplicate enable hooks are gone, and an unchanged repaint
  writes nothing to the overlay label. Enabling or disabling a control no longer queues a pass over
  its whole window; a click still does.
- Performance: Attune's quest details and rewards restyle when Attune finishes filling them,
  instead of half a second later on a timer. GearQuest Forever's pass runs on the next frame
  instead of after 0.05 s.
- Performance: `ns.IsEnabled` keeps EllesmereUI's version answer after the first read, and
  Battleground Enemies keeps inline secret checks on its combat path, which now matches 2.4.0
  (`benchmarks/bge_combat`). `H.Texture` returns at once for a missing value: Auctionator's
  result-row update is about 15 % faster than 2.4.0 (`benchmarks/auctionator`). Deadly Boss Mods'
  restyle no longer builds a temporary table on every call.
- Internal: one gateway to EllesmereUI (`Engine/EUI.lua`, `ns.EUI`): every EllesmereUI call,
  setting, constant and internal goes through it, guarded and listed (`EUI.INTERNALS`). Lint
  [eui] keeps it that way. It includes guarded EllesmereUI Damage Meters functions (hide toggle,
  profile settings, bar texture) and Unlock Mode registration.
- Internal: one palette (`Engine/Palette.lua`, `ns.Palette`) for EllesmereUI's panel and accent,
  the shades derived from them, one brightness measure, the contrast test, text readability, the
  card's meaning colours (`TONES`) and the fixed greys (`Palette.GREYS`, read with
  `Palette.Grey`; lint [grey]).
- Internal: one lifecycle for every skin. Attune, Deadly Boss Mods, Whisper Messenger,
  BattlegroundEnemiesFixed, GearQuest Forever, Forever Dungeon Journal and OneForAll moved onto the
  shared session (`ns.SkinModule`, `Engine/Skin.lua`): the same coalesced pass, combat hold, looks
  repaint and `/eas perf` timing as `ns.Skin`. Protected work found in combat waits on `C.Defer`
  and runs once when combat ends. `ns.Skin` and `ns.SkinModule` share their registration.
- Internal: the helpers are split by purpose: `Engine/FrameWalk.lua` (frame reads, hooks, the
  queue, the walk), `Engine/Art.lua` (fades, fonts, shells, icons, panels) and
  `Engine/Controls.lua` (controls, the soft skin, button styles). They replace
  `Engine/Widgets.lua` and `Engine/Helpers.lua`.
- Internal: Core's shared helpers (`ns.IsSecret`, `ns.IsPlain`, `ns.PlainNumber`, `ns.Clamp`,
  `ns.IsShown`, `ns.IsVisible`) replace about 40 hand-written secret-value and shown-state checks
  in the engine, skins, Naowh Forever, Attune and the meter card. Standalone specs load them
  through `tests/core_stub.lua`.
- Internal: Naowh Forever keeps its state about frames in weak tables, not `_eui*` fields on them
  (lint [state]). The soft skin, OneForAll's Auction House tab and the Dungeon Journal's run
  tracker no longer build helper sets of their own.
- Internal: the engine's layout numbers, fixed delays (`RELOAD_POPUP_DELAY`,
  `REVEAL_SETTLE_DELAY`, `CLOSE_AFTER_BLUR_DELAY`) and the dialog hover wash
  (`DIALOG_HOVER_ALPHA`) have names; specs check the delays.
- Docs: the workarounds that go beyond post-hooks are named as exceptions in CLAUDE.md and
  ARCHITECTURE.md (EllesmereUI Bags' combat queue, OneForAll's gear planner quality wrapper,
  GearQuest's one tracker relayout after a font change).
- Checked against Naowh Forever 1.8.0: every factory, method and field the integration uses is
  unchanged.

### Removed

- Auctionator: the legacy `AuctionFrame` support (WoW Forever has only the modern auction house).
  `auctionator_legacy_spec` is now `auctionator_controls_spec`.
- Field Guides: the Compact Action Buttons option, and with it their own settings pages. A saved
  value is left unread.
- Naowh Forever settings: **Enable custom borders** (`useEdges`) with `/easnf borders`, and the
  **Enable All** / **Disable All** buttons.
- Whisper Messenger: border options (its button draws no border).
- Fallbacks for EllesmereUI older than 10.0.7 (`EUI.CreatePixelBorder`, the borderless soft
  Shell, Panel and Edit Box for skin API below 4), `EUI.TESTED_VERSIONS` and
  `EUI.IsTestedVersion`.
- Forever Dungeon Journal: hooks on 14 names that journal 3.0.0 doesn't have.
- Unused code: 25 functions nothing called (`H.Selection`, `C.WalkNow`,
  `ns.SetConfiguredBorderStyleProvider`, Attune adapters ported from BeautifulSkins, Attune's
  `A.IsTestedVersion` and `P.Version`), dropdown-menu options no skin used (about 75 lines of
  `Engine/Menus.lua`; `ns.BindPopupOwner` and `C.MenuOwner` take no `options`), Naowh Forever's
  one-module registry and unused config aliases, and `EUI.DamageMetersHidden`.

### Fixed

- Button labels kept an old colour after a button was enabled or disabled (BugSack's Previous,
  Next and Send). Labels recoloured through EllesmereUI's `S.Font` report a colour alpha of 0 in
  game and were skipped as invisible; the repaint also runs after `Enable`, `Disable` and
  `SetEnabled` again.
- OneForAll: Buff Reminder cards shown at login or after a reload are skinned again.
- OneForAll: the border beside the tracker marks hides with them.
- Field Guides: compact buttons no longer lose their black edge at some positions, and lines are
  no longer hidden below EllesmereUI's button background.
- `HighestFrameLevel` lookup in the Naowh cast bar hull and top bar groups.
- Options: EllesmereUI's hidden search pre-build no longer creates the settings cogs.
- OneForAll's Auction House tab: a paint asked for in combat runs once combat ends instead of
  waiting for the next update.

## [2.4.0] - 2026-12-04

### Added

- The addon has its own icon in the AddOns list (`Media/Icon.tga`); the same logo and a
  CurseForge description are kept in `curseforge/`.
- Whisper Messenger: a chat button (EllesmereUI chat sidebar or the chat corner) that opens its
  window and counts unread whispers.
- Attune: window scale, icon view off, line weight, dungeon banner, a zoom bar (10-150 %, Fit,
  Ctrl + mouse wheel), a search with filters and jump-to-card, and an EUI "Attune: Next" window.
  Settings in the Attune row's three-dot menu.
- What's Training?: its floating window, settings window, Train All confirmation and dropdown
  menus are skinned. Icon toggles show only the icon, the Filter button loses its oversized
  background, and menu rows are plain text.
- OneForAll: its Auction House "OFA" tab and page, the buy question, and more of its windows
  (guild games, tracker settings, TSM search, text box, skill-up guide, low-rank popup, map menu).
- Forever Dungeon Journal: the dungeon run tracker is styled (look only).
- GearQuest Forever: BeautifulSkins' guide arrow (Chevron, Ring, Pill, Classic) with distance and
  the hunt's name, a free movable mode and settings in the row's three-dot menu; Hide Portrait and
  the tracker's Background Opacity.
- **EllesmereUI Windows** borders with a global **Default border source**, **HUD Borders** and
  per-skin overrides; one shared builder for the manual border options.

### Changed

- Files reorganised into `Core/`, `Engine/`, `Integrations/` and `Skins/`; `Scoped.lua` merged
  into `Engine/Skin.lua`. The runtime is rebuilt around shared event delivery, skin sessions,
  native options and an owned-border service; the skins, the Field Guide adapters and the DBM
  timer border were ported onto it.
- GearQuest Forever: the skin is a port of BeautifulSkins' GearQuest skin (MIT, HeartOfD2): flat
  dark window without portrait, light text, flat backdrops, the EllesmereUI quest tracker look and
  EllesmereUI's window border; buttons flat with 1px black lines. Its side tabs sit 3px further
  right and behind the window.
- Attune and GearQuest Forever main windows use EllesmereUI's `S.Shell`; Attune, GearQuest, the
  Dungeon Journal, the helpers and Auctionator take their colours live from EllesmereUI.
- Field Guides (Hunter's and Angler's): compact text action buttons (18px) with 1px black edges;
  notifications and the Hunter's target panel get the configured EllesmereUI border.
- Hunter's Field Guide: welcome controls stay inside the journal.
- BugSack: a visible gap above its navigation; dim text on styled buttons is brighter and
  disabled actions stay readable.
- BattlegroundEnemiesFixed: the class/spec and CC icon border sits above its icons, one pixel
  inside, clear of the unit frame's border.
- Auctionator: modern tabs get one EllesmereUI backdrop; standard controls use the host's
  item-slot and sort-header primitives.
- Naowh Forever: windows get a neutral black-to-grey-to-black background inside their native
  rounded edges (kept on 1.7); skinning starts once EllesmereUI dispatches its skin callback and
  uses the facade for panel colour, accent, font and live theme changes.
- Published EllesmereUI options are used for third-party shells, panels, inputs and icon quality.
- Options refreshes are scoped to this addon's page.

### Removed

- The Altoholic and LagBuddy skins and their option rows.
- The override for Blizzard and EllesmereUI windows, with its toggle and slash command (the
  EllesmereUI Bags border stays).
- The button text settings (default font size, text wrapping, automatic text resizing) and the
  dark fill thin backdrop edges added to frames without a background.
- Added borders on OneForAll's main tabs and the Journal's gear and WoW logo, and the 1px edge on
  the Dungeon Journal header's map, LFG and route icons.

### Fixed

- Game Menu button style: buttons no longer keep EllesmereUI's dark window-button edge around the
  Game Menu border.
- Attune's caret uses an animation instead of `OnUpdate`; GearQuest Forever's two polling tickers
  are gone.
- Auctionator event and configuration scoping without global scans; modern menus are no longer
  skinned twice when EllesmereUI's popup skinning is on.
- Stale native tab highlight on Auctionator tabs.

## [2.3.2] - 2026-11-20

### Added

- Angler's Field Guide skin: its journal, export window, filter menu, icon slots and catch toast.
  The toast uses the configured border and dark EUI fill; entries, tabs, maps, controls, timing and
  clicks are kept.

## [2.3.1] - 2026-11-19

### Added

- Global **Disable Button Text Wrapping** (off by default) with per-skin Default/Enabled/Disabled.
  The fixed mode does no fitting or measuring; intentional multiline text stays native.

### Changed

- Hunter's Field Guide's target and notification panels use the dark EUI panel fill and one
  configured border; native parchment and ornate edges stay hidden across reopening and reuse.

## [2.3.0] - 2026-11-18

### Added

- Skins for DBM timers and LagBuddy's windows, each with its own toggle. DBM gets one cached
  border around the bar and all visible icons, with icon/bar dividers that can be switched
  separately.
- Global **Default Button Font Size** (8) with per-skin Default, Addon's Font Size and 4-32
  choices; optional automatic resizing never enlarges beyond the addon's own size.
- Lifecycle, reuse and combat regressions, source-specific docs and an offline combat benchmark
  for BattlegroundEnemiesFixed (10,000 update cycles).

### Changed

- Each catalog entry has one enable toggle and EllesmereUI's three-dot settings popup, generated
  from a shared registry and usable while its skin or addon is disabled.
- Naowh Forever's appearance, component, border and bulk settings moved into its three-dot popup;
  the standalone page is gone. Saved settings stay compatible.
- BattlegroundEnemiesFixed: roles, raid targets and castbars stay native; trinket, objective and
  respawn borders follow icon visibility; target and focus recolour the outer border, target
  first. Unprotected updates apply at once in combat; only protected decoration waits.
- Border ownership and recolouring moved into shared code, so BGE no longer depends on Naowh
  Forever state.
- With Auto Resize off, no resize hooks, fit state, measurements or font writes run.

### Fixed

- DBM normal/huge style changes: a native border created later by the pooled bar is hidden at once.
- Unchanged button text reuses the cached fit result instead of measuring again.
- BGE icon visibility updates no longer allocate.

## [2.2.0] - 2026-11-16

### Added

- **New skins:** GearQuest Forever (log window, simulate dialog, menus, controls) and Hunter's
  Field Guide (journal, export window, panels, controls), each with its own toggle.
- **Button style per addon:** each addon's row has its own button style (Default, EllesmereUI
  windows or Game Menu); **Default button style** sets the rest. Switches at once.
- Automatic label fitting for styled buttons: labels keep their size when possible and shrink only
  as needed, to a readable 9px minimum.
- Performance regressions and offline benchmarks for warm button label fitting and closed popup
  pools.

### Changed

- The default button style is **EllesmereUI windows**; Game Menu is opt-in.
- Lower idle and warm-path cost: button label fitting allocates almost nothing when reapplied,
  closed popup pools no longer rescan unrelated menus, and Auctionator ignores unrelated
  addon-load events.
- Repository-wide skin consistency and lifecycle audit: popup menus no longer create the retired
  coloured stripe, BugSack navigation no longer rewrites unchanged geometry, and readable-text
  conversion rejects unsafe colour values.

### Removed

- The class/accent-coloured 2px top line on every managed window (accent colours stay on text,
  selections and indicators).

### Fixed

- Opening the Trade window raised an error (the EllesmereUI window border read a forbidden frame).
- GearQuest Forever's right-side page tabs render behind the main window and stay stable across
  navigation; its Play style and Track intro washes cover the whole button.
- Hunter's Field Guide and GearQuest Forever portraits sit fully inside the top-left corner.

## [2.1.0] - 2026-11-16

### Added

- **Button style** (Skins page): buttons in every skinned addon follow EllesmereUI's Game Menu
  buttons (your Popup Menu button colour and border) by default, or the window skins' dark grey
  button. Switches at once, no reload.

### Changed

- In the Game Menu style the hover highlight stays inside the button's border, as on the Game
  Menu.

## [2.0.0] - 2026-11-15

### Added

- Initial release.

[Unreleased]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.4.0...HEAD
[3.4.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.3.0...v3.4.0
[3.3.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.2.0...v3.3.0
[3.2.1]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.2.0...5f866a17fa70c057343f727d9b5194e8c719794b
[3.2.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.1.0...v3.2.0
[3.1.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v3.0.0...v3.1.0
[3.0.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.4.0...v3.0.0
[2.4.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.3.2...v2.4.0
[2.3.2]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.3.1...v2.3.2
[2.3.1]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.3.0...v2.3.1
[2.3.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.2.0...v2.3.0
[2.2.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/compare/v2.0.0...v2.1.0
[2.0.0]: https://github.com/AngelosNaoumis/EUI-Additional-Skinning/releases/tag/v2.0.0
