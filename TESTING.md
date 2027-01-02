# Testing

Skins are tested without the game: each spec builds fake WoW frames, installs the skin, and
asserts what it styled. Everything runs in Lua 5.1 (WoW's Lua) through `lupa`.

## Running

```sh
pip install lupa                  # once
python tests/run.py               # everything: lint, Lua 5.1 compile, specs, tool tests
python tests/run.py --lua 5.4     # the same on Lua 5.4 (catches float/integer slips 5.1 lets through)
```

`lupa` installs from a ready-made wheel only on Python versions it publishes one for; elsewhere pip
builds it from source and needs a C++ compiler (on Windows, Microsoft C++ Build Tools). `lupa` 2.8
has no Windows x64 wheel for Python 3.15. There, run the tests through
[uv](https://docs.astral.sh/uv/) on Python 3.13, which fetches that Python and `lupa` the first
time and leaves the default Python alone. The same prefix works for every script that needs `lupa`:

```sh
uv run --no-project --python 3.13 --with lupa python tests/run.py
uv run --no-project --python 3.13 --with lupa python scripts/mutations.py --only <id>
```

`tests/run.py` runs, in order:

1. **`scripts/lint.py`.** House rules: ASCII, tabs, trailing whitespace, globals missing on WoW
   Forever, `OnUpdate`/tickers, combat handling or `SetScript` in skins, `_eui*` fields on frames,
   a doc and a spec per skin, and `docs/API.md` up to date.
2. **Compile.** Every addon file, as Lua 5.1. This enforces 5.1 syntax (no `goto`, `//`,
   bitwise operators) and its 60-upvalue / 200-local limits.
3. **Specs.** Every `tests/*_spec.lua`, each in its own fresh Lua state.
4. **Tool tests.** Every `tests/test_*.py`: the Python scripts, and the docs' Lua examples.

**Reading the output:**

- **Pass:** each spec prints one `PASS: ...` line naming what it covers, and the run ends with
  `All N specs passed on Lua 5.1 (M addon files compiled)`.
- **Spec failure:** `FAIL <spec>: <file>:<line>: <message>`. The line is the failing `assert`;
  its message says what broke.
- **Compile failure:** `FAIL compile (Lua 5.1): ...`.
- **Lint problem:** `<file>:<line>: [<rule>] <message>`.

Run only the specs you are working on (every addon file is still compiled; lint and the tool
tests are skipped, so run the whole suite before you finish):

```sh
python tests/run.py --spec menus --spec palette   # tests/menus_spec.lua and tests/palette_spec.lua
```

## Mutation checks

A spec that never fails proves nothing. `tests/mutations.json` lists deliberate breaks, each one
replacing an exact snippet (`find`/`replace`, or several at once in `edits` when two checks guard
the same behaviour) in one addon file, the spec that must catch it, and the text its failure must
show (`expect`). `python scripts/mutations.py` applies each break to a temporary copy (the
repository is never touched), runs that spec, and reports CAUGHT, MISSED (the spec passed, or
failed with another message) or STALE (the snippet is not in the file exactly once). Run it before
a release; `--only <id part>` runs some, `--list` names them. When you add a behaviour and prove
its assert by breaking the code once, record that break here. `tests/test_targets.py` checks on
every run that each entry still matches its file.

## Test files

| File | Kind | Covers |
| --- | --- | --- |
| `tests/support.lua` | Shared fakes | WoW API, frames, the recording EUI facade, load/install helpers |
| `tests/core_stub.lua` | Core for standalone specs | Specs that load engine files without Core (Auctionator x3, OneForAll, widgets, menus) get Core's own `IsSecret`, `IsPlain`, `PlainNumber`, `IsShown`, `IsVisible`, `Clamp`, `PanelColor` and `ValidFrame`, read from `Core/Core.lua`, plus its event delivery |
| `tests/<addon>_spec.lua` | Skin spec | One skin's behaviour on a mirror of the target's frames |
| `tests/skin_spec.lua` | Framework | `ns.Skin`: roots and modes, passes (a click queues one, enable/disable none), combat, visibility, events, gates, `ace`, the unnamed close-button guess, status bar fill (again after a recolour); `ns.SkinModule`: install, refresh, combat hold, `C.Defer`, `runInCombat`, `looks` |
| `tests/buttonlabels_spec.lua` | Framework | Button labels: state repaint after `Enable`/`Disable`/`SetEnabled` (label and overlay), hover hooks only with a highlight font, warm repaints write nothing |
| `tests/helpers_spec.lua` | Helpers | Every art and control building block (`Engine/Art.lua`, `Engine/Controls.lua`); `ns.OnePixel` is one screen pixel at the region's scale and falls back to 1; `ns.PixelLine` turns snapping off; the legacy slider thumb and the default portrait keep their sizes |
| `tests/widgets_spec.lua` | Scanner | `H.Scan` scroll scoping, discovery, exclusions, fades |
| `tests/settings_spec.lua` | Settings | Declarative registration, defaults, validation, per-skin isolation, no migrations and reset |
| `tests/eui_spec.lua` | EllesmereUI gateway | `ns.EUI`: public calls, settings, guarded internals, border constants and calls, the EllesmereUI 10.0 minimum (no skin loads below it; login line and `/eas` say why) and the missing-internal report |
| `tests/palette_spec.lua` | Palette | `ns.Palette`: live panel and accent with fallbacks, shades, brightness, contrast, text readability rules; every named grey keeps its value and `Grey` reads `GREYS` live |
| `tests/test_lint.py` | Lint | `[eui]` reports every direct EllesmereUI reach outside `Engine/EUI.lua` and none of the gateway calls; `[state]` reports `_eui*` frame fields and not weak-table state; `[grey]` reports fixed greys in colour calls and not palette reads, white, black, dark fills, tints or texture coordinates |
| `tests/deadlybossmods_spec.lua` | Skin spec | Unified both/left/right/no-icon geometry, dividers, pooled reuse, style transitions, native-edge suppression, disabled and protected paths |
| `tests/battlegroundenemiesfixed_spec.lua` | Skin spec | Native role/raid/castbars, immediate combat-safe icon/highlight updates, operation-level protected deferral, recycling and idempotence |
| `tests/borders_spec.lua` | Shared borders | Target-addon independence, one-owner lifecycle, in-place style updates, internal-frame ownership, isolated colour overrides and normal-colour restoration, the window engine's button edge alpha (compared, protected edges left alone) |
| `tests/core_spec.lua` | Core | TOC order, lazy activation, EUI toggles for enabled targets, GUID enable state, no old-addon guard or import, combat-end pass only after a deferral, `/eas` and `/easnf` only (no legacy commands, one handler each), Debug Mode help |
| `tests/loader_spec.lua` | Loader | Factories per enabled, loaded target; combat; EUI toggle; failure isolation |
| `tests/media_spec.lua` | SharedMedia | Bundled `.ttf` registration into `LibSharedMedia-3.0` and skipping `SharedMedia_SyntaxErrorUI`'s font when loaded |
| `tests/menus_spec.lua` | Menus | Bound popup and dropdown menus, no top accent allocation, restoration, combat |
| `tests/naowh_spec.lua` | Naowh Forever | Load order, factory wrapping, saved settings, unified cog settings, independent Window/HUD borders, segmented `Parts.Tabs` switch, `/easnf`, `Reset to Defaults` and player-only GCD event |
| `tests/options_spec.lua` | Options | Compact rows, native cogs, style/component settings, the Default Window/HUD Border cogs (source and reset per domain), a skin's saved setting (save and apply), isolation, reload lifecycle, `/eas options` and `/eas euibags` |
| `tests/damagemeter_spec.lua` | Damage meter card | Off costs nothing; Show Solo / Show Everywhere; EllesmereUI's meters hidden through their own toggle, given back in a group or when off, hidden again after their toggle was reset; the hide option's locks; after-fight and in-fight faces; secret numbers; coalesced redraws; the record (10 s minimum, weaker fights, reset); the fight picker; threat, its six positions, Show on Combat (back to the earlier state; off: the tab only) and its tab; In a Fight with its fade; the look (follow or own); Unlock Mode; settings stored as differences and Reset to Defaults; missing internals reported only while the meters are loaded |
| `tests/dev_spec.lua` | Dev tools | Debug Mode gate (off: no work), `/eas dump`, `probe` (secret-safe) and `perf` (the Damage Meter Card's timings are in `damagemeter_spec.lua`) |
| `tests/limits_spec.lua` | Headroom | Every skin handler at or under 50 upvalues |
| `tests/auctionator_*_spec.lua` | Skin specs | Auctionator; they keep their own fakes |
| `tests/<addon>_spec.lua` (AnglersFieldGuide, Attune, BugSack, ForeverDungeonJournal, GearQuestForever, HuntersFieldGuide, WhatsTraining, ZygorGuidesViewerForever, OneForAll x2) | Skin specs | One per skin; OneForAll has two (source-shaped and Forever API); the source-shaped one also covers HUD borders (info bar host, protected tracker marks beside it and following their visibility, HUD Border Off) |
| `tests/deadlybossmods_windows_spec.lua` | Skin spec | DBM's options window, raid checks, dialogs held through combat, info and range frames, switches |
| `tests/naowh_layout_spec.lua` | Naowh Forever | Training Planner Beasts rows and Dungeon Journal quest counts |
| `tests/test_*.py` | Tool tests | `read_dump.py` round trip; the docs' Lua examples; scripts compile and `new_skin.py` output passes the suite |

## `tests/support.lua`

Load it first. It installs the fake WoW API as globals and returns `T`:

| Call / field | What it does |
| --- | --- |
| `T.Load(...)` | Load the TOC's shared files (everything except `Skins/`), then the given skin files; returns `ns`. |
| `T.Install(id)` | Mark the skin's target loaded, fire its `ADDON_LOADED` and hand EUI's facade over as at login: the factory runs and the module installs if `available()` is true. Returns the module. A spec's own test skin (not in the catalog) gets an entry targeting a folder of its id. |
| `T.Entry(id)` | The skin's catalog entry (created for a test skin). |
| `T.Refresh(id)` | Queue a pass for that skin and run it. |
| `T.Flush()` | Run every queued pass (`C_Timer.After(0)` work); fails on a refresh loop. |
| `T.Delayed(delay, since)` | Whether a `C_Timer.After` with that delay was queued after the first `since` ones (`since = #T.delays` before the action). |
| `T.Fire(event, ...)` | Deliver an event to every frame registered for it (`ADDON_LOADED`, `PLAYER_REGEN_ENABLED`, ...). |
| `T.Frame(kind, parent, name)` | A frame: `"Frame"`, `"Button"`, `"EditBox"`, `"CheckButton"`, `"Slider"`, ... A name makes it a global. |
| `T.Texture(parent, layer, kind)` / `T.FontString(parent, text)` | Regions on a frame. |
| `T.S` | The recording facade (below). `T.accent` is the accent colour it returns. |
| `T.combat = true` | `InCombatLockdown()` returns true. |
| `T.shift = true` | `IsShiftKeyDown()` returns true. |
| `T.loaded.Addon = true` | `C_AddOns.IsAddOnLoaded("Addon")` returns true (e.g. `T.loaded.OtherSkins = true`). `T.enabled.Addon = true`: enabled but not loaded. |
| `T.chat` | Chat lines the addon printed. `T.looks`: functions registered with `OnLooksChanged` (call them to simulate a theme change). |
| `T.Module(id)` / `T.ns` | The registered module; the loaded namespace. |
| `T.SetBorderStyle(ns, resolve)` | Fix the configured border style: `resolve(id, kind)` returns a style table; `nil` goes back to the real Window/HUD border settings. |

**Frames** are plain tables, so a spec sets their state as fields and builds them the way the
target does:

- **Keys:** `parent.Inset = T.Frame('Frame', parent)`.
- **State fields:** `shown`, `width`, `height`, `protected`, `forbidden`, `disabled`, `checked`, `id`.
- **Layout fields:** `left` / `right` / `top` / `bottom` (what `GetLeft()` and friends return;
  nil until set, like a frame that hasn't been laid out).
- **Labels and textures:** `label` (a button's text, as `GetFontString()`), `normal`
  (`GetNormalTexture()`), `pushed` (`GetPushedTexture()`), `disabledTexture`
  (`GetDisabledTexture()`; `disabled` is the enabled flag). A texture's `GetTexCoord()` returns its
  `crop` as eight values.
- **Recorded by the frame:** `points` (written by `SetPoint`), `scripts` (hooked and set
  scripts; `f:Show()` / `f:Hide()` run `OnShow` / `OnHide`), `alpha`.
- **Methods to hook:** add them as fields; `H.Hook` wraps them like `hooksecurefunc`.

**Regions** record what the skin wrote on them:

- **Textures:** `alpha`, `color` (`SetColorTexture`), `vertex`, `atlas`, `path`, `crop`, `masks`,
  `layer`, `points`, `desaturated`.
- **FontStrings:** `text`, `font` (`'native'` until EUI's font is applied, then `'eui'`),
  `fontWrites`, `textColor`.

**The recording facade:** every EUI primitive records itself on the object it styled, as
`f.skin.<Name> = options` (or `true` when called without options). Examples:
`window.skin.Shell.noTopBar`, `button.skin.Button`, `input.skin.EditBox.padInput`,
`bar.skin.ScrollBar`, `icon.skin.SquareIcon == ownerFrame`. `S.SetTabSelection` sets
`f.selected`, and `S.Font` sets the font to `'eui'`.

## Writing a skin spec

`python scripts/new_skin.py <Addon>` creates a spec that already passes. Then grow it:

1. **Mirror the real frames.** With Debug Mode on, `/eas dump <Frame>` in game, `/reload`, then
   `python scripts/read_dump.py <Frame> --spec` prints a fixture that rebuilds the real tree. Paste
   it in, or keep only the parts the skin touches.
2. **Install, then assert one behaviour per line,** with a message naming it.
3. **Cover the standard behaviours** below.
4. **Break each feature once on purpose** (comment the line out) and check that its assert fails.
   Put it back.

```lua
-- Foo: main window shelled, buttons styled, list rows washed on refill, warm passes idempotent.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/Foo.lua')

Foo = {ToggleMain = function() end}
local window = T.Frame('Frame', nil, 'FooMainFrame')
local go = T.Frame('Button', window); go.label = T.FontString(go, 'Go')
local list = T.Frame('Frame', window)
local rows = {T.Frame('Button', list)}
list.ScrollBox = T.Frame('Frame', list)
list.ScrollBox.ForEachFrame = function(_, fn) for _, row in ipairs(rows) do fn(row) end end
list.ScrollBox.Update = function() end

T.Install('Foo')
assert(window.skin.Shell, 'main window not shelled')
assert(go.skin.Button, 'button not styled')

-- Pooled rows: a row added later is styled when the box refills.
rows[2] = T.Frame('Button', list)
list.ScrollBox:Update()
assert(rows[2].styled, 'refilled row not styled')

-- Warm passes create nothing and rewrite nothing.
local regions, writes = #window.regions, go.label.fontWrites
T.Refresh('Foo'); T.Refresh('Foo')
assert(#window.regions == regions and go.label.fontWrites == writes, 'warm pass not idempotent')
print('PASS: Foo window, buttons, pooled rows, warm passes')
```

## Behaviours every skin spec should cover

| Behaviour | How |
| --- | --- |
| Waits for its target | Install with the target global nil: `module.attempted` stays false; set it, `T.Fire('ADDON_LOADED')`, `T.Flush()`. |
| Styles what it should | Assert `f.skin.<Primitive>` and the region fields the skin writes (`alpha == 0`, `color`, `points`). |
| Leaves alone what it shouldn't | Protected frames, non-target buttons, values: assert the field is still nil or unchanged. |
| Late frames | Create after install, then fire the hook or `f:Show()`; assert styled. |
| Pooled rows/icons | Refill (call `Update`, `SetTexture`), assert restyled. |
| Hidden windows | `f.shown = false`: not walked again on a refresh; styled after `f:Show()`. |
| Combat | `T.combat = true` â†’ refresh does nothing; `T.combat = false`, `T.Fire('PLAYER_REGEN_ENABLED')` â†’ applied. |
| Measured layout | Set `left`/`right`/`top`/`bottom`, refresh, assert `points` or sizes; then refresh again and assert they didn't move twice. |
| Warm idempotence | Count regions, children, `fontWrites` before and after a few refreshes: equal. |
| Off / guarded | `EUIAdditionalSkinningDB.skins = {Foo = false}`; the master switch via `/eas off`. |

## Rules for test code

- Specs run on Lua 5.1 too: use `table.unpack`/`table.pack` (shimmed) and `io.open(...):read('*a')`;
  no `goto` or `//`.
- One fresh state per spec: no cleanup between specs is needed, and globals don't leak.
- Asserts carry a message saying what broke.
- Plain-text matches use `text:find(fragment, 1, true)`. Lua patterns treat `-`, `(`, `.` and `%`
  as special.
- First line: one comment naming every behaviour the spec covers (lint checks specs exist; this
  line is how a reader finds the right one).

## In-Game Window Border Checks

Ticked items were confirmed in game on 2026-12-05; open ones still need a check or a fix.

- [x] Compare the rewrite with the previous build using the same profile. Check every enabled
  skin's main window, one lazy dialog, option reloads, combat deferral, and `/eas` commands.
- [x] Test DBM's left, right and two-icon timer variants and BGE target/focus swaps in combat.
- [x] Open a menu attached to a skinned window, then open an unrelated menu that reuses the list.
- [x] On EllesmereUI 10, check one edge on the character sheet with its side pane open and closed,
  the merchant in compact and expanded layouts, and the world map quest log and quest dialog.
- [x] Switch Window Skins Border Style and Corner Radius while a third-party window is open.
  Check that its border follows the host and that embedded panels keep their own layout.
- [x] Open a Naowh Forever 1.8 window and its settings. Compare the native backdrop with
  EllesmereUI at several opacities and window sizes. Switch between the EllesmereUI and
  Modern styles and check that the gray-brown house backdrop and black bars fit the
  rounded corners. Check that the selected Modern color still follows EllesmereUI. Check the
  character panel and HUD borders, then open and close windows during combat and look for taint
  or blocked actions.
- [x] Open The Market standalone, docked, and covering the auction house. Check tab labels
  and counts, selection, the category menu, both Buy searches, and sorting on real results.
- [x] Open the Naowh profession overview and a recipe. Check that Shopping List and Crafting Queue sit fully inside the title strip. Check card contrast, the skill fills,
  reagent controls, and the Shopping List in both docked and detached modes. Confirm the
  Blizzard view still works when Naowh steps aside.
- [x] In a profession recipe list, expand and collapse categories, scroll pooled rows, then
  change the EllesmereUI accent. Check the selection, recipe colors, and craft/quantity button
  visuals. Verify disabled Create, Add to List and druid form handling still behave normally.
- [x] Check the outer border and close glyph on Home, PvP, Threat Meter and Buff Reminders.
- [x] Compare Merchant alongside Mining, Shopping List, Junk List and Training Planner.
  Check the warm body, subdued panels, Mining labels, and Training Planner's Skip and
  Restore buttons. Confirm Hide Learned still shows its accent when active.
- [x] Open a window from Naowh Home and check Reload UI before and after a reload is required.
  Check GearQuest panel edges and Journal loot-filter inputs.
- [x] Resize a modern Auctionator results list through the native and fitted header layouts.
  Check that only one strip and hover are visible and that sorting still works.
- [x] Compare the Naowh Junk List with EllesmereUI Friends. Change Window Skins Border Style
  and check the Junk List corners, search icon and focus, Close, and Clear All. Confirm that
  item filtering and drag-and-drop still work.
- [x] Trigger both Field Guide notifications. Check their border, fade, click targets and reuse.

## One skin lifecycle (in game)

Every skin now runs on one session. Check each moved skin once with the same profile as the
previous build, in and out of combat (a target dummy is enough):

- [x] Attune: open the window, search, zoom and change chains; switch EllesmereUI's accent.
  In combat, open the window and change a chain: it keeps painting.
- [x] Deadly Boss Mods: start test bars (`/dbm test`) in and out of combat; change the HUD
  border style while bars run.
- [x] Whisper Messenger: the chat button sits in the sidebar chain after login and after
  `/reload`. Turn **Hide Original Button** on in combat: the original hides when combat ends.
- [x] BattlegroundEnemiesFixed: in a battleground, enemy frames, target and focus highlights and
  new icons in combat; frames created in combat get their borders once combat ends.
- [x] GearQuest Forever: the window, a popup, the tracker (collapse and expand) and the arrow;
  switch EllesmereUI's accent with the window open.
- [x] Forever Dungeon Journal: open the journal in combat, then leave combat: it is styled once.
  Search boxes created in combat get styled afterwards. Check the run tracker.
- [x] OneForAll: open a section first in combat, then after it; switch EllesmereUI's accent.
  The auction house tab still styles, also when its page opens in combat (styled after combat).
- [ ] BugSack, What's Training? and Auctionator (soft borders): buttons and inputs look as before.
- [x] Naowh Forever: window backdrops, mirrors, cast bar hulls and nameplates look as before
  (its state moved to weak tables).
- [x] Debug Mode on, `/eas perf`: every skin reports pass timings; no Lua errors or taint in
  BugSack.

## OneForAll Buff Reminder (in game)

- [ ] With a watched buff missing, `/reload`: the cards shown about 2 seconds after loading have
  the EllesmereUI panel fill, accent bar, square icon and HUD border, like cards that show later.

## Button style defaults (in game)

- [ ] On a fresh settings file: other skins' buttons use the Game Menu style; OneForAll and Naowh
  Forever buttons (Junk List Clear All, Home Open) use EllesmereUI windows.
- [ ] Naowh Forever's three dots: Button Style switches its buttons live; Default follows the
  Skins page's default.

## Performance pass (in game)

- [ ] Button labels look as before in every skin, in both button styles. Hover a button whose
  label changes on hover (a highlight font): it still changes.
- [ ] Disable and enable buttons (BugSack's Previous/Next at the ends of the list, Auctionator's
  Buy, a Forever Dungeon Journal action): labels switch between the enabled and disabled colours.
- [x] Open an Attune quest's details and rewards for an item not cached yet (first open after
  login): the rows that arrive later are styled too.
- [x] Open GearQuest Forever's window, switch slots and open a popup: no unstyled flash.
- [x] Debug Mode on, `/eas perf`: compare pass counts and times with the previous build while
  clicking through Auctionator and BugSack.

## Fixed values (in game)

- [x] Text greys look as before: the Dungeon Journal (titles, captions, empty states, search
  placeholder), OneForAll (disabled and enabled labels), menu arrows and Auctionator labels.
- [x] OneForAll's Auction House navigation buttons follow the EllesmereUI panel colour; change it
  and `/reload`.
- [x] Whisper Messenger's unread badge and Attune's done badge: the number reads clearly on a light
  and on a dark accent.
- [x] At a UI scale that is not EllesmereUI's pixel-perfect one, thin lines are one sharp pixel:
  Auctionator icon edges, OneForAll card edges and tab underline, the Dungeon Journal's tracker
  separators, GearQuest's tracker divider and arrow pill, Attune's dividers and zoom bar, Ace
  check boxes.
- [ ] Hunter's and Angler's Field Guide: every action button keeps its 22px height and
  shows four grey edges inside its own outline, with nothing overlapping its neighbours, also
  after scrolling, resizing the window and changing the UI scale. (Lines on the button broke and the EllesmereUI edge overlapped,
  2026-12-05; now lines on a host above the button.)

## Cleanup audit (in game)

- [ ] OneForAll in a dungeon with the run tracker's marks shown: their HUD border shows with them,
  and goes away when the marks hide (leaving the dungeon, closing the tracker).
- [x] Dropdown menus in What's Training?, BugSack and the Dungeon Journal look as before: accent
  submenu arrows, plain check marks, white hover; closing and reusing a list restores it.
- [x] Attune search: choose a result in another chain. The card pulses at once and the arrow
  points at it a moment later. Click a result in the list: it opens before the list closes.
- [x] OneForAll Armory: every gear slot keeps its rarity border on first open and after reopening,
  before you click any slot.
- [x] GearQuest Forever tracker: change EllesmereUI's quest tracker font or size. The rows are
  laid out again once, with no overlap or cut-off text.

## Damage Meter Card (in game)

- [ ] Switch **Damage Meter Card** on (no reload): the card shows solo; move it in Unlock Mode and
  reload: it stays there.
- [ ] Fight a mob solo: the fight face updates during the fight (DPS, total, duel health) without
  lag; after it, the enemy line, skills and "Fight over" show, and a fight of 10 s or more sets
  the record on the gauge.
- [ ] Click the enemy line: the fight picker lists This Fight, Overall and past fights; picking
  one shows it; the next fight goes back to the latest.
- [ ] **Hide EllesmereUI Damage Meters** with Show Solo: EllesmereUI's meter windows hide solo,
  come back when you join a group (the card hides), hide again when you leave.
- [ ] Show Everywhere in a group: card shown, EllesmereUI's meters hidden. Switch the card off:
  they come back and the hide option greys out.
- [ ] With the meters hidden and your pet out, fight: threat shows under the card; the tab puts it
  away and brings it back.
- [ ] **Anchor Point** Bottom Right: the card doesn't move when picked; its bottom-right corner
  stays put while it grows (a fight with skills listed) and it grows up and left. Move it in Unlock
  Mode and `/reload`: it stays where it was put. The same for the other three corners.
- [ ] **Match EllesmereUI Meter Width** on: the card takes the width of EllesmereUI's first meter
  window; resize that window in Unlock Mode: the card follows. Off: the Width slider is back.
- [ ] Anchor another addon's frame to EllesmereUI's meter window (and one to the card). With **Hide
  With EllesmereUI's Meter** on, hiding the meters (their hotkey or the card's hide option) hides
  that frame, showing them brings it back; the same with **Hide With the Card** when the card
  hides after a fight (In a Fight). No error and no lag when they hide.
- [ ] With an Attached Elements switch on and a meter hidden, open and close the settings, and hide
  and show the meters: no freeze. Debug Mode, `/eas perf` after a `/reload`: `Attached Elements:
  scan` ran at login only (once or twice: the card, then EllesmereUI's windows), and its count does
  not grow when the meters hide or the settings open.
- [ ] Debug Mode on, `/eas perf`, a few fights with the card (one in a group), `/eas perf`: the card's
  reads and draws, the threat meter's draws and Attached Elements' scans are listed with counts and
  times. Note the worst times and how many after-fight draws each fight makes.
- [ ] With Debug Mode on and a meter hidden, `/eas attached` lists that meter and the frames
  attached to it (an Unlock Mode Anchor To link included), and hides any still shown, including
  a frame anchored to the meter after login.
- [ ] An EllesmereUI data bar with a Hearth button (Gold/Durability), anchored to Damage Meter 1 in
  Unlock Mode: it hides and shows with the meter out of combat. Hide or show the meter in combat:
  the bar waits and follows when combat ends, with no blocked-action error.
- [ ] With the meter hidden (the card's Hide EllesmereUI Damage Meters, or its hotkey), `/reload` and
  log in again: the Gold/Durability bar is hidden from the start, without a fight.
- [ ] Threat meter after several fights (Show on Combat), and after the tab put it away and back:
  its background and border show every time.
- [ ] Show on Combat on: threat opens in a fight whether it was shown or hidden, and is back as it
  was after the fight. Off: a fight doesn't open it; only the tab does, and it stays as left.
- [ ] Show Threat Meter, each Position: Top sits over the card; Left/Right Top line up with the
  card's top edge and Left/Right Bottom with its bottom edge. The tab sits on the threat meter's
  outer edge (upright on the sides) and on the card's same edge when threat is put away.
- [ ] The threat settings are in their own THREAT METER CARD section under the three dots.
- [ ] When It Shows: In a Fight: the card comes with the fight and fades after the seconds set.
- [ ] Follow EllesmereUI's Meter on: the skill rows match the meter's row height, text size,
  texture and colours; off: the card's own settings apply.

## Zygor Guides Viewer (in game)

- [ ] Viewer: EllesmereUI panel colour at Background Opacity, the HUD border, no Zygor title logo
  or tab art; EllesmereUI's font on steps, tabs, step number and progress text.
- [ ] Icons: title bar, toolbar and tab buttons show the Font Awesome icons, grey at rest and accent
  on hover; the share button is green when synced. The selected tab has an accent underline.
- [ ] Goal rows: unfinished red to gold to green as the count rises, finished green; a completed
  goal still flashes and then shows our fill.
- [ ] Change the accent or font in EllesmereUI: the viewer follows once; change the HUD border
  style: the viewer border follows.
- [ ] Arrow: EllesmereUI colours (accent ahead, gold to the side, red behind) and Zygor's; each
  Arrow Design after `/reload`: the picture points the right way (TGA orientation) with no border.
- [ ] Action buttons: square icons, HUD border, accent highlight; still usable in combat.
- [ ] Fresh settings (Reset to Defaults): Questward arrow, Zygor's map and auction house buttons
  hidden.
- [ ] Hide Map Button: `ZygorWorldMapMenu` gone on the world map, back when switched off.
  Hide Auction House Button: Zygor's Gold button gone on the auction house, back when off.
- [ ] Skin off, or Zygor disabled: no errors and Zygor looks as before.
- [ ] Guide menu (Home, Featured, Options), Gear Finder, gold guide, auction tools, step feedback and
  bug report: EllesmereUI's shell and border, readable text, our close button; no rounded corners left over.
- [ ] Zygor settings page: buttons, edit boxes, dropdowns and sliders readable and usable. Popups,
  toasts and dropdown menus are square in EllesmereUI's shades.

## Deadly Boss Mods windows (in game)

- [ ] `/dbm`: shell, list rows with an accent highlight, plus and minus buttons intact, tabs follow
  the page, colour swatches keep their colour, search marker stays gold; collapse and resize work.
- [ ] Raid checks, update reminder, notes editor: shell, close button, tabs. Opened in combat they
  are styled when combat ends.
- [ ] `/range` and a boss's info frame: panel and HUD border, text and dots readable, in combat too.

## Naowh Forever layout and pet level (in game)

- [ ] Training Planner, Beasts: the two lines sit beside the middle of the icon.
- [ ] Dungeon Journal home: quest counts on all cards stand on one line.
- [ ] Pet XP bar: the level shows at the left, follows a level-up, and is gone on a narrow bar.
- [ ] With EllesmereUI older than 10.0: the login line and `/eas` say it is too old and no skin
  loads. With a skin API older than 4 (`EllesmereUI.RegisterSkin` facade): one chat line, `/eas`
  says it is too old, and each skin shows "not loaded".

## BugSack v12.1.12 layout (in game)

- [ ] First open after `/reload` (`/bugsack` or the minimap icon): styled at once, no stock flash.
  Shell and border, square sack icon, EllesmereUI close button.
- [ ] Title bar: the full title ("Today (n)" or the error's date, sender and session), the count
  (`1/3`), the search box and the send icon, in BugSack's order, nothing overlapping.
- [ ] Bottom row: Previous, Highlight and Next flat, no red art, labels readable; Previous and Next
  dim at the ends of the list. Options tab: Wipe saved bugs in Highlight's place, check boxes and
  both dropdowns styled.
- [ ] Send icon: grey, white on hover, dimmed with no bugs; click opens BugSack's send popup.
- [ ] Search: typing filters, the clear X works, the count follows.
- [ ] Tabs under the window: the selected one follows clicks; trigger an error with the window
  open (`/run error("test")`): the tabs stay right.
- [ ] Error log keeps BugSack's Font size choice; the scroll bar is EllesmereUI's.
- [ ] Debug Mode on, `/eas perf reset`, window open, `/run error("test")` a few times: the
  BugSack pass count does not rise.
- [ ] Skin off and `/reload`: BugSack looks stock.

## Button and footer fixes

- [ ] Open Hunter's Field Guide's first-run pages. Check both choices pages and the footer buttons
  at the usual UI scale. Compare the Filter button in the main view.
- [ ] Scroll a long BugSack error above Previous, Highlight, and Next. Check label contrast when each
  button is enabled and disabled.
- [x] Switch between OneForAll's Armory and Dungeons & Raids. Check that the selected underline shows
  on the borderless tabs. Check the Journal's settings gear and WoW logo for bare icons.

## Live color audit

The source review used EllesmereUI 10.0.7 and Naowh Forever 1.8.0 on Forever.

| Surface | Color owner and refresh path |
| --- | --- |
| Character, Merchant, Quest, Friends, and Window Skins windows | EllesmereUI owns the shell and configured edge. |
| EllesmereUI Bags | The optional Additional Skinning outer edge follows the configured border. The bag, reagent bag and bank keep their EllesmereUI chrome. |
| Auctionator, Attune, BugSack, GearQuest Forever, Angler's Field Guide, Hunter's Field Guide, What's Training? | The shared skin session invokes host primitives and schedules visible custom touches on `OnLooksChanged`. Compatibility art keeps the target's geometry and color meanings. |
| Forever Dungeon Journal | Host panel and accent colors drive both the Journal palette and existing custom canvases. |
| OneForAll | Native shell plus a live repaint for semantic accents, panel fills, and selections. Item quality and built-in art stay with OneForAll. |
| BattlegroundEnemiesFixed and DBM timers | Shared EllesmereUI border and divider renderer (**Default HUD Border** + per-skin HUD overrides). Existing custom edges replay when **EllesmereUI Windows** or HUD border settings change. |
| Naowh windows, settings, Market and Professions | Host shell and control primitives plus live bindings for Naowh palette text and fills. The neutral image tint and black header/footer are intentional Naowh treatments. |

- [x] With all relevant windows open, change the EllesmereUI accent, then change Window Skin
  Background and Border Style. Check native windows, Naowh open windows, Auctionator, the
  Journal, OneForAll and popup menus. Change an item selection to confirm its state color survives.
- [x] Disable Naowh Forever in EllesmereUI's third-party skin list and reload. Open Naowh before
  and after enabling the skin again. Check its first-open windows and HUD, plus the independent bag
  overlay with Naowh disabled.
- [x] Change EllesmereUI's Window Skin Border Style or Color with **Default Window Border** and **Default HUD Border** set to
  **EllesmereUI Windows**. Check Naowh item/HUD borders, a DBM timer, BGE, EllesmereUI Bags, and GearQuest.
- [x] Switch **Default Window Border**, **Default HUD Border**, or one skin's **Window Border** / **HUD Border** to **Manual** with a custom style.
  Verify changing HUD borders never alters open windows and changing Window borders never alters open HUD elements.

## Other tests

- **Tool tests (`tests/test_*.py`):** a Python script that exits non-zero on failure. `run.py`
  picks it up.
- **Benchmarks:**
  - `benchmarks/<name>.lua` builds a synthetic workload and prints one `MEASURE` line.
  - `python scripts/benchmark.py <name> --before <older copy>` compares medians. Any copy works,
    releases included: `git archive v2.4.0 EUIAdditionalSkinning | tar -x -C <folder>`.
    `benchmarks/core.lua` gives each copy its own Core helpers and finds its files in either
    layout (`Engine/`, or 2.3.2's single folder); `bge_combat` loads the copy `--before` names.
  - Timings vary by up to 25 % between runs of the same code. For a release comparison, alternate
    the copies trial by trial and compare both the fastest and the median time.
  - `bge_combat` measures existing combat-time target/focus, trinket visibility, and recycled-row paths; border/divider creation and queued work must remain zero.
  - `menus` covers closed bound menus and custom pools; `scan` and `auctionator` cover the shared walker
    and largest integration.
  - `dbm` covers Deadly Boss Mods timers (40 new bars, then 4000 restyles and pooled reuses);
    `naowh` covers Naowh Forever's segmented tab switches and HUD backdrops (built, 4000 repaints
    and tab changes, 20 border style changes); `skins` covers warm work in BugSack, What's
    Training? and Whisper Messenger. Each also repeats its warm work with the skin off, which is
    the fake addon's own cost. The mock's `hooksecurefunc` packs a table per hooked call, so warm
    KB is mostly the mock's.
  - `hotpaths` covers hooks that run every frame or every second: GearQuest's guide arrow (10,000
    `SetTexCoord` calls) and Forever Dungeon Journal's run tracker (3,600 `UpdateRunTracker` calls).
  - Use it for any change to per-pass code.
  - Last release comparison (3.3.0 against five older releases, alternating trials: 11 for `auctionator`,
    21 for the rest; Lua 5.4 host; seconds as fastest / median; "-" means the release has no such
    skin). 3.3.0 matches 3.2.0 in every workload, with identical counts. The RestedXP, auction tab and
    Profession Planner skins have no workload yet. 3.4.0 against 3.3.0 (`benchmark.py`, all eight
    workloads): the same counts and memory, times within run-to-run noise. The new Deadly Boss Mods,
    Zygor and Naowh Forever layout code has no workload yet.

    | Workload | 2.3.2 | 2.4.0 | 3.0.0 | 3.1.0 | 3.2.0 | 3.3.0 |
    | --- | --- | --- | --- | --- | --- | --- |
    | `bge_combat` (10,000 updates) | 0.121 / 0.128 | 0.129 / 0.144 | 0.135 / 0.158 | 0.129 / 0.143 | 0.135 / 0.147 | 0.135 / 0.143 |
    | `auctionator` refresh x200 | 0.518 / 0.534 | 0.510 / 0.517 | 0.507 / 0.532 | 0.517 / 0.527 | 0.516 / 0.533 | 0.515 / 0.539 |
    | `auctionator` row update x2000 | 0.127 / 0.134 | 0.131 / 0.134 | 0.106 / 0.111 | 0.108 / 0.111 | 0.109 / 0.111 | 0.107 / 0.111 |
    | `scan` 200 scrolls | 0.021 / 0.026 | 0.021 / 0.026 | 0.020 / 0.026 | 0.021 / 0.026 | 0.022 / 0.026 | 0.021 / 0.027 |
    | `dbm` 40 new bars | 0.001 / 0.001 | 0.001 / 0.002 | 0.001 / 0.002 | 0.001 / 0.002 | 0.001 / 0.002 | 0.001 / 0.002 |
    | `dbm` 4000 restyles (skin off: 0.012) | 0.049 / 0.051 | 0.065 / 0.066 | 0.068 / 0.071 | 0.067 / 0.071 | 0.069 / 0.071 | 0.068 / 0.071 |
    | `naowh` build 60 switches + 60 HUD | 0.002 / 0.003 | 0.002 / 0.003 | 0.003 / 0.004 | 0.003 / 0.004 | 0.003 / 0.004 | 0.003 / 0.004 |
    | `naowh` 4000 repaints/tab changes | 0.001 / 0.001 | 0.002 / 0.003 | 0.018 / 0.019 | 0.018 / 0.019 | 0.018 / 0.019 | 0.018 / 0.019 |
    | `naowh` 20 border style changes | 0 (no listener) | 0.007 / 0.008 | 0.017 / 0.017 | 0.017 / 0.017 | 0.016 / 0.017 | 0.016 / 0.017 |
    | `skins` BugSack | 0.007 / 0.008 | 0.009 / 0.010 | 0.009 / 0.011 | 0.009 / 0.010 | 0.006 / 0.006 | 0.005 / 0.006 |
    | `skins` What's Training? 1000 refreshes, one per frame | 0.069 / 0.080 | 0.084 / 0.090 | 0.081 / 0.091 | 0.082 / 0.086 | 0.084 / 0.089 | 0.084 / 0.094 |
    | `skins` Whisper Messenger | - | 0.001 / 0.002 | 0.003 / 0.004 | 0.003 / 0.004 | 0.003 / 0.004 | 0.003 / 0.004 |
    | `hotpaths` GearQuest arrow | - | 0.019 / 0.020 | 0.020 / 0.020 | 0.019 / 0.020 | 0.020 / 0.021 | 0.019 / 0.020 |
    | `hotpaths` Forever Dungeon Journal tracker | - | 0.014 / 0.015 | 0.015 / 0.016 | 0.015 / 0.016 | 0.015 / 0.016 | 0.015 / 0.016 |

    `menus` makes no menu-frame reads in any of these releases. Memory that changed between them, in KB:

    | Workload | 2.3.2 | 2.4.0 | 3.0.0 | 3.1.0 | 3.2.0 | 3.3.0 |
    | --- | --- | --- | --- | --- | --- | --- |
    | `scan` | 748 | 687 | 687 | 687 | 687 | 687 |
    | `dbm` 4000 restyles | 4766 | 5273 | 4765 | 4765 | 4765 | 4765 |
    | `naowh` 20 border style changes | 1 | 31 | 155 | 155 | 155 | 158 |
    | `skins` BugSack | 454 | 728 | 564 | 564 | 354 | 354 |
    | `skins` What's Training? | 1276 | 2146 | 1599 | 1599 | 1599 | 1599 |
    | `hotpaths` Forever Dungeon Journal tracker | - | 591 | 591 | 591 | 281 | 281 |

    Naowh Forever's segmented tab switches (one outer border, dividers between tabs) are new in
    3.0.0: older releases border every tab instead, so their warm numbers are not like for like.
    Since 3.0.0, Deadly Boss Mods' restyle builds no table per call (about 500 KB less per 4000).
    What's Training? runs one full pass per frame however often it calls `Refresh` (1000 calls in
    one frame are one pass); a pass runs about 11 % more Lua than 2.3.2 because of the checks 2.4.0
    added for its clear X, Filter button, menus and recipe rows.
    The row update was about 7 % slower from commit `4423fc7` (one skin lifecycle) on: `H.Texture`
    called `H.Allowed` for missing values too (36,000 calls per 100 updates instead of 6,000; a
    row's cells mostly have no icon). It returns at once for a missing value again, and the row
    update is now about 15 % faster than 2.4.0. Before 3.0.0's fix, Battleground
    Enemies' combat path was 15-20 % slower than 2.4.0 because of new `ns.IsShown` / `ns.IsSecret`
    calls and the version check in `ns.IsEnabled`; it now keeps its inline checks and Core caches
    the version answer.
  - In game: Debug Mode on, then `/eas perf`.
- **Target drift:** `python scripts/targets.py --addons <Interface/AddOns>` compares each installed
  target's TOC version with the version `docs/targets.json` says its skin was checked against;
  `--names` also lists names a changed skin reads that the new version lacks (a hint to read, not a
  verdict). It never reads Auctionator or the installed BattlegroundEnemiesFixed. After checking a
  skin against a new version, update its doc and its line in `docs/targets.json`.
- **CI:** `.github/workflows/checks.yml` runs the same `tests/run.py` on Lua 5.1 and 5.4, then
  packages. Its actions are pinned to commit SHAs (the tag in a comment); to update one, resolve
  the new tag with `gh api repos/<owner>/<action>/git/ref/tags/<tag>`.
