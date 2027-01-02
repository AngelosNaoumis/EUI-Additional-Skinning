# RestedXP and Disenchantry

On the modern auction house, LibAHTab creates LibAHFrame-1.0-RXPGuides and
LibAHFrame-1.0-Disenchantry. Its root starts at the last Blizzard tab, where
Auctionator also starts. Anchor the first extension after the last
AuctionatorAHTabsContainer.Tabs button when present. Follow library order
and observe frameRef visibility for selection. Leave unrelated buttons alone.

AUCTION_HOUSE_SHOW queues discovery after delayed creation. Without the library,
look for the direct RXPGuides button and DisenchantryAuctionTab instead.
The legacy AuctionFrame, auction logic and result row styling are outside scope.
Check both switches, selection and spacing after reopening the auction house.
When both extension tabs end the library row, trim excess padding to fit the window while preserving room for both labels.

## Panel controls

Use the library tab's frameRef or identify the standalone panel by its fields.
RestedXP exposes searchButton, buyButton and ResultsInset. The second anchor
argument on buyButton identifies its unnamed Close button. Leave sortable headers,
item buttons and money displays alone.

Disenchantry creates scan, cancelBuy, material, materialMenu, moneyFields and
rows at construction. Style the menu choices, direct checkbox and each row's
purchase button once, including hidden controls. Restore each currency texture
anchored outside the input after EditBox fades the template. Check the open
menu, currency icons, Include losses and populated results in game.

At installation, follow the auctionhouse window card. Keep stock artwork under Classic and Blizzard. If the library row extends beyond the window,
share the excess across enabled extension and Auctionator tabs by reducing
padding with PanelTemplates_TabResize. Leave Blizzard tabs and library order
alone. An individually disabled auction house in the EUI look stays untouched. Reload after switching looks.

## History

- 3.3.0: added.
- 3.4.0: overflowing tabs are fitted under the Blizzard look too.
