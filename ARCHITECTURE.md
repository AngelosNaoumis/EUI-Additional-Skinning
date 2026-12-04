# Architecture

One addon folder, the repository's `EUIAdditionalSkinning/` (Lua paths below are relative to it), one private namespace (`local ADDON, ns = ...` in every
file). Globals: `EUIAdditionalSkinningDB`, the slash-command tables (`/eas`, `/easnf`) and the
FontObjects `Engine/Menus.lua` creates on first use. Nothing else.

## Layers

| Layer | Files | Owns |
| --- | --- | --- |
| Registry & Media | `Core/Catalog.lua`, `Core/Core.lua`, `Core/Media.lua` | Catalog, facade handoff, SharedMedia font registration, pending installers, shared events and `/eas` |
| EllesmereUI gateway | `Engine/EUI.lua` | `ns.EUI`: the only file that reads EllesmereUI (public calls, settings, guarded internals, tested versions) |
| Palette | `Engine/Palette.lua` | `ns.Palette`: live panel and accent, the shared shades every skin uses, brightness, contrast and text readability rules |
| Shared helpers | `Engine/Widgets.lua`, `Engine/Helpers.lua` | `H` (scan, hooks, fades, fonts, shells, building blocks), soft-skin proxy, button styles |
| Skin sessions | `Engine/Skin.lua` | Unified refresh queue, combat barrier, auto-controls & panel painting (`ns.Skin`) |
| Borders & Menus | `Engine/Borders.lua`, `Engine/Menus.lua` | Unified border inheritance (`db.borders` + per-skin overrides) and popup/dropdown menu skinning |
| Skins & Guides | `Skins/*.lua`, `Engine/FieldGuides.lua` | Source-verified frame mapping, target-specific layout and lifecycle hooks |
| Integrations | `Integrations/Attune/*`, `Integrations/GearQuest/*`, `Integrations/NaowhForever/*.lua` | Attune, GearQuest Forever kits & Naowh Forever theme/border bridges |
| Options and tools | `Core/Options.lua`, `Engine/Dev.lua` | The EUI options section; `/eas dump`, `/eas probe`, `/eas perf` (only in Debug Mode, `db.debug`) |

Load order is the TOC's: catalog, the EllesmereUI gateway and palette, core, helpers, shapes, menus, dev tools, the Naowh
integration, options, then the skins. A skin file only *defines* its factory.

## Lifecycle of a skin

```text
Skins/Foo.lua loads   -> ns.DefineSkin("Foo", factory)          (nothing else runs)
ADDON_LOADED / login  -> Register(): target enabled for this character?     -> EUI toggle "EUI Additional Skinning - Foo"
EUI hands S over      -> entry.skin = S -> ns.LoadSkin(entry)
LoadSkin              -> skinning on, row on, EUI toggle on, target enabled and loaded, not in combat
                      -> factory() -> ns.Skin / RegisterModule -> module
TryModules            -> module.available() true -> install(S, module), once
install               -> hooks + events; every later change arrives through them as coalesced passes
```

- **Target state** (`Core/Core.lua`): `ns.TargetEnabled` asks `C_AddOns.GetAddOnEnableState` with the
  player's GUID (a name can read as enabled for an addon disabled on this character) and caches
  per character; `ns.TargetLoaded` asks `IsAddOnLoaded`. A failing factory or install is reported
  once through the error handler and never retried.
- **Combat:** the dispatcher retries waiting factory loads and installers after combat. A live skin
  session coalesces redraw requests into a single pass and shares that barrier with immediate
  subtree redraws. Scoped visitors and window visitors use the same event delivery.
- **Switches:** `EUIAdditionalSkinningDB.disabled` (master) and `.skins[id] = false` (per row) gate
  `ns.IsEnabled`. Switching on applies at once; switching off needs a reload (hooks stay).

## Skin shapes

| Shape | Used by | What it gives |
| --- | --- | --- |
| `ns.Skin(id, spec)` | Auctionator, BugSack, What's Training?, Field Guides, new skins | Roots by mode, `before`/`visit`/`after` passes, optional `autoControls`/`softBorders`/`immediateShow`/`panels`/`hooks`, `C.Panel`, `C.MenuOwner`, coalesced pass per frame, combat deferral, `ace`, timing for `/eas perf` |
| `ns.RegisterModule(id, label, available, install)` | OneForAll, Forever Dungeon Journal, Attune, GearQuest | Lowest-level install-once hook for specialized adapters owning custom trees/dispatch |

Both entry points use `ns.StartSkinSession`. They keep separate root and visitor adapters so
a scoped skin can repaint an owned subtree immediately without changing ordinary window behavior.
Specialized factory and timer integrations own their drawing rules. Their generic subscriptions
use the shared dispatcher, and Naowh's player-specific unit event stays filtered by the client.

## Naowh Forever

Not a frame skin. Naowh Forever builds almost every frame from shared factories on its namespace
(`_G.NaowhForever`: `THEME`, `Border`, `Button`, `Color`, `UIFontPath`, `ApplyThemeColors`,
`Shared.ItemBar.NewButton`, `Shared.Parts.HudBackdrop`, `Shared.Parts.Panel`, `Shared.Parts.Tabs`;
`Parts.SetTabs` and `Parts.PaintTabs` are post-hooked), and its modules read them from the
namespace at call time. `Runtime.lua` repaints `THEME` in place, post-hooks `ApplyThemeColors` and
the backdrop class's `Paint`, and wraps the other factories (they must return their result) before
the modules load.

- **Load order:** activation requires the Naowh addon and the facade granted by EllesmereUI's
  skin callback. The host dispatches at `PLAYER_LOGIN` or later and honors its third-party master
  and per-addon settings. Any Naowh visuals created before activation can retain their original
  styling until the target rebuilds them.
- **What counts as a window:** Naowh Forever 1.7's `Parts.WindowEdge` identifies standard windows
  and supplies their mask. The bridge paints the native EllesmereUI shell under the existing
  controls and uses the native edge when the window-border switch is enabled. Legacy top-level
  frames with Naowh's black outline or shared backdrop can still get an
  EllesmereUI shell at 160x100 or larger. Frames built by
  `Parts.HudBackdrop` (alerts, restock, trackers, waypoint cards) or by `Parts.Panel` with a title
  (trackers, Bags Are Full, zone info) are HUD elements and never do,
  whatever their size: their background follows Naowh's own background mode.
- **Borders and clipping:** EllesmereUI draws a border on child frames at the frame's edge. A frame
  that clips its children (`SetClipsChildren`, e.g. the waypoint's Quest Objectives card) gets its
  border on a host beside it (same parent and rectangle, shown with it). HUD borders apply one
  frame after the factory, so the module's own setup (clipping, size, hidden state) is seen.
- **EllesmereUI Bags** (Skins page, `euiBags`): `Skins/EllesmereUIBags.lua` observes only the three
  bag/bank frames and adds the configured outer edge from `Engine/Borders.lua` independently of the Naowh skin.
- **Gate:** `NS.Live()` checks the addon master and Naowh row. The granted facade's
  `IsEnabled()` also gates the third-party skin. EllesmereUI Bags uses its own gate.
- **Borders:** `Engine/Borders.lua` provides independent Window (`mode`) and HUD (`hudMode`/`hud`) global defaults plus per-domain per-skin overrides (`skins[id]` for windows, `hudSkins[id]` for HUD elements) inside `EUIAdditionalSkinningDB.borders`, following **EllesmereUI Windows** by default (or independent **Manual** settings), decoupled from Action Bar 1.
  Naowh Forever routes window backdrops/shells through its `"window"` domain and HUD trackers, bars, and item buttons through its `"hud"` domain, calling shared clip/level helpers in `Engine/Borders.lua`.
- **Live colors:** the facade's `OnLooksChanged` refreshes Naowh's palette bindings and
  custom touches in the skin adapters. Naowh foregrounds and fills that have been recolored by
  their source addon retain that assignment. Native shells and bar fills repaint in the host.
- **Work after install:** show/hide/size hooks on the frames whose state really changes, one
  `UNIT_SPELLCAST_SUCCEEDED` for the player (GCD icons, only when the pool grows) and one-shot
  `C_Timer.After(0)` deferrals. No ticker, no `OnUpdate`, no scan of `UIParent`.

## OneForAll factories

OneForAll also wraps selected constructors and lazy panel factories to style their returned
frames while preserving every return value. It skips explicitly protected controls and defers
styling until after combat when a target window inherits protection.

## Settings

`EUIAdditionalSkinningDB`: `disabled`, `skins[id]`, `borders` (global Window `mode` = `"blizzWin"`/`"manual"`/`"off"`, independent global HUD `hudMode`/`hud`, per-skin Window overrides `skins[id]`, and per-skin HUD overrides `hudSkins[id]`),
`naowh` (the Naowh appearance/component keys, validated by `Integrations/NaowhForever/Config.lua`), `euiBags`,
`debug` (Debug Mode), `buttonStyle` (`"gamemenu"`; unset = EllesmereUI windows), `buttonStyles[id]`
(per skin; unset = the default), `skinSettings[id]` (declarative values) and `dumps` (dev tools).
There are no migrations: a saved value is read as it is, a missing one gets its default, and keys
earlier versions used are neither read nor removed.

`Core/Settings.lua` owns the declarative registry and compact saved values, plus the manual border rows
(`ns.ManualBorderRows`) that the Skins page cogs and Naowh Forever's popup share, each with its own labels
and lock style. `Engine/Borders.lua` resolves a manual config into a drawn style (`ns.ResolveManualBorderStyle`)
for both. `Core/Options.lua` renders toggles,
the **Default Window Border** and **Default HUD Border** cogs, plus EllesmereUI's native `BuildInlineCog` on every catalog row; the lazy shared cog popup
is populated from button metadata, catalog `windowBorder`/`hudBorder` flags, optional features and `ns.RegisterSkinSettings`. Disabled or
absent targets remain configurable. Naowh registers its appearance, component, and strength controls into the same
popup alongside the unified **Window Border** and **HUD Border** sections.


## Button style

Core wraps the facade EllesmereUI hands each skin (`ns.StyledFacade`, `Engine/Widgets.lua`): after
`S.Button` styles a button, the Game Menu style (opt-in; the default is the window style) adds an inset 2px inside it with the
Popup Menu button colour (EllesmereUI's `popupMenuButtonBackgroundColor` setting) and EllesmereUI's
configured `popupMenuButton` border, and hides the window fill, border and the window engine's
dark button edge frame (`btnBorder`, hidden, its alpha untouched); the window style shows them
again. Field Guide buttons hide their own 1px black lines in the Game Menu style too. The style is the skin's own (`buttonStyles[id]`, the facade knows its skin) or the
default (`buttonStyle`). Per button the applied style is remembered, so passes repeat nothing; a
changed setting repaints only the owning skin's styled buttons. The inset is in `ns.OwnFrames`.

Buttons keep their own fonts and sizes: the facade changes no label font, size or wrapping.

Optional automatic resizing is off by default and its active state is snapshotted at load. A saved
toggle therefore cannot partially activate before the requested reload. When active it ignores the
fixed selection, starts at the original addon size, shrinks only overflowing single-line text toward
the configured minimum (8 by default), and never enlarges. Weak per-object state and targeted text,
size and font hooks make unchanged calls a no-op; protected updates skipped in combat use Core's
existing combat-end event. When automatic resizing is inactive, fixed/native application never
enters the fit engine: it installs no fit hooks, creates no fit state, and performs no text
measurement. There is no global Blizzard-button hook, scan, timer or `OnUpdate`.

`Engine/Borders.lua` owns the unified configured-border service used by HFG, AFG, BGE, DBM, EllesmereUIBags, and per-skin **Manual** overrides:
**EllesmereUI Windows** (`blizzWin`) default or **Manual** config (`db.borders` + `db.borders.hud` + `db.borders.skins[id]`), weak owner/style cache, clip-host management, colour overrides,
and horizontal/vertical dividers. Reading the default style never creates or depends on Naowh SavedVariables.

## Menus

`Engine/Menus.lua` styles legacy/custom dropdowns only while their owner was bound by an enabled skin
(`ns.BindPopupOwner`), restores them when reused, and skips backdrop overriding on modern Blizzard compositor
menus whenever EllesmereUI's native popup/menu reskinning (`reskinPopupsMenus`) is active. Its global hooks (`ToggleDropDownMenu`, `UIDropDownMenu_AddButton`, the
LibUIDropDownMenu copies) install on the first bind and return at once unless a bound menu is
shown or one of ours needs restoring.

## Dependencies

- Required: `EllesmereUI` (public skin API, plugin API, widgets, popups, border style).
- Optional, loaded first when present: `EllesmereUIBlizzardSkin` (dispatches the skin facade; without
  it no frame skin activates, the separate EllesmereUI Bags overlay and SharedMedia fonts can still work), `EllesmereUIActionBars` (border style),
  `EllesmereUIBags` (optional bag and bank outer edges), and `SharedMedia_SyntaxErrorUI` (`Core/Media.lua` skips registering its owned `|cFF8C1616SEUI|r |cFFFFFF00Outfit Semibold|r` font when loaded; `LibSharedMedia-3.0` receives the remaining bundled `.ttf` fonts from `Media/Fonts/`).
- Never: the target addons or NaowhForever.

## Extension points

- A skin: catalog entry + `Skins/<Addon>.lua` (`python scripts/new_skin.py`).
- A helper: `Engine/Helpers.lua` (`ns.AddSkinHelpers`), documented by its comment (`api_index.py`).
- Per-skin options: `ns.RegisterSkinSettings(id, sections, options)`; prefer the three-dot popup to
  a separate page.
- A slash subcommand: `ns.SlashCommands[name] = function(argument, Print)`.
- A non-frame integration: its own folder under `Integrations/`, a catalog entry with
  `integration = true`, `entry.onSkin` / `entry.active`, gated like `NS.Live()`.
