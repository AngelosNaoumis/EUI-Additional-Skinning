# Changelog

## Unreleased

- SharedMedia fonts (`Core/Media.lua`, `Media/Fonts/`):
  - Bundled four fonts and registered them with `LibSharedMedia-3.0`: EAS Gilroy Medium, EAS Gilroy
    SemiBold, EAS Quicksand SemiBold and SEUI Outfit Semibold. They register only while the addon
    is switched on.
  - When `SharedMedia_SyntaxErrorUI` is loaded as an addon (`OptionalDeps` + `ns.AddOnLoaded`), fonts owned by `SharedMedia_SyntaxErrorUI` (`Outfit Semibold`) are skipped while the rest still register.
- Window & HUD Border Split:
  - Split global borders into independent **Default Window Border** and **Default HUD Border** settings (`EllesmereUI Windows`, `Manual`, and `Off`) across `Engine/Borders.lua` and `Core/Options.lua`.
  - Added catalog-driven per-skin **Window Border** and **HUD Border** sections (`Default` / `EllesmereUI Windows` / `Manual` / `Off` + independent resets), showing only applicable domains per skin (including Naowh Forever) and none on borderless Whisper Messenger.
  - Integrated HUD borders onto `Attune_NextFrame`, `ForeverDungeonJournalRunTracker` (+ Loot/Group rows), `GearQuestTracker`, `AnglerGuideToast`, `FieldGuideToast`, `FieldGuideTargetPanel`, `OneForAllRunTracker` (+ LootRolls & Marks), `OneForAllInfoBar`, `OneForAllBuffReminder` cards, `OneForAllFlightTimer`, `OneForAllMiniDungeonMap`, plus reclassified `OneForAllBagsFull`, `OneForAllNearbyAlert`, `OneForAllNewsShot` (window), and Naowh `Parts.Panel` HUDs (`DestroyCheapestPopup`, trackers, zone info), protected item/trinket buttons, and Naowh `Parts.Tabs` Character/Inspect segmented switches (`Beast | All Stats`) with a single outer border and vertical seam divider; fixed `HighestFrameLevel` lookup in `CastBarHull` / `TopBarGroups`.
  - Naowh Forever settings popup: removed the redundant **Enable custom borders** (`useEdges`) toggle / `/easnf borders` command and **Enable All** / **Disable All** bulk buttons; moved **Divider strength** and **Button-border strength** under **APPEARANCE** and guarded `BorderLineColor()` against `size <= 0` so dividers stay visible when **HUD Border** is **Off**.
- Whisper Messenger: its settings no longer offer border options; the button draws no border.
- Saved settings: no more migrations from earlier versions. Settings saved in the current shape
  are read as they are; anything else starts from its default. Border choices saved before the
  Window/HUD split (Naowh Forever's old border source and manual border, Deadly Boss Mods' and
  BattlegroundEnemiesFixed's border source) go back to Default.
- Licence: the addon is now GPL-2.0 (it was MIT). Code from earlier releases keeps its MIT
  notice at the end of `LICENSE`.
- Colours: every skin uses the same shades of the EllesmereUI panel (raised, control, track,
  inset, canvas, line). Attune, GearQuest Forever, Forever Dungeon Journal, Ace check boxes and
  scroll tracks shift slightly to match each other.
- Internal: one gateway to EllesmereUI (`Engine/EUI.lua`, `ns.EUI`). Every EllesmereUI call,
  setting and internal goes through it; internals are guarded and listed, and `/eas` says when
  EllesmereUI is an untested version or an internal is missing. Lint [eui] keeps it that way.
- Internal: one palette (`Engine/Palette.lua`, `ns.Palette`) for EllesmereUI's panel and accent,
  the shades derived from them, one brightness measure, the contrast test and the text
  readability rules; Attune, GearQuest Forever, Forever Dungeon Journal, the helpers and the
  button labels use it. Button-label contrast now measures brightness the same way as the
  rest, which may shift a few strongly coloured labels slightly.
- Options: EllesmereUI's hidden search pre-build no longer creates the settings cogs.
- Performance: button labels no longer repaint on every hover or mouse-up (only buttons with a
  highlight font repaint on hover), drop three duplicate enable hooks, and an unchanged repaint
  writes nothing to the overlay label (it re-anchored and rewrote it every time). Enabling or
  disabling a control no longer queues a pass over its whole window; a click still does.
- Performance: Attune's quest details and rewards restyle when Attune finishes filling them,
  instead of half a second later on a timer. GearQuest Forever's pass runs on the next frame
  instead of after 0.05 s.
- Internal: one lifecycle for every skin. Attune, Deadly Boss Mods, Whisper Messenger,
  BattlegroundEnemiesFixed, GearQuest Forever, Forever Dungeon Journal and OneForAll moved onto
  the shared session (`ns.SkinModule`, `Engine/Skin.lua`): the same coalesced pass, combat hold,
  looks repaint and `/eas perf` timing as `ns.Skin`. Protected work found in combat waits on
  `C.Defer` and runs once when combat ends; skins keep no combat listeners of their own. Skins
  that touch only unprotected frames (`runInCombat`) keep painting in combat as before.
- Internal: Naowh Forever keeps its state about frames in weak tables, not `_eui*` fields on
  them. Lint [state] keeps it that way.
- Internal: the soft skin (`ns.CreateSoftSkin`), OneForAll's Auction House tab and Forever
  Dungeon Journal's run tracker no longer build helper sets of their own; each skin has one. The
  Auction House tab's paint asked for in combat now runs once combat ends instead of waiting for
  the next update.
- Internal: the helpers are split by purpose: `Engine/FrameWalk.lua` (frame reads, hooks, the
  queue, the walk), `Engine/Art.lua` (fades, fonts, shells, icons, panels) and
  `Engine/Controls.lua` (controls, the soft skin, button styles). They replace
  `Engine/Widgets.lua` and `Engine/Helpers.lua`.

## 2.4.0 - 2026-12-04

- The addon has its own icon in the AddOns list (`Media/Icon.tga`), and the same logo and a
  CurseForge description are kept in `curseforge/`.
- Architecture & Engine refactor:
  - Reorganized addon files cleanly into `Core/`, `Engine/`, `Integrations/`, and `Skins/`, updated `.toc`, build/lint/API scripts, and specs.
  - Merged `Scoped.lua` into `Engine/Skin.lua` (`ns.Skin` with `autoControls`, `softBorders`, `immediateShow`, `C.Panel`, `C.MenuOwner`).
  - Unified window & HUD borders around **EllesmereUI Windows** (`blizzWin`) with a global **Default border source** (`EllesmereUI Windows` / `Manual`), **HUD Borders** setting, and per-skin `Default` / `EllesmereUI Windows` / `Manual` inheritance overrides across `Engine/Borders.lua`, `Core/Options.lua`, `EllesmereUIBags`, and `NaowhForever`, plus systemic elevated button label overlays in `Engine/Widgets.lua`.
  - Migrated Attune & GearQuest Forever main window frames onto official `S.Shell` (`apiVersion = 4`), derived all Attune/GearQuest/FDJ/Helpers/SoftBorders/Auctionator colors live from `S.GetPanelColor()` & `S.GetAccentColor()`, replaced Attune caret `OnUpdate` with an `AnimationGroup`, removed both GearQuest Forever polling tickers, fixed `Auctionator` `Blizzard_AuctionHouseUI` event/config/Stock scoping without `_G` scans, avoided modern `Menu` double-skinning when EllesmereUI popup skinning is active, and added a Compact Action Buttons toggle for Field Guides.

- Game Menu button style: buttons no longer keep EllesmereUI's dark window-button edge around the
  Game Menu border (all skins).
- Field Guides (Hunter's and Angler's): compact text action buttons (18px). EUI's wide
  window-button edge is replaced by 1px black lines on the button's own edges, as on GearQuest's
  buttons; the Game Menu button style keeps its own inner border. Their notifications and the
  Hunter's target panel get the configured EllesmereUI border instead of a 1px grey edge.
  The 1px lines are at least one screen pixel and snap to the pixel grid, so none goes missing
  at EllesmereUI's pixel-perfect UI scale.
- Internal: one shared builder for the manual border options (Skins page and Naowh Forever), one
  manual border resolver and size-step table, one panel colour helper (`ns.PanelColor`), and the
  Attune adapter split into `Attune.lua` and `AttuneViews.lua` (each under 1500 lines).
- What's Training: skin its floating window, settings window, Train All confirmation and its
  dropdown menus. Icon toggles show only the icon (no box), the Filter button loses its oversized
  background, and menu rows are plain text.
- OneForAll: skin its Auction House "OFA" tab and page, the buy question, and more of its windows
  (guild games, tracker settings, TSM search, text box, skill-up guide, low-rank popup, map menu).
- Forever Dungeon Journal: style the dungeon run tracker (look only) and drop the 1px edge from
  the header's map, LFG and route icons.
- GearQuest Forever: the skin is now a port of BeautifulSkins' GearQuest skin (MIT, HeartOfD2):
  flat dark window without portrait, light text, flat backdrops, the EllesmereUI quest tracker
  look for its tracker, with EllesmereUI's window border. Buttons are drawn the BeautifulSkins
  way (flat, 1px black lines on their edges); the Game Menu button style still applies. The
  side tabs sit 3px further right and behind the window. BeautifulSkins' guide arrow (Chevron,
  Ring, Pill, Classic) with its distance and the hunt's name, a free movable mode and settings in
  the row's three-dot menu. New settings: Hide Portrait
  and the tracker's Background Opacity.
- Removed the button text settings (default font size, text wrapping, automatic text resizing)
  and the code behind them. Removed the dark fill that thin backdrop edges added to frames
  without a background of their own.
- Whisper Messenger: new chat button (EllesmereUI chat sidebar or the chat corner) that opens its
  window and counts unread whispers.
- Attune: window scale, icon view off, line weight, dungeon banner, a zoom bar (10-150 %, Fit,
  Ctrl + mouse wheel), a search with filters and jump-to-card, and an EUI "Attune: Next" window.
  Settings in the Attune row's three-dot menu.
- BattlegroundEnemiesFixed: the class/spec and CC icon border sits above its icons (corners no
  longer hidden) and one pixel inside, clear of the unit frame's border.

- Keep Hunter's Field Guide welcome controls inside the journal and use compact actions with a
  subdued border.
- Reserve a visible gap above BugSack's navigation. Brighten dim text on styled buttons and keep
  disabled actions readable.
- Remove added borders from OneForAll's main tabs and the Journal's gear and WoW logo.
- Remove the Altoholic skin and its options row.

- Give modern Auctionator tabs one EllesmereUI backdrop and clear the stale native tab highlight.

- Rebuilt the addon runtime around shared event delivery, skin sessions, native options and
  an owned-border service. Ported the existing skins and kept their target-specific layout rules.
- Rebuilt the Field Guide adapters and the DBM timer border on the shared services.

- Give Naowh Forever windows a neutral black-to-gray-to-black background inside their native
  rounded borders.
- Removed the LagBuddy skin and its options row.
- Removed Additional Skinning's override for Blizzard and EllesmereUI windows, including its
  fallback toggle and slash command. Retained the independent EllesmereUI Bags outer border.
- Use the published EllesmereUI options for third-party shells, panels, inputs and icon quality.
  Field Guide notifications use the host's bordered panel. Auctionator styles its own tabs and panels.
- Start Naowh Forever skinning only once EllesmereUI dispatches its skin callback.
- Use the host item-slot and sort-header primitives for standard Auctionator controls.
- Use the skinning facade for Naowh's panel color, accent, font and live theme changes.
- Scope options refreshes to the plugin's own page and invalidate its cache when another module is
  active.
- Preserve the native rounded edges on Naowh Forever 1.7 windows. Keep the existing border
  settings for custom HUD elements and fallback windows.

## 2.3.2 - 2026-11-20

- Added source-verified Angler's Field Guide skinning for its classic/Forever journal, export
  window, filter menu, icon slots and singleton catch toast. The toast uses the configured shared
  border and dark EUI fill; catch entries, tabs, maps, controls, timing and click behavior are kept.

## 2.3.1 - 2026-11-19

- Added global **Disable Button Text Wrapping** (off by default) and per-skin
  **Default/Enabled/Disabled** inheritance for the same typography-capable skins. The fixed-mode
  path still performs no fitting, measurement or fit-hook work; intentional multiline stays native.
- Updated Hunter's Field Guide's target and notification panels with the dark EUI panel fill and
  one configured border. Native parchment and ornate edges stay suppressed across reopening and
  reuse, while movement, dismissal, notification timing, content and dimensions remain unchanged.

## 2.3.0 - 2026-11-18

- Replaced expanded per-skin controls with one enable toggle and EllesmereUI's native three-dot
  settings popup per catalog entry. Popups are generated from a shared declarative registry and
  remain configurable while their skin or target addon is disabled.
- Added global **Default Button Font Size** (8) with per-skin **Default**, **Addon's Font Size**, and
  explicit 4-32 choices. Optional automatic resizing is reload-gated, disables the fixed selector,
  and never enlarges beyond the addon's original size. Naowh Forever retains native typography.
- Consolidated every Naowh Forever appearance, component, border, manual-border and bulk setting
  into its three-dot popup and removed the duplicate standalone settings page. Existing
  `naowh`, `buttonStyles` and `skinFeatures` SavedVariables remain compatible.
- Added event-driven skins for DBM timers and LagBuddy's analyzer/settings/results windows. Each
  has an independent master toggle; DBM's unified timer
  border and icon/bar dividers can also be switched independently.
- Reused the configured Additional Skinning border engine for one cached DBM layout hull around
  the bar and all visible icons, with castbar-style dividers, native-edge suppression,
  secret/protected-frame guards, and no timer-update hooks.
- Added lifecycle and reuse regressions plus source-specific documentation. No polling, recurring
  timer, global frame-creation hook, metric-update hook, or interaction-time tree scan was introduced.
- Fixed DBM normal/huge style transitions so a native border created lazily by the pooled bar is
  suppressed immediately through the shared bar-style lifecycle, without rescanning active timers.
- Repeated assignments of unchanged styled-button text now reuse the cached fit result instead of
  measuring the label again.
- Corrected the source-verified BattlegroundEnemiesFixed integration: role, raid-target and castbar
  visuals stay native; trinket/objective/respawn borders follow actual icon visibility; target and
  focus recolour the existing outer border with target precedence. No polling or protected-frame
  geometry writes were added.
- Moved standalone configured-border ownership and recolouring into shared infrastructure, removing
  BGE's runtime dependency on Naowh Forever state and avoiding Naowh SavedVariables when it is absent.
- Made Auto Resize OFF bypass the fitting engine completely: fixed/native modes install no resize
  hooks, allocate no fit state, and perform zero automatic measurements or automatic font writes.
  Added regressions for dynamic text, dimensions, visibility, reapplication and the disabled hot path.
- Applied BGE's existing and unprotected visual updates immediately in combat. Only decoration that
  must attach to an actually protected frame is queued by operation for the existing combat-end
  event; no full BGE refresh is deferred. Stale pooled trinket/objective hosts are still retired.
- Removed the temporary allocation from every BGE icon-visibility update and added an offline combat
  benchmark covering 10,000 target/focus, trinket, and recycled-row update cycles.

## 2.2.0 - 2026-11-16

- Reduced idle and warm-path skinning overhead: button label fitting now allocates nothing material
  when reapplied and releases dead controls on Lua 5.1, closed custom popup pools no longer rescan
  unrelated menus, and Auctionator ignores unrelated addon-load events.
- Added performance regressions for all three paths and offline benchmarks for warm button label
  fitting and closed popup pools; no polling or recurring timer was added.
- Fixed GearQuest Forever's right-side page tabs so their eight-pixel overlap renders behind the
  main window while the exposed original buttons, states, tooltips and click handlers remain intact;
  navigation no longer causes any skin-owned positioning or repeated layering writes.
- Added scoped automatic label fitting for buttons styled by supported integrations: labels keep
  their intended font size when possible, shrink only as needed to a readable 9px minimum, and
  respond to real text, size and font changes without polling or changing button geometry.
- Completed a repository-wide skin consistency and lifecycle audit: popup menus no longer allocate
  the retired coloured top stripe, BugSack navigation refreshes no longer rewrite unchanged control
  geometry, and readable-text conversion now rejects unsafe colour channels before arithmetic.
- Added regressions for accent-free legacy and modern menus, one-time BugSack navigation layout and
  secret-safe readable text; corrected integration lifecycle and supported-skin documentation.
- Removed Additional Skinning's class/accent-coloured 2px top line from every managed window while
  retaining accent colours on text, selections and functional indicators.
- Fixed Hunter's Field Guide and GearQuest Forever portraits so their original art and hit targets
  sit fully inside the top-left corner.
- Fixed GearQuest's Play style and Track intro washes to cover the full EUI button interior, and
  kept its four original right-side page buttons stable across page navigation by leaving their
  combined layout and selected-state lifecycle under GearQuest's ownership.
- **New skins:** GearQuest Forever (log window, simulate dialog, menus, controls) and Hunter's Field
  Guide (journal, export window, panels, controls), each with its own toggle on the Skins page.
- **Button style per addon:** each addon's row on the Skins page has its own button style (Default,
  EllesmereUI windows or Game Menu) beside its toggle; **Default button style** (General) sets the
  rest. Switches at once.
- The default button style is now **EllesmereUI windows**; Game Menu is opt-in (as the default or
  per addon).
- Fixed: opening the Trade window raised an error (the EllesmereUI window border read a frame the
  game forbids reading).

## 2.1.0 - 2026-11-16

- **Button style** (Skins page): buttons in every skinned addon follow EllesmereUI's Game Menu
  buttons (your Popup Menu button colour and border) by default, or the window skins' dark grey
  button. Switches at once, no reload.
- In the Game Menu style the hover highlight stays inside the button's border, as on the Game
  Menu.

## 2.0.0 - 2026-11-15

- Initial release.
