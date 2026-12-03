# Architecture

One addon folder, the repository's `EUIAdditionalSkinning/` (Lua paths below are relative to it), one private namespace (`local ADDON, ns = ...` in every
file). Globals: `EUIAdditionalSkinningDB`, the slash-command tables (`/eas`, `/easnf`) and the
FontObjects `Menus.lua` creates on first use. Nothing else.

## Layers

| Layer | Files | Owns |
| --- | --- | --- |
| Registry | `Catalog.lua`, `Core.lua` | Catalog, facade handoff, pending installers, shared event delivery and `/eas` |
| Shared helpers | `Widgets.lua`, `Helpers.lua` | `H` (scan, hooks, fades, fonts, shells, building blocks), soft-skin proxy |
| Skin sessions | `Skin.lua`, `Scoped.lua` | One refresh queue and combat barrier for both window and scope adapters |
| Menus | `Menus.lua` | Dropdown and popup menus bound by a skin |
| Skins | `Skins/*.lua`, `FieldGuides.lua` | Source-verified frame mapping, target-specific layout and lifecycle hooks |
| Naowh Forever | `Integrations/NaowhForever/*.lua` | Naowh Forever's theme, fonts, borders; optional EllesmereUI Bags outer edges |
| Options and tools | `Options.lua`, `Dev.lua` | The EUI options section; `/eas dump`, `/eas probe`, `/eas perf` (only in Debug Mode, `db.debug`) |

Load order is the TOC's: catalog, core, helpers, shapes, menus, dev tools, the Naowh
integration, options, then the skins. A skin file only *defines* its factory.

## Lifecycle of a skin

```text
Skins/Foo.lua loads   -> ns.DefineSkin("Foo", factory)          (nothing else runs)
ADDON_LOADED / login  -> Register(): target enabled for this character?     -> EUI toggle "EUI Additional Skinning - Foo"
EUI hands S over      -> entry.skin = S -> ns.LoadSkin(entry)
LoadSkin              -> skinning on, row on, EUI toggle on, target enabled and loaded, not in combat
                      -> factory() -> ns.Skin / RegisterScopedSkin / RegisterModule -> module
TryModules            -> module.available() true -> install(S, module), once
install               -> hooks + events; every later change arrives through them as coalesced passes
```

- **Target state** (`Core.lua`): `ns.TargetEnabled` asks `C_AddOns.GetAddOnEnableState` with the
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
| `ns.Skin(id, spec)` | Auctionator, new skins | Roots by mode, `before`/`visit`/`after` passes, one coalesced pass per frame, combat deferral, visible-only rewalks, `build(C)` for big skins, `ace`, timing for `/eas perf` |
| `ns.RegisterScopedSkin(id, label, config)` | Attune, BugSack, What's Training? | Roots per pass, `hooks`, `visit`, panel painting, `C.RefreshControlsNow` for subtree repaints, `immediateShow` |
| `ns.RegisterModule(id, label, available, install)` | OneForAll, Forever Dungeon Journal | Nothing beyond install-once; the skin owns its own scheduling |

Both entry points use `ns.StartSkinSession`. They keep separate root and visitor adapters so
a scoped skin can repaint an owned subtree immediately without changing ordinary window behavior.
Specialized factory and timer integrations own their drawing rules. Their generic subscriptions
use the shared dispatcher, and Naowh's player-specific unit event stays filtered by the client.

## Naowh Forever

Not a frame skin. Naowh Forever builds almost every frame from shared factories on its namespace
(`_G.NaowhForever`: `THEME`, `Border`, `Button`, `Color`, `UIFontPath`, `ApplyThemeColors`,
`Shared.ItemBar.NewButton`, `Shared.Parts.HudBackdrop`), and its modules read them from the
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
  `Parts.HudBackdrop` (alerts, restock, trackers, waypoint cards) are HUD elements and never do,
  whatever their size: their background follows Naowh's own background mode.
- **Borders and clipping:** EllesmereUI draws a border on child frames at the frame's edge. A frame
  that clips its children (`SetClipsChildren`, e.g. the waypoint's Quest Objectives card) gets its
  border on a host beside it (same parent and rectangle, shown with it). HUD borders apply one
  frame after the factory, so the module's own setup (clipping, size, hidden state) is seen.
- **EllesmereUI Bags** (Skins page, `euiBags`): `WindowBorders.lua` observes only the three
  bag/bank frames and adds the configured outer edge after their own chrome is in place. The
  addon master switch and this bag toggle gate it independently of the Naowh skin.
- **Gate:** `NS.Live()` checks the addon master and Naowh row. The granted facade's
  `IsEnabled()` also gates the third-party skin. EllesmereUI Bags uses its own gate.
- **Borders** copy the EllesmereUI main action bar's border (`EllesmereUI.ApplyBorderStyle`), read
  after login and cached between edits. A guarded post-hook on `ApplyBordersForBar` refreshes
  existing copied edges and dividers outside combat. With copying off, the manual border
  (`naowh.manual`) uses the same renderer. Show Behind puts the border at the element's level.
  Reading the copied style uses EllesmereUI's action-bar profile and thickness resolver.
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

`EUIAdditionalSkinningDB`: `disabled`, `skins[id]`, `naowh` (the Naowh keys and the `manual`
border table, validated by `Integrations/NaowhForever/Config.lua`), `euiBags`,
`debug` (Debug Mode), `buttonStyle` (`"gamemenu"`; unset = EllesmereUI windows), `buttonStyles[id]`
(per skin; unset = the default), `defaultButtonFontSize` (unset = 8),
`disableButtonTextWrapping` (unset = false), `skinSettings[id]` (declarative values, including
per-skin font size, wrapping selection and auto-resize preference),
and `dumps` (dev tools). Existing `buttonStyles`, `skinFeatures` and `naowh` keys remain in their
original locations for SavedVariables compatibility.

`Settings.lua` owns the declarative registry and compact saved values. `Options.lua` renders one
toggle plus EllesmereUI's native `BuildInlineCog` on every catalog row; the lazy shared cog popup
is populated from button metadata, optional features and `ns.RegisterSkinSettings`. Disabled or
absent targets remain configurable. Naowh registers all of its former page sections into the same
popup, including copied/manual borders, and no longer creates a second options page.


## Button style

Core wraps the facade EllesmereUI hands each skin (`ns.StyledFacade`, `Widgets.lua`): after
`S.Button` styles a button, the Game Menu style (opt-in; the default is the window style) adds an inset 2px inside it with the
Popup Menu button colour (`EllesmereUIDB.popupMenuButtonBackgroundColor`) and EllesmereUI's
configured `popupMenuButton` border, and hides the window fill and border; the window style shows
them again. The style is the skin's own (`buttonStyles[id]`, the facade knows its skin) or the
default (`buttonStyle`). Per button the applied style is remembered, so passes repeat nothing; a
changed setting repaints only the owning skin's styled buttons. The inset is in `ns.OwnFrames`.

The same facade applies typography only to catalog entries with `typography = true`. Their absent
per-skin value means **Default** and inherits `defaultButtonFontSize`; `"addon"` restores native
font properties and then relinquishes control so later addon font changes remain untouched; a number from 4-32
is an explicit fixed override. Existing numeric 8 values remain explicit rather than being
silently converted. Naowh Forever and buttonless skins have no typography capability.

The global wrapping opt-out is off by default. A typography-capable skin may inherit it or choose
Enabled/Disabled explicitly. Fixed/native mode only compares and restores the captured
`WordWrap`/`MaxLines` values; it does not enter the fitting engine. Active automatic fitting uses
the same captured layout and respects the selection. Controls marked for intentional multiline
text, or captured with more than one maximum line, are always preserved.

Optional automatic resizing is off by default and its active state is snapshotted at load. A saved
toggle therefore cannot partially activate before the requested reload. When active it ignores the
fixed selection, starts at the original addon size, shrinks only overflowing single-line text toward
the configured minimum (8 by default), and never enlarges. Weak per-object state and targeted text,
size and font hooks make unchanged calls a no-op; protected updates skipped in combat use Core's
existing combat-end event. When automatic resizing is inactive, fixed/native application never
enters the fit engine: it installs no fit hooks, creates no fit state, and performs no text
measurement. There is no global Blizzard-button hook, scan, timer or `OnUpdate`.

`Borders.lua` owns the target-independent configured-border lifecycle used by HFG, BGE and DBM: one
weak owner/style cache, in-place configured-style updates, colour overrides, and horizontal/vertical dividers. The Naowh runtime supplies the
resolved action-bar/manual style but neither Naowh Forever's installation, enable state nor runtime
initialization gates the shared service. Reading the default style for another integration does not
create Naowh SavedVariables.

## Menus

`Menus.lua` styles a dropdown only while its owner was bound by an enabled skin
(`ns.BindPopupOwner`), restores it when reused by anyone else, and paints synchronously so a menu
never shows unskinned. Its global hooks (`ToggleDropDownMenu`, `UIDropDownMenu_AddButton`, the
LibUIDropDownMenu copies) install on the first bind and return at once unless a bound menu is
shown or one of ours needs restoring.

## Dependencies

- Required: `EllesmereUI` (public skin API, plugin API, widgets, popups, border style).
- Optional, loaded first when present: `EllesmereUIBlizzardSkin` (dispatches the skin facade; without
  it no frame skin activates, the separate EllesmereUI Bags overlay can still work), `EllesmereUIActionBars` (border style),
  `EllesmereUIBags` (optional bag and bank outer edges).
- Never: the target addons or NaowhForever.

## Extension points

- A skin: catalog entry + `Skins/<Addon>.lua` (`python scripts/new_skin.py`).
- A helper: `Helpers.lua` (`ns.AddSkinHelpers`), documented by its comment (`api_index.py`).
- Per-skin options: `ns.RegisterSkinSettings(id, sections, options)`; prefer the three-dot popup to
  a separate page.
- A slash subcommand: `ns.SlashCommands[name] = function(argument, Print)`.
- A non-frame integration: its own folder under `Integrations/`, a catalog entry with
  `integration = true`, `entry.onSkin` / `entry.active`, gated like `NS.Live()`.
