local ADDON, ns = ...
-- Deadly Boss Mods' windows and on-screen boxes, used by Skins/DeadlyBossMods.lua (which owns the
-- timer bars and the session). Notes: docs/skins/DeadlyBossMods.md.
--   * Windows: options (DBM-GUI, loaded on demand), its ability options dialog, raid checks, the
--     update reminder and the notes editor. EllesmereUI's window shell and controls, out of combat.
--   * Boxes: the info frame, the range list and the range radar. A panel fill behind DBM's own text
--     and dots and the HUD border around it, dressed once each, also in combat (none is protected).
local Palette = ns.Palette
local ID = "DeadlyBossMods"
local OPTIONS, GUI = "DBM_GUI_OptionsFrame", "DBM-GUI"

local PLAIN = {noTopBar = true} -- small dialogs without a title row
local WINDOWS = {
    {name = OPTIONS},
    {name = "DBM_GUI_ModOptions", options = PLAIN},
    {name = "DBMRaidChecksFrame"},
    {name = "DBMUpdateReminder", options = PLAIN},
    {name = "DBMNotesEditor", options = PLAIN},
}
local BOXES = {"DBMInfoFrame", "DBMRangeCheck", "DBMRangeCheckRadar"}
local SHADE, EDGE_ONLY = {shade = true}, {noBg = true}
local CLOSE_CORNER = 8     -- a close button's greatest distance to its window's corner
local ROW_ALPHA = 0.18     -- the accent on a hovered or selected list row
local BOX_ALPHA = 0.8      -- the boxes' fill, as the Zygor tracker's default
local BOX_LIFT = 6         -- border frame above the box's content
local LIST_SEAM = 20       -- the line between the page list and the page, right of the list

-- Hidden option pages stay out of the walk: DBM keeps every page it has built.
local hiddenPages = setmetatable({}, {__index = function(_, frame)
    return frame.mytype == "panel" and not ns.IsShown(frame)
end})

-- Installs the hooks once. Returns the window pass, the box pass and the border redraw.
function ns.DBMWindows(C)
    local H, S = C.H, C.S
    local roots = setmetatable({}, {__mode = "k"})     -- window -> shelled
    local tabs = setmetatable({}, {__mode = "k"})      -- tab -> its number
    local selected = setmetatable({}, {__mode = "k"})  -- tab -> selection last shown
    local coloured = setmetatable({}, {__mode = "k"})  -- row highlight or slider -> looks generation
    local boxes = setmetatable({}, {__mode = "k"})     -- box -> {fill, edge}
    local looks = 0

    local function Row(row)
        if coloured[row] == looks then return end
        coloured[row] = looks
        local light = row.GetHighlightTexture and row:GetHighlightTexture()
        if light then
            local r, g, b = Palette.Accent(S)
            light:SetVertexColor(1, 1, 1, 1)
            light:SetColorTexture(r, g, b, ROW_ALPHA)
        end
        if row.text then H.Font(row.text) end
    end

    local function Tab(tab, window)
        local number = tabs[tab]
        if number == nil then
            local name = tab.GetName and tab:GetName()
            number = type(name) == "string" and tonumber(name:match("Tab(%d+)$")) or false
            tabs[tab] = number
        end
        if not number then return false end
        local on = (window.tab or window.selectedTab) == number
        if selected[tab] ~= on then
            selected[tab] = on
            H.Tab(tab, on)
        end
        return true
    end

    local function IsClose(button)
        if button.GetFontString and button:GetFontString() then return false end
        local point, _, _, x, y = button:GetPoint(1)
        return point == "TOPRIGHT" and math.abs(x or 0) <= CLOSE_CORNER and math.abs(y or 0) <= CLOSE_CORNER
    end

    local function Button(button, parent)
        -- A list row or an ability's fold button, and the plus or minus on it: DBM swaps that art.
        if button.toggle then Row(button); return true end
        if parent and parent.toggle == button then return true end
        if button.pickerGeneration or button.r and button.g and button.b then return true end -- a colour swatch
        if not roots[parent] then return end
        if Tab(button, parent) then return true end
        if button.GetText and button:GetText() == "REFRESH" then H.Glyph(button); return true end
        if IsClose(button) then S.CloseButton(button); return true end
    end

    local function Slider(slider)
        if slider:GetOrientation() ~= "HORIZONTAL" then return end
        if coloured[slider] ~= looks then
            coloured[slider] = looks
            H.LegacySlider(slider)
            for _, region in ipairs(H.Regions(slider)) do H.Font(region) end
        end
        return true
    end

    -- Boxes inside a window. The search result marker keeps DBM's gold.
    local function Box(frame, parent)
        local options = _G[OPTIONS]
        if options and frame == options.searchHighlightFrame then return true end
        if not frame.GetBackdrop or not H.Once(frame, "box") or not frame:GetBackdrop() then return end
        if not (parent and parent:GetObjectType() == "Slider") then
            S.Panel(frame, parent == options and EDGE_ONLY or SHADE)
        end
        frame:SetBackdrop(nil)
    end

    local function Visit(frame, kind)
        if roots[frame] then return end
        local parent = frame:GetParent()
        if kind == "Button" then return Button(frame, parent) end
        if kind == "Slider" then return Slider(frame) end
        if kind == "Frame" then return Box(frame, parent) end
        if kind == "EditBox" and parent and parent:GetObjectType() == "Slider" then
            S.EditBox(frame) -- a narrow number box: no extra padding
            return true
        end
    end

    -- The list and the page share one frame; DBM's tooltip-border strip between them is faded with
    -- its art, and a one-pixel line takes its place.
    local function Seam()
        local list = _G[OPTIONS .. "List"]
        if not H.Allowed(list) or not H.Once(list, "seam") then return end
        local line = list:GetParent():CreateTexture(nil, "ARTWORK")
        line:SetPoint("TOPLEFT", list, "TOPRIGHT", LIST_SEAM, 0)
        line:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", LIST_SEAM, 0)
        line:SetWidth(ns.PixelLine(line))
        line:SetColorTexture(Palette.Shade(S, "track"))
    end

    local function HookOptions(options)
        H.Hook(options, "ShowTab", C.refresh)
        H.Hook(options, "DisplayFrame", C.refresh)
        -- DBM sets a row's font object each time it fills the row.
        H.Hook(options, "DisplayButton", function(_, row) H.Font(row.text) end)
    end

    local function Dress()
        for _, window in ipairs(WINDOWS) do
            local frame = _G[window.name]
            if H.Allowed(frame) then
                if not roots[frame] then
                    roots[frame] = true
                    H.Shell(frame, C.refresh, window.options)
                    if window.name == OPTIONS then HookOptions(frame) end
                end
                C.WalkVisible(frame, Visit, hiddenPages)
                if window.name == OPTIONS then Seam() end
            end
        end
    end

    local function Windows()
        if not ns.SkinFeature(ID, "windows") then return end
        for _, window in ipairs(WINDOWS) do
            if _G[window.name] then return C.Defer("windows", Dress) end
        end
    end

    local function PaintBox(box)
        local r, g, b = Palette.Panel(S)
        box.fill:SetColorTexture(r, g, b, BOX_ALPHA)
    end

    local function Boxes()
        if not ns.SkinFeature(ID, "frames") then return end
        for _, name in ipairs(BOXES) do
            local frame = _G[name]
            if not boxes[frame or false] and H.Allowed(frame) then
                H.Fade(frame.Center) -- DBM's backdrop; it has no edge
                H.Fade(frame.background) -- the radar's
                local box = {fill = frame:CreateTexture(nil, "BACKGROUND", nil, -8), edge = ns.CreateLayerHost(frame, BOX_LIFT)}
                boxes[frame] = box
                box.fill:SetAllPoints(frame)
                box.edge:SetAllPoints(frame)
                PaintBox(box)
                ns.ApplyConfiguredBorder(box.edge, ID, "hud")
            end
        end
    end

    local function RedrawBorders()
        for _, box in pairs(boxes) do ns.ApplyConfiguredBorder(box.edge, ID, "hud") end
    end

    if S.OnLooksChanged then
        S.OnLooksChanged(function()
            if not ns.IsEnabled(C.module) then return end
            looks = looks + 1
            for _, box in pairs(boxes) do PaintBox(box) end
        end)
    end

    -- Each builds its frame on first use, so dress it right after DBM shows it.
    local DBM = _G.DBM
    if type(DBM) == "table" then
        H.Hook(DBM.InfoFrame, "Show", Boxes)
        H.Hook(DBM.InfoFrame, "ShowDirect", Boxes)
        H.Hook(DBM.RangeCheck, "Show", Boxes)
        H.Hook(DBM.RaidChecks, "Show", Windows)
        for _, method in ipairs({"ShowUpdateReminder", "ShowNoteEditor", "ShowTextEditor"}) do
            H.Hook(DBM, method, Windows)
        end
    end
    return Windows, Boxes, RedrawBorders
end

-- The options window's addon, loaded on demand: a pass when it arrives.
function ns.DBMWindowsEvent(_, event, name)
    return event ~= "ADDON_LOADED" or name == GUI
end
