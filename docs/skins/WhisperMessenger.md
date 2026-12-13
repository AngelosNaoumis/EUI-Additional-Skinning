# Whisper Messenger

`Skins/WhisperMessenger.lua` · tests: `whispermessenger_spec`

A chat button for Whisper Messenger: click to open or close its window, Shift-click to mark every
whisper read; an accent badge counts
unread whispers, and Whisper Messenger's own whisper pop-up shows beside it. With EllesmereUI Chat it sits in the chat sidebar below EllesmereUI's last icon
and looks like those icons. Without it, a small dark button sits in ChatFrame1's top right corner.
Whisper Messenger's own windows are not restyled.

Built from Whisper Messenger 2.2.0 and EllesmereUI Chat (installed copies), with the
BeautifulSkins Extras chat button as the reference. Checked again against v2.2.2: the window,
toggle icon and unread badge are unchanged. **Not yet checked in game.**

## Scope

| Part | Look |
| --- | --- |
| Sidebar button (EllesmereUI Chat) | 22px x sidebar icon scale, EllesmereUI's icon colour (or accent), faded until hovered or a whisper waits; configurable **Sidebar Position** (`First` taking the top slot and shifting EllesmereUI's chain down one step, or `Last` below it) |
| Corner button (no sidebar) | 18px dark square in ChatFrame1's top right, white glyph, accent on hover |
| Original button toggle | **Hide Original Button** setting (enabled by default) conceals `WhisperMessengerToggleIcon` (post-hooking `OnShow`, combat-safe) |
| Badge | Accent square with the unread count (99+ above 99), in dark or white text, whichever reads better on the accent (`Palette.TextOn`) |
| Glyph | Whisper Messenger's chat glyph, cropped to a square centred on its art (the art sits low and right in its 256px file), so it lines up with and matches the size of EllesmereUI's icons |
| Whisper pop-up | While the original button is hidden, Whisper Messenger's own pop-up (sender, message, quick reply, dismiss) shows beside our button, at Whisper Messenger's pop-up position; beside the sidebar it clears the sidebar's edge and its top lines up with the button's |

## Frame map

| What | Where |
| --- | --- |
| Toggle | `WhisperMessenger_Toggle()` (Whisper Messenger's binding function) |
| Mark all read | `WhisperMessengerToggleIcon`'s own `OnClick` handler, which marks every whisper read on Shift+Left-click (`WhisperMessengerAPI` has no call for it) |
| Window | `WhisperMessengerWindow`; its `OnShow` clears our count |
| Own badge | Numeric FontString in a child frame (at most 32px wide) of `WhisperMessengerToggleIcon`; its `SetText` is post-hooked |
| Icon art | `Interface\AddOns\WhisperMessenger\Media\chat_glyph_front.png` (Whisper Messenger's own file); its art spans x 92-226, y 99-225 of 256 |
| Whisper pop-up | Unnamed child of `WhisperMessengerToggleIcon`: the one with two or more FontStrings (sender, message) and a Button (dismiss). Placed by `SetPoint(point, icon, relPoint, x, y)` each time it shows; Detached mode anchors it to a holder on `UIParent` instead |
| EllesmereUI sidebar | `EllesmereUI._chatCFD(ChatFrame1)`: `sidebar`, `_iconChainOrder`, the `*Btn` buttons and their count tails |
| EllesmereUI settings | `_ECHAT_DB.profile.chat`: `iconUseAccent`, `iconR/G/B`, `sidebarIconScale`, `sidebarIconSpacing` |

## Decisions

- **Our own frame.** The button is created by this addon; EllesmereUI's sidebar and buttons are
  only read and post-hooked (`OnShow`/`OnHide` move ours). No chat frame geometry is read.
- **Unread count:** `CHAT_MSG_WHISPER` and `CHAT_MSG_BN_WHISPER` while Whisper Messenger's window
  is closed, or the number on Whisper Messenger's own badge, whichever is higher. Whisper text is
  never read (it can be secret in instances).
- **Whisper pop-up moved, not rebuilt:** the original button is hidden, and its pop-up is its
  child, so it was hidden too. While Hide Original Button is on, the card is re-parented to our
  button and every anchor Whisper Messenger gives it relative to its icon is placed on ours
  (post-hooked `SetPoint`), so Whisper Messenger's pop-up position setting and all of the pop-up's
  own behaviour stay. Beside the sidebar (positions Right and Left) its gap is measured from the
  sidebar's edge, which is wider than the button, and its top lines up with the button's top
  instead of centring on it; positions Top and Bottom keep Whisper Messenger's anchor. Turning the setting off returns the card to the original button. Detached
  mode is left alone. In combat a protected card waits on `C.Defer`.
- **Shift-click marks all read through Whisper Messenger:** it has no public call for it, only a
  Shift+Left-click on its own icon. Our Shift-click calls that icon's `OnClick` handler (read with
  `GetScript`, never replaced), so Whisper Messenger's window, unread count and badge clear
  together; our own count clears with them. A plain right-click cannot reach it.
- **No border:** the button draws no border, so its settings offer neither Window Border nor HUD Border
  (`noBorders` in the catalog).
- **No art files:** the glyph is Whisper Messenger's own file, so nothing is added to this package.
- **Left out from the reference:** the glow pulse (needs an art file), Shift-drag free move (needs
  an update handler while dragging), and the chat corner choice.

## Performance

No polling or timers. Runs on `ns.SkinModule` with `runInCombat`: one placement as the first pass, one
on `PLAYER_ENTERING_WORLD` (EllesmereUI builds its sidebar at login), and one coalesced placement
when an EllesmereUI sidebar icon shows or hides. Hiding the protected original button waits on
`C.Defer` until combat ends.
A whisper repaints the badge once. The pop-up card is searched for once (until found) and
re-anchored only when Whisper Messenger places it.

## Known limits

- EllesmereUI Chat's stock styles (Blizzard, Classic, WoW Forever) dress their own icons; ours keeps
  the EllesmereUI look there.
- With EllesmereUI's "Free Move Icons" the button still follows the last icon in the chain.
- The pop-up shows only while our button is shown: with the sidebar hidden or faded out
  (EllesmereUI's sidebar visibility), it is hidden with it. Whisper Messenger's Detached position
  works regardless.
- The pop-up card is found by its shape (two text lines and a button). If a Whisper Messenger
  update changes that, the button shows no pop-up.
- `_chatCFD` and `_ECHAT_DB` are EllesmereUI internals, read only through `ns.EUI.ChatFrameData` and
  `ns.EUI.ChatSettings` (`Engine/EUI.lua`): if they change, the button falls back to
  the chat corner.

## History

- 2.4.0: added.
- Unreleased: the glyph is centred and sized like EllesmereUI's icons; Whisper Messenger's whisper
  pop-up shows beside the button while the original is hidden; Shift-click marks all read.
