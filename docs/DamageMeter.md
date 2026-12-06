# Damage Meter Card

A card with your own side of the fight, in the look of EllesmereUI's damage meters. It is a
feature of this addon, not a skin of another one. Ported from the meter card of the author's own
Daylight UI plugin (AUI), without its docking to other frames.

Files: `Integrations/DamageMeter/` (`Kit.lua` settings, look and makers; `Data.lua` the game's
numbers; `Card.lua` building and drawing; `Threat.lua` threat beside the card; `Attached.lua`
other addons' frames that hide with a meter; `Runtime.lua` when it shows, events, EllesmereUI's
meters, Unlock Mode; `Options.lua` the Skins page rows).
Spec: `tests/damagemeter_spec.lua`.

## What it shows

- **After a fight:** the enemy you fought (click to pick This Fight, Overall or one of your last 25
  fights), you and your pet on one bar, the total, your skills (your pet's in its own colour),
  "Fight over" with your DPS, and the DPS gauge with your best fight.
- **In a fight:** the you / pet bar, your DPS big with the total, you against your target (health,
  damage taken and done) and the gauge.
- The numbers are the game's own (`C_DamageMeter`), the same ones EllesmereUI's damage meters show.
  In a fight they can be secret: they go straight into bars and `SetFormattedText`, and the skill
  list waits for the fight's end.
- Your best DPS is kept from fights of 10 seconds or more (`db.meter.record`).

## Options (Skins page, DAMAGE METER)

| Option | Where | Does |
| --- | --- | --- |
| Damage Meter Card | Row | On or off, at once (no reload). Off: no frames, no events. Locked while Enable Skinning is off. |
| Hide EllesmereUI Damage Meters | Row, beside it | On by default. Hides EllesmereUI's damage meter windows where the card shows. Locked (and the meters shown) while the card is off or EllesmereUI Damage Meters is missing. |
| Show | Three dots | **Show Solo:** the card while you play solo; EllesmereUI's meters come back in a group. **Show Everywhere:** the card always; EllesmereUI's meters hidden always. |
| When It Shows, Seconds Shown After a Fight | Three dots | Always, or only in a fight and a few seconds after it (a fade whose start delay is the wait). |
| Damage Session | Three dots | This Fight or Overall. |
| Anchor Point | Three dots | As Placed by default: the point EllesmereUI's Unlock Mode saved. Top Left, Top Right, Bottom Left or Bottom Right: that corner stays put and the card grows away from it as its height or width changes (Bottom Right grows up and to the left). Picking a corner, or saving a spot in Unlock Mode with one picked, moves the saved spot onto that corner with the card where it is on screen. |
| Match EllesmereUI Meter Width | Three dots | Off by default. The card takes the width of EllesmereUI's damage meter window 1 (`EllesmereUIDMFrame1`; its saved width while the frame is missing), at least 160, and follows it when that window is resized. The Width slider hides while it is on. |
| Width, Skills Shown | Three dots | 160 to 480; 0 to 12 skills. |
| You Against Your Target, DPS Gauge | Three dots | The duel box in a fight; the gauge. |
| Show Threat Meter | Three dots, THREAT METER CARD (the section shows with the hide option on) | With EllesmereUI's meters hidden, threat rows beside the card; a small tab slides them out or in, and they stay as left. Each time it comes out, its panel fill is anchored again and its border drawn again: in game, after it had been hidden once, the fill could lose its anchors and the border go (cause not found). |
| Show on Combat | THREAT METER CARD (with Show Threat Meter on) | On (default): the threat meter opens in every fight whatever its state (the tab can still put it away for that fight) and goes back to its state from before the fight when it ends. Off: only the tab shows or hides it. |
| Position | THREAT METER CARD (with Show Threat Meter on) | Where the threat meter sits: **Top** (over the card, the default) or **Bottom** (under it), both at the card's width; **Left Top** / **Right Top** beside the card with its top edge on the card's top; **Left Bottom** / **Right Bottom** with its bottom edge on the card's bottom. Beside the card it takes the card's width. The tab follows: it sits on the threat meter's outer edge on that side (upright on the left and right), and on the card's same edge while threat is put away. |
| Follow EllesmereUI's Meter | Three dots, LOOK | Rows take EllesmereUI's damage meter row height, text size, bar texture, bar colour (class, accent or its colour) and bar background. Off: Row Height, Text Size, Bar Color (Class, Accent, Custom), Custom Color and Empty Part. |
| Hide With EllesmereUI's Meter, Hide With the Card | Three dots, ATTACHED ELEMENTS | Both off by default. Other addons' frames attached to EllesmereUI's damage meter windows, or to the card, hide when that meter hides and show when it shows (see below). |
| Reset Best DPS, Reset to Defaults | Three dots, RESET | Reset to Defaults keeps the switch, the position and the record. |

The card is moved in EllesmereUI's **Unlock Mode** ("Damage Meter Card"). Its panel takes
EllesmereUI's damage meter window fill and the **Default HUD Border**; its font is EllesmereUI's
damage meter font.

## How EllesmereUI's meters are hidden

Through EllesmereUI Damage Meters' own hide-all toggle (`ToggleDMWindows`, the one its hotkey
flips), only when its state differs from what the card wants. The toggle is runtime only and never
saved. Switching the card off, or a group with Show Solo, gives them back. If their hotkey or a
profile change shows them, the next group change, zone change or fight puts the choice back. These
internals are guarded in `Engine/EUI.lua` and listed in `EUI.INTERNALS`.

## Attached elements (`Attached.lua`)

A frame is attached to a meter when one of its anchors points at the meter or at anything inside
it (a child frame or region), when EllesmereUI's Unlock Mode anchored its element to the meter
(Anchor To; `ns.EUI.UnlockAnchoredFrames`), or when it is attached in either way to a frame that is
itself attached (chains are followed). Unlock Mode keeps no real anchor: it saves the link in
`EllesmereUIDB.unlockAnchors` and places the element against UIParent, so its links are read
from there, through each element's `getFrame` in `_unlockRegisteredElements`.

Each meter is scanned once: at the first world load after a login or `/reload` (the card), when
EllesmereUI registers its windows a moment later, or when a switch is turned on later in the
session. One scan of every frame (`ns.EachFrame`, reading each through `ns.SafeRead`) finds what is
attached, and the list is kept. What is inside a meter is found by walking the meter's own children
and regions, so the scan reads only each frame's anchors (not its parents). When a watched meter
hides (an `OnHide` post-hook), the shown frames on its list, plus what Unlock Mode links to it now
(read live, no scan), get `Hide()` at once; when it shows, those same frames get `Show()`. Nothing
scans again: not hiding or showing, a setting change, EllesmereUI registering Unlock Mode elements
(its options do that for every module when they load), a switch turned off and on, or a later
loading screen. Only `/eas attached` scans again. While the meter is hidden, an attached frame its addon shows again is
hidden again (an `OnShow` post-hook that does nothing once the meter is back). Left alone: the
meter's own children (they hide with it), secure frames themselves (explicitly protected),
forbidden frames, our own frames (`ns.OwnFrames`: the threat meter and its tab) and frames already
hidden. A frame protected only through a secure child inside it (EllesmereUI's data bars, with
their Hearth button) is hidden and given back out of combat only: in combat it stays as it is, and
when combat ends (`PLAYER_REGEN_ENABLED`) it is hidden or given back to match its meter, from the
kept list, never a scan. That catch-up runs only after a fight that held such a frame; any other
fight ends with no work. Turning a switch off shows what it hid; turning it on while its meter is
hidden hides them at once. The player asks for this, so these frames are really hidden, not faded:
the exception to the rule for other addons' frames.

Limits: a frame anchored to a meter after its scan (another addon building a frame late, or the
player anchoring something new) is not found until `/eas attached` or a `/reload`. A frame its addon
hid on purpose while the meter was hidden is shown again with the meter.
An anchor whose offsets are secret can't be read and is skipped.

After a login or `/reload`, EllesmereUI makes its damage meter windows one per frame, after the
world has loaded, and registers them in Unlock Mode once the last one exists. While a switch is on,
a post-hook on that registration (`ns.EUI.AfterUnlockRegistered`, EllesmereUI's
`RegisterUnlockElements`) runs the same pass as a setting change: the new windows are watched,
scanned once together, and what is attached to a hidden one hides. It runs once for each module
that registers; windows already scanned are not scanned again.

`/eas attached` (Debug Mode on) watches the meters again, scans them again (new lists), hides what
is attached to a hidden one,
and lists each watched meter (its switch, shown or hidden, its Unlock Mode keys and the keys
linked to them) and each frame found, with what was done with it (hidden by us, shown, hidden,
protected, protected in combat, forbidden or ours).

## Cost

Off: one `PLAYER_LOGIN` listener that returns at once. On but away (Show Solo in a group, or In a
Fight out of one): its own frame listens for the group, zone changes and the fight's start and
end. Shown: also the damage meter events, your target and pet, and in a fight the health of you
and your target. A burst of damage meter events is coalesced into one redraw (0.5 seconds in a
fight, next frame out of one) with a one-shot timer; there is no ticker and no `OnUpdate`.
Attached elements: nothing while both switches are off; on, one scan of every frame per meter, at
login (the card at the world load, EllesmereUI's windows together when they register), and none
after: hiding a meter walks only its kept list and Unlock Mode's links. In game, before this, a scan
on each hide took about 466 ms and opening the settings ran six (`/eas perf`); offline, on 20,000
mock frames nested ten deep, a scan went from 170,011 frame calls (about 60 ms) to 40,019 (about
26 ms), and a hide from one such scan to 11 frame calls.
Positions, sizes and shown states are compared before they are written.

`/eas perf` (Debug Mode) times, by name: `Damage Meter Card: game data read` and `best DPS read`
(`Data.lua` `D.Read`), `draw in a fight` and `draw after a fight` (`Card.lua` `C.Draw`), `Threat
meter: draw` and `Attached Elements: scan`. Each shows its count, average and worst time; while
timing is off each costs one check.

## Checked in game

Not yet. See `TESTING.md` (Damage Meter Card).
