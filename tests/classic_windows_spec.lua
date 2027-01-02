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
assert(auction.active and not tab.skin.Tab, 'leave standalone artwork intact')
local tabs = {}
local function add(name, text)
    local t = T.Frame('Button', host, name)
    t.label = T.FontString(t, text)
    t.label.size = 10
    t:SetWidth(100)
    tabs[#tabs + 1] = t
    return t
end
local first = add('LibAHFrame-1.0-RXPGuides', 'RXPGuides')
local shop = add('ShoppingTab', 'Shopping')
local other = add('OtherTab', 'Other')
local last = add('LibAHFrame-1.0-Disenchantry', 'Disenchantry')
AuctionatorAHTabsContainer = {Tabs = {shop}}
local lib = {internalState = {Tabs = tabs}}
LibStub = function() return lib end
host.right, last.right = 720, 770
local resized = 0
PanelTemplates_TabResize = function(t, _, width)
    last.right = last.right - t:GetWidth() + width
    t:SetWidth(width)
    resized = resized + 1
end
T.Refresh('AuctionTabs')
assert(last.right <= host.right and last:GetWidth() >= 88, 'fit Classic row with readable labels')
assert(shop:GetWidth() < 100 and other:GetWidth() == 100, 'trim only participating tabs')
assert(not first.skin.Tab and not last.skin.Tab and not first.points, 'keep native art and anchors')
T.Refresh('AuctionTabs')
assert(resized == 3, 'no cumulative shrink')
assert(not prof.active and not planner.skin.Shell and not toggle.skin.Button, 'leave the native planner intact')
assert(not rxp.active and not guide.BottomFrame.backdrop, 'leave the Classic guide intact')
profile.windowSkinLook = 'blizzard'
for _, card in ipairs({'off', 'blizzard'}) do
    styles.auctionhouse = card
    assert(auction.available(), 'Blizzard look skipped the tab width adjustment')
    first:SetWidth(100); shop:SetWidth(100); last:SetWidth(100)
    last.right, resized = 770, 0
    T.Refresh('AuctionTabs')
    assert(last.right <= host.right and last:GetWidth() >= 88, 'fit Blizzard row')
    assert(not first.skin.Tab and not last.skin.Tab and not first.points, 'keep Blizzard artwork and order')
    T.Refresh('AuctionTabs')
    assert(resized == 3 and other:GetWidth() == 100, 'stable Blizzard widths')
end
styles.auctionhouse = 'off'
profile.windowSkinLook = 'eui'
styles.professions = 'eui'
assert(prof.available() and not auction.available(), 'independent window cards')
styles.auctionhouse = 'blizzard'
assert(auction.available(), 'Blizzard card skipped the tab width adjustment')
styles.auctionhouse, styles.professions = 'modern', 'off'
assert(auction.available() and not prof.available(), 'accept modern and respect disabled professions')
profile.windowSkinLook = 'forever'
assert(rxp.available(), 'Forever guide stays enabled')
EllesmereUI.ProfileWindowSkinLook = nil
EllesmereUIDB = {windowSkinStyleSlots = {active = 'classic'}}
assert(not rxp.available(), 'older EUI active look fallback')
print('PASS: Classic guide and per-window auction and profession styles')
