-- Naowh Forever layout corrections (Integrations/NaowhForever/Layout.lua): Beasts rows centred on
-- their icon, quest counts on Dungeon Journal cards on the best-in-slot count's bottom line; each
-- frame once, nothing else moved, nothing while Naowh styling is off.
local T = dofile('tests/support.lua')
T.enabled.NaowhForever = true
EUIAdditionalSkinningDB = nil
local A = T.Load()
T.Fire('ADDON_LOADED', T.ADDON)

local body = T.Frame('Frame')
local function Row()
    local row = T.Frame('Button', body)
    row.icon, row.name, row.sub = T.Texture(row), T.FontString(row, 'Claw'), T.FontString(row, 'Rank 2')
    row.name:SetPoint('TOPLEFT', row.icon, 'TOPRIGHT', 10, -2)
    return row
end
local row, header = Row(), T.Frame('Frame', body)
header.name = T.FontString(header, 'Abilities'); header.name:SetPoint('LEFT')

local function Card(content)
    local card = T.Frame('Button', content)
    card.dungeon, card.quests, card.bis = {}, T.FontString(card, '3 quests'), T.FontString(card, '')
    card.quests:SetPoint('RIGHT', card.bis, 'LEFT', -10, 0)
    return card
end
local window, card = T.Frame('Frame'), nil
NaowhForever = {
    Training = {View = {body = body}, BeastsView = {Draw = function() end}},
    Journal = {Home = {Build = function(parent)
        local scroll = T.Frame('ScrollFrame', T.Frame('Frame', parent))
        scroll:SetScrollChild(T.Frame('Frame', scroll))
        card = Card(scroll.scrollChild)
    end}},
}
T.loaded.NaowhForever = true; T.Fire('ADDON_LOADED', 'NaowhForever')
T.loaded.NaowhForever_Training = true; T.Fire('ADDON_LOADED', 'NaowhForever_Training')
T.loaded.NaowhForever_DungeonJournal = true; T.Fire('ADDON_LOADED', 'NaowhForever_DungeonJournal')

NaowhForever.Training.BeastsView.Draw()
local name, sub = row.name.points, row.sub.points
assert(#name == 2 and name[1][1] == 'BOTTOMLEFT' and name[1][2] == row.icon and name[1][3] == 'RIGHT' and name[1][5] > 0,
    'a Beasts name does not end above the icon middle')
assert(#sub == 2 and sub[1][1] == 'TOPLEFT' and sub[1][2] == row.icon and sub[1][3] == 'RIGHT' and sub[1][5] == -name[1][5],
    'a Beasts second line does not start below the icon middle')
assert(header.name.points[1][1] == 'LEFT', 'a row without an icon was moved')
NaowhForever.Training.BeastsView.Draw()
assert(row.name.points == name, 'a placed Beasts row was anchored again')

NaowhForever.Journal.Home.Build(window)
local quests = card.quests.points
assert(#quests == 1 and quests[1][1] == 'BOTTOMRIGHT' and quests[1][2] == card.bis and quests[1][3] == 'BOTTOMLEFT',
    'a journal quest count is not on the best-in-slot bottom line')

-- Styling off: new rows keep Naowh's anchors.
A.Naowh.Live = function() return false end
local late = Row()
NaowhForever.Training.BeastsView.Draw()
assert(late.name.points[1][1] == 'TOPLEFT', 'a row was moved while Naowh styling is off')
print('PASS: Naowh layout: Beasts rows centred, journal quest counts aligned, once per frame, off when not live')
