-- LibSharedMedia-3.0 font registration and conditional skip when SharedMedia_SyntaxErrorUI is loaded.
local T = dofile('tests/support.lua')

local registered = {}
local mockLSM = {
    Register = function(_, mediaType, name, path)
        registered[#registered + 1] = {type = mediaType, name = name, path = path}
    end,
}
LibStub = setmetatable({
    GetLibrary = function(_, name)
        if name == 'LibSharedMedia-3.0' then return mockLSM end
    end,
}, {
    __call = function(_, name)
        if name == 'LibSharedMedia-3.0' then return mockLSM end
    end,
})

-- Nothing registers at file load (SavedVariables are not read yet), nor while switched off.
T.loaded.SharedMedia_SyntaxErrorUI = false
local ns = T.Load()
assert(#registered == 0, 'fonts registered before the saved settings were read')
EUIAdditionalSkinningDB = {disabled = true}
T.Fire('ADDON_LOADED', T.ADDON)
assert(#registered == 0, 'fonts registered while the addon is switched off')
EUIAdditionalSkinningDB = {}
T.Fire('ADDON_LOADED', 'SomeOtherAddon')
assert(#registered == 0, 'fonts registered on another addon loading')

-- Case 1: switched on, SharedMedia_SyntaxErrorUI is NOT loaded -> all 5 fonts register.
T.Fire('ADDON_LOADED', T.ADDON)
assert(#registered == 5, 'expected all 5 fonts when SharedMedia_SyntaxErrorUI is absent, got ' .. #registered)
local byName = {}
for _, item in ipairs(registered) do
    assert(item.type == 'font', 'unexpected media type: ' .. tostring(item.type))
    byName[item.name] = item.path
end
for _, expected in ipairs({
    '|cFF0CD29FEAS|r |cFFFFFF00Gilroy Medium|r',
    '|cFF0CD29FEAS|r |cFFFFFF00Gilroy SemiBold|r',
    '|cFF0CD29FEAS|r |cFFFFFF00Quicksand SemiBold|r',
    '|cFF0CD29FEAS|r |cFFFFFF00Adobe Blank 2|r',
    '|cFF8C1616SEUI|r |cFFFFFF00Outfit Semibold|r',
}) do
    assert(byName[expected] and byName[expected]:find('Media\\Fonts\\', 1, true),
        'missing registered font: ' .. expected)
end

-- Case 2: SharedMedia_SyntaxErrorUI IS loaded -> Outfit Semibold is skipped, only the other 4 register.
registered = {}
T.loaded.SharedMedia_SyntaxErrorUI = true
ns.RegisterSharedMediaFonts()
assert(#registered == 4, 'expected 4 fonts when SharedMedia_SyntaxErrorUI is loaded, got ' .. #registered)
for _, item in ipairs(registered) do
    assert(item.name ~= '|cFF8C1616SEUI|r |cFFFFFF00Outfit Semibold|r',
        'registered font already provided by SharedMedia_SyntaxErrorUI')
end

LibStub = nil
print('PASS: LibSharedMedia fonts register cleanly and defer SEUI Outfit Semibold when SharedMedia_SyntaxErrorUI is loaded')
