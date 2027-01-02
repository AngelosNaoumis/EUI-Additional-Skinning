# EUI Additional Skinning

<img src="curseforge/logo.png" alt="EUI Additional Skinning" width="160">

Extends **EllesmereUI** styling to supported third-party addons and adds optional borders and SharedMedia fonts.

## Supported addons

| Addon | What changes |
| --- | --- |
| [Angler's Field Guide](docs/skins/AnglersFieldGuide.md) | Journal and export windows, readable spellbook text, grey-edged buttons, bordered catch toast. |
| [Attune](docs/skins/Attune.md) | Main window, list, chain graph, zoom bar, search, and "Attune: Next" window. |
| [RestedXP and Disenchantry](docs/skins/AuctionTabs.md) | Auction house tabs and panel controls, with separate switches. |
| [RestedXP Guides](docs/skins/RXPGuides.md) | Guide window, step list and current step panels (classic guide layout). |
| [Profession Planner](docs/skins/ProfPlanner.md) | Profession toggle, planner window, controls and tabs. |
| [Auctionator](docs/skins/Auctionator.md) | Auction house tabs, panels, headers, rows, bag icons, and sell controls. |
| [BattlegroundEnemiesFixed](docs/skins/BattlegroundEnemiesFixed.md) | Enemy unit-frame borders, Health/Power dividers, trinket/objective/CC/DR icon borders; native roles and castbars kept. |
| [BugSack](docs/skins/BugSack.md) | Window shell, title-bar search and send button, the Send bugs dialog, flat bottom buttons, and tabs; BugSack's layout kept. |
| [Deadly Boss Mods](docs/skins/DeadlyBossMods.md) | Timer bars with unified outer borders and optional icon dividers; options, raid check, update and notes windows; info frame, range list and radar. |
| [EllesmereUI Bags](docs/skins/EllesmereUIBags.md) | Optional outer window border on bag, reagent bag, keyring, and bank frames (works without Naowh Forever). |
| [Forever Dungeon Journal](docs/skins/ForeverDungeonJournal.md) | Journal, settings, loot filter, favourites, Run Log and its dialogs and menus, and dungeon run tracker. |
| [GearQuest Forever](docs/skins/GearQuestForever.md) | Port of BeautifulSkins' flat dark window, popups, bordered tracker, and guide arrow. |
| [Hunter's Field Guide](docs/skins/HuntersFieldGuide.md) | Journal and export windows, readable text, grey-edged buttons, bordered toast and target panel. |
| [Naowh Forever](docs/skins/NaowhForever.md) | EllesmereUI palette, accent, font, window shells, item plates, HUD/item/aura/GCD/top-bar borders, Character/Inspect tab switches, and the pet XP bar (with the pet's level) below the XP bar. |
| [OneForAll](docs/skins/OneForAll.md) | Main frame, sections, secondary windows, AH "OFA" tab, HUD trackers/alerts/info bar/buff cards, and rarity borders. |
| [What's Training?](docs/skins/WhatsTraining.md) | Floating/settings/confirmation windows, spellbook and recipe-page controls, Train All button, squared icons, and dropdown menus. |
| [Whisper Messenger](docs/skins/WhisperMessenger.md) | Chat sidebar/corner button with unread whisper counter badge, Whisper Messenger's whisper pop-up and Shift-click to mark all read. |
| [Zygor Guides Viewer](docs/skins/ZygorGuidesViewerForever.md) | Guide viewer with panel fill and HUD border, font, accent, goal rows and icons; arrow colours or picture sheets (no border); bordered action buttons; hides its world map and auction house buttons (both options, on by default); hides WoW's quest tracker while the viewer shows (toolbar checkbox, off by default). Also its guide menu, settings, Gear Finder, gold and report windows, popups and menus. |

A skin's code runs only when its addon is enabled and loaded; otherwise it costs nothing.

### Damage Meter Card

A card with your own side of the fight in the look of EllesmereUI's damage meters: your DPS, your
pet's share, your skills, you against your target, the fight picker and a DPS gauge with your best
fight. **Show Solo** or **Show Everywhere**; it can hide EllesmereUI's damage meters where it shows
and show a threat meter under, over or beside itself. It can match the width of EllesmereUI's
damage meter, and other addons' frames attached to either meter can hide with it. Move it in
EllesmereUI's Unlock Mode. Off by default. Details:
[docs/DamageMeter.md](docs/DamageMeter.md).

## Requirements

- World of Warcraft Forever (interface `16001`).
- **EllesmereUI** 10.0 or newer with skin API 4 (required; with an older one no skin loads and `/eas` says why). **EllesmereUI Blizzard Skins+** (`EllesmereUIBlizzardSkin`) for window shells; without it, only Naowh Forever colours, fonts, and borders apply.

## Installation

1. Download the repository or a release ZIP.
2. Copy the `EUIAdditionalSkinning` folder into `Interface/AddOns`.

### Optional: SyntaxError UI profile

A matching EllesmereUI profile: import it from
[ellesmereui.com/preset/syntaxerrorui](https://ellesmereui.com/preset/syntaxerrorui).

### Optional: chat bubble style (`Tooltips.zip`)

[`Tooltips.zip`](https://github.com/AngelosNaoumis/EUI-Additional-Skinning/raw/refs/heads/main/Tooltips.zip) contains three chat bubble styles (`Tooltips-Gray+Dark - Recomended`, `Tooltips-Brown+Dark`, `Tooltips-Brown`):

1. Extract `Tooltips.zip` and copy the `Tooltips` folder from your chosen style into `Interface/` (next to `AddOns/`).
2. Restart the game (`/reload` does not pick up new texture files). Delete `Interface/Tooltips` to revert.

## Configuration

Open **EllesmereUI > Additional Skinning** (`/eas options`):

- **Global settings:** Master skinning toggle, **Enable Debug Mode**, **Default Window Border** & **Default HUD Border** (cog to pick **EllesmereUI Windows**, customize **Manual** borders, or turn **Off**), **Default button style** (**Game Menu**, the default, or **EllesmereUI windows**), and **Border EllesmereUI bags**.
- **Damage meter:** **Damage Meter Card** (its settings under the three dots: Show Solo or Show Everywhere, when it shows, session, width, skills, duel, gauge, Show Threat Meter and its Position, the row look, Anchor Point, Match EllesmereUI Meter Width and the two Attached Elements switches) and **Hide EllesmereUI Damage Meters** beside it (locked while the card is off). Changes apply at once.
- **Per-skin settings:** Each addon has an enable toggle (also synced with **Blizzard Skins+ > Window Skins > Third-Party Addons**) and a three-dot cog popup with only its applicable options (**Button Style**: Default, except OneForAll and Naowh Forever, which start on EllesmereUI windows; **Window Border**, **HUD Border**, **COMPONENTS**, skin-specific sections, and **Reset to Defaults**). Preferences remain editable even when the target addon is disabled.
- **Naowh Forever:** Appearance (font, colours, window shells, item plates, divider/button-border strength), **Window Border** / **HUD Border**, **SKINNED COMPONENTS**, **PET EXPERIENCE BAR**, and **Reset to Defaults** all live in its three-dot popup.
- **Bundled SharedMedia fonts:** Registers **EAS Gilroy Medium**, **EAS Gilroy SemiBold**, **EAS Quicksand SemiBold**, **EAS Adobe Blank 2** (draws no visible text, to hide a text element), and **SEUI Outfit Semibold** in `LibSharedMedia-3.0` (`SEUI Outfit Semibold` is skipped automatically if `SharedMedia_SyntaxErrorUI` is loaded).

## Commands

| Command | Does |
| --- | --- |
| `/eas` | Integration status and help |
| `/eas options` | Open the options page |
| `/eas on` / `off` | Toggle skinning (reload recommended) |
| `/eas refresh` | Re-apply active skins |
| `/eas euibags` | Toggle the EllesmereUI Bags outer border |
| `/easnf <cmd>` | Naowh Forever: `font`, `colors`, `shell`, `slots`, `edge [window\|hud] default\|windows\|off\|<0-4>`, `border <0-100>`, `button <0-100>`, `reset`, `debug [all]` |
| `/eas dump <frame\|mouse\|clear>`, `/eas probe <frame\|mouse>`, `/eas perf [off\|reset]`, `/eas attached` | Debug Mode diagnostics (off by default) |

## Compatibility

- Cosmetic only: post-hooks and alpha fades, never touches protected/forbidden frames, defers updates out of combat, and uses no `OnUpdate` loops or repeating timers.
- Uses EllesmereUI's public skinning API (`S.Shell`, `S.Panel`) plus guarded internal border hooks for **EllesmereUI Windows** and custom **Manual** styles.

## Development

- Addon payload: `EUIAdditionalSkinning/` (exact WoW load folder checked by `scripts/package.py`).
- Docs & tools: [CLAUDE.md](CLAUDE.md), [ARCHITECTURE.md](ARCHITECTURE.md), [SKIN-DEVELOPMENT.md](SKIN-DEVELOPMENT.md), [TESTING.md](TESTING.md), [docs/API.md](docs/API.md), [CHANGELOG.md](CHANGELOG.md), and [`curseforge/`](curseforge/).

```sh
python tests/run.py           # lint, Lua 5.1 compile, specs, tool tests
python tests/run.py --lua 5.4 # same checks on Lua 5.4
python scripts/package.py     # dist/EUIAdditionalSkinning-<version>.zip
```

## Licence and credits

Licensed under **GPL-2.0** ([LICENSE](LICENSE); earlier MIT-licensed portions keep their MIT notices).

- **EllesmereUI** provides the look and public skinning API; **Naowh Forever** is by Naowh.
- **GearQuest Forever** (`Integrations/GearQuest/*`, `Media/GearQuest`) and **Attune** (`Integrations/Attune/*`) include ports from **BeautifulSkins** by HeartOfD2 (MIT).
- The **RestedXP**, **Disenchantry** and **Profession Planner** skins were contributed by gigio-santin.
- The **Damage Meter Card** (`Integrations/DamageMeter/*`) is ported from the author's own Daylight UI plugin (AUI).
- The **Zygor Guides Viewer** skin takes its ideas and `goal.tga` from **Zygor Bridge** by riotinprogress (MIT). Its arrow sheets are from **Waypoint Tracker** by sanjaygbhat (MIT, resized) and **Questward** by Odigo (public domain); the Fluent navigation icon is by Microsoft (MIT).
- The **Font Awesome Free** icons (`Media/Zygor/fontawesome-*.tga`) are by Fonticons, Inc. under **CC BY 4.0**, not the GPL.
