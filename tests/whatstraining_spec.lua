-- What's Training?: embedded in the Spellbook, so no window shell (no second background or border), controls styled, spell icons squared, square icon toggles without a box, the Filter button without its oversized background and its menu rows as plain white text, its Refresh post-hooked, warm passes create nothing; its own floating, settings and Train All windows shelled when created (slash, broker and minimap launchers post-hooked, never replaced), its dropdown menus a panel; nothing when its EUI toggle is off.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/WhatsTraining.lua')

local overlay = T.Frame('Frame', nil, 'WhatsTrainingOverlay') -- parented to the Spellbook in game
local window = T.Frame('Frame', overlay, 'WhatsTrainingFrame')
local filter = T.Frame('Button', window); filter.label = T.FontString(filter, 'All')
local refreshed = 0
function window:Refresh() refreshed = refreshed + 1 end
local row = T.Frame('Button', window)
row.spell = {icon = T.Texture(row)}

-- Launchers: the slash command and the two LibDataBroker objects (broker, minimap).
local opened = {}
SlashCmdList.WHATSTRAINING = function() opened.slash = (opened.slash or 0) + 1 end
local brokers = {
    WhatsTraining = {OnClick = function() opened.broker = (opened.broker or 0) + 1 end},
    WhatsTrainingMinimap = {OnClick = function() opened.minimap = (opened.minimap or 0) + 1 end},
}
LibStub = function(name)
    if name ~= 'LibDataBroker-1.1' then return nil end -- LibSharedMedia (Core/Media.lua): not installed here
    return {GetDataObjectByName = function(_, object) return brokers[object] end}
end

T.Install('WhatsTraining')
assert(not window.skin.Shell and not overlay.skin.Shell, 'a window shell covers the Spellbook page')
assert(filter.skin.Button, 'controls inside the page not styled')
assert(row.spell.icon.skin and row.spell.icon.skin.SquareIcon, 'spell icon not squared')
window:Refresh()
assert(refreshed == 1 and #T.timers > 0, 'Refresh hook missing or replaced the original')
T.Flush()
local regions = #window.regions
T.Refresh('WhatsTraining'); T.Refresh('WhatsTraining')
assert(#window.regions == regions, 'warm pass created regions')

-- /wt builds the floating window (UIPanelDialogTemplate) on first use: the slash hook finds it.
local floating = T.Frame('Frame', nil, 'WhatsTrainingFloatingFrame')
floating.Title = T.FontString(floating, "What's Training?")
local spells = T.Frame('Frame', floating, 'WhatsTrainingFloatingFrameSpells')
local spellsRefreshed = 0
function spells:Refresh() spellsRefreshed = spellsRefreshed + 1 end
local spellRow = T.Frame('Button', spells); spellRow.spell = {icon = T.Texture(spellRow)}
SlashCmdList.WHATSTRAINING('')
assert(opened.slash == 1, 'slash command replaced')
T.Flush()
assert(floating.skin.Shell, 'floating window not shelled')
assert(spellRow.spell.icon.skin and spellRow.spell.icon.skin.SquareIcon, 'floating window spell icon not squared')
spells:Refresh(); T.Flush()
assert(spellsRefreshed == 1, 'floating list Refresh replaced')

-- Square icon toggles: the icon alone with an accent hover, no EUI box.
local gear = T.Frame('Button', spells); gear.Icon = T.Texture(gear, 'ARTWORK'); function gear:SetIcon() end
gear.normal = T.Texture(gear, 'BACKGROUND'); gear.highlight = T.Texture(gear, 'HIGHLIGHT')
-- The professions page's Filter button (a plain Button): atlas background 4px outside it, a reset X,
-- and its menu as a child with a title and option rows.
local professions = T.Frame('Frame', floating, 'WhatsTrainingFloatingFrameProfessions')
local profSearch = T.Frame('EditBox', professions, 'WhatsTrainingFloatingFrameProfessionsSearch')
profSearch:SetHeight(20); profSearch:SetPoint('TOPLEFT', 8, -8)
profSearch.clearButton = T.Frame('Button', profSearch); profSearch.clearButton:SetSize(17, 17)
profSearch.clearButton.icon = T.Texture(profSearch.clearButton, 'ARTWORK')
profSearch.clearButton:SetPoint('RIGHT', profSearch, 'RIGHT', -3, 0)
professions.searchBox = profSearch
local filterButton = T.Frame('Button', professions, 'WhatsTrainingFloatingFrameProfessionsFilter'); filterButton:SetSize(90, 20)
filterButton:SetPoint('TOPRIGHT', -40, -8)
profSearch:SetPoint('TOPRIGHT', filterButton, 'TOPLEFT', -4, 0)
filterButton.Background = T.Texture(filterButton, 'BACKGROUND'); filterButton.Text = T.FontString(filterButton, 'Filter')
filterButton.Text:SetTextColor(1, 0.82, 0)
function filterButton:GetMenu() return self.popup end
filterButton.ResetButton = T.Frame('Button', filterButton); filterButton.ResetButton.label = T.FontString(filterButton.ResetButton, 'x')
local filterMenu = T.Frame('Frame', filterButton, 'WhatsTrainingMenu2'); filterMenu.rootMenu = filterMenu
filterMenu.backing = T.Texture(filterMenu, 'BACKGROUND'); filterMenu.borderFrame = T.Frame('Frame', filterMenu)
filterMenu.border = T.Texture(filterMenu.borderFrame, 'OVERLAY'); filterButton.popup = filterMenu
local title = T.Frame('Frame', filterMenu); title.fontString = T.FontString(title, 'Sources')
local option = T.Frame('Button', filterMenu); option.menu = filterMenu
option.text = T.FontString(option, 'Show recipes requiring reputation'); option.fontString = option.text
T.Refresh('WhatsTraining')
-- Our added textures are found by layer: the skin keeps them in weak tables, not on the frames.
local function Layer(frame, layer)
    for _, region in ipairs(frame.regions) do
        if region.kind == 'Texture' and region.layer == layer and region.color then return region end
    end
end
local function Glyph(button)
    for _, region in ipairs(button.regions) do
        if region.kind == 'Texture' and region.layer == 'OVERLAY'
            and (region.atlas == 'uitools-icon-close' or tostring(region.path):find('eui%-close')) then return region end
    end
end
assert(not gear.skin.Button and gear.normal.alpha == 0 and gear.highlight.alpha == 0 and gear.Icon.skin.SquareIcon,
    'icon toggle boxed or its native square art kept')
local gearHover = Layer(gear, 'HIGHLIGHT')
assert(gearHover and gearHover.color[1] == T.accent[1] and gearHover.color[4] == 0.15,
    'icon toggle has no accent hover')
local hovers = #gear.regions
T.Refresh('WhatsTraining')
assert(#gear.regions == hovers, 'icon hover recreated')
assert(filterButton.Background.alpha == 0 and filterButton.skin.Button and filterButton.Text.textColor[1] == 1
    and filterButton.Text.textColor[3] == 1, 'Filter button keeps its oversized background or a gold/grey label')
assert(filterButton.width < 90 and filterButton.height == 16, 'Professions Filter button was not compacted')
assert(select(4, profSearch:GetPoint(2)) == -8 and select(2, profSearch:GetPoint(2)) == filterButton,
    'Professions search box not spaced clear of compacted Filter')
assert(not profSearch.clearButton.skin.Button and profSearch.clearButton.width == 14
    and Glyph(profSearch.clearButton), 'Search clear X boxed or oversized')
assert(not filterButton.ResetButton.skin.Button and Glyph(filterButton.ResetButton), 'Filter reset X boxed')
assert(filterMenu.skin.Panel and filterMenu.backing.alpha == 0, 'Filter menu not a panel')
assert(not option.skin.Button and option.text.textColor[1] == 1 and option.text.textColor[3] == 1,
    'menu rows boxed as buttons or their text not white')
assert(title.fontString.textColor[1] == T.accent[1], 'menu title not in the accent')

-- The minimap's right click opens the settings window; the trainer builds the Train All dialog.
local settings = T.Frame('Frame', nil, 'WhatsTrainingSettings')
local done = T.Frame('Button', settings); done.label = T.FontString(done, 'Done')
brokers.WhatsTrainingMinimap.OnClick(nil, 'RightButton')
assert(opened.minimap == 1, 'minimap launcher replaced')
T.Flush()
assert(settings.skin.Shell and done.skin.Button, 'settings window not shelled or its button not styled')
local confirm = T.Frame('Frame', nil, 'WhatsTrainingTrainAllConfirmation')
local accept = T.Frame('Button', confirm, 'WhatsTrainingTrainAllAccept'); accept.label = T.FontString(accept, 'Train All')
brokers.WhatsTraining.OnClick(nil, 'LeftButton')
assert(opened.broker == 1, 'broker launcher replaced')
T.Flush()
assert(confirm.skin.Shell and accept.skin.Button, 'Train All confirmation not shelled')
-- 12.0.0 builds its Train All button when Blizzard's trainer loads: that load's pass styles it.
local trainAll = T.Frame('Button', UIParent, 'WhatsTrainingTrainAllButton'); trainAll.label = T.FontString(trainAll, 'Train All')
T.Fire('ADDON_LOADED', 'Blizzard_TrainerUI'); T.Flush()
assert(trainAll.skin.Button, 'Train All button not styled')

-- Its dropdown menu (Forever/Menu.lua) opens under a dropdown button on the page.
local menu = T.Frame('Frame', window, 'WhatsTrainingMenu1'); menu.rootMenu = menu
menu.backing = T.Texture(menu, 'BACKGROUND'); menu.borderFrame = T.Frame('Frame', menu)
menu.border = T.Texture(menu.borderFrame, 'OVERLAY')
T.Refresh('WhatsTraining')
assert(menu.backing.alpha == 0 and menu.border.alpha == 0 and menu.skin.Panel, 'dropdown menu art kept')

-- Recipe list headers keep their plus and minus toggles; a recipe's icon is squared.
local recipes = {}
for name, file in pairs({plus = 'Interface\\Buttons\\UI-PlusButton-Up', minus = 'Interface\\Buttons\\UI-MinusButton-Up',
        recipe = 'Interface\\Icons\\INV_Misc_Gear_01'}) do
    local r = T.Frame('Button', window)
    r.rankBackground, r.icon, r.label = T.Texture(r), T.Texture(r), T.FontString(r, name)
    r.icon:SetTexture(file)
    recipes[name] = r.icon
end
T.Refresh('WhatsTraining')
assert(recipes.recipe.skin and recipes.recipe.skin.SquareIcon, 'recipe icon not squared')
assert(not (recipes.plus.skin and recipes.plus.skin.SquareIcon), 'plus toggle cropped as an icon')
assert(not (recipes.minus.skin and recipes.minus.skin.SquareIcon), 'minus toggle cropped as an icon')

-- A second load with its EUI toggle off installs nothing.
local T2 = dofile('tests/support.lua')
T2.S.IsEnabled = function() return false end
T2.Load('Skins/WhatsTraining.lua')
local other = T2.Frame('Frame', nil, 'WhatsTrainingFrame')
T2.loaded.WhatsTraining = true
T2.Fire('ADDON_LOADED', 'WhatsTraining')
T2.registered[T2.PREFIX .. "What's Training?"](T2.S); T2.Flush()
assert(not other.skin.Shell and #T2.ns.modules == 0, 'installed with its EUI toggle off')
print("PASS: What's Training? no shell inside the Spellbook, controls styled, squared spell icons, post-hooked Refresh, warm passes, floating/settings/Train All windows, launchers, menus, EUI toggle off")
