# EUI Additional Skinning: project guide

EllesmereUI skins for Angler's Field Guide, Attune, Auctionator, BattlegroundEnemiesFixed, BugSack,
Deadly Boss Mods, Forever Dungeon Journal, GearQuest Forever, Hunter's Field Guide, OneForAll,
Profession Planner, RestedXP Guides, RestedXP's and Disenchantry's auction house tabs, What's Training?, Whisper Messenger, Zygor Guides Viewer and Naowh Forever, plus EllesmereUI Bags borders and a Damage Meter Card, in one addon
(WoW Forever, interface 16001). The list is `Core/Catalog.lua`. Cosmetic only, so
**runtime cost is the first priority**.

**Layout:** the repository's `EUIAdditionalSkinning/` folder is the addon, exactly what WoW loads
(the TOC, its Lua files, the `.tga` art and `.ttf` fonts in `Media/` that the code loads or the TOC names as its icon, and `LICENSE`, a copy of
the root one; `scripts/package.py` refuses anything else). Lua paths in the docs (`Core/Core.lua`, `Skins/<Addon>.lua`) are relative to it. Docs, `tests/`,
`benchmarks/` and `scripts/` stay outside it; run every command from the repository root. Locally,
`Interface/AddOns/EUIAdditionalSkinning` is a junction to that folder.

## Read this, not that

| Task | Read | Skip |
| --- | --- | --- |
| How it fits together | `ARCHITECTURE.md` | Every Lua file |
| Write a new skin | `SKIN-DEVELOPMENT.md`, `docs/API.md`, a frame dump | Other skins' Lua, `Engine/FrameWalk.lua`, `Art.lua`, `Controls.lua` internals |
| Change an existing skin | `docs/skins/<Addon>.md`, then the section of `Skins/<Addon>.lua` it names | The rest |
| The Damage Meter Card | `docs/DamageMeter.md`, then `Integrations/DamageMeter/<file>` it names | Skin docs |
| Naowh Forever styling | `ARCHITECTURE.md` "Naowh Forever", then `Integrations/NaowhForever/Runtime.lua` by section | Frame-skin docs |
| Look up a helper | `docs/API.md` (signature, purpose, file:line) | Whole files |
| Reach EllesmereUI or pick a colour | `Engine/EUI.lua` (`ns.EUI`), `Engine/Palette.lua` (`ns.Palette`) | EllesmereUI's source |
| Write or fix a test | `TESTING.md` | Other specs' fakes |
| A target's frames and hooks | Debug Mode on (Skins page), `/eas dump <Frame>`, `/reload`, `python scripts/read_dump.py <Frame>` | Guessing keys, the target's source |
| What draws over a window | Debug Mode on, `/eas probe <Frame|mouse>` | Inferring from screenshots |
| Why a frame doesn't hide with a meter | Debug Mode on, `/eas attached` | Guessing anchors |
| Real cost in game | Debug Mode on, `/eas perf` | Mock timings alone |

## Commands

```sh
python tests/run.py                                    # lint, Lua 5.1 compile, specs, tool tests: after every change
python tests/run.py --lua 5.4                          # same on 5.4
python tests/run.py --spec <name>                      # compile, then only tests/<name>_spec.lua (repeatable)
python scripts/mutations.py                            # each tests/mutations.json break must fail its spec: before a release
python scripts/targets.py --addons <AddOns> --names    # installed targets vs docs/targets.json: after addon updates
python scripts/new_skin.py <AddonFolder> --label "X"   # skin + spec + doc + catalog + TOC
python scripts/api_index.py                            # after changing any ns.* / H.* function or its comment
python scripts/benchmark.py <auctionator|bge_combat|dbm|hotpaths|menus|naowh|scan|skins> --before <copy>   # after per-pass or hook changes
python scripts/package.py                              # before a release
```

Tests need `lupa` (`pip install lupa`; on a Python without wheels: `LUPA_NO_LUAJIT=true`, which
still needs a C++ compiler). Without a wheel or a compiler (Python 3.15 on Windows), prefix the
command with `uv run --no-project --python 3.13 --with lupa` (TESTING.md).

## Rules and what enforces them

| Rule | Enforced by |
| --- | --- |
| Lua 5.1 only: no `goto`, `//`, bitwise operators; at most 60 upvalues per function, 200 locals in scope. | `tests/run.py` compiles every file with 5.1 |
| Each `ns.Skin` handler captures at most 50 upvalues. | `tests/limits_spec.lua` |
| ASCII, 4-space indent, no tabs or trailing whitespace, final newline. | `lint.py` [format] |
| No globals WoW Forever lacks (`GetItemInfo`, ...): use the `C_` form. | `lint.py` [forever-global] |
| No `OnUpdate` scripts or repeating timers in skins; hooks and events only. | `lint.py` [polling] |
| Skins don't handle combat themselves (`ns.Skin`/`ns.SkinModule` sessions defer passes). | `lint.py` [combat] |
| Visual only: post-hooks (`H.Hook`, `H.Script`), never `SetScript` on a target's frames, never replace a target's callbacks, fade art with alpha. **Factory exceptions:** Naowh Forever and OneForAll wrap selected factories and preserve their return values; OneForAll also wraps its gear planner's `paintSlots` to keep a known item quality (ARCHITECTURE.md), and GearQuest Forever calls `Tracker:Refresh` once after a font change so rows are laid out again (`docs/skins/GearQuestForever.md`). Zygor Guides Viewer writes values into Zygor's active style table (`ZGV.CurrentSkinStyle`, never its saved settings) and, when the player asks, hides Zygor's world map and auction house buttons and, while its guide viewer shows, WoW's quest tracker (EllesmereUI Quest Tracker's `_EQT_SetSuppressed`, else `ObjectiveTrackerFrame` out of combat; `docs/skins/ZygorGuidesViewerForever.md`). The Damage Meter Card's Attached Elements switches, when the player turns them on, `Hide()` and `Show()` other addons' frames anchored to a meter (`docs/DamageMeter.md`). Whisper Messenger's Hide Original Button setting, on by default, `Hide()`s Whisper Messenger's own chat icon (`WhisperMessengerToggleIcon`; alpha 0 while it is protected in combat) because the skin draws its replacement; while it is hidden, Whisper Messenger's whisper pop-up (a child of that icon) is re-parented to our button and its anchors to the icon are placed on ours (clear of the sidebar, top-aligned), and a Shift-click on our button calls that icon's own `OnClick` handler to mark all read (`docs/skins/WhisperMessenger.md`). | `lint.py` [setscript]; review |
| Reject protected and forbidden frames (`H.Allowed` first). OneForAll handles inherited protection out of combat within target windows and skips explicitly protected controls. The Damage Meter Card's Attached Elements hide and show frames with inherited protection out of combat only, and skip explicitly protected ones. Zygor's Hide Quest Tracker changes Blizzard's `ObjectiveTrackerFrame` out of combat only (held until combat ends) and skips it when explicitly protected. | `H.Scan` skips them; review |
| Every skin is a catalog entry plus `ns.DefineSkin`; never add option rows by hand. | `tests/options_spec.lua` |
| Every skin has `docs/skins/<Addon>.md` and a spec that loads it; `docs/API.md` matches the code. | `lint.py` [docs] |
| Only `Engine/EUI.lua` touches EllesmereUI directly (`_G.EllesmereUI`, `EllesmereUIDB`, `_` fields, WSkin, its media paths); everything else calls `ns.EUI`. A new internal gets one guarded function there and a line in `EUI.INTERNALS`. | `lint.py` [eui] |
| Our state about another addon's frames lives in weak tables keyed by the frame, never as fields on it (lint flags `_eui*`, `euias*`, `gq*` and `<name>Skin*`). Exception: a texture we add to a button that `S.Button(button, keepKeys)` must keep is a field named `eui*` (no underscore), because keepKeys names regions by field. | `lint.py` [state] |
| Colours come from `ns.Palette` (panel, accent, the shared shades in `Palette.SHADES`, brightness, contrast, text readability); no per-skin shade amounts, panel or accent fallbacks or luminance formulas. | Review |
| Fixed text and icon greys are named in `Palette.GREYS` and read with `Palette.Grey(name)`, never written as numbers in a skin. | `lint.py` [grey] |
| Every behaviour has a spec assert, and breaking it once on purpose makes one fail. Record the break in `tests/mutations.json`. | Review; `scripts/mutations.py` |
| No secret-value comparisons or arithmetic (12.x combat data). | Judgment |
| Auctionator's repository asks AI tools not to use it as a reference: work from its frames. | Judgment |
| BattlegroundEnemiesFixed: use the GitHub version (github.com/rbgdevx/battleground-enemies-fixed, GPL-2.0, no AI restriction) as the reference. Its code may be used (this addon is GPL-2.0 too): keep its copyright notice with any copied code and name it in README's credits. | Judgment |
| This addon is GPL-2.0. Code or art taken from elsewhere needs a GPL-2.0-compatible licence (MIT, BSD, GPL-2.0); keep its notice in the file. Exceptions: the Gilroy fonts (`Media/Fonts/Gilroy-*.ttf`) are bundled under the author's own commercial licence, noted in `LICENSE`; the Font Awesome Free icons (`Media/Zygor/fontawesome-*.tga`) are CC BY 4.0, noted in `LICENSE` and README's credits; and the Quicksand, Outfit and Adobe Blank 2 fonts are bundled unmodified under the SIL Open Font License 1.1, its full text in `LICENSE`. Don't add other non-free files. | Judgment |

Exceptions: a tag on the line or the line above, naming who and why; an optional date expires it.
Keys: `format`, `forever-global`, `polling`, `combat`, `setscript`, `docs`, `eui`, `state`, `grey`, `global`.

```lua
local t = C_Timer.NewTicker(1, Poll) -- lint-allow: polling until 2026-12-31 by Angelos: Foo has no event for this yet
```

## Initialization rules (easy to break)

- `Core/Catalog.lua` loads first; a skin's code runs only from its factory, never at file load.
- The folder name must sort before `NaowhForever`, and the TOC must never list `NaowhForever`, a
  Naowh module or any addon that depends on them in `Dependencies` or `OptionalDeps`: the Naowh
  factories are wrapped at NaowhForever's `ADDON_LOADED`, before its modules build frames.
- `EllesmereUI` is the only hard dependency. Don't add target UI addons to `OptionalDeps` (`SharedMedia_SyntaxErrorUI` is listed only so `Core/Media.lua` can skip registering its duplicate font when loaded).
- Register shared lifecycle listeners with `ns.OnEvent`. Keep client-filtered unit events on their own frame.
- Keep every new entry point behind `ns.IsEnabled` (Naowh: `NS.Live()`). The replaced addons
  are not detected; they must be disabled.
- Settings live in `EUIAdditionalSkinningDB` and apply after `/reload`; options pages say so.

## Common pitfalls

- `x and false or nil` is always `nil` in Lua: write the `if`.
- Enable state is cached per character for the session (it can't change without a reload).
- Read a target's shown state with `ns.IsShown` / `ns.IsVisible` and secret checks with
  `ns.IsSecret` / `ns.IsPlain` / `ns.PlainNumber` (Core); don't write `issecretvalue` checks by hand.
  Exception: a measured combat hot path (BattlegroundEnemiesFixed's frame updates) keeps inline checks.
- `GetLeft()` and friends are nil until layout: measure in `after`, mark done only then.
- A global hook (`UIDropDownMenu_AddButton`, `PanelTemplates_*`) runs for the whole UI: return at
  once unless the frame is yours.
- Fake frames in `tests/support.lua` only have the methods listed there: add one when a spec needs it.
- `GetAddOnInfo` knows an installed addon before it loads; mocks must too (`T.enabled`), or the
  per-session enable-state cache records "not enabled".
- A frame that clips its children cuts off a border drawn on its own children: border it from
  beside (`Engine/Borders.lua` `ns.GetOrCreateClipHost`).
- Size is not a window test for HUD elements; EllesmereUI's window engine key is a better one.
- A frame this addon creates inside a target's window (a border host, hull, backdrop) must go in
  `ns.OwnFrames` (Naowh `ours`): otherwise the window's skin walks into it and styles it (Attune
  painted our border's backdrop frame as a panel over the whole window).
- An addon drawn for a light page (parchment, spellbook) uses dark text: on EUI's dark shell call
  `H.Readable` on its FontStrings, and never paint a fill over its panels (fade the page art).
- Code that inspects arbitrary frames (dev tools, `EnumerateFrames`) meets restricted frames whose
  getters return secret values: even `if f:IsVisible()` is an error that taints. Read them only
  through `Engine/Dev.lua`'s helpers (`ns.SafeRead`, `ns.EachFrame`: `pcall` plus `issecretvalue`
  on every result) and treat a secret as unknown.
- A skin's `hooks` / `setup` runs on every pass unless guarded (`setup` runs once; `hooks` in autoControls runs per pass unless using `H.Hook`).
- Every skin runs on one session (`ns.Skin` or `ns.SkinModule`): no `PLAYER_REGEN_ENABLED`
  listener or `module.combatDeferred` flag in a skin; use the session's hold or `C.Defer(key, fn)`.
  **Exception:** `Skins/EllesmereUIBags.lua` is a border overlay for an EllesmereUI module, not a
  catalog skin: it has its own `euiBags` toggle, registers its listeners at file load (they return
  at once while the toggle is off or EllesmereUI Bags is absent) and defers with `ns.AfterCombat`,
  which exists only for it. Don't use `ns.AfterCombat` in a skin.
- A one-pixel line with pixel-grid snapping on can round to nothing at a fractional position:
  size line textures with `ns.PixelLine`, never `1` plus `SetSnapToPixelGrid(true)`.
- A `local function` used by an earlier function must be declared above it (or forward-declared
  with `local Name` and defined as `function Name()`); otherwise the call hits a nil global.
- Lines drawn on a button's own layers sit below any child frame of that button, such as
  EllesmereUI's button background frame, and can vanish (Field Guide compact buttons). Keep
  EllesmereUI's own button border (it is on a frame above the background), or draw from a host
  frame above the button's children.
- `ns.ValidFrame` rejects our own frames (`ns.OwnFrames`): don't use it to check a host we create.
- EllesmereUI's API uses methods: `EUI:RefreshPage()`, `EUI:InvalidateModulePageCache(key)`.

## Compatibility risks (all guarded; check after an EllesmereUI or Naowh Forever update)

- EllesmereUI internals all live in `Engine/EUI.lua` and are listed in `EUI.INTERNALS`; `/eas` names
  any that went missing. EllesmereUI older than `EUI.MIN_VERSION` (10.0), or a skin facade older than `EUI.MIN_SKIN_API` (4), loads no skin, and chat and `/eas` say so. They are
  `_ModuleNS` (the window engine `WSkin`: `FFD`, `AtlasBorder`, `ButtonBorder`, `ButtonBorderColor`,
  `RefreshBorders`), `PP.GetBorders` and `_bdBorderData` (border frames), and `BorderPxSliderCfg`/`BorderOffsetRowCfgs` (manual border controls, checked only while EllesmereUIOptions is loaded).
  Border constants (`BORDER_STEP_OF_LABEL`, `ELLESMERE_GREEN`, `RESKIN.BRD_ALPHA`) and border calls
  (`HideBorderStyle`, `SetBorderStyleColor`, the `sepV` divider) are read through `ns.EUI` too, each with a fallback. Main window shells and borders use the public `S.Shell` (`apiVersion = 4`) primitive; `Engine/Controls.lua` uses `ns.SetNativeButtonPartsShown` for Game Menu button toggling. Field Guide panels use the public `S.Panel` primitive.
- Whisper Messenger's whisper pop-up for its button: the card is found as the child of `WhisperMessengerToggleIcon` with two or
  more FontStrings and a Button; without it the button has no pop-up.
- EllesmereUI Chat internals for the Whisper Messenger button (`ns.EUI.ChatFrameData`, `ns.EUI.ChatSettings`):
  `_chatCFD(ChatFrame1)` (`sidebar`, `_iconChainOrder`, `*Btn`) and `_ECHAT_DB.profile.chat`; without them it uses the chat corner.
- The Game Menu button style (`ns.EUI.ApplyGameMenuBorder`): `_applyBlizzardConfiguredBorder`, the `popupMenuButton*`
  settings, and `Engine/Borders.lua` `ns.SetNativeButtonPartsShown` (`Engine/Controls.lua`).
- Naowh Forever internals: the factories `Runtime.lua` wraps (ARCHITECTURE.md "Naowh Forever"), and for the
  pet XP bar (`PetXP.lua`) `XPBarLook.Pet`, `XPBarColor`, `NaowhForeverXPBar` and its `pet`/`petBack` textures and `pct` font string; for `Layout.lua`
  `Training.BeastsView.Draw`, `Training.View.body` and `Journal.Home.Build`.
- EllesmereUI Damage Meters internals for the Damage Meter Card (`ns.EUI.SetDamageMetersHidden`,
  `DamageMeterSettings`, `DamageMeterBarTexture`): `_ModuleNS.EllesmereUIDamageMeters` `ToggleDMWindows`
  and `_toggleHidden`, `EDM.DB()` and `_dmInternals.GetBarTexturePath`; without them the hide option is
  locked and the card uses its own look. Match EllesmereUI Meter Width and Attached Elements read the
  window frames by name (`EllesmereUIDMFrame<i>`, `ns.EUI.DamageMeterWindow`) and window 1's saved
  width (`EDM.DB().windows[1].width`); Attached Elements also reads Unlock Mode's links
  (`EllesmereUIDB.unlockAnchors`, `_unlockRegisteredElements` `getFrame`; `ns.EUI.UnlockAnchoredFrames`), and post-hooks
  `RegisterUnlockElements` to watch windows made after login (`ns.EUI.AfterUnlockRegistered`).
- EllesmereUI Bags internals for the keyring window's border (`ns.EUI.AfterBagsKeyringClick`):
  `EUI_MainBagFrame:SyncHeaderIcons` (post-hooked) and `_keyringBtn` (its `OnClick` post-hooked);
  without them the keyring window, built after login, gets no border.
- Attune (`Integrations/Attune/*`, ported from BeautifulSkins_Attune, MIT, HeartOfD2) reads Attune internals
  listed in `Integrations/Attune/Adapters/AttuneCompat.lua` (`Attune_MainFrame`, `AttuneBronzeChrome`,
  `Attune_Line*`/`Attune_Node_*`, `Attune_DB`, `Attune_Data`, `AttuneLang`, `Attune_Select`,
  `Attune_ApplyGraphZoom`, `Attune_PathForAttune`, `AttuneNextFrame`, `AttuneQuestDetail`,
  `attunelocal_resultHolder`).
- Zygor Guides Viewer (`Skins/ZygorGuidesViewerForever.lua`) reads Zygor internals through `_G.ZGV`:
  `CurrentSkinStyle`, `Frame:ApplySkin`, `Frame.Border` buttons, `Frame.stepFramePools`, `Tabs.Pool`,
  `ProgressBar`, `Pointer.ArrowSkins`, `ActionBar.ButtonOverlayPool`/`ReanchorButtons`,
  `MapCoords.SetupMapButtons`/`MapButtonFrame`, `Gold.Appraiser.MakeOptionsButton`/`AuctionButtonFrame`,
  `DoUpdateFrame`, the `SKIN_UPDATED` and `ZGV_FRAME_VISIBILITY` messages and `Frame.Border.Toolbar.GuideShareButton`
  (the Hide Quest Tracker checkbox's anchor), and for its other windows (`Integrations/Zygor/Windows.lua`)
  `GuideMenu`, `ItemScore.GearFinder`, `Goldguide`, `Gold.Appraiser`, `BugReport` and `PopupHandler.popups`
  (frame map in its doc).
- Deadly Boss Mods' windows (`Integrations/DeadlyBossMods/Windows.lua`) are found by name (`DBM_GUI_OptionsFrame`
  and its `ShowTab`, `DisplayFrame`, `DisplayButton`; `DBMRaidChecksFrame`, `DBMNotesEditor`, `DBMUpdateReminder`,
  `DBMInfoFrame`, `DBMRangeCheck`, `DBMRangeCheckRadar`); a missing one keeps DBM's look.
- EllesmereUI Quest Tracker's `_EQT_SetSuppressed(key, on)` (`ns.EUI.SetQuestTrackerSuppressed`), for Zygor's Hide Quest
  Tracker; without it the skin hides Blizzard's `ObjectiveTrackerFrame` itself.
- `Engine/Dev.lua` (`/eas dump`, `probe`, `perf`) ships in the package; the commands work only with Debug
  Mode on (`ns.DebugMode()`, Skins page) and do no work otherwise.
- Commands: `/eas` and `/easnf` (Naowh Forever) only; one handler each (`core_spec` checks).

## Acceptance for a skin

Zero cost while its addon is absent or it is switched off; hooks and events only, no per-pass
allocations, values compared before writing; no taint; follows EUI's style for a Blizzard host
window; switchable from its options row (reload offered); doc and spec complete; checked in game.

## Keeping docs current

Update the skin's doc with the code, `docs/API.md` with `api_index.py`, and `CHANGELOG.md` per
release in Keep a Changelog form (`## [x.y.z] - date`, Added/Changed/Removed/Fixed, compare links). `curseforge/description.html` (HTML for CurseForge's editor) and `curseforge/logo.png` are the
CurseForge page, and `curseforge/changelog.html` is the player-facing changelog of the latest release (no internals); keep them true to the addon (`tests/test_curseforge.py` checks every skin is named)
and upload them by hand when they change. The logo and `Media/Icon.tga` are the same image. When a mistake is
corrected in review, add the rule here, and a lint check if it can be enforced.
