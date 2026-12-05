-- OneForAll Auction House tab: nothing before the auction house opens; its own "OFA" tab styled and selected with its page, the page's buttons/inputs/scroll bar styled, the buy question's NineSlice border faded into a panel, its show/hide hooks post-hooked (never replaced); the LibAHTab button when OneForAll uses the library.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/OneForAll.lua')

local shown, hidden, asked = 0, 0, 0
local AT = {}
function AT.OnShown() shown = shown + 1 end
function AT.OnHidden() hidden = hidden + 1 end
function AT.Show() end
function AT.Ask() asked = asked + 1 end
OneForAll = {UI = {}, AHTab = AT}

T.Install('OneForAll')
local host = T.Frame('Frame', nil, 'AuctionHouseFrame')
T.Fire('AUCTION_HOUSE_SHOW'); T.Flush()
assert(#T.timers == 0, 'work queued before the tab exists')

-- AUCTION_HOUSE_SHOW: OneForAll builds its page, then its tab one frame later.
local page = T.Frame('Frame', host)
page.nav = T.Frame('Frame', page); page.listFrame = T.Frame('Frame', page)
local slot = T.Frame('Button', page.nav); slot.label = T.FontString(slot, 'Head')
local level = T.Frame('EditBox', page.nav)
local list = T.Frame('ScrollFrame', page.listFrame); list.ScrollBar = T.Frame('Slider', list)
local buyView = T.Frame('Frame', page)
local dialog = T.Frame('Frame', buyView)
local border = T.Frame('Frame', dialog)
border.TopLeftCorner = T.Texture(border, 'BORDER'); border.BottomRightCorner = T.Texture(border, 'BORDER')
local accept = T.Frame('Button', dialog); accept.label = T.FontString(accept, 'Accept')
-- A main navigation button: its fill is EllesmereUI's raised panel shade.
local navButton = T.Frame('Button', page.nav); navButton.text = T.FontString(navButton, 'Browse')
navButton.view, navButton.sel, navButton.bg = 'browse', T.Texture(navButton), T.Texture(navButton, 'BACKGROUND')
page:Hide()
T.Fire('AUCTION_HOUSE_SHOW')
local tab = T.Frame('Button', host, 'OneForAllAHTab'); tab.label = T.FontString(tab, 'OFA')
T.Flush()
assert(tab.skin and tab.skin.Tab and tab.selected == false, 'OFA tab not styled, or shown selected')
assert(not slot.skin.Button, 'hidden page walked')

-- The tab's click shows the page: OneForAll calls AT.OnShown from the page's OnShow.
page:Show(); AT.OnShown(); T.Flush()
assert(shown == 1, 'OnShown replaced')
assert(tab.selected == true, 'OFA tab not selected with its page')
assert(slot.skin.Button and level.skin.EditBox and list.ScrollBar.skin.ScrollBar, 'page controls not styled')
assert(border.skin and border.skin.FadeNineSlice and dialog.skin.Panel and accept.skin.Button,
    'buy question kept its Blizzard border')
local rr, rg, rb = ns.Palette.Shade(T.S, 'raised')
local fill = navButton.bg.color
assert(fill and fill[1] == rr and fill[2] == rg and fill[3] == rb and fill[4] == 0.7,
    'navigation fill is not the raised panel shade')
AT.Ask(); T.Flush()
assert(asked == 1, 'Ask replaced')

-- Another tab hides the page.
page:Hide(); AT.OnHidden(); T.Flush()
assert(hidden == 1 and tab.selected == false, 'OFA tab stayed selected after leaving it')

-- With LibAHTab (Auctionator or TSM loaded), OneForAll's button comes from the library.
OneForAllAHTab = nil
local T2 = dofile('tests/support.lua')
T2.Load('Skins/OneForAll.lua')
local AT2 = {OnShown = function() end, OnHidden = function() end}
OneForAll = {UI = {}, AHTab = AT2}
local libButton = T2.Frame('Button', nil); libButton.label = T2.FontString(libButton, 'OFA')
LibStub = function(name)
    if name == 'LibAHTab-1-0' then
        return {GetButton = function(_, id) if id == 'OneForAll' then return libButton end end}
    end
end
T2.Install('OneForAll')
local host2 = T2.Frame('Frame', nil, 'AuctionHouseFrame')
local page2 = T2.Frame('Frame', host2); page2.nav = T2.Frame('Frame', page2); page2.listFrame = T2.Frame('Frame', page2)
AT2.OnShown(); T2.Flush()
assert(libButton.skin and libButton.skin.Tab and libButton.selected == true, 'LibAHTab button not styled')
LibStub = nil

print('PASS: OneForAll Auction House: idle until built, OFA tab styled/selected with its page, page controls, buy question panel, hooks preserved, LibAHTab button')
