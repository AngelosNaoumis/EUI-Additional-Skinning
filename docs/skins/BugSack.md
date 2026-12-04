# BugSack

`Skins/BugSack.lua` · tests: `bugsack_spec`

## Scope

BugSack's window gets the shell (76px footer, no accent bar), square portrait, flat tabs along the bottom, and compact single-line Previous/Next/Send/Wipe buttons with crisp white enabled labels and native click actions.

Audited against the installed BugSack source; the final look still needs an in-game check.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Window | `BugSackFrame` (root) |
| Tabs | `BugSackTabAll`, `BugSackTabSession`, `BugSackTabLast`, `BugSackTabOptions`; selection followed through `PanelTemplates_SelectTab` / `DeselectTab` |
| Buttons | `BugSackPrevButton`, `BugSackNextButton`, `BugSackSendButton`, `BugSackWipeButton` |
| Opening | `BugSack.OpenSack`, `OpenConfig` repaint at once (`C.RefreshNow`); `CreateOptionsTab` queues |

## Decisions

- `immediateShow` repaints the sack when it opens.
- The error text viewport keeps a 10px gap above the compact navigation row (`y = 46`, `20`px tall,
  single-line labels sized to fit cleanly at `104`px+ for Prev/Next and `136`px+ for Send/Wipe).
  Enabled/disabled button contrast and overlay label syncing are handled systemically by `Engine/Controls.lua` (`SyncButtonOverlay`), while the titlebar caption button keeps a compact `Label`. The viewport's top anchor,
  horizontal alignment, text selection and inline syntax colors keep their native behavior.

## Performance

Six hook sites. The `PanelTemplates_*` hooks are global but return at once for tabs that are not BugSack's. Tab and footer-button geometry is applied once per control; selection refreshes update state without reanchoring or resizing.

## Fixes

- **Refresh layout:** scoped refreshes used to repeat unchanged `ClearAllPoints`, `SetPoint` and `SetSize` calls. Per-control one-time guards retain late-created controls while keeping navigation geometry stable.

## Known limits

- Runs on unified `Engine/Skin.lua` (`autoControls = true`) / `Engine/Menus.lua` and the shared helpers.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.

## History

- 2.0.0: added.
