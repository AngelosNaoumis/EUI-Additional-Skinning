# Architecture

One addon folder, the repository's `EUIAdditionalSkinning/` (Lua paths below are relative to it), one private namespace (`local ADDON, ns = ...` in every
file). Globals: `EUIAdditionalSkinningDB`, the slash-command tables (`/eas`, `/easnf`) and the
FontObjects `Engine/Menus.lua` creates on first use. Nothing else.

## Layers

| Layer | Files | Owns |
| --- | --- | --- |
| Registry & Media | `Core/Catalog.lua`, `Core/Core.lua`, `Core/Media.lua` | Catalog, facade handoff, SharedMedia font registration, pending installers, shared events and `/eas` |
| EllesmereUI gateway | `Engine/EUI.lua` | `ns.EUI`: the only file that reads EllesmereUI (public calls, settings, guarded internals, tested versions) |
| Palette | `Engine/Palette.lua` | `ns.Palette`: live panel and accent, the shared shades every skin uses, the named fixed greys (`GREYS`), brightness, contrast and text readability rules |
| Shared helpers | `Engine/FrameWalk.lua`, `Engine/Art.lua`, `Engine/Controls.lua` | `H`, by purpose: the frame walk (shared frame reads, safe calls, hooks, the queue, `Once`, `Scan`); art (fades, fonts, shells, icons, portraits, backdrops, floating panels); controls (tabs, actions, sliders, scroll bars, Ace, grips), the soft-skin proxy and button styles |
| Skin sessions | `Engine/Skin.lua` | One session per skin: coalesced pass queue, combat hold, `C.Defer`, looks repaints, pass timing; `ns.Skin` (window walks, auto-controls, panels) and `ns.SkinModule` (hook-driven skins) |
| Borders & Menus | `Engine/Borders.lua`, `Engine/Menus.lua` | Unified border inheritance (`db.borders` + per-skin overrides) and popup/dropdown menu skinning |
| Skins & Guides | `Skins/*.lua`, `Engine/FieldGuides.lua` | Source-verified frame mapping, target-specific layout and lifecycle hooks |
| Integrations | `Integrations/Attune/*`, `Integrations/GearQuest/*`, `Integrations/NaowhForever/*.lua` | Attune, GearQuest Forever kits & Naowh Forever theme/border bridges |
| Damage meter card | `Integrations/DamageMeter/*.lua` | `ns.Meter`: a card of our own with your side of the fight, its threat rows, Unlock Mode, other addons' frames hidden with a meter (Attached Elements), and EllesmereUI's damage meters hidden through their own toggle ([docs/DamageMeter.md](docs/DamageMeter.md)) |
| Options and tools | `Core/Options.lua`, `Engine/Dev.lua` | The EUI options section; `/eas dump`, `/eas probe`, `/eas perf` (only in Debug Mode, `db.debug`; `/eas attached` lives with the Damage Meter Card in `Integrations/DamageMeter/Attached.lua`) |

Load order is the TOC's: catalog, the EllesmereUI gateway and palette, core, helpers, shapes, menus, dev tools, the Naowh
integration, options, then the skins, then the damage meter card. A skin file only *defines* its factory;
the card builds only when it is switched on.

## Lifecycle of a skin

```text
Skins/Foo.lua loads   -> ns.DefineSkin("Foo", factory)          (nothing else runs)
ADDON_LOADED / login  -> Register(): target enabled for this character?     -> EUI toggle "EUI Additional Skinning - Foo"
EUI hands S over      -> entry.skin = S -> ns.LoadSkin(entry)
LoadSkin              -> skinning on, row on, EUI toggle on, target enabled and loaded, not in combat
                      -> factory() -> ns.Skin / ns.SkinModule -> module
TryModules            -> module.available() true -> session starts, once: setup / install, first pass
session               -> hooks + events; every later change arrives through them as coalesced passes
```

- **Target state** (`Core/Core.lua`): `ns.TargetEnabled` asks `C_AddOns.GetAddOnEnableState` with the
  player's GUID (a name can read as enabled for an addon disabled on this character) and caches
  per character; `ns.TargetLoaded` asks `IsAddOnLoaded`. A failing factory or install is reported
  once through the error handler and never retried.
- **Combat:** the dispatcher retries waiting factory loads and installers after combat. Every skin
  then runs on one session (`ns.StartSkinSession`): redraw requests coalesce into one pass per
  frame, a pass asked for in combat waits and runs once after it, and `C.Defer(key, fn)` holds
  other protected work (the latest `fn` per key) until combat ends. A skin that only touches
  unprotected frames sets `runInCombat` and keeps painting in combat. Skins keep no combat
  listeners of their own.
- **Looks:** when EllesmereUI's panel or accent changes, the session runs the skin's `looks(C)` if
  it has one (a cheap repaint), otherwise a full pass.
- **Switches:** `EUIAdditionalSkinningDB.disabled` (master) and `.skins[id] = false` (per row) gate
  `ns.IsEnabled`. Switching on applies at once; switching off needs a reload (hooks stay).

## Skin shapes

| Shape | Used by | What it gives |
| --- | --- | --- |
| `ns.Skin(id, spec)` | Auctionator, BugSack, What's Training?, Field Guides, new skins | Roots by mode, `before`/`visit`/`after` passes, optional `autoControls`/`softBorders`/`immediateShow`/`hooks`, `C.Panel`, `C.MenuOwner`, coalesced pass per frame, combat deferral, `ace`, timing for `/eas perf`. Its facade records the child frames an EllesmereUI primitive creates on a frame (first call per frame) in `ns.Decorations`; the walk skips them while they stay on that frame, and paints a backdrop as a panel only when `ns.HasBackdropFill` finds a real fill |
| `ns.SkinModule(id, spec)` | Attune, Deadly Boss Mods, Whisper Messenger, BattlegroundEnemiesFixed, GearQuest Forever, Forever Dungeon Journal, OneForAll, Zygor Guides Viewer | Hook-driven skins that own their own frame trees: `install(C)` once, `refresh(C)` as the coalesced pass, optional `events`, `runInCombat`, `looks(C)`, `style(S, module)` (wrap the facade first) |

Both entry points use `ns.StartSkinSession` (on `ns.RegisterModule`), so every skin gets the same
queue, combat hold, `C.Defer`, looks handling and `/eas perf` timing. `ns.Skin` keeps its root and
visitor adapters so a scoped skin can repaint an owned subtree immediately without changing
ordinary window behavior. No skin calls `ns.RegisterModule` directly.
A skin that also dresses its target's other windows keeps them in `Integrations/<Addon>/Windows.lua`
(Deadly Boss Mods, Zygor Guides Viewer), loaded before the skin and run on its session. An
`ns.SkinModule` that walks windows passes `style = ns.TrackDecorations`, as `ns.Skin` does itself.
Specialized factory and timer integrations own their drawing rules. Their generic subscriptions
use the shared dispatcher, and Naowh's player-specific unit event stays filtered by the client.

## Naowh Forever

Not a frame skin. Naowh Forever builds almost every frame from shared factories on its namespace
(`_G.NaowhForever`: `THEME`, `Border`, `Button`, `Color`, `ThemeTint`, `UIFontPath`, `ApplyThemeColors`,
`Shared.ItemBar.NewButton`, `Shared.Parts.HudBackdrop`, `Shared.Parts.Panel`, `Shared.Parts.Tabs`;
`Parts.SetTabs` and `Parts.PaintTabs` are post-hooked), and its modules read them from the
namespace at call time. `Runtime.lua` repaints `THEME` in place, post-hooks `ApplyThemeColors` and
the backdrop class's `Paint`, and wraps the other factories (they must return their result) before
the modules load.

- **Load order:** activation requires the Naowh addon and the facade granted by EllesmereUI's
  skin callback. The host dispatches at `PLAYER_LOGIN` or later and honors its third-party master
  and per-addon settings. Any Naowh visuals created before activation can retain their original
  styling until the target rebuilds them.
- **What counts as a window:** Naowh Forever's `Parts.WindowEdge` (1.7 and later) identifies standard windows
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
- **EllesmereUI Bags** (Skins page, `euiBags`): `Skins/EllesmereUIBags.lua` observes only its five
  bag, reagent bag, bank, bags-window and keyring frames and adds the configured outer edge from `Engine/Borders.lua` independently of the Naowh skin.
  It is the one exception to the skin session: not in the catalog (a full options row would offer
  settings it doesn't use), its listeners are registered at file load and return at once while it is
  off or EllesmereUI Bags is absent, and combat work waits in `ns.AfterCombat` (used by nothing else).
- **Pet XP bar:** `PetXP.lua` post-hooks `XPBarLook.Pet` (exported by `NaowhForever_QoL`) once it
  loads, fades Naowh's pet line on the live `NaowhForeverXPBar` and draws its own bar below it
  (in `ns.OwnFrames`). Behind `NS.Live()` and its own `petBar` setting. The pet's level
  (`petBarLevel`) is read again on `UNIT_LEVEL`.
- **Layout corrections:** `Layout.lua` post-hooks the Training Planner's `BeastsView.Draw` and the
  Dungeon Journal's `Home.Build` and re-anchors text on the rows and cards they made, once each.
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

One exception goes further than a factory wrap: the gear planner's `paintSlots` is replaced by a
wrapper (`GearQuality` in `Skins/OneForAll.lua`). OneForAll's quality lookup sometimes returns nil
for worn gear, which drops the slot's rarity border. Before calling the original paint with the
same arguments (and returning its results), the wrapper writes back into `b.q` only a quality
OneForAll gave earlier for the same item ID; a gear change clears it. It does nothing while the
skin is off or in combat. `oneforall_spec.lua` reproduces the nil quality and checks the cost.

## Settings

`EUIAdditionalSkinningDB`: `disabled`, `skins[id]`, `borders` (global Window `mode` = `"blizzWin"`/`"manual"`/`"off"`, independent global HUD `hudMode`/`hud`, per-skin Window overrides `skins[id]`, and per-skin HUD overrides `hudSkins[id]`),
`naowh` (the Naowh appearance/component keys, validated by `Integrations/NaowhForever/Config.lua`), `euiBags`,
`meter` (the damage meter card: `on`, its options, `pos` and `record`; only values that differ from the defaults),
`debug` (Debug Mode), `buttonStyle` (`"gamemenu"`; unset = EllesmereUI windows), `buttonStyles[id]`
(per skin; unset = the default), `skinSettings[id]` (declarative values) and `dumps` (dev tools).
There are no migrations: a saved value is read as it is, a missing one gets its default, and keys
earlier versions used are neither read nor removed.

`Core/Settings.lua` owns the declarative registry and compact saved values, plus the manual border rows
(`ns.ManualBorderRows`) that the Skins page cogs and Naowh Forever's popup share, each with its own labels
and lock style. `Engine/Borders.lua` turns a manual config into a drawn style for both. `Core/Options.lua` renders toggles,
the **Default Window Border** and **Default HUD Border** cogs, plus EllesmereUI's native `BuildInlineCog` on every catalog row; the lazy shared cog popup
is populated from button metadata, catalog `windowBorder`/`hudBorder` flags, optional features and `ns.RegisterSkinSettings`. Disabled or
absent targets remain configurable. Naowh registers its appearance, component, and strength controls into the same
popup alongside the unified **Window Border** and **HUD Border** sections.


## Button style

Core wraps the facade EllesmereUI hands each skin (`ns.StyledFacade`, `Engine/Controls.lua`): after
`S.Button` styles a button, the Game Menu style (the default; EllesmereUI windows is the other) adds an inset 2px inside it with the
Popup Menu button colour (EllesmereUI's `popupMenuButtonBackgroundColor` setting) and EllesmereUI's
configured `popupMenuButton` border, and hides the window fill, border and the window engine's
dark button edge frame (`btnBorder`, hidden, its alpha untouched); the window style shows them
again. Field Guide buttons hide their own 1px black lines in the Game Menu style too. The style is the skin's own (`buttonStyles[id]`, the facade knows its skin), else the skin's
catalog default (`buttonStyle = "window"` for OneForAll and Naowh Forever), else the main page's
default (`buttonStyle`: unset is Game Menu, `"window"` is EllesmereUI windows). A stored
`"default"` makes a skin with a catalog default follow the main page. Naowh Forever's buttons get
the style through the same facade (its `ns.Button` wrapper calls `S.Button`). Per button the applied style is remembered, so passes repeat nothing; a
changed setting repaints only the owning skin's styled buttons. The inset is in `ns.OwnFrames`.

Buttons keep their own fonts and sizes: the facade changes no label font, size or wrapping.

Labels get a readable colour for the button's fill and state (`Palette.ButtonText`), drawn by an
overlay label above EllesmereUI's button layers. They repaint from the label's own text, colour and
font hooks, the button's text and font-object hooks, and `OnEnable`/`OnDisable`/`OnShow`. Hover
repaints only on a button with a highlight font (the engine swaps that font without a Lua call).
Every overlay write is compared first, so an unchanged repaint writes nothing.

Optional automatic resizing is off by default and its active state is snapshotted at load. A saved
toggle therefore cannot partially activate before the requested reload. When active it ignores the
fixed selection, starts at the original addon size, shrinks only overflowing single-line text toward
the configured minimum (8 by default), and never enlarges. Weak per-object state and targeted text,
size and font hooks make unchanged calls a no-op; protected updates skipped in combat use Core's
existing combat-end event. When automatic resizing is inactive, fixed/native application never
enters the fit engine: it installs no fit hooks, creates no fit state, and performs no text
measurement. There is no global Blizzard-button hook, scan, timer or `OnUpdate`.

`Engine/Borders.lua` owns the unified configured-border service used by the Field Guides, Attune's next window, BGE, DBM, FDJ, GearQuest, OneForAll, Zygor, EllesmereUIBags, the Damage Meter Card, Naowh Forever, and per-skin **Manual** overrides:
**EllesmereUI Windows** (`blizzWin`) default or **Manual** config (`db.borders` + `db.borders.hud` + `db.borders.skins[id]`), weak owner/style cache, clip-host management, colour overrides,
and horizontal/vertical dividers. Reading the default style never creates or depends on Naowh SavedVariables.

## Menus

`Engine/Menus.lua` styles the legacy dropdown lists (`DropDownList1` and its submenus) only while their
owner was bound by an enabled skin (`ns.BindPopupOwner`) and restores them when reused. Modern Blizzard
menus are left to EllesmereUI. Its global hooks (`ToggleDropDownMenu`, `UIDropDownMenu_AddButton`)
install on the first bind and return at once unless a bound menu is
shown or one of ours needs restoring.

## Dependencies

- Required: `EllesmereUI` (public skin API, plugin API, widgets, popups, border style).
- Optional, loaded first when present: `EllesmereUIBlizzardSkin` (dispatches the skin facade; without
  it no frame skin activates, the separate EllesmereUI Bags overlay and SharedMedia fonts can still work),
  `EllesmereUIBags` (optional bag and bank outer edges), and `SharedMedia_SyntaxErrorUI` (`Core/Media.lua` skips registering its owned `|cFF8C1616SEUI|r |cFFFFFF00Outfit Semibold|r` font when loaded; `LibSharedMedia-3.0` receives the remaining bundled `.ttf` fonts from `Media/Fonts/`).
- Never: the target addons or NaowhForever.

## Extension points

- A skin: catalog entry + `Skins/<Addon>.lua` (`python scripts/new_skin.py`).
- A helper: `Engine/Art.lua` (`ns.AddArtHelpers`) or `Engine/Controls.lua` (`ns.AddControlHelpers`);
  walk and hook primitives go in `Engine/FrameWalk.lua`. Document it by its comment (`api_index.py`).
- Per-skin options: `ns.RegisterSkinSettings(id, sections, options)`; prefer the three-dot popup to
  a separate page.
- A feature of our own (not a skin): its own folder under `Integrations/`, its own switch in `db`, a row
  (and cog) in its own section of `Core/Options.lua`, no frames or events while off. The damage meter card is the example.
- A slash subcommand: `ns.SlashCommands[name] = function(argument, Print)`.
- A non-frame integration: its own folder under `Integrations/`, a catalog entry with
  `integration = true`, `entry.onSkin` / `entry.active`, gated like `NS.Live()`.
