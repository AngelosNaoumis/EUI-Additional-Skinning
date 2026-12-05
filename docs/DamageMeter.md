# Damage Meter Card

A card with your own side of the fight, in the look of EllesmereUI's damage meters. It is a
feature of this addon, not a skin of another one. Ported from the meter card of the author's own
Daylight UI plugin (AUI), without its docking to other frames.

Files: `Integrations/DamageMeter/` (`Kit.lua` settings, look and makers; `Data.lua` the game's
numbers; `Card.lua` building and drawing; `Threat.lua` threat beside the card; `Runtime.lua` when
it shows, events, EllesmereUI's meters, Unlock Mode; `Options.lua` the Skins page rows).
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
| Width, Skills Shown | Three dots | 160 to 480; 0 to 12 skills. |
| You Against Your Target, DPS Gauge | Three dots | The duel box in a fight; the gauge. |
| Show Threat Meter | Three dots, THREAT METER CARD (the section shows with the hide option on) | With EllesmereUI's meters hidden, threat rows beside the card; a small tab slides them out or in, and they stay as left. |
| Show on Combat | THREAT METER CARD (with Show Threat Meter on) | On (default): the threat meter opens in every fight whatever its state (the tab can still put it away for that fight) and goes back to its state from before the fight when it ends. Off: only the tab shows or hides it. |
| Position | THREAT METER CARD (with Show Threat Meter on) | Where the threat meter sits: **Top** (over the card, the default) or **Bottom** (under it), both at the card's width; **Left Top** / **Right Top** beside the card with its top edge on the card's top; **Left Bottom** / **Right Bottom** with its bottom edge on the card's bottom. Beside the card it takes the card's width. The tab follows: it sits on the threat meter's outer edge on that side (upright on the left and right), and on the card's same edge while threat is put away. |
| Follow EllesmereUI's Meter | Three dots, LOOK | Rows take EllesmereUI's damage meter row height, text size, bar texture, bar colour (class, accent or its colour) and bar background. Off: Row Height, Text Size, Bar Color (Class, Accent, Custom), Custom Color and Empty Part. |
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

## Cost

Off: one `PLAYER_LOGIN` listener that returns at once. On but away (Show Solo in a group, or In a
Fight out of one): its own frame listens for the group, zone changes and the fight's start and
end. Shown: also the damage meter events, your target and pet, and in a fight the health of you
and your target. A burst of damage meter events is coalesced into one redraw (0.5 seconds in a
fight, next frame out of one) with a one-shot timer; there is no ticker and no `OnUpdate`.
Positions, sizes and shown states are compared before they are written.

## Checked in game

Not yet. See `TESTING.md` (Damage Meter Card).
