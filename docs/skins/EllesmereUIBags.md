# EllesmereUI Bags Borders

Optional outer borders for **EllesmereUI Bags** windows (`EUI_MainBagFrame`, `EUI_ReagentBagFrame`, `EUI_BankFrame`, `EUI_BagsWindowFrame`, `EUI_BagsKeyringFrame`), implemented in [Skins/EllesmereUIBags.lua](../../EUIAdditionalSkinning/Skins/EllesmereUIBags.lua).

## How it works

- Independent from Naowh Forever (`EUIAdditionalSkinningDB.euiBags`, enabled by default and toggled under **EllesmereUI > Border EllesmereUI bags** or `/eas euibags`).
- Matches **EllesmereUI Windows** (`WSkin.AtlasBorder` / `blizzWin`, consistent with Blizzard and Naowh windows) while hiding the stock dark gray bag border when enabled, falling back to `Engine/Borders.lua` -> `ns.ApplyConfiguredBorder(..., "EllesmereUIBags")` when the Blizzard window engine is unavailable or `EllesmereUIBags` uses `Manual` border mode.
- Defers frame-creation border attachment cleanly out of combat via `ns.AfterCombat`.
- A live border change (`ns.OnBorderStyleChanged`) re-applies every watched window, including those
  with no host of ours (EllesmereUI Windows mode, or opened while borders were Off).
- Four of the windows exist at login. The keyring window (`EUI_BagsKeyringFrame`, WoW Forever) is
  built on the first click of the bags' Keyring Icon, and that icon is built in
  `EUI_MainBagFrame:SyncHeaderIcons` the first time it is turned on. `ns.EUI.AfterBagsKeyringClick`
  post-hooks `SyncHeaderIcons` to find the icon (`_keyringBtn`), then the icon's `OnClick`, so the
  window is watched and bordered on that first click. Cost: one boolean test per `SyncHeaderIcons`
  call and per icon click.
