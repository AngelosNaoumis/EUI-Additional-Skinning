# EUI Additional Skinning

<img src="curseforge/logo.png" alt="EUI Additional Skinning" width="160">

Skins some EllesmereUI functions and additionally skins the addons below.

## Supported addons

| Addon | What changes |
| --- | --- |
| [Auctionator](docs/skins/Auctionator.md) | Modern auction house: Auctionator's tabs join the native tab row; the four Auctionator tabs share the native backdrop with styled headers, rows, bag icons and sell controls. Follows EUI's auction house window style (stock under the Blizzard or Classic look); the legacy `AuctionFrame` keeps a softer style. |
| [Naowh Forever](docs/skins/NaowhForever.md) | EllesmereUI's palette, accent and font; window shells; the border of your EllesmereUI main action bar on items, HUD elements, trackers, aura and GCD icons, the focus cast bar and the top bar; dark item plates. |
| EllesmereUI Bags | An optional outer border for the bag, reagent bag and bank. Works without Naowh Forever. |
| [Attune](docs/skins/Attune.md) | Windows, graph nodes, tree rows. |
| [BugSack](docs/skins/BugSack.md) | Window, tabs, buttons. |
| [GearQuest Forever](docs/skins/GearQuestForever.md) | Port of BeautifulSkins' GearQuest skin: flat dark window, light text, flat backdrops and controls, popups, and the EllesmereUI quest tracker look for its tracker. |
| [Angler's Field Guide](docs/skins/AnglersFieldGuide.md) | Fishing journal and export window: EllesmereUI shell, readable text, panels and controls; catch entries, tabs, map content and icons kept. |
| [Hunter's Field Guide](docs/skins/HuntersFieldGuide.md) | Journal and export window: EllesmereUI shell, readable text, panels and controls; beast entries, tabs and icons kept. |
| [BattlegroundEnemiesFixed](docs/skins/BattlegroundEnemiesFixed.md) | Enemy unit-frame borders, Health/Power dividers, visible trinket/objective/respawn and CC/DR icon borders; target/focus recolour the existing outer border. Role, raid-target and castbar visuals remain native. |
| [Deadly Boss Mods](docs/skins/DeadlyBossMods.md) | Timer bars only: one configured border around each pooled bar and its visible icons, with optional matching dividers; warnings and DBM options are untouched. |
| [Forever Dungeon Journal](docs/skins/ForeverDungeonJournal.md) | Journal, settings, loot filter and favourites windows. |
| [OneForAll](docs/skins/OneForAll.md) | Main frame, its sections and secondary windows, rarity borders. |
| [What's Training?](docs/skins/WhatsTraining.md) | Window, spell icons, scroll bar. |

A skin's code runs only when its addon is enabled and loaded; otherwise it costs nothing.

## Requirements

- World of Warcraft Forever (interface 16001).
- **EllesmereUI** (required). **EllesmereUI Blizzard Skins+** (`EllesmereUIBlizzardSkin`) for the
  window skins; without it only the Naowh Forever colours, fonts and borders apply.

The CurseForge page's logo and description live in [`curseforge/`](curseforge/): `logo.png` and
`description.html` (paste it into the description editor's Source view).

## Installation

1. Download the repository (Code > Download ZIP) or a release ZIP.
2. Copy its `EUIAdditionalSkinning` folder into `Interface/AddOns`. That folder is the whole addon;
   everything else in the repository is for development.

### Optional: chat bubble style (`Tooltips.zip`)

`Tooltips.zip` holds three chat bubble styles. Pick the one you prefer:

| Folder in the zip | Style |
| --- | --- |
| `Tooltips-Gray+Dark - Recomended` | Gray border, dark background (recommended) |
| `Tooltips-Brown+Dark` | Brown border, dark background |
| `Tooltips-Brown` | Brown |

1. Extract `Tooltips.zip` and open the style folder you chose.
2. Copy the `Tooltips` folder inside it into `Interface` (next to `AddOns`, not inside it), so you
   end up with `Interface/Tooltips/ChatBubble.tga` and `Interface/Tooltips/ChatBubbleVertical.tga`.
3. Restart the game (a `/reload` does not pick up new texture files).

To switch styles, replace the `Interface/Tooltips` folder with another style's. To go back to the
default look, delete `Interface/Tooltips`.

## Configuration

EUI's options panel has an **Additional Skinning** section (`/eas options`):

- **Skins:** the master switch, **Enable Debug Mode** (off by default), **Default button style**,
  **Default border source**, and one compact row per addon: its enable toggle and an EllesmereUI three-dot settings button.
  The three-dot button stays available when the skin or target addon is disabled, so preferences
  can be prepared before enabling it. Each skin also has its own toggle on EUI's Window Skins page
  (Third-Party Addons, "EUI Additional Skinning - ..."); a skin runs only when both are on.
- **Per-skin three-dot settings:** only applicable controls are shown. Button skins expose
  **Button Style**. Every skin exposes **Border Source** (**Default** inheriting **Default border source**, **EllesmereUI Windows**, or **Manual** with custom border controls). BattlegroundEnemiesFixed and DBM component switches live
  here instead of expanding the main page. Every configurable popup has a confirmed
  **Reset to Defaults** action.
- **Naowh Forever:** its appearance, components, borders, manual border controls and bulk actions
  are consolidated into the Naowh three-dot popup; the old separate settings page was removed.
  **Enable All** / **Disable All** keep the manual border, while **Reset to Defaults** clears it.
  By default, Naowh Forever inherits **Default border source** (**EllesmereUI Windows**) instead of Action Bar 1.
- **EllesmereUI 10 window borders:** use **Window Skins > Global Settings > Border Style** for
  the character sheet, merchant, quest window, world map and third-party window shells.
  Naowh Forever 1.7 windows keep their own edge, shadow and EllesmereUI corner radius.
- **General:** **HUD Borders** lets HUD skins default to **EllesmereUI Windows** or a custom **Manual** border.
- **EllesmereUI:** **Border EllesmereUI bags** controls the optional outer edge (inheriting the border source). Manage Blizzard windows and EllesmereUI Friends in EllesmereUI itself.

**Button style** (takes effect at once): **EllesmereUI windows** (default) keeps the window skins'
dark grey button; **Game Menu** draws the buttons like EllesmereUI's Game Menu buttons, in your
EllesmereUI **Popup Menu** button colour and border settings, with no black edge around them. **Default button style** (under
General) sets it for every addon; each applicable skin's three-dot popup can choose **Default**,
**EllesmereUI windows** or **Game Menu**.

Buttons keep their addon's own font and size.

## Commands

| Command | Does |
| --- | --- |
| `/eas` | Each integration's state |
| `/eas options` | Open the options section |
| `/eas on` / `off` | Master switch (reload for a clean result) |
| `/eas refresh` | Re-apply the active skins |
| `/eas euibags` | Toggle the optional EllesmereUI Bags outer border (reload to apply) |
| `/easnf <command>` | Naowh Forever: `font`, `colors`, `shell`, `slots`, `borders`, `edge default\|windows\|<0-4>` (a number sets a solid manual border of that size), `border <0-100>`, `button <0-100>`, `reset`, `debug [all]` |
| `/eas dump <frame|mouse|clear>`, `/eas perf [off|reset]` | Debug Mode only. For writing skins: frame maps, in-game pass timings |
| `/eas probe <frame|mouse>` | Debug Mode only. Diagnostic: the textures drawn over a window (or under the cursor), top first, with strata, level, layer, alpha, colour and owner; saved for `read_dump.py "probe <frame>"` |

With Debug Mode off the developer commands only say how to turn it on, and `/eas` help leaves them
out.

## Compatibility

- Visual only: post-hooks and alpha fades; protected and forbidden frames are never touched; work
  is deferred through combat. No `OnUpdate` scripts or repeating timers.
- Naowh Forever skinning starts when the target is loaded and EllesmereUI grants its skin facade.
  The integration wraps shared drawing functions for Naowh's flat "Naowh" look.
- Custom borders use guarded EllesmereUI integration points for **EllesmereUI Windows** borders and custom border styles across Naowh Forever and the three
  EllesmereUI Bags frames. Third-party windows use the documented skin facade.

## Development

| Path | What |
| --- | --- |
| `EUIAdditionalSkinning/` | The addon: exactly what WoW loads (`scripts/package.py` checks) |
| `docs/`, `*.md` | Documentation |
| `tests/`, `benchmarks/`, `scripts/` | Specs, benchmarks and tools (run from the repository root) |

[CLAUDE.md](CLAUDE.md) (start here), [ARCHITECTURE.md](ARCHITECTURE.md),
[SKIN-DEVELOPMENT.md](SKIN-DEVELOPMENT.md), [TESTING.md](TESTING.md), [docs/API.md](docs/API.md),
[CHANGELOG.md](CHANGELOG.md).

```sh
python tests/run.py           # lint, Lua 5.1 compile, specs, tool tests
python tests/run.py --lua 5.4 # the same checks under Lua 5.4
python scripts/benchmark.py scan --before <older-addon-copy>
python scripts/package.py     # dist/EUIAdditionalSkinning-<version>.zip
```

## Credits and licence

MIT ([LICENSE](LICENSE)).

- **EllesmereUI** provides the look and the public skinning API; **Naowh Forever** is by Naowh.
- The GearQuest Forever skin and its arrow art (`EUIAdditionalSkinning/Media/GearQuest`) are ported
  from **BeautifulSkins** by HeartOfD2 (MIT); its copyright and licence notice is kept in
  `EUIAdditionalSkinning/Integrations/GearQuest/Kit.lua`.
