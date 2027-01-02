# Deadly Boss Mods

## Scope

`Skins/DeadlyBossMods.lua` (timer bars) and `Integrations/DeadlyBossMods/Windows.lua` (windows and
boxes) | tests: `deadlybossmods_spec`, `deadlybossmods_windows_spec`

| Part | Look |
| --- | --- |
| Timer bars (`DBM-StatusBarTimers`) | One HUD border around bar and icons, dividers between them. |
| Options window (`DBM_GUI_OptionsFrame`, `DBM-GUI`, loaded on demand) | EllesmereUI's shell, tabs and controls; list rows with an accent highlight; option areas as shaded panels. |
| Ability options dialog (`DBM_GUI_ModOptions`), raid checks (`DBMRaidChecksFrame`), update reminder (`DBMUpdateReminder`), notes editor (`DBMNotesEditor`) | Shell and controls. |
| Info frame (`DBMInfoFrame`), range list (`DBMRangeCheck`), range radar (`DBMRangeCheckRadar`) | Panel colour behind DBM's own text and dots, the HUD border around. |

Warnings, alerts and DBM's own settings are untouched.

## Timer bars

The installed DBM 12.1.23 source was inspected, and again on 12.1.28 and 12.1.31 (nothing the skin uses
changed). Timer objects are created or taken from DBM's own
pool by `DBT:CreateBar`; their named status bar and two optional icons remain attached to that
pooled object while `barPrototype:ApplyStyle` changes size and layout. The skin post-hooks the
creation method and the shared `ApplyStyle` lifecycle once. It does not hook timer-progress updates,
add `OnUpdate`, poll, or continuously scan active bars. It runs on `ns.SkinModule` with
`runInCombat` (timer bars are not protected); a border style change queues one session pass.

Each pooled timer gets one cached hull using Additional Skinning's configured border style. The
hull spans the status bar and whichever left/right icons are currently visible. One matching
vertical divider is cached for each icon side. Hidden icons hide their divider; left-only,
right-only, both-icon and no-icon layouts update only when `ApplyStyle` changes the participating
objects. DBM's own anchors make the hull follow ordinary width animation without repeated skin
geometry writes.

No independent border is applied to the status bar or either icon. DBM's optional built-in
four-edge bar border is alpha-faded to prevent duplicate thickness. Pool reuse retains the same
hull, border and divider textures. Secret encounter-timeline bars and protected or forbidden
frames are skipped.

## Windows and boxes

Read from the installed DBM 12.1.31 source, names only (All Rights Reserved: no code taken).

- DBM builds each window on first use, so the skin post-hooks what shows it (`DBM.RaidChecks.Show`,
  `DBM.ShowUpdateReminder`, `ShowNoteEditor`, `ShowTextEditor`) and waits for `DBM-GUI` to load. In
  the options window, `ShowTab` and `DisplayFrame` queue a pass and `DisplayButton` puts the row font back.
- Windows are styled out of combat (`C.Defer`); the boxes appear in combat and are not protected, so
  each is dressed once right away. Their text is never read: it can hold secret values.
- Left as DBM draws them: the plus and minus on list rows and ability headers, colour swatches, the
  gold search marker, model previews. Hidden option pages are not walked.

Known limits: DBM's import and export window has no name to find it by and keeps DBM's look, and so does
the Mythic+ keystone window. Not yet checked in game.

## Settings

- `Deadly Boss Mods`: master integration toggle, on by default.
- `Unified timer border`: one outer border around the complete visible timer layout, on by default.
- `Icon/bar dividers`: matching divider at each visible icon/bar boundary, on by default.
- `Windows`: the options, raid check, update reminder and notes windows, on by default.
- `Info and range frames`: the info frame, range list and radar, on by default.

The two timer settings retain the existing `bars` and `icons` SavedVariable keys for backward
compatibility. Changes request a reload, like the other skin toggles.

## History

- 3.4.0: windows, info frame, range list and radar.
- 2.3.0: added timer-bar hulls and optional icon/bar dividers.
