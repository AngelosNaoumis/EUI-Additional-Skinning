# What's Training?

`Skins/WhatsTraining.lua` · tests: `whatstraining_spec`

## Scope

The Spellbook page and the Skills button get styled controls (no shell). Its own windows get
EUI's window shell: the floating window (`/wt`, broker, minimap), the settings window and the
trainer's Train All confirmation. Spell and UI icons are squared, the grouping popup and its own
dropdown menus are panels, its scroll bars EUI's.

Installed on Forever (11.4.7): check in game.

## Frame map

| Part | Frames and hooks |
| --- | --- |
| Spellbook page | `WhatsTrainingFrame` in `WhatsTrainingOverlay`, `WhatsTrainingSkillsButton` (controls) |
| Recipe pages (12.0.0) | `WhatsTrainingCraftingPage` in Blizzard's `ProfessionsFrame` (built at `Blizzard_Professions` load) and `WhatsTrainingCraftingSkillsPage` in `SkillFrame` (controls) |
| Floating window | `WhatsTrainingFloatingFrame` (`UIPanelDialogTemplate`, window), spells list `$parentSpells` |
| Settings | `WhatsTrainingSettings` (`SettingsFrameTemplate`, window) |
| Train All | `WhatsTrainingTrainAllConfirmation` (window) and `WhatsTrainingTrainAllButton` (controls), built at `Blizzard_TrainerUI` load |
| Menus | `WhatsTrainingMenu<n>` (`Forever/Menu.lua`): `backing`, `borderFrame.border` faded, panel |
| Redraw | `WhatsTrainingFrame:Refresh`, `WhatsTrainingFloatingFrameSpells:Refresh` post-hooked |
| Launchers | `SlashCmdList.WHATSTRAINING`, LibDataBroker `WhatsTraining` and `WhatsTrainingMinimap` `OnClick` post-hooked |

## Decisions

- The floating and settings windows are created on first use, so the launchers that create them
  (slash command, broker and minimap objects) each queue one pass; clicks inside a skinned page
  already queue one through the scan's `OnClick` hook.

- Spell and city indicators keep their colours and artwork; only icons are cropped square.
- **Icon toggles** (weapons, grouping, professions: `SquareIconButtonTemplate`, found by `SetIcon`
  and `Icon`): no EUI box, which sat far outside the icon. The native square art is faded, the icon
  cropped square, and an accent wash shows on hover.
- **Filter button** (`Forever.createDropdown`, a plain Button with `Background`, `Text`, `GetMenu`):
  its atlas background is drawn 4px outside the button, so it is faded and the button gets EUI's
  face with a white label. On the floating window's Professions tab, `Filter` is compacted (`16`px
  high, ~`62`px wide) and `Search` gets an 8px gap so the `Pixels` button border never crowds
  `Search` or the view toggle. Both the `Filter` reset X (`ResetButton`) and `SearchBoxTemplate`'s
  clear X (`clearButton`) are claimed without `S.Button` boxes, shrunk to `14x14`, and given a
  clean `10x10` EUI close glyph (`uitools-icon-close` / `eui-close.png`).
- **Menu rows** (`item.menu`) are plain white text on the menu panel, not boxed buttons; menu titles
  use the accent colour.

## Performance

Hooks only: two `Refresh` methods and three launchers. No scan outside its own frames.

## Fixes

- **No window shell:** What's Training? always lives inside the Spellbook (on Forever,
  `WhatsTrainingFrame` sits in `WhatsTrainingOverlay` on `PlayerSpellsFrame` and paints its own
  page). Shelled as a window, it got a second, dark background and a second border
  over the page. It is now styled as controls only.

## Known limits

- Runs on unified `Engine/Skin.lua` (`autoControls = true`) / `Engine/Menus.lua` and the shared helpers.
- Mock specs check the behaviour listed in the spec header; the look itself needs an in-game check.
- 12.0.0's recipe pages and collapsing sections were checked against the source only; their side tabs on `ProfessionsFrame` keep WoW's look.

## History

- 2.0.0: added.
- Unreleased: floating window, settings window, Train All confirmation and dropdown menus; icon
  toggles without a box, a fixed Filter button and plain menu rows.
- Unreleased: the minus toggle of expanded recipe headers keeps its shape, like the plus.
