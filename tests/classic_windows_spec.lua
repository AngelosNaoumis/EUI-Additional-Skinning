local T = dofile('tests/support.lua')
T.Load('Skins/ProfPlanner.lua', 'Skins/AuctionTabs.lua', 'Skins/RXPGuides.lua')
local guide = T.Frame('Frame', nil, 'RXPFrame')
guide.BottomFrame = T.Frame('Frame', guide)
local planner = T.Frame('Frame', nil, 'ProfPlannerFrame')
local toggle = T.Frame('Button', nil, 'ProfPlannerToggleButton')
local host = T.Frame('Frame', nil, 'AuctionHouseFrame')
host.Tabs = {T.Frame('Button', host)}
local tab = T.Frame('Button', host, 'DisenchantryAuctionTab')
local profile = {windowSkinLook = 'classic'}
EllesmereUI.GetActiveProfileData = function() return profile end
EllesmereUI.ProfileWindowSkinLook = function(p) return p.windowSkinLook end
local styles = {auctionhouse = 'off', professions = 'blizzard'}
EllesmereUI.GetBlizzWindowStyle = function(key) return styles[key] end
T.enabled.ProfPlanner = true
local auction = T.Install('AuctionTabs')
local prof = T.Install('ProfPlanner')
local rxp = T.Install('RXPGuides')
T.Fire('TRADE_SKILL_SHOW')
T.Fire('AUCTION_HOUSE_SHOW')
T.Flush()
assert(not auction.active and not tab.skin.Tab, 'leave the stock auction row intact')
assert(not prof.active and not planner.skin.Shell and not toggle.skin.Button, 'leave the native planner intact')
assert(not rxp.active and not guide.BottomFrame.backdrop, 'leave the Classic guide intact')
styles.professions = 'eui'
assert(prof.available() and not auction.available(), 'independent window cards')
styles.auctionhouse, styles.professions = 'modern', 'off'
assert(auction.available() and not prof.available(), 'accept modern and respect disabled professions')
profile.windowSkinLook = 'forever'
assert(rxp.available(), 'Forever guide stays enabled')
EllesmereUI.ProfileWindowSkinLook = nil
EllesmereUIDB = {windowSkinStyleSlots = {active = 'classic'}}
assert(not rxp.available(), 'older EUI active look fallback')
print('PASS: Classic guide and per-window auction and profession styles')
