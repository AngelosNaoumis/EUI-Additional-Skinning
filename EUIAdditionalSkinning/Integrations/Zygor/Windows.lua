local ADDON, ns = ...
-- Zygor's other windows, used by Skins/ZygorGuidesViewerForever.lua: the guide menu with its
-- settings, Gear Finder, the gold guide, the auction tools, the report windows, and its popups,
-- toasts and menus. Zygor reads their look from its active style table, so panes, fields, buttons
-- and menus are set there (runtime only, never its saved settings); each window gets EllesmereUI's
-- shell. Notes: docs/skins/ZygorGuidesViewerForever.md.
local Palette = ns.Palette
local ID = "ZygorGuidesViewerForever"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLOSE = "fontawesome-xmark"
local REPORTS = {"dumpFrameBasic", "dumpFrameReport"}
local PLAIN = {noTopBar = true} -- Zygor's headers hold tabs: no title bar stripe

-- Square, with a one-pixel edge, in place of Zygor's rounded art. One table, so a warm pass
-- changes nothing.
local FLAT = {bgFile = WHITE, edgeFile = WHITE, tile = true, tileSize = 20, edgeSize = 1,
    insets = {left = 0, right = 0, top = 0, bottom = 0}}

-- Style keys by the colour they get. Window backgrounds: clear, our shell shows.
local CLEAR_KEYS = {"GuideMenuBackdropColor", "GuideMenuBackdropBorderColor", "GearFinderBackdropColor",
    "GearFinderBackdropBorderColor", "GoldguideBackdropColor", "GoldguideBackdropBorderColor",
    "AuctionToolsBackdropColor", "AuctionToolsBackdropBorderColor", "BugBackdropColor", "BugBackdropBorderColor",
    "GuideMenuContentBackground", "GuideMenuContentBackdropColor", "GuideMenuContentBackdropBorderColor"}
local COLOR_KEYS = {
    pane = {"GuideMenuMenuBackgroundColor", "GuideMenuDetailsBackdropColor", "GuideMenuExpandedBackdropColor",
        "TriBackdropColor", "FloatMenuBackdropColor", "FloatMenuSmallBackdropColor", "AceGUIDropDownBackdropColor",
        "GuideMenuFeaturedDropdownBackdropColor", "DropDownPulloutColor", "NotificationPopupHeaderBackdropColor",
        "NotificationPopupContentBackdropColor"},
    field = {"BugEditBackdropColor", "SearchEditBackdropColor", "UIDropDownBackdropColor", "WidgetsBackdropColor",
        "AceGUIEditBackdropColor", "DropDownBackdrop1Color", "DropDownBackdrop2Color"},
    control = {"ButtonColor1", "AceGUIButtonTextureColor"},
    edge = {"GuideMenuMenuBackdropBorderColor", "GuideMenuDetailsBackdropBorderColor", "GuideMenuExpandedBackdropBorderColor",
        "FloatMenuBackdropBorderColor", "FloatMenuSmallBackdropBorderColor", "AceGUIDropDownBackdropBorderColor",
        "GuideMenuFeaturedDropdownBackdropBorderColor", "DropDownPulloutBorderColor", "SearchEditBorderColor",
        "UIDropDownBorderColor", "WidgetsBackdropBorderColor", "AceGUIEditBackdropBorderColor", "DropDownBackdrop2BorderColor",
        "NotificationPopupHeaderBackdropBorderColor", "NotificationPopupContentBackdropBorderColor", "ButtonBorderColor1",
        "ButtonHighlight", "ButtonHighlightColor1"},
}
local FLAT_KEYS = {"GuideMenuMenuBackground", "GuideMenuDetailsBackdrop", "GuideMenuContentBackdrop", "SearchBackdrop",
    "UIDropDownBackdrop", "WidgetsBackdrop", "FloatMenuBackdrop", "FloatMenuSmallBackdrop", "AceGUIDropDownBackdrop",
    "AceGUIEditBackdrop", "AceGUIEditBackdropMultiline", "AceGUIButtonTexture", "GuideMenuFeaturedDropdown",
    "DropDownPulloutBackdrop", "NotificationPopupHeaderBackdrop", "NotificationPopupContentBackdrop"}
-- Which of EllesmereUI's shades each colour is.
local SHADES = {pane = "raised", field = "inset", control = "control", edge = "track"}

-- Nested field of a table, nil when any step is missing.
local function Path(t, ...)
    for index = 1, select("#", ...) do
        if type(t) ~= "table" then return nil end
        t = t[select(index, ...)]
    end
    return t
end

-- Installs the hooks once. dressClose(button, icon) is the viewer's icon helper.
-- Returns patch(style, set): writes our keys with set(style, key, value), true when something
-- changed; repaint(z): Zygor's own repaint of each window it has built; dress(z): the window pass.
function ns.ZygorWindows(C, zygor, dressClose)
    local H, S = C.H, C.S
    local colors = {} -- in Zygor's format, changed in place so its references stay valid
    for name in pairs(SHADES) do colors[name] = {0, 0, 0, 1} end
    local text = {0, 0, 0, 1}
    local shelled = setmetatable({}, {__mode = "k"}) -- window -> true
    local closes = setmetatable({}, {__mode = "k"}) -- report window -> its close button, or false

    local function On() return ns.SkinFeature(ID, "windows") end

    local function Put(color, r, g, b)
        if color[1] == r and color[2] == g and color[3] == b then return false end
        color[1], color[2], color[3] = r, g, b
        return true
    end

    local function Patch(style, set)
        if not On() then return false end
        local changed = Put(text, Palette.Grey("soft"))
        for name, shade in pairs(SHADES) do changed = Put(colors[name], Palette.Shade(S, shade)) or changed end
        for _, key in ipairs(CLEAR_KEYS) do changed = set(style, key, style.Transparent) or changed end
        for name, keys in pairs(COLOR_KEYS) do
            for _, key in ipairs(keys) do changed = set(style, key, colors[name]) or changed end
        end
        for _, key in ipairs(FLAT_KEYS) do changed = set(style, key, FLAT) or changed end
        return set(style, "SearchEditTextColor", text) or changed
    end

    -- Colours Zygor writes in its code, not its style.
    local function Recolor(frame, color)
        if H.Allowed(frame) and frame.SetBackdropColor then
            frame:SetBackdropColor(color[1], color[2], color[3], color[4])
            frame:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end

    -- Shell and close button; false when there is nothing to do. The viewer's redraws run this pass,
    -- so a dressed window is left alone while it is hidden (its OnShow queues a pass).
    local function Window(frame, close)
        if not H.Allowed(frame) or (shelled[frame] and not ns.IsVisible(frame)) then return false end
        shelled[frame] = true
        H.Shell(frame, C.refresh, PLAIN)
        if close then dressClose(close, CLOSE) end
        return true
    end

    -- The report windows keep no field for their close button: the button in their top right corner.
    local function CornerButton(frame)
        if closes[frame] == nil then
            closes[frame] = false
            for _, child in ipairs({frame:GetChildren()}) do
                if child:GetObjectType() == "Button" and child:GetPoint(1) == "TOPRIGHT" then closes[frame] = child end
            end
        end
        return closes[frame]
    end

    local function GuideMenu(z)
        local window = Path(z, "GuideMenu", "MainFrame")
        if not (window and Window(window, Path(window, "Header", "CloseButton"))) then return end
        Recolor(Path(window, "FullColumnFeatured", "Dropdown", "frame"), colors.field)
        Recolor(Path(z, "GuideMenu", "MissingPopup", "Frame"), colors.pane)
    end

    local function GearFinder(z)
        local window = Path(z, "ItemScore", "GearFinder", "MainFrame")
        if window then Window(window, window.close) end
    end

    local function GoldGuide(z)
        local window = Path(z, "Goldguide", "MainFrame")
        if not (window and Window(window, Path(window, "HeaderFrame", "close"))) then return end
        Recolor(Path(window, "MenuFrame", "decor1"), colors.edge)
        Recolor(Path(window, "MenuFrame", "decor2"), colors.pane)
    end

    local function AuctionTools(z)
        local window = Path(z, "Gold", "Appraiser", "MainFrame")
        if not (window and Window(window, Path(window, "HeaderFrame", "close"))) then return end
        Recolor(window.ContentFrame, colors.pane)
    end

    local function Reports(z)
        for _, key in ipairs(REPORTS) do
            local window = Path(z, "BugReport", key)
            if H.Allowed(window) then Window(window, CornerButton(window)) end
        end
        local feedback = Path(z, "BugReport", "StepFeedback", "Frame")
        if feedback then Window(feedback, feedback.close) end
    end

    local function Dress(z)
        if not On() then return end
        GuideMenu(z)
        GearFinder(z)
        GoldGuide(z)
        AuctionTools(z)
        Reports(z)
    end

    -- Zygor's owners with a repaint of their own. The report windows are left out: Zygor's repaint
    -- of them expects fields that only one of the two has.
    local function Owners(z)
        return {{z.GuideMenu, "MainFrame", GuideMenu}, {Path(z, "ItemScore", "GearFinder"), "MainFrame", GearFinder},
            {z.Goldguide, "MainFrame", GoldGuide}, {Path(z, "Gold", "Appraiser"), "MainFrame", AuctionTools},
            {Path(z, "BugReport", "StepFeedback"), "Frame", Reports}}
    end

    local function Repaint(z)
        if not On() then return end
        for _, entry in pairs(Owners(z)) do
            local owner = entry[1]
            if type(owner) == "table" and owner[entry[2]] and type(owner.ApplySkin) == "function" then
                H.Safe(owner.ApplySkin, owner)
            end
        end
        for _, popup in pairs(Path(z, "PopupHandler", "popups") or {}) do
            if type(popup) == "table" and type(popup.ApplySkin) == "function" then H.Safe(popup.ApplySkin, popup) end
        end
    end

    if On() then
        -- Zygor repaints a window when it builds it and with each new style: ours follows at once.
        for _, entry in pairs(Owners(zygor)) do
            local dress = entry[3]
            H.Hook(entry[1], "ApplySkin", function() dress(zygor) end)
        end
        H.Hook(zygor, "ShowDump", Reports)
        H.Hook(zygor.BugReport, "ShowReportDialog", function() Reports(zygor) end)
    end
    return Patch, Repaint, Dress
end
