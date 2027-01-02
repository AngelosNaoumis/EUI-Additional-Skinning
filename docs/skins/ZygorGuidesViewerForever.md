# Zygor Guides Viewer

`Skins/ZygorGuidesViewerForever.lua`, `Integrations/Zygor/Windows.lua` · tests: `zygorguidesviewerforever_spec` · media: `Media/Zygor/`

Zygor Guides Viewer (Forever edition) in EllesmereUI's look: the guide viewer (Zygor's "tracker")
on EllesmereUI's panel colour with the HUD border, the player's font and accent, goal rows in our
tones, Font Awesome icons on its buttons, the navigation arrow in our colours (or one of two
picture sheets), and Zygor's action buttons squared with the HUD border. Its guide menu, settings,
Gear Finder, gold, auction and report windows, popups and menus follow too (**Other windows**). The ideas and media come from **Zygor Bridge**, a Daylight UI
plugin by riotinprogress (MIT); see "Credits" below.

## Scope

| Part | Look |
| --- | --- |
| Guide viewer | Panel colour fill (Background Opacity, 80 % by default) and the **HUD Border**; Zygor's window, toolbar and tab backdrops clear; no title logo or tab art; step backdrop without its art. |
| Text | EllesmereUI's font on step lines (through `ZGV.Font`), step number, tab titles, progress text and the arrow's two lines. |
| Accent | Zygor's orange style keys (accent, accent buttons, notification bubble, guide marks) in the EllesmereUI accent; an accent line under the selected tab. |
| Buttons | Font Awesome / Fluent icons on the title bar, toolbar and tab buttons; grey at rest, accent on hover, Zygor's glow off. The share button keeps Zygor's sync meaning (green synced, grey alone). |
| Goal rows | `goal.tga` fill: unfinished in the "bad" tone blending through gold to green as the count goes up (Zygor's own blend), finished in the "good" tone. Other states (impossible, warning) stay Zygor's. |
| Progress bar | `goal.tga` as its fill, shown whole; Zygor's mode colours kept. |
| Arrow | **Arrow Colors**: accent ahead, gold to the side, red behind (EllesmereUI, default) or Zygor's. **Arrow Design**: Questward (default), Waypoint Tracker or Zygor's. No border. |
| Action buttons | Icons cropped square, the **HUD Border**, an accent highlight; the bar's backdrop clear; its close button in our xmark. |
| Other windows | EllesmereUI's window shell and border on the guide menu (with its settings), Gear Finder, gold guide, auction tools, step feedback and report windows; panes, fields, buttons, popups, toasts and dropdown menus square, in EllesmereUI's shades. Own switch **Other windows**, on by default. |
| Map button | **Hide Map Button** (on by default) hides Zygor's world map button (`ZygorWorldMapMenu`). |
| Auction house button | **Hide Auction House Button** (on by default) hides Zygor's Gold button on the auction house window. |
| Quest tracker | **Hide Quest Tracker** (off by default): a checkbox on the viewer's toolbar, left of the share button, and the same setting under TRACKER. While ticked, WoW's quest tracker is hidden whenever the guide viewer shows and comes back when the viewer closes or the box is unticked. |

Settings are in the skin's three-dot popup: TRACKER (with Hide Quest Tracker), ARROW, BUTTONS. All apply at once except
Arrow Design, which needs a `/reload`.

## Frame map

From Zygor's source (GPL, read for names only). The skin reaches all of it through `_G.ZGV`.

| What | Where |
| --- | --- |
| Look | `ZGV.CurrentSkinStyle`, the active style table (`Skins.lua` `SetSkin`); `Transparent` is its clear colour. |
| Repaint | `ZGV.Frame:ApplySkin()` (viewer); message `SKIN_UPDATED` before Zygor repaints with a new style. |
| Viewer | `ZGV.Frame` (`ZygorGuidesViewerFrame`), its `Border`; `Border.TitleBar.CloseButton`, `Border.MenuSettingsButton`, `Border.TabContainer.TabsAddButton/TabsMoreButton`, `Border.Toolbar.PrevButton/NextButton/ReportStep/MenuAdditionalButton/GuideShareButton` (`Skins\Default\ViewerFrame.xml`). |
| Step lines | `ZGV.Frame.stepFramePools` → step `.lines` → `line.back`, `line.goal:GetStatus()`, `line:SetFadeAnimRGBA()`, `line.anim_fade`; redrawn by `ZGV:DoUpdateFrame()` (hooked). |
| Tabs | `ZGV.Tabs.Pool[i]`: `.Button`, `.Text`, `.Icon`, `.Close`, `.isActive`, `.guide`. |
| Progress bar | `ZGV.ProgressBar.Texture`, `.Text`. |
| Arrow | `ZGV.Pointer.ArrowSkins[id].options` (`color_gradient`, read by `SetupColors`) and `.frame` (`title`, `desc`, `arrow.arr` sprite, `arrow.arrspecular`, `ShowTraveling(elapsed, angle)` each update). |
| Action buttons | `ZGV.ActionBar.Frame` (secure, left alone), `.ButtonOverlayPool` (plain overlay buttons with `.icon`), `:ReanchorButtons()` after each refill (hooked). |
| Map button | `ZygorWorldMapMenu` = `ZGV.MapCoords.MapButtonFrame`, made by `MapCoords:SetupMapButtons()` (hooked). |
| AH button | `ZGV.Gold.Appraiser.AuctionButtonFrame` (no name), made by `Appraiser:MakeOptionsButton()` on the auction house's first display mode change (hooked). |
| Other windows | `GuideMenu.MainFrame`, `ItemScore.GearFinder.MainFrame`, `Goldguide.MainFrame`, `Gold.Appraiser.MainFrame`, `BugReport.StepFeedback.Frame` (each owner's `ApplySkin` hooked), `BugReport.dumpFrameBasic` / `dumpFrameReport` (`ZGV.ShowDump`, `BugReport.ShowReportDialog` hooked), `PopupHandler.popups`. |
| Quest checkbox | Ours (a `CheckButton`, `UICheckButtonTemplate`, `S.Checkbox`, in `ns.OwnFrames`) on `Border.Toolbar`, its right edge 5 px left of `Toolbar.GuideShareButton` (Zygor's own button gap). |
| Viewer shown | `ZGV.Frame:IsVisible()`; message `ZGV_FRAME_VISIBILITY` from the viewer's `OnShow` / `OnHide`. |
| Quest tracker | With EllesmereUI Quest Tracker: `_EQT_SetSuppressed(key, on)` (`ns.EUI.SetQuestTrackerSuppressed`, key `EUIAdditionalSkinning.Zygor`), which hides its own tracker or Blizzard's. Without it: `ObjectiveTrackerFrame` (Zygor's `ZGV.Replacements.ObjectiveTracker` on this client). |

## Decisions

- **Style keys, not frame edits.** Zygor reads its whole look from the active style table on every
  repaint, so writing our values there (once, compared first) holds through resizes, its opacity
  toggle and new windows with no per-frame hooks. Nothing reaches Zygor's saved settings. The
  colour tables are ours and change in place, so Zygor's references stay valid; a colour change
  repaints the viewer once.
- **Other windows are style keys too**: their backgrounds are cleared so EllesmereUI's shell shows,
  and the rest takes EllesmereUI's shades. Windows built before the style changed are repainted once
  with Zygor's own `ApplySkin`; the few colours Zygor writes in its code go on right after each of its
  repaints. The report windows are not repainted by us: Zygor's repaint of them expects fields only
  one of the two has.
- **The shell sits under Zygor's `Border`**, one level below the viewer, so it shows and hides with
  Zygor's chrome; the border host sits above, so steps never cover it.
- **Goal rows**: Zygor colours them on every redraw and sends no message, so `DoUpdateFrame` is
  post-hooked and the rows are dressed before the frame is drawn. Zygor's own colour layer is
  made clear with its `SetFadeAnimRGBA`, so its flashes still play; our fill steps aside while
  one plays and comes back when it ends.
- **Action buttons**: the buttons that act are secure (`SecureActionButtonTemplate`); the icons
  Zygor shows over them are plain overlays, so only those are dressed. A sheet icon (Zygor's own
  "script" icons) keeps its crop.
- **Hiding the map and auction house buttons** is the one place the skin hides another addon's
  frames, on the player's request: `Hide()` plus an `OnShow` post-hook. Hiding also stops the
  `OnUpdate` scripts Zygor runs on them every frame.
- **Hiding WoW's quest tracker** is the other exception, also on the player's request. With
  EllesmereUI Quest Tracker loaded it goes through that addon's suppression call: it hides
  whichever tracker it draws (its Custom Quest Tracker leaves Blizzard's frame invisible, so
  hiding Blizzard's frame would do nothing there) and handles combat; callers stack by key, as its
  Mythic+ timer does. Without it, `ObjectiveTrackerFrame` is hidden with `Hide()` plus an
  `OnShow` post-hook. Edit Mode makes that frame's `Hide` and `Show` protected in combat, so it
  changes only out of combat (the change waits for combat's end, `C.Defer`) and is left alone
  when explicitly protected. It is hidden only while the guide viewer shows, so the checkbox that
  brings it back is always in reach. Runtime only: nothing is saved in either addon, so a
  `/reload` with the skin off leaves the tracker as it was. Zygor's own `hidetracker` profile
  option (not in its settings window) is left alone.
- **Not taken from Zygor Bridge**: moving the tabs into the title bar (a layout change), its
  per-frame fade driver for gradient bars, wrapping Zygor's `info` text function (would replace
  a callback), recolouring the arrow text every update.
- **Media**: the PNG icons are 64 px TGA files (the package ships only TGA); the Waypoint Tracker
  sheet is halved to 1152 x 1536 (128 px a frame, like Questward) to keep the download small.

## Performance

- Off or without Zygor: nothing loads (catalog factory).
- Per pass: style-key and colour comparisons, nine icon buttons, the tab pool, the shown step
  lines, the arrow frames and the active action overlays; every write is compared first, and
  borders are drawn again only when the HUD border style changes.
- Per Zygor redraw (`DoUpdateFrame`) while the viewer shows: one walk of the shown step lines right
  away (before the frame is drawn) and one queued pass, which walks them again. While the viewer is
  hidden, nothing (Zygor's redraw returns at once too).
- Quest tracker: per pass one setting read and one visibility read; the tracker changes only when
  the wanted state changes. The viewer's show and hide (`ZGV_FRAME_VISIBILITY`) queue one pass.
- Per frame: while a picture **Arrow Design** is chosen (the default), each arrow update picks the
  sheet frame for the angle (texture coordinates only change when the frame does).

## Known limits

- The other windows keep Zygor's font: it is read when Zygor's files load, before the skin. Their
  check boxes and slider thumbs keep Zygor's art, and their opacity is EllesmereUI's. Not yet checked
  in game.
- The arrow text keeps Zygor's colour codes.
- Arrow Design applies after a `/reload`.
- The quest tracker checkbox has no label (the toolbar is small); its tooltip names it. On a very
  narrow viewer it may crowd the step number. Not yet checked in game.
- Without EllesmereUI Quest Tracker, the quest tracker can't be hidden or given back during
  combat; it changes when combat ends.

## Credits

- Zygor Bridge (Daylight UI plugin) by riotinprogress, MIT: ideas and `goal.tga`.
- Font Awesome Free icons by Fonticons, Inc., CC BY 4.0 (converted to 64 px white TGA).
- Fluent UI System Icons by Microsoft, MIT (`fluent-navigation`).
- Waypoint Tracker arrow sheet by sanjaygbhat (mythrandir), MIT (resized).
- Questward arrow sheet by Odigo, public domain.

The full notices are in `LICENSE`.

## History

- First version: viewer, arrow, action buttons, map and auction house button options.
- Hide Quest Tracker: checkbox on the toolbar and TRACKER setting, off by default.
- 3.4.0: other windows: guide menu, settings, Gear Finder, gold, auction and report windows, popups, menus.
