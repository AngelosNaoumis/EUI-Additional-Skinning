local _, ns = ...
-- GearQuest Forever helpers, ported from BeautifulSkins_Extras (UI/Skin.lua, UI/Theme.lua,
-- UI/TrackerStyle.lua, Core/EUI.lua). Buttons are theirs, or our facade's with the Game Menu
-- button style; check boxes, close buttons, scroll bars and edit boxes go through our EllesmereUI
-- facade (S); the rest is their code. Notes: docs/skins/GearQuestForever.md.
--
-- Portions Copyright (c) 2026 HeartOfD2 (BeautifulSkins), MIT License:
-- Permission is hereby granted, free of charge, to any person obtaining a copy of this software
-- and associated documentation files (the "Software"), to deal in the Software without
-- restriction, including without limitation the rights to use, copy, modify, merge, publish,
-- distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
-- Software is furnished to do so, subject to the following conditions:
-- The above copyright notice and this permission notice shall be included in all copies or
-- substantial portions of the Software.
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
-- BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
-- NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
-- DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

local JADE = {0.047, 0.824, 0.616} -- EllesmereUI's default accent

local DEFAULT_PANEL = {0.06, 0.06, 0.07}

local function CreatePalette(S)
    local colors = {
        panel = {DEFAULT_PANEL[1], DEFAULT_PANEL[2], DEFAULT_PANEL[3]},
        panelAlpha = 0.95,
        inset = {0.035, 0.035, 0.035},
        control = {0.11, 0.11, 0.12},
        border = {0, 0, 0},
        text = {0.92, 0.92, 0.92},
        soft = {0.72, 0.72, 0.72},
        dim = {0.45, 0.45, 0.45},
    }
    local function Refresh()
        local r, g, b, a = DEFAULT_PANEL[1], DEFAULT_PANEL[2], DEFAULT_PANEL[3], 0.95
        if S and S.GetPanelColor then
            local pr, pg, pb, pa = S.GetPanelColor()
            if ns.PlainNumber(pr) and ns.PlainNumber(pg) and ns.PlainNumber(pb) then
                r, g, b = pr, pg, pb
                if ns.PlainNumber(pa) then a = pa end
            end
        end
        colors.panel[1], colors.panel[2], colors.panel[3] = r, g, b
        colors.panelAlpha = a
        colors.inset[1] = math.max(0.01, r * 0.55)
        colors.inset[2] = math.max(0.01, g * 0.55)
        colors.inset[3] = math.max(0.01, b * 0.55)
        colors.control[1] = math.min(1, r + 0.045)
        colors.control[2] = math.min(1, g + 0.045)
        colors.control[3] = math.min(1, b + 0.045)
    end
    Refresh()
    return colors, Refresh
end

-- x when it is a table (a frame or region), else nil: fields of GearQuest's frames are checked before use.
local function T(x)
    return type(x) == "table" and x or nil
end

local function Mix(a, b, t)
    return a + (b - a) * t
end

local function Clamp(value, low, high, default)
    if type(value) ~= "number" or value ~= value then return default end
    if value < low then return low end
    if value > high then return high end
    return value
end

local function Luminance(r, g, b)
    return 0.299 * (r or 0) + 0.587 * (g or 0) + 0.114 * (b or 0)
end

local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

local function Weak() return setmetatable({}, {__mode = "k"}) end

-- SetFont that never leaves a FontString without a font (an unknown file falls back to the game font).
local function SetFont(fs, path, size, flags)
    if not (fs and fs.SetFont) then return end
    local ok, result = pcall(fs.SetFont, fs, path or STANDARD_TEXT_FONT, size or 12, flags or "")
    if not ok or result == false then
        pcall(fs.SetFont, fs, STANDARD_TEXT_FONT, size or 12, flags or "")
    end
end

function ns.GearQuestKit(S, H, id)
    local C, RefreshColors = CreatePalette(S)
    local Skin = {}

    local function Accent()
        if S.GetAccentColor then
            local r, g, b = S.GetAccentColor()
            if type(r) == "number" then return r, g, b end
        end
        return JADE[1], JADE[2], JADE[3]
    end

    -- Font file and outline flags: EllesmereUI's font.
    local function Font()
        local path, flags = S.GetFont and S.GetFont()
        if type(path) == "string" and path ~= "" then return path, flags or "" end
        return STANDARD_TEXT_FONT, ""
    end

    -- Same face as Font(), the size the FontString already has (GearQuest's layouts stay valid).
    local function KeepSizeFont(fs, flags)
        if not (fs and fs.GetFont) then return end
        local _, size, oldFlags = fs:GetFont()
        local path, ourFlags = Font()
        SetFont(fs, path, size or 12, flags or (ourFlags ~= "" and ourFlags) or oldFlags or "")
    end

    local own = Weak()     -- frame -> {bg, edges, hover}
    local hooks = Weak()   -- object -> {[method] = true}
    local busy = Weak()    -- object -> true while we re-apply (our own call must not trigger the hook again)
    local done = Weak()    -- object -> kind it was skinned as
    local wantBg = Weak()  -- backdrop frame -> colour GearQuest asked for last
    Skin.done = done

    -- hooksecurefunc once per object and method.
    function Skin.Hook(obj, method, fn)
        if type(obj) ~= "table" or type(obj[method]) ~= "function" then return end
        local h = hooks[obj]
        if not h then
            h = {}
            hooks[obj] = h
        end
        if h[method] then return end
        h[method] = true
        hooksecurefunc(obj, method, fn)
    end

    -- Runs fn(obj) with the busy flag set, so post-hooks on obj ignore our own calls.
    function Skin.Quiet(obj, fn, ...)
        busy[obj] = true
        local ok, err = pcall(fn, obj, ...)
        busy[obj] = nil
        if not ok then geterrorhandler()(err) end
    end

    function Skin.IsBusy(obj)
        return busy[obj] == true
    end

    local function Fade(region)
        if T(region) and region.SetAlpha then region:SetAlpha(0) end
    end
    Skin.Fade = Fade

    local function Named(obj, suffix)
        local name = obj.GetName and obj:GetName()
        return name and rawget(_G, name .. suffix) or nil
    end

    -- Own background and 1 px border on frame (created once, recoloured on every call).
    function Skin.Flat(frame, color, alpha, border)
        local d = own[frame] or {}
        own[frame] = d
        if not d.bg then
            d.edges = {}
            d.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
            d.bg:SetAllPoints(frame)
            for i = 1, 4 do d.edges[i] = frame:CreateTexture(nil, "BORDER", nil, 7) end
            local e = d.edges
            e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
            e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
            e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
            e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
        end
        local c = color or C.panel
        d.bg:SetColorTexture(c[1], c[2], c[3], alpha or C.panelAlpha)
        local b = border or C.border
        for i = 1, 4 do d.edges[i]:SetColorTexture(b[1], b[2], b[3], b[4] or 1) end
        d.bg:Show()
        for i = 1, 4 do d.edges[i]:Show() end
        return d
    end

    -- Accent overlay while the mouse is over frame.
    function Skin.Hover(frame, alpha)
        local d = own[frame] or {}
        own[frame] = d
        if d.hover then return end
        d.hover = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        d.hover:SetPoint("TOPLEFT", 1, -1)
        d.hover:SetPoint("BOTTOMRIGHT", -1, 1)
        d.hover:Hide()
        frame:HookScript("OnEnter", function()
            local r, g, b = Accent()
            d.hover:SetColorTexture(r, g, b, alpha or 0.22)
            d.hover:Show()
        end)
        frame:HookScript("OnLeave", function() d.hover:Hide() end)
    end

    local function Goldish(r, g, b)
        return r > 0.85 and g > 0.6 and g < 0.92 and b < 0.35
    end

    -- Colour shown instead of the one GearQuest asked for, or nil to keep it: dark text (written for
    -- parchment) becomes light, the classic gold of headings becomes the accent; quality colours stay.
    function Skin.MapTextColor(r, g, b)
        if type(r) ~= "number" or IsSecret(r) then return nil end
        -- "dark" by the brightest channel, so blue and purple item names keep their colour
        if math.max(r, g or 0, b or 0) < 0.5 then return C.text[1], C.text[2], C.text[3] end
        if Goldish(r, g, b) then
            local ar, ag, ab = Accent()
            return Mix(ar, 1, 0.15), Mix(ag, 1, 0.15), Mix(ab, 1, 0.15)
        end
        return nil
    end

    local function FixText(fs, r, g, b, a)
        local nr, ng, nb = Skin.MapTextColor(r, g, b)
        if nr then Skin.Quiet(fs, fs.SetTextColor, nr, ng, nb, a or 1) end
    end

    -- Text colour rule on a FontString, now and whenever GearQuest sets a new colour.
    function Skin.Text(fs)
        if done[fs] then return end
        done[fs] = "text"
        Skin.Hook(fs, "SetTextColor", function(self, r, g, b, a)
            if busy[self] then return end
            FixText(self, r, g, b, a)
        end)
        local r, g, b, a = fs:GetTextColor()
        FixText(fs, r, g, b, a)
    end

    local fontObjects = {}

    -- A font object with the face and size fs has now and our colour for a button state.
    local function StateFont(fs, state)
        local path, size, flags = fs:GetFont()
        if not path then return nil end
        local key = ("%s|%s|%s|%s"):format(path, tostring(size), tostring(flags), state)
        local fo = fontObjects[key]
        if not fo then
            fo = CreateFont(("EUIASGearQuestButtonFont%d"):format(#fontObjects + 1))
            fontObjects[#fontObjects + 1] = fo
            fontObjects[key] = fo
            fo:SetFont(path, size or 12, flags or "")
            fo:SetShadowOffset(1, -1)
            fo:SetShadowColor(0, 0, 0, 0.8)
            local c = state == "disabled" and C.dim or (state == "highlight" and {1, 1, 1} or C.text)
            fo:SetTextColor(c[1], c[2], c[3])
        end
        return fo
    end

    local function ButtonFonts(btn)
        local fs = btn.GetFontString and btn:GetFontString()
        if not fs then return end
        local normal, highlight, disabled = StateFont(fs, "normal"), StateFont(fs, "highlight"), StateFont(fs, "disabled")
        if normal and btn.SetNormalFontObject then
            btn:SetNormalFontObject(normal)
            btn:SetHighlightFontObject(highlight)
            btn:SetDisabledFontObject(disabled)
        end
    end

    local TEMPLATE_PARTS = {"Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled",
        "HighlightLeft", "HighlightMiddle", "HighlightRight", "LeftSeparator", "RightSeparator"}

    -- A button made from UIPanelButtonTemplate (or a look-alike with Left/Middle/Right).
    function Skin.IsTemplateButton(btn)
        return (T(btn.Left) and T(btn.Middle) and T(btn.Right)) ~= nil or Named(btn, "Middle") ~= nil
    end

    local buttons = Weak()

    local function PaintFlatButton(btn, menu)
        local d = own[btn]
        if menu then
            if d and d.bg then d.bg:Hide() end
            if d and d.edges then
                for i = 1, 4 do d.edges[i]:Hide() end
            end
            S.Button(btn)
        else
            Skin.Flat(btn, C.control, 1)
            Skin.Hover(btn)
        end
    end

    function Skin.Button(btn)
        if done[btn] then return end
        done[btn] = "button"
        buttons[btn] = true
        for _, part in ipairs(TEMPLATE_PARTS) do
            Fade(btn[part])
            Fade(Named(btn, part))
        end
        Fade(btn.GetNormalTexture and btn:GetNormalTexture())
        Fade(btn.GetPushedTexture and btn:GetPushedTexture())
        Fade(btn.GetHighlightTexture and btn:GetHighlightTexture())
        Fade(btn.GetDisabledTexture and btn:GetDisabledTexture())
        PaintFlatButton(btn, ns.ButtonStyle(id) == "gamemenu")
        ButtonFonts(btn)
    end

    local function RefreshButtons()
        local menu = ns.ButtonStyle(id) == "gamemenu"
        for btn in pairs(buttons) do
            if type(btn) == "table" and btn.GetObjectType then
                PaintFlatButton(btn, menu)
            end
        end
    end

    function Skin.Check(check)
        if done[check] then return end
        done[check] = "check"
        S.Checkbox(check)
        local label = T(check.Text) or T(check.text) or Named(check, "Text")
        if label and label.GetTextColor then Skin.Text(label) end
    end

    function Skin.Close(btn)
        if done[btn] then return end
        done[btn] = "close"
        S.CloseButton(btn)
    end

    function Skin.ScrollBar(bar)
        if done[bar] then return end
        done[bar] = "scrollbar"
        H.ScrollBar(bar)
    end

    function Skin.EditBox(box)
        if done[box] then return end
        done[box] = "edit"
        S.EditBox(box)
    end

    local FLAT = {bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1,
        insets = {left = 1, right = 1, top = 1, bottom = 1}}

    -- Colour painted instead of a backdrop colour GearQuest asked for: dark fills become our greys,
    -- light fills (a selected tab, a picked card) a faint accent.
    function Skin.MapFill(r, g, b, a)
        if type(r) ~= "number" or IsSecret(r) then return C.panel[1], C.panel[2], C.panel[3], C.panelAlpha end
        local lum = Luminance(r, g, b)
        if lum >= 0.3 then
            local ar, ag, ab = Accent()
            return ar, ag, ab, 0.25
        end
        local v = Clamp(C.inset[1] + lum * 0.55, C.inset[1], 0.15, C.panel[1])
        return v, v, v, a or 1
    end

    local function PaintBackdrop(frame)
        local want = wantBg[frame] or {0, 0, 0, 0.9}
        local r, g, b, a = Skin.MapFill(want[1], want[2], want[3], want[4])
        Skin.Quiet(frame, function(f)
            f:SetBackdrop(FLAT)
            f:SetBackdropColor(r, g, b, a)
            f:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 1)
        end)
    end

    -- A BackdropTemplate frame: flat backdrop with our colours, kept after GearQuest sets its own again.
    function Skin.Backdrop(frame)
        if done[frame] or not frame.SetBackdrop then return end
        local info = frame.backdropInfo
        if type(info) ~= "table" then return end
        done[frame] = "backdrop"
        if frame.GetBackdropColor then
            local r, g, b, a = frame:GetBackdropColor()
            if type(r) == "number" then wantBg[frame] = {r, g, b, a} end
        end
        if not info.bgFile then wantBg[frame] = {0, 0, 0, 0} end
        Skin.Hook(frame, "SetBackdrop", function(self, newInfo)
            if busy[self] then return end
            if type(newInfo) == "table" and not newInfo.bgFile then wantBg[self] = {0, 0, 0, 0} end
            PaintBackdrop(self)
        end)
        Skin.Hook(frame, "SetBackdropColor", function(self, r, g, b, a)
            if busy[self] then return end
            wantBg[self] = {r, g, b, a}
            PaintBackdrop(self)
        end)
        Skin.Hook(frame, "SetBackdropBorderColor", function(self)
            if busy[self] then return end
            Skin.Quiet(self, self.SetBackdropBorderColor, C.border[1], C.border[2], C.border[3], 1)
        end)
        PaintBackdrop(frame)
    end

    -- A texture that must stay a flat colour (a parchment, a fill), also after GearQuest sets it again.
    function Skin.Solid(tex, color, alpha)
        if not (T(tex) and tex.SetColorTexture) then return end
        local function Paint(self)
            Skin.Quiet(self, self.SetColorTexture, color[1], color[2], color[3], alpha or 1)
        end
        if done[tex] ~= "solid" then
            done[tex] = "solid"
            Skin.Hook(tex, "SetTexture", function(self) if not busy[self] then Paint(self) end end)
            Skin.Hook(tex, "SetColorTexture", function(self) if not busy[self] then Paint(self) end end)
            Skin.Hook(tex, "SetAtlas", function(self) if not busy[self] then Paint(self) end end)
        end
        Paint(tex)
    end

    -- A colour-fill texture that keeps its role but gets our shade (mapped like a backdrop fill).
    function Skin.Fill(tex)
        if not (T(tex) and tex.SetColorTexture) or done[tex] == "fill" or done[tex] == "solid" then return end
        done[tex] = "fill"
        Skin.Hook(tex, "SetColorTexture", function(self, r, g, b, a)
            if busy[self] then return end
            Skin.Quiet(self, self.SetColorTexture, Skin.MapFill(r, g, b, a))
        end)
        Skin.Quiet(tex, tex.SetColorTexture, C.inset[1], C.inset[2], C.inset[3], 1)
    end

    -- A texture that must stay invisible (a gold edge, a portrait ring).
    function Skin.Hide(region)
        if not (T(region) and region.SetAlpha) then return end
        if done[region] ~= "hidden" then
            done[region] = "hidden"
            Skin.Hook(region, "SetAlpha", function(self, a)
                if busy[self] or a == 0 then return end
                Skin.Quiet(self, self.SetAlpha, 0)
            end)
        end
        Skin.Quiet(region, region.SetAlpha, 0)
    end

    -- visit(object, objectType) for frame, its regions and all descendants (forbidden frames skipped).
    function Skin.Walk(frame, visit, depth)
        depth = depth or 0
        if depth > 30 or type(frame) ~= "table" or ns.OwnFrames[frame] then return end
        if frame.IsForbidden and frame:IsForbidden() then return end
        visit(frame, frame:GetObjectType())
        for _, region in ipairs(H.Regions(frame)) do
            visit(region, region:GetObjectType())
        end
        for _, child in ipairs(H.Children(frame)) do
            Skin.Walk(child, visit, depth + 1)
        end
    end

    -- The standard rule set for a whole GearQuest window.
    function Skin.Auto(object, kind)
        if done[object] then return end
        if kind == "FontString" then
            Skin.Text(object)
        elseif kind == "CheckButton" then
            if object.GetCheckedTexture and object:GetCheckedTexture() then Skin.Check(object) end
        elseif kind == "Button" then
            if Skin.IsTemplateButton(object) then
                Skin.Button(object)
            elseif object.backdropInfo then
                Skin.Backdrop(object)
                Skin.Hover(object, 0.15)
            end
        elseif kind == "Slider" then
            if object.GetThumbTexture and (T(object.ScrollUpButton) or Named(object, "ScrollUpButton")) then
                Skin.ScrollBar(object)
            end
        elseif kind == "EditBox" then
            if T(object.Left) or Named(object, "Left") or T(object.Middle) or Named(object, "Mid") then Skin.EditBox(object) end
        elseif kind == "Frame" then
            if object.backdropInfo then Skin.Backdrop(object) end
            if T(object.NineSlice) then Skin.Hide(object.NineSlice) end
        end
    end

    -- The EllesmereUI quest tracker look (fonts, sizes, colours, background): EllesmereUI Quest
    -- Tracker's own settings when it is loaded, else its defaults.
    local Track = {}
    local QT_TITLE = {1.0, 0.910, 0.471}
    local QT_BG = {0.035, 0.035, 0.035}
    local QT_SIZE = {header = 13, title = 12, line = 10}
    Track.LINE = {0.72, 0.72, 0.72} -- objective grey
    local fontSig = Weak() -- FontString -> signature of the font applied

    local function Num(v, default)
        if type(v) == "number" and v == v then return v end
        return default
    end

    local function Host()
        local e = rawget(_G, "EllesmereUI")
        return type(e) == "table" and e or nil
    end

    local function Call(fn, ...)
        if type(fn) ~= "function" then return nil end
        local ok, a, b, c = pcall(fn, ...)
        if ok then return a, b, c end
        return nil
    end

    -- Quest tracker settings of the active EllesmereUI profile (internal, read only).
    local function TrackerSettings()
        if not ns.AddOnLoaded("EllesmereUIQuestTracker") then return nil end
        local db = rawget(_G, "_EQT_DB")
        local p = type(db) == "table" and type(db.profile) == "table" and db.profile or nil
        return p and type(p.questTracker) == "table" and p.questTracker or nil
    end

    function Track.Sizes()
        local qt = TrackerSettings() or {}
        return Num(qt.headerFontSize, QT_SIZE.header), Num(qt.titleFontSize, QT_SIZE.title),
            Num(qt.objectiveFontSize, QT_SIZE.line)
    end

    function Track.TitleColor()
        local qt = TrackerSettings()
        if qt then return {Num(qt.titleR, QT_TITLE[1]), Num(qt.titleG, QT_TITLE[2]), Num(qt.titleB, QT_TITLE[3])} end
        return QT_TITLE
    end

    function Track.BackgroundColor()
        local qt = TrackerSettings()
        if qt and type(qt.bgR) == "number" then return Num(qt.bgR, QT_BG[1]), Num(qt.bgG, QT_BG[2]), Num(qt.bgB, QT_BG[3]) end
        return QT_BG[1], QT_BG[2], QT_BG[3]
    end

    -- {path, flags, shadow, sig} of the quest tracker font (falls back to EllesmereUI's font).
    function Track.Font()
        local E = Host()
        local path = Call(E and E.GetFontPath, "questTracker")
        local flags = Call(E and E.GetFontOutlineFlag, "questTracker")
        local shadow = Call(E and E.GetFontUseShadow, "questTracker")
        if type(path) ~= "string" or path == "" then path, flags = Font() end
        if type(flags) ~= "string" then flags = "" end
        if shadow == nil then shadow = flags == "" end
        shadow = shadow and true or false
        return {path = path, flags = flags, shadow = shadow, sig = path .. "|" .. flags .. "|" .. tostring(shadow) .. "|"}
    end

    -- Returns true when the font actually changed (GearQuest may need a new layout).
    function Track.StyleFont(fs, size, font)
        if not fs then return false end
        local sig = font.sig .. size
        if fontSig[fs] == sig then return false end
        local E = Host()
        -- a drop shadow only renders when carried by a font object
        if E and type(E.PrimeFontShadow) == "function" then pcall(E.PrimeFontShadow, fs, font.shadow) end
        SetFont(fs, font.path, size, font.flags)
        if not font.shadow and fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
        fontSig[fs] = sig
        return true
    end

    function Track.SetColor(fs, c)
        if fs then fs:SetTextColor(c[1], c[2], c[3]) end
    end

    function Track.Tint(tex, r, g, b)
        if not T(tex) then return end
        if tex.SetDesaturated then tex:SetDesaturated(true) end
        if tex.SetVertexColor then tex:SetVertexColor(r, g, b) end
    end

    return {Skin = Skin, Colors = C, Track = Track, T = T, Clamp = Clamp, Accent = Accent, Font = Font,
        SetFont = SetFont, KeepSizeFont = KeepSizeFont, RefreshTheme = RefreshColors,
        RefreshButtons = RefreshButtons}
end
