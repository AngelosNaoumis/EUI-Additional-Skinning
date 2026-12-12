# Whisper Messenger

`Skins/WhisperMessenger.lua` · tests: `whispermessenger_spec`

A chat button for Whisper Messenger: click to open or close its window; an accent badge counts
unread whispers. With EllesmereUI Chat it sits in the chat sidebar below EllesmereUI's last icon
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

## Frame map

| What | Where |
| --- | --- |
| Toggle | `WhisperMessenger_Toggle()` (Whisper Messenger's binding function) |
| Window | `WhisperMessengerWindow`; its `OnShow` clears our count |
| Own badge | Numeric FontString in a child frame (at most 32px wide) of `WhisperMessengerToggleIcon`; its `SetText` is post-hooked |
| Icon art | `Interface\AddOns\WhisperMessenger\Media\chat_glyph_front.png` (Whisper Messenger's own file) |
| EllesmereUI sidebar | `EllesmereUI._chatCFD(ChatFrame1)`: `sidebar`, `_iconChainOrder`, the `*Btn` buttons and their count tails |
| EllesmereUI settings | `_ECHAT_DB.profile.chat`: `iconUseAccent`, `iconR/G/B`, `sidebarIconScale`, `sidebarIconSpacing` |

## Decisions

- **Our own frame.** The button is created by this addon; EllesmereUI's sidebar and buttons are
  only read and post-hooked (`OnShow`/`OnHide` move ours). No chat frame geometry is read.
- **Unread count:** `CHAT_MSG_WHISPER` and `CHAT_MSG_BN_WHISPER` while Whisper Messenger's window
  is closed, or the number on Whisper Messenger's own badge, whichever is higher. Whisper text is
  never read (it can be secret in instances).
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
A whisper repaints the badge once.

## Known limits

- EllesmereUI Chat's stock styles (Blizzard, Classic, WoW Forever) dress their own icons; ours keeps
  the EllesmereUI look there.
- With EllesmereUI's "Free Move Icons" the button still follows the last icon in the chain.
- `_chatCFD` and `_ECHAT_DB` are EllesmereUI internals, read only through `ns.EUI.ChatFrameData` and
  `ns.EUI.ChatSettings` (`Engine/EUI.lua`): if they change, the button falls back to
  the chat corner.

## History

- Unreleased: added.
