local ADDON, ns = ...

local FONT_PATH = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Fonts\\"
local SHARED_MEDIA = "LibSharedMedia-3.0"
local SEUI_ADDON = "SharedMedia_SyntaxErrorUI"

-- Fonts shipped inside Media/Fonts/. Entries with `skipIfLoaded` defer to that addon when loaded.
local FONTS = {
    {name = "|cFF0CD29FEAS|r |cFFFFFF00Gilroy Medium|r", file = "Gilroy-Medium.ttf"},
    {name = "|cFF0CD29FEAS|r |cFFFFFF00Gilroy SemiBold|r", file = "Gilroy-SemiBold.ttf"},
    {name = "|cFF0CD29FEAS|r |cFFFFFF00Quicksand SemiBold|r", file = "Quicksand-SemiBold.ttf"},
    -- No visible glyphs: text set in it draws nothing (a way to hide a text element).
    {name = "|cFF0CD29FEAS|r |cFFFFFF00Adobe Blank 2|r", file = "AdobeBlank2.ttf"},
    {name = "|cFF8C1616SEUI|r |cFFFFFF00Outfit Semibold|r", file = "Outfit-SemiBold.ttf", skipIfLoaded = SEUI_ADDON},
}

local function SharedMedia()
    local stub = rawget(_G, "LibStub")
    if type(stub) == "table" and type(stub.GetLibrary) == "function" then
        return stub:GetLibrary(SHARED_MEDIA, true)
    elseif type(stub) == "function" then
        return stub(SHARED_MEDIA, true)
    end
end

-- Register bundled SharedMedia fonts, skipping entries owned by loaded SharedMedia addons.
function ns.RegisterSharedMediaFonts()
    local lsm = SharedMedia()
    if not (lsm and type(lsm.Register) == "function") then return 0 end
    local registered = 0
    for _, font in ipairs(FONTS) do
        local skip = font.skipIfLoaded and ns.AddOnLoaded and ns.AddOnLoaded(font.skipIfLoaded)
        if not skip then
            lsm:Register("font", font.name, FONT_PATH .. font.file)
            registered = registered + 1
        end
    end
    return registered
end

ns.sharedMediaFonts = FONTS
-- The master switch lives in SavedVariables, which are read only at our own ADDON_LOADED:
-- register then, and not at all while the addon is switched off.
ns.OnEvent("ADDON_LOADED", function(_, name)
    if name == ADDON and ns.IsEnabled() then ns.RegisterSharedMediaFonts() end
end)
