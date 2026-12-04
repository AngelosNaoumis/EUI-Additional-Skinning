# EllesmereUI Bags Borders

Optional outer borders for **EllesmereUI Bags** windows (`EUI_MainBagFrame`, `EUI_ReagentBagFrame`, `EUI_BankFrame`, `EUI_BagsWindowFrame`, `EUI_BagsKeyringFrame`), implemented in [Skins/EllesmereUIBags.lua](../../EUIAdditionalSkinning/Skins/EllesmereUIBags.lua).

## How it works

- Independent from Naowh Forever (`EUIAdditionalSkinningDB.euiBags`, enabled by default and toggled under **EllesmereUI > Border EllesmereUI bags** or `/eas euibags`).
- Matches **EllesmereUI Windows** (`WSkin.AtlasBorder` / `blizzWin`, consistent with Blizzard and Naowh windows) while hiding the stock dark gray bag border when enabled, falling back to `Engine/Borders.lua` -> `ns.ApplyConfiguredBorder(..., "EllesmereUIBags")` when the Blizzard window engine is unavailable or `EllesmereUIBags` uses `Manual` border mode.
- Defers frame-creation border attachment cleanly out of combat via `ns.AfterCombat`.
