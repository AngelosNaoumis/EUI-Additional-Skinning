# Attune

`Skins/Attune.lua`, `Integrations/Attune/*` · tests: `attune_spec`, `attune_extras_spec`

## Scope

Ported from `BeautifulSkins_Attune` (MIT, Copyright (c) 2026 HeartOfD2; full notice in `Integrations/Attune/Core.lua`), wired to EllesmereUI's live accent, panel colour, and font through `ns.SkinModule` (`runInCombat`: Attune's frames are not protected):

- **Window (`Integrations/Attune/Skin/Window.lua`):** EllesmereUI native window shell & border (`S.Shell` on `Attune_MainFrame` with 1px flat border fallback), custom header with logo, title, `Attunes` / `Results` segmented switch, Next window toggle, Attune options button, and close button; bottom status strip with resize grip and `Survey` button; upward-opening `Attune_SurveyMenuFrame`; window scale (70–130 %).
- **List (`Integrations/Attune/Skin/Tree.lua`):** themed decoration frames per TreeGroup row (icon, level range, progress percentage or green check, section chevrons and counts), thin scrollbar, draggable divider, and `Hide Icon View` option.
- **Chain (`Integrations/Attune/Skin/Graph.lua`):** flat cards with status stripe, edge, icon frame, completion check, and guild badges (`Modern` or `Attune Classic` status schemes); crisp connectors at `Fine` / `Normal` / `Strong` weight with closed corners; `OR` pills; `Attune_SideBox` / `Attune_FollowBox`; custom chain header card (icon, name, level/size/faction/class tags, progress bar, description) with optional dungeon art `Banner`, `Background`, or `Off`.
- **Zoom (`Integrations/Attune/Skin/Zoom.lua`):** pill zoom bar (`-`, `%`, `+`, `Fit`) replacing Attune's slider; 10–150 % (`Zoom Above 100 %`), Ctrl + mouse wheel zoom, saved zoom restored after login.
- **Will not do (`Integrations/Attune/Skin/SkipCheck.lua`):** pill checkbox matching the zoom bar.
- **Search (`Integrations/Attune/Search/Index.lua`, `Integrations/Attune/Search/SearchUI.lua`):** search strip above the list, result overlay with filter chips (`All`, `Attunements`, `Quests`, `NPCs`, `Items`, `Zones`), `Only open` toggle, accent match highlighting (accent/umlaut folding), status dots, keyboard navigation, jump with vertical scroll, pulse and edge arrow, and chain card marking/dimming.
- **Details & rewards (`Integrations/Attune/Skin/Detail.lua`):** `AttuneQuestDetail` panel (sheet, map box, +/- buttons, quality-tinted reward frames), `AttuneQuestRewardFrame`, and `AttuneGiverTip`. Attune refills both panels once quest and item data load and ends every fill by sizing the content (`rewardChild`, `content`); a post-hook on that `SetHeight` restyles them, with no timer.
- **Results (`Integrations/Attune/Skin/Results.lua`):** `attunelocal_resultHolder` with zebra stripes, thin scrollbars, and themed AceGUI controls/labels.
- **Attune: Next (`Integrations/Attune/Skin/NextWindow.lua`):** flat background, configured HUD border (`"Attune", "hud"` with 1px flat fallback), title bar, close/minimize glyphs, and accent row highlight.

## Settings (three-dot menu on the Attune row)

| Section | Setting | Default |
| --- | --- | --- |
| Status | Status Colors | Modern |
| Window | Window Scale | 100 % |
| Window | Hide Icon View | On |
| Chain | Line Weight | Normal |
| Chain | Dungeon Picture | Banner |
| Chain | Zoom Above 100 % | On |
| Search | Mark Matches in the Chain | On |
| Search | Only Open Steps | Off |

The active search filter (`searchFilter`) and chain zoom (`zoom`) are also persisted under `EUIAdditionalSkinningDB.skinSettings.Attune`.

## Frame map

See `Integrations/Attune/Adapters/AttuneCompat.lua` for the full contract of Attune globals, frames, fields, and `hooksecurefunc` entry points (`Attune_MainFrame`, `AttuneBronzeChrome`, `Attune_SurveyMenuFrame`, `Attune_GraphRoot`, `Attune_Node_*`, `Attune_Line1/2/3_*`, `Attune_OrLabel_*`, `Attune_SideBox`, `Attune_FollowBox`, `AttuneSkipCheck`, `AttuneQuestDetail`, `AttuneQuestRewardFrame`, `AttuneGiverTip`, `attunelocal_resultHolder`, `AttuneNextFrame`, etc.).

## Decisions

- **Private sub-namespace (`ns.AttunePort`):** keeps BeautifulSkins_Attune's `Theme`, `Kit`, `Skin`, `Attune`, `Search`, and `Modules` separate from EUI Additional Skinning's own `ns.Skin` and `ns.Modules`.
- **Lazy activation:** `Integrations/Attune/*.lua` files register modules and tables without creating frames, registering events, or hooking Attune until `Skins/Attune.lua`'s `ns.SkinModule` installs once Attune is loaded and enabled. `P.Install` sets up hooks once; each session pass runs `P.Refresh` (live check and full restyle).
- **Chain header level:** the card covers Attune's own title, icon and description, so its level is taken from their frames (Attune 52 nests the title three levels below the scroll content).
- **Done badge text:** dark or white, whichever reads better on the badge's green fill (`Palette.TextOn`); the port's fixed dark green is gone.
- **EUI live bindings:** `Integrations/Attune/Theme.lua` derives `bg`, `bgAlt`, `control`, `inputBg`, `canvasBg`, `accent`, and fonts live from `S.GetPanelColor()`, `S.GetAccentColor()`, `S.GetFont()`, and `S.OnLooksChanged()`.
- **Native window border (`Engine/Borders.lua`):** `Integrations/Attune/Skin/Window.lua` attaches the public `S.Shell(host, {noTopBar = true})` chrome, registers the resulting border host via `ns.NativeWindowBorder` in `ns.OwnFrames`, and suppresses `w.back`'s fill and 1px edge while native `S.Shell` is active.
- **Game Menu button style (`Core/Catalog.lua` & `Integrations/Attune/Kit.lua`):** `Attune` sets `buttons = true` so users can choose **Window** or **Game Menu** button styling; when set to `"gamemenu"`, `Kit.Button` delegates to `ns.S.Button(b)` and hides its flat backdrop/border, refreshing all live buttons on `RefreshButtonStyle`.
- **ASCII source:** UTF-8 glyphs (`·`, `–`, `…`, and umlaut folding tables in `Search/Index.lua`) are encoded as Lua byte escapes so `scripts/lint.py` passes cleanly.

## Known limits

- Mock specs verify module activation, settings, zoom, search, and frame decoration logic offline; visual layout and in-game behaviour require verification in the WoW Forever client.

## History

- 2.0.0: initial scoped skin.
- 2.4.0: replaced with a 1:1 port of `BeautifulSkins_Attune` (MIT, HeartOfD2).
- 3.2.1: status colours repaint when picked or reset; an expanded search group (up to 150 rows) shows no "+N more" row.
- 3.3.0: checked with Attune 16001-52; the chain header's level follows Attune's label frames.
