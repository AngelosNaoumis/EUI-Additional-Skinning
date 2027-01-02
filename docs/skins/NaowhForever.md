# Naowh Forever

With **Use EllesmereUI Window Shells** enabled, Naowh windows use EllesmereUI's native
backdrop and follow the selected third-party window style. Standard windows keep Naowh's
corner mask and opacity. With **Window Borders** enabled, they also use the native
EllesmereUI window edge when available.

The standard EllesmereUI backdrop uses a muted gray-brown tint. Main settings, module
settings and standard window headers have black title strips sized to their controls.
The Market, Junk List, Shopping List, Instance Tracker and Training Planner also have black footer strips.
The Modern backdrop still follows the color selected in EllesmereUI.

`Integrations/NaowhForever/` | tests: `naowh_spec`, `naowh_petxp_spec`, `naowh_layout_spec`

## Window coverage

| Surface | Skin behavior | Source path checked |
| --- | --- | --- |
| The Market and its auction-house dock | Native navigation tabs, search fields and category dropdowns. Result panes use the same light wash as the EllesmereUI Friends panes. The main window keeps its Naowh layout and gains the native edge. | `Market/UI/Window.lua`, `UI/Dock.lua`, `UI/Tabs.lua`, `View/Browse.lua`, `View/Finder.lua` |
| Professions and recipe view | The replacement `NaowhForeverProfessions` gets EllesmereUI's window shell, a 36px title strip sized for Naowh's header, search and buttons. Recipe category fills and selections follow the host panel and accent colors live. Crafting buttons and quantity fields use the native control styles. Book cards use a light pane wash and skill bars use the host fill. Docked Blizzard buttons still belong to Naowh and Blizzard. | `Professions/UI/Window.lua`, `UI/Book.lua`, `UI/Takeover.lua` |
| Junk List, Shopping List, Instance Tracker and Training Planner | Share the native edge and close glyph. Shared search boxes and navigation tabs use native styling. Shopping and Junk List cards and Training Planner cards use the shared subdued pane wash. Junk and Shopping List actions, and Training Planner Skip/Restore, use the native button face. | `Shared/UI/Window.lua`, `Shared/UI/Tabs.lua`, the modules' window builders |
| Home, PvP, Threat Meter and other settings windows | Native window backdrop, edge and close glyph. Home Open and Reload UI use the native button face, including the pending-reload accent. Naowh owns their tabs, switches and layout. | `Core/Options/Window.lua` |
| HUD, aura buttons and toasts | Continue through their specific border and safety paths. They are outside the window control hooks. | `Runtime.lua`, `Auras.lua` |

## Scope

Naowh Forever's flat "Naowh" look in EllesmereUI's palette, accent and font; EllesmereUI window
shells on Naowh windows; the global **EllesmereUI Windows** border (or a per-skin manual border)
on item buttons, HUD elements, trackers, PvP and raid aura icons, GCD icons, the focus cast bar
(one hull with a divider) and the top bar's groups; dark item plates. The optional EllesmereUI Bags outer edges use this popup's border style and have their own switch
on the Skins page. They work without Naowh Forever (ARCHITECTURE.md). Naowh's metal "Forever" look is left
alone (a chat line says so). No border on on-screen alerts or the minimap layer readout.

Reference sources checked on Forever with Naowh Forever 1.8.0 and EllesmereUI 10.0.7. The wrapped
factories and the pet XP bar fields were checked again, unchanged, against the 2.0.1 source
(EllesmereUI 10.1.3); its new Raid Reminders frames are not checked in game yet. Against 2.9.0
(EllesmereUI 10.2.3) every factory, frame and pet XP bar field the skin uses still exists, and the
settings window was checked in a WoW UI simulator, not in the game.

## Frame map

| Part | How it is reached |
| --- | --- |
| Palette | `GetPanelColor` and `GetAccentColor` supply the palette. `OnLooksChanged` refreshes existing palette-bound labels, fills and item plates. |
| Font | `ns.UIFontPath` uses `GetFont` and falls back to Naowh's own font. |
| Buttons | `ns.Button` wrapped: brighter resting edge |
| Text colours | `ns.Color` wrapped: string tokens resolve to the live theme table |
| Settings window, Home rows and cards | `ns.ThemeTint` wrapped: Naowh 2.9.0 asks it for these fills with its own blue as the fallback; the live theme colour is returned. After a colour change in the session, Home rows follow when the page is next drawn and the fade on the Quick access cards after `/reload` |
| Outlines, windows | `ns.Border` wrapped: remembers outlines, watches top-level windows |
| Window backdrops | the shared backdrop class's `Paint`, post-hooked |
| Item buttons | `Shared.ItemBar.NewButton` wrapped: plate and border |
| HUD elements | `Shared.Parts.HudBackdrop` wrapped (border in every background mode) and `Shared.Parts.Panel` wrapped for non-empty titled HUD panels |
| Segmented tab switch | `Shared.Parts.Tabs`, `SetTabs`, `PaintTabs` post-hooked outside Naowh windows for one outer `"window"` border and seam divider |
| Aura icons | `PvP.Icon.New`, `RaidDebuffs.Icon.New` post-hooked after `NaowhForever_Combat` loads (`Auras.lua`) |
| Focus cast bar, top bar, GCD tracker | `NaowhForeverFocusCastBar`, `NaowhForeverTopBar`, `NaowhForeverGcdTracker` |
| EllesmereUI Bags | `EUI_MainBagFrame`, `EUI_ReagentBagFrame`, `EUI_BankFrame` |
| Pet XP bar | `XPBarLook.Pet(bar, width, share)` post-hooked after `NaowhForever_QoL` loads; only the live `NaowhForeverXPBar`, never the settings preview. Its `bar.pet` / `bar.petBack` lines are faded with alpha. Colours from `XPBarColor` (`xpBarPetColor`, `xpBarBgColor`, `xpBarBorderColor`). (`PetXP.lua`) |
| Training Planner, Beasts rows | `Training.BeastsView.Draw` post-hooked after `NaowhForever_Training` loads; rows in `Training.View.body` (`.icon`, `.name`, `.sub`): both lines meet at the icon's middle. (`Layout.lua`) |
| Dungeon Journal home cards | `Journal.Home.Build` post-hooked after `NaowhForever_DungeonJournal` loads; cards (`.dungeon`, `.quests`, `.bis`): the quest count stands on the best-in-slot count's bottom line. (`Layout.lua`) |

## Decisions

- **Layout corrections move text only.** The Beasts rows' two lines and the journal cards' quest
  count are anchored again once per frame, after Naowh made them; nothing is resized. The quest
  count followed the middle of the best-in-slot text, whose height is zero on cards without one.
- **Wrapping, not post-hooking,** for the factories that return a frame or value: the one
  exception to the addon's post-hook rule. Naowh's modules read these from the namespace at call
  time, so wrapping them reaches frames constructed after activation.
- **Load order:** wrapping starts once Naowh is loaded and `RegisterSkin` grants the facade.
  Either event may happen first. Both addons' skin switches gate activation.
- **Restricted aura buttons** get one non-interactive child overlay during Blizzard's allowed
  `initializeFrame` phase; never a script, never a branch on their secret `IsShown()`.
- **Hidden frames stay hidden:** applying a border never shows a frame Naowh built hidden.
- Integration switches and manual border settings apply after `/reload`. Live EllesmereUI
  appearance changes update native shells, controls and tracked theme colors during the session.
- **Button Style** (APPEARANCE, first row): EllesmereUI windows by default (catalog
  `buttonStyle`), Game Menu, or Default (the Skins page's default). Live, no reload. Naowh's
  buttons get it through the styled facade its `ns.Button` wrapper calls.
- **One settings popup:** appearance (including **Divider strength** and **Button-border strength** sliders), component switches, **Window Border** / **HUD Border** settings,
  and a confirmed **Reset to Defaults** action are registered through `A.RegisterSkinSettings` and rendered by the Naowh row's
  three-dot control. The old standalone page and expanded border sections were removed. Settings
  remain editable while Naowh is absent or switched off.
- **Independent Window & HUD borders:** **Window Border** (`borders.skins.NaowhForever`, `"window"`) and **HUD Border** (`borders.hudSkins.NaowhForever`, `"hud"`) live in the unified three-dot popup (`"default"`, `"blizzWin"`, `"manual"`, or `"off"`). `"default"` inherits **Default Window Border** or **Default HUD Border** independently. `"manual"` draws custom borders using EllesmereUI's own controls (`GetBorderTextureDropdown`, `BorderPxSliderCfg`, `BorderOffsetRowCfgs`, offsets in its `blizzardSkin` registry) and `ApplyBorderStyle`. `"off"` hides/suppresses borders on that domain. Protected item/trinket buttons use unprotected child border hosts and live-update out of combat (one first met in combat gets its border when combat ends); Naowh's divider lines are tinted with the HUD border's colour; `Parts.Panel` HUDs (`DestroyCheapestPopup`, trackers, zone info) stay classified as HUD elements rather than Windows.
- **Show Behind** leaves the border at its element's level (under child content) instead of
  raising it one level above.
- **Pet XP bar** (PET EXPERIENCE BAR, on by default): Naowh's Hunter Pet XP line under the XP
  bar becomes a bar of its own, centred below the XP bar, with the pet's XP percent inside (the XP
  bar's inside font, or a fallback font, at the **Pet XP text size**). While **General element borders**
  is on it gets the same EllesmereUI border as the XP bar (`A.ApplyConfiguredBorder`, HUD domain).
  That border is drawn inside the frame on four sides, so the pet bar moves up by its thickness
  and its top edge lies on the XP bar's bottom edge: three edges show. As on the XP bar, the fill
  runs under that border from the frame's edge (a textured border's art does not reach exactly its
  thickness inward), and the border's backdrop frame sits one level above the pet bar so the art
  stays on top. With the HUD border Off it
  has no edge, like the XP bar. Without general borders it draws Naowh's Border Color as
  one-pixel lines on the left, right and bottom. It sits one strata below the XP bar, so the
  XP bar covers its top edge. Settings: width 50-1000 (default 200), height 2-50 (default 24),
  text size 6-30 (default 12). **Show on mouseover** (default on) keeps it at alpha 0 until the mouse is over the XP bar
  (a motion-only layer that passes the mouse on, when the client has `SetPropagateMouseMotion`) or
  the pet bar. It shows only while Naowh shows the pet line (Hunter Pet XP on, a pet below max level).
  **Show pet level** (on by default) writes the pet's level at the left in the percent's font, and
  leaves it out when the bar is too narrow for both.
- **Character / Inspect segmented stats switch (`Parts.Tabs`):** On Blizzard's Character/Inspect panes (e.g., `Beast | All Stats`), per-button borders are suppressed in favor of a single outer `"window"` border around the switch bar with a matching vertical divider (`ApplyConfiguredDividerV` / `PlaceBelowBorder`) down the seam between buttons.

## Performance

| Work | When |
| --- | --- |
| Factory wrappers | Only when Naowh builds an element; idempotent per frame (weak-key caches) |
| Show/hide/size hooks | Only on frames whose visibility or geometry really changes |
| `UNIT_SPELLCAST_SUCCEEDED` | Registered for the player only; one child-count compare, a scan only when the GCD pool grew |
| `C_Timer.After(0)` | One-shot, deduplicated deferrals while a factory finishes |
| Pet XP bar | Only on Naowh's XP bar updates; sizes, edges and colours compared before writing |
| Border style | Cached between edits. Window changes repaint only open windows; HUD changes repaint only HUD elements outside combat. |

No `OnUpdate`, no repeating timer, no periodic or `UIParent` scan. Disabled features install
nothing: there is no GCD ticker or extras poll.

## Integration wiring

Namespace wiring, the `NS.Live()` gate,
the facade through the catalog, the player-only GCD event, and the declarative three-dot settings.

## Known limits

- Reads EllesmereUI internals for the window borders (`blizzWin`) and window engine, including
  `WSkin.AtlasBorder` for standard windows. They keep their original edge when the native
  window border is unavailable. Host-specific border gradients are outside the resolved border style.
- **Border Above Effects** (an action bar option) is not offered: it lifts a bar's border above
  the button's cooldown swipe and proc glow. Naowh's borders sit on frames without those effect
  layers and are already drawn above the element's content (Show Behind is the opposite choice).
- The manual Border Size, offset and style controls are EllesmereUI's; if its options are not
  loaded when the page is built, only Style, Shift, Color, Class Color and Show Behind show.
- The pet bar joins the XP bar by moving up by its border's thickness. That is exact for
  EllesmereUI's pixel (solid) border, which is drawn inside the frame; a textured border style
  may not line up to the pixel.
- Naowh visuals created before the host's skin callback can retain their own styling until Naowh
  rebuilds them. The public facade has no controls for Naowh's custom strip height or shell tint.
  Those treatments read guarded window-engine data for Naowh frames.

## History

- 2.0.0: added; settings in `EUIAdditionalSkinningDB.naowh` and EUI's options; GCD event filtered
  to the player.
- 3.3.0: checked with Naowh Forever 2.9.0; `ns.ThemeTint` wrapped for the settings window and Home.
- 3.4.0: checked with Naowh Forever 3.7.0 (source read: every factory, frame and pet XP bar field the
  skin uses still exists; not in game); pet level, Beasts rows and journal quest counts.
