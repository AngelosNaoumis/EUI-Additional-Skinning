# BugSack

`Skins/BugSack.lua` · tests: `bugsack_spec`

## Scope

BugSack's window (v12.1.12 layout) gets EllesmereUI's window shell and border, a square portrait,
EllesmereUI's close button, a glyph for the "Send bugs" button, a styled search box and scroll
bar, flat bottom buttons (Previous, Highlight, Next, and Wipe on the Options tab) and house tabs
under the window. The Options tab's check boxes and dropdowns are styled too. The "Send bugs"
dialog gets the same window shell, square portrait, input box and flat buttons.

BugSack's own layout is kept: the skin moves and resizes none of its frames.

Written from the installed BugSack v12.1.12 source (`sack.lua`, `config.lua`; read only, licence
"All Rights Reserved, free to fork and modify", no AI notice, no code copied). The look needs an
in-game check.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Window | `BugSackFrame` (`PortraitFrameTemplate`, 800x310, built on first open), shelled as a window root |
| Title bar | `TitleContainer`: the title (session label, left at +40), the count (`2/2`), the search box (`SearchBoxTemplate`, 200x16, no global name) |
| Send bugs | `BugSackSendButton`: `RedButton-Expand` atlases, the close button's size, `RIGHT` of `CloseButton`; the search box and count are anchored to it |
| Send dialog | Unnamed `PortraitFrameTexturedBaseTemplate` frame on `UIParent` (`showSendPopup`, built on the first Send click): its title, a text, an `InputBoxTemplate` recipient box (focused on open), Send and Close (`SharedButtonTemplate`) |
| Close | `BugSackFrame.CloseButton` |
| Error log | Unnamed `ScrollFrameTemplate` (its `ScrollBar`), `BugSackScrollText` (multi-line EditBox) |
| Bottom row | `BugSackPrevButton`, `BugSackNextButton` (`SharedButtonTemplate`, 200x40 at the corners), `BugSackHighlightButton` between them; `BugSackWipeButton` in the same place on the Options tab |
| Options | Unnamed frame over the log area: `UICheckButtonTemplate` check boxes, `WowStyle1DropdownTemplate` dropdowns, a sound preview button |
| Tabs | `BugSackTabAll`, `BugSackTabSession`, `BugSackTabLast`, `BugSackTabOptions` (`PanelTabButtonTemplate`, below the window); selection followed through `PanelTemplates_SelectTab` / `DeselectTab` |
| Opening | `BugSack.OpenSack`, `OpenConfig` post-hooked with `C.RefreshNow` |

## Decisions

- **Nothing is moved.** BugSack anchors the search box and the count to the send button, and the
  title's right edge to the count. The 3.1.0 skin moved the send button into its old bottom
  row (BugSack used to have a text "Send" button there), which dragged the search box down over
  Previous and cut the title to a few letters. The rewrite changes no anchor or size of
  BugSack's frames; the spec counts every geometry call on them.
- **Bottom buttons:** `SharedButtonTemplate` draws a red three-slice (`Left`, `Center`, `Right`
  regions) and sets its atlas again on each state change. The skin fades those regions and the
  state textures once, before EllesmereUI adds its own, then applies `S.Button` and
  `S.StateButtonLabel`.
- **Send bugs** is an icon button, so it is not boxed like a text button. Its red atlases are faded
  and EllesmereUI's `export` icon is drawn in their place: the icon grey, white on hover, dimmed
  (`muted`, 40% alpha) while disabled. The state follows post-hooks on `Enable`, `Disable` and
  `SetEnabled`, which run after the switch. While the button is held down (and enabled) an
  accent tint at 12% alpha covers it (`OnMouseDown`); release or hide removes it. The accent is
  read at each press, so a colour change needs no repaint. Idea from EUI AddonSkins v1.7.1.
- **Send dialog:** BugSack keeps no reference to it that we can reach and gives it no name. It
  focuses the recipient box when it opens the dialog, so a post-hook on the Send button's
  `OnClick` reads `GetCurrentKeyBoardFocus()` and takes the box's parent as the dialog only if
  it is a frame on `UIParent` with `TitleContainer` and `PortraitContainer`. It is found once,
  then added as a window root (`C.AddRoot`) and skinned in the same click; the root's `OnShow`
  hook skins later opens. Its Send and Close get the bottom row's treatment. Nothing in it is
  moved or resized. Idea from EUI AddonSkins v1.7.1 (MIT); no code copied.
- **Error log:** `BugSackScrollText` is claimed so it keeps BugSack's font (its Font size option)
  and gets no input box.
- **Tabs** stay below the window, where BugSack puts them, as house tabs (`H.Tab`). BugSack selects
  and deselects every tab on each redraw, including when a new error arrives while the window is
  open. The hook repaints only a tab whose state changed, and starts no skin pass (a click on a tab
  still queues one through the walk's `OnClick` hook).
- **No footer strip:** the default window shell. The bottom buttons sit 2px below the log area, so
  a strip would run under the log or the scroll bar.
- `immediateShow` and the `OpenSack` / `OpenConfig` hooks skin the window in the same frame it is
  built and shown, so it never flashes stock.

## Performance

Four hook sites at install: the two global `PanelTemplates_*` hooks return at once for tabs that
are not BugSack's; `OpenSack` and `OpenConfig` run one pass each; the send button gets nine
(`OnEnter`, `OnLeave`, `Enable`, `Disable`, `SetEnabled`, each a vertex colour write;
`OnMouseDown`, `OnMouseUp`, `OnHide`, the press tint; and `OnClick`, a focus read until the
dialog is found, then an early return). BugSack's
redraws (a new error with the window open) no longer queue a pass. Mock benchmark (`scripts/benchmark.py skins`, 1000 tab
selections with a pass every tenth; mock host, not WoW CPU): 0.009-0.011 s before, 0.005-0.006 s
after, heap 564 KB before, 354 KB after.

## Known limits

- In game, the bottom buttons and tabs still show red art after the fades above: its source
  is not found yet (needs `/eas dump BugSackPrevButton` and `/eas probe mouse`).
- Runs on `ns.Skin` with `autoControls`; the close button, search box, scroll bar and options
  controls are the walk's standard primitives.
- Built for the WoW Forever (`isModern`) branch of `sack.lua`. The classic branch (no
  `TitleContainer`, a text-free send button on `UI-Panel-BiggerButton` art) is not a target.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.

## History

- 2.0.0: added.
- 3.2.0: rewritten for BugSack v12.1.12's layout (send button and search box in the title
  bar, Highlight between Previous and Next).
- 3.2.0: the Send bugs dialog is styled; the send button shows a press tint.
- 3.4.0: checked with v12.1.14 (source read; its window is unchanged).
