-- Declarative settings registry and compact per-skin SavedVariables.
local T = dofile('tests/support.lua')
local ns = T.Load()

local entry = {id = 'FutureSkin', label = 'Future Skin', targets = {'FutureSkin'}, buttons = true}
ns.skinCatalog[#ns.skinCatalog + 1] = entry
ns.skinCatalogByID.FutureSkin = entry
local reset = 0
local sections = {{section = 'ADVANCED', settings = {
    {key = 'enabledPart', type = 'toggle', label = 'Enabled Part', default = true},
    {key = 'amount', type = 'slider', label = 'Amount', default = 8, min = 4, max = 32},
    {type = 'dropdown', label = 'Existing Value', get = function() return 'a' end,
        set = function() end, values = {a = 'A'}},
    {type = 'colorpicker', label = 'Existing Color', get = function() return 1, 1, 1 end,
        set = function() end},
}}}
ns.RegisterSkinSettings('FutureSkin', sections, {reset = function() reset = reset + 1 end})
assert(ns.skinSettings.FutureSkin.sections == sections, 'registered settings were copied or lost')
assert(not pcall(ns.RegisterSkinSettings, 'FutureSkin', {}), 'duplicate registration was accepted')
assert(not pcall(ns.RegisterSkinSettings, 'MissingSkin', {}), 'unknown skin registration was accepted')

assert(ns.SkinSetting('FutureSkin', 'amount', 8) == 8, 'default setting not returned')
ns.SetSkinSetting('FutureSkin', 'enabledPart', false, true)
assert(ns.SkinSetting('FutureSkin', 'enabledPart', true) == false, 'an explicit false override was lost')
ns.SetSkinSetting('FutureSkin', 'enabledPart', true, true)
ns.SetSkinSetting('FutureSkin', 'amount', 12, 8)
assert(ns.SkinSetting('FutureSkin', 'amount', 8) == 12
    and EUIAdditionalSkinningDB.skinSettings.FutureSkin.amount == 12, 'non-default setting not persisted')
ns.SetSkinSetting('OtherSkin', 'amount', 20, 8)
assert(ns.SkinSetting('FutureSkin', 'amount', 8) == 12, 'skin settings are coupled')
ns.SetSkinSetting('FutureSkin', 'amount', 8, 8)
assert(not EUIAdditionalSkinningDB.skinSettings.FutureSkin, 'default did not remove the per-skin table')

EUIAdditionalSkinningDB.buttonStyles = {FutureSkin = 'gamemenu', OtherSkin = 'window'}
EUIAdditionalSkinningDB.skinFeatures = {FutureSkin = {part = false}, OtherSkin = {part = false}}
ns.ResetSkinSettings('FutureSkin')
assert(reset == 1 and not EUIAdditionalSkinningDB.skinSettings.FutureSkin
    and not EUIAdditionalSkinningDB.buttonStyles.FutureSkin
    and not EUIAdditionalSkinningDB.skinFeatures.FutureSkin, 'per-skin reset left registered or legacy values')
assert(EUIAdditionalSkinningDB.skinSettings.OtherSkin and EUIAdditionalSkinningDB.buttonStyles.OtherSkin
    and EUIAdditionalSkinningDB.skinFeatures.OtherSkin, 'per-skin reset changed another skin')

-- One-time SavedVariables cleanup removes only retired ownership. Unrelated skin values survive
-- exactly as saved.
T = dofile('tests/support.lua')
EUIAdditionalSkinningDB = {
    skins = {LayerSwap = false, Altoholic = false},
    buttonStyles = {LayerSwap = 'window', Altoholic = 'gamemenu'},
    skinFeatures = {LayerSwap = {part = false}, BattlegroundEnemiesFixed = {castbars = false, icons = false}},
    skinSettings = {LayerSwap = {buttonFontSize = 9}, Altoholic = {buttonFontSize = 8},
        NaowhForever = {buttonFontSize = 10, autoResizeButtonText = true, minimumAutoFontSize = 5}},
}
ns = T.Load()
ns.DB()
assert(not EUIAdditionalSkinningDB.skins.LayerSwap and not EUIAdditionalSkinningDB.buttonStyles.LayerSwap
    and not EUIAdditionalSkinningDB.skinFeatures.LayerSwap and not EUIAdditionalSkinningDB.skinSettings.LayerSwap,
    'retired LayerSwap SavedVariables were not removed')
assert(not EUIAdditionalSkinningDB.skinSettings.NaowhForever,
    'obsolete Naowh typography settings were not removed')
assert(EUIAdditionalSkinningDB.skins.Altoholic == false
    and EUIAdditionalSkinningDB.buttonStyles.Altoholic == 'gamemenu'
    and EUIAdditionalSkinningDB.skinSettings.Altoholic.buttonFontSize == 8,
    'cleanup changed unrelated preferences')
assert(EUIAdditionalSkinningDB.skinFeatures.BattlegroundEnemiesFixed.icons == false
    and EUIAdditionalSkinningDB.skinFeatures.BattlegroundEnemiesFixed.castbars == nil,
    'obsolete BGE castbar setting was not removed independently')

print('PASS: declarative skin setting registration, defaults, validation, isolation, legacy compatibility and reset')
