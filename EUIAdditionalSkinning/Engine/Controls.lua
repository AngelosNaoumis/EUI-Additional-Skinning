local ADDON, ns = ...

-- Control helpers on H (tabs, actions, sliders, scroll bars, Ace widgets, toggles, grips), the soft
-- skin proxy, and the button style facade (ns.StyledFacade).
local Palette = ns.Palette
-- A horizontal slider's thumb (width, height) and its accent opacity.
local THUMB_W, THUMB_H, THUMB_ALPHA = 8, 14, 0.8
-- The Game Menu button style's fill, inset from the button edge.
local GAME_MENU_INSET = 2
local Reads = ns.FrameReads
local Children, Regions, Allowed, Texture = Reads.Children, Reads.Regions, Reads.Allowed, Reads.Texture

-- Ace check box: fill (darker than the panel), then edge (lighter); no tables, as this runs every pass.
local function AceCheckColors(S)
    local pr, pg, pb = Palette.Panel(S)
    local fr, fg, fb = Palette.ShadeOf("inset", pr, pg, pb)
    local er, eg, eb = Palette.ShadeOf("track", pr, pg, pb)
    return fr, fg, fb, er, eg, eb
end

-- Register the control helpers on H for each skin instance.
function ns.AddControlHelpers(H, S, module)
    local tabs, glyphs, pooled, aceChecks, toggles, grips = {}, {}, {}, {}, {}, {}
    local BUTTON_TEXTURES = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}

    function H.Tab(f, selected)
        if not H.Allowed(f) or not S.Tab then return false end
        if not tabs[f] then S.Tab(f); tabs[f] = true end
        if S.SetTabSelection then S.SetTabSelection(f, selected) end
        return true
    end

    local actions, sliders = {}, {}

    function H.Action(f, keep)
        if not H.Allowed(f) then return end
        S.Button(f, keep)
        if f.SetBackdrop then
            f:SetBackdrop(nil)
            if not actions[f] then
                actions[f] = true
                H.Hook(f, "SetBackdrop", function(_, value)
                    if value and H.Allowed(f) then f:SetBackdrop(nil) end
                end)
            end
        end
        for _, r in ipairs(H.Regions(f)) do H.Font(r) end
    end

    function H.LegacySlider(f, keep)
        if not H.Allowed(f) then return end
        if not f.GetThumbTexture then if S.ScrollBar then S.ScrollBar(f) end; return end
        local thumb = f:GetThumbTexture()
        if not thumb then return end
        for _, r in ipairs(H.Regions(f)) do if r ~= thumb and r ~= sliders[f] and r ~= keep and r.GetTexture then H.Fade(r) end end
        if f.SetBackdrop then f:SetBackdrop(nil) end
        local r, g, b = S.GetAccentColor()
        if thumb.SetColorTexture then thumb:SetColorTexture(r, g, b, THUMB_ALPHA) end
        local horizontal = f.GetOrientation and f:GetOrientation() == "HORIZONTAL"
        if horizontal and thumb.SetSize and thumb.GetWidth and thumb:GetWidth() ~= THUMB_W then thumb:SetSize(THUMB_W, THUMB_H) end
        local track = sliders[f]
        if not track and f.CreateTexture then
            track = f:CreateTexture(nil, "BACKGROUND"); sliders[f] = track
            if horizontal then
                track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(2)
            else
                track:SetPoint("TOP"); track:SetPoint("BOTTOM"); track:SetWidth(2)
            end
        end
        if track then track:SetColorTexture(Palette.Shade(S, "track")) end
        local name = f.GetName and f:GetName()
        local up = f.ScrollUpButton or (name and _G[name .. "ScrollUpButton"])
        local down = f.ScrollDownButton or (name and _G[name .. "ScrollDownButton"])
        if up and S.PageButton then S.PageButton(up, "^") end
        if down and S.PageButton then S.PageButton(down, "v") end
    end

    function H.ScrollBar(bar)
        if not H.Allowed(bar) then return end
        if bar.GetThumbTexture then H.LegacySlider(bar); return end
        if H.Once(bar, "trim") then
            for _, region in ipairs(H.Regions(bar)) do if region.GetTexture then H.Fade(region) end end
            if H.Allowed(bar.Background) then
                for _, region in ipairs(H.Regions(bar.Background)) do if region.GetTexture then H.Fade(region) end end
            end
        end
        S.ScrollBar(bar)
    end

    function H.Glyph(button)
        if glyphs[button] or not (H.Allowed(button) and button.CreateTexture) then return glyphs[button] end
        if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo("UI-RefreshButton") then return end
        for _, region in ipairs(H.Regions(button)) do if H.Texture(region) then H.Fade(region) end end
        local glyph = button:CreateTexture(nil, "OVERLAY")
        glyph:SetAtlas("UI-RefreshButton", false); glyph:SetSize(16, 16); glyph:SetPoint("CENTER")
        glyph:SetDesaturated(true); glyph:SetVertexColor(1, 1, 1, 0.9)
        glyphs[button] = glyph
        H.Script(button, "OnEnter", function() glyph:SetVertexColor(1, 1, 1, 1) end)
        H.Script(button, "OnLeave", function() glyph:SetVertexColor(1, 1, 1, 0.9) end)
        return glyph
    end

    function H.Pooled(box, styleRow)
        if not (H.Allowed(box) and box.ForEachFrame) or pooled[box] then return end
        pooled[box] = true
        H.Hook(box, "Update", function() box:ForEachFrame(styleRow) end)
    end

    function H.Ace(f, refresh)
        local widget = f.obj
        if not (type(widget) == "table" and widget.frame == f) then return false end
        if widget.type == "Dropdown" and H.Allowed(widget.dropdown) then
            S.Dropdown(widget.dropdown)
            if H.Allowed(widget.button) then
                for _, region in ipairs(H.Regions(widget.button)) do if region.GetTexture then H.Fade(region) end end
            end
            return true
        end
        if widget.type == "CheckBox" and widget.checkbg and widget.check then
            local fr, fg, fb, er, eg, eb = AceCheckColors(S)
            widget.checkbg:SetColorTexture(fr, fg, fb, 1)
            local r, g, b = S.GetAccentColor()
            if widget.disabled then widget.check:SetVertexColor(Palette.Grey("disabled"))
            else widget.check:SetVertexColor(r, g, b, 1) end
            local edges = aceChecks[f]
            if not edges and f.CreateTexture then
                edges = {}
                aceChecks[f] = edges
                for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
                    local edge = f:CreateTexture(nil, "ARTWORK")
                    if side == "TOP" or side == "BOTTOM" then
                        edge:SetPoint(side .. "LEFT", widget.checkbg, side .. "LEFT")
                        edge:SetPoint(side .. "RIGHT", widget.checkbg, side .. "RIGHT")
                        edge:SetHeight(ns.PixelLine(edge))
                    else
                        edge:SetPoint("TOP" .. side, widget.checkbg, "TOP" .. side)
                        edge:SetPoint("BOTTOM" .. side, widget.checkbg, "BOTTOM" .. side)
                        edge:SetWidth(ns.PixelLine(edge))
                    end
                    edges[#edges + 1] = edge
                end
                if refresh then H.Hook(widget, "SetType", refresh); H.Hook(widget, "SetDisabled", refresh) end
            end
            if edges then
                for _, edge in ipairs(edges) do
                    edge:SetColorTexture(er, eg, eb, 1)
                end
            end
            H.Font(widget.text)
            return true
        end
        return false
    end

    function H.Toggle(f, expanded)
        if not H.Allowed(f) then return end
        H.Action(f)
        local text = toggles[f]
        if not text and f.CreateFontString then
            text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); toggles[f] = text
            text:SetPoint("CENTER")
        end
        if text then
            H.Font(text, 1, 1, 1)
            text:SetText(expanded and "-" or "+")
        end
        for _, getter in ipairs(BUTTON_TEXTURES) do
            local t = f[getter] and f[getter](f)
            if t then H.Fade(t) end
        end
    end

    function H.Resize(f, force)
        if not H.Allowed(f) then return end
        local found = force
        for _, region in ipairs(H.Regions(f)) do
            local path = region.GetTexture and region:GetTexture()
            if region.GetTexture and (force or (type(path) == "string" and path:find("SizeGrabber"))) then
                H.Fade(region); found = true
            end
        end
        if not found and not grips[f] then return end
        if not grips[f] and f.CreateFontString then
            local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); label:SetPoint("BOTTOMRIGHT", -2, 2)
            H.Font(label, Palette.Grey("muted"))
            label:SetText("+"); grips[f] = label
        end
        if grips[f] then H.Font(grips[f], Palette.Grey("muted")) end
    end
end

-- Wrap S so borderless(f) controls suppress decorative pixel borders while keeping EUI fills and hovers.
-- A thin proxy over S: it keeps only the border edges it repaints, no helper set of its own.
function ns.CreateSoftSkin(S, module, borderless)
    local proxy, paints = {}, {}
    local inspected = setmetatable({}, {__mode = "k"})
    local native = (S.apiVersion or 0) >= 4
    local function Options(options, inset)
        local out = {}
        for k, v in pairs(options or {}) do out[k] = v end
        out.noBorder = true
        if inset and out.inset == nil then out.inset = true end
        return out
    end
    for _, name in ipairs({"Shell", "Panel", "EditBox"}) do
        if S[name] and not native then
            proxy[name] = function(f, options) return S[name](f, Options(options, name == "Panel")) end
        end
    end
    for _, name in ipairs({"Button", "Dropdown", "Checkbox", "SoftPageButton"}) do
        local method = name == "SoftPageButton" and "PageButton" or name
        if S[method] then
            proxy[name] = function(f, ...)
                if not Allowed(f) then return end
                if native and not (borderless and borderless(f)) then return S[method](f, ...) end
                local before
                if not inspected[f] then
                    before = {}
                    for _, child in ipairs(Children(f)) do before[child] = true end
                end
                S[method](f, ...)
                if not before then return end
                inspected[f] = true
                for _, child in ipairs(Children(f)) do
                    if not before[child] and Allowed(child) and child:GetObjectType() == "Frame" then
                        local edges = Regions(child)
                        local border = #edges == 4
                        for _, edge in ipairs(edges) do
                            local layer = edge.GetDrawLayer and edge:GetDrawLayer()
                            local w, h = edge.GetWidth and edge:GetWidth(), edge.GetHeight and edge:GetHeight()
                            if not Texture(edge) or layer ~= "BORDER" or not w or not h
                                or not ((w > 0 and w <= 4) or (h > 0 and h <= 4)) then border = false; break end
                        end
                        if border then
                            for _, edge in ipairs(edges) do
                                local painting = false
                                local function Paint()
                                    if painting then return end
                                    if InCombatLockdown and InCombatLockdown() then
                                        if module.refresh then module.refresh() end
                                        return
                                    end
                                    painting = true
                                    local er, eg, eb = Palette.Shade(S, "line")
                                    edge:SetColorTexture(er, eg, eb, borderless and borderless(f) and 0 or 1)
                                    painting = false
                                end
                                paints[#paints + 1] = Paint
                                Paint()
                                -- A new edge frame, so each edge is hooked once; runs only while enabled.
                                hooksecurefunc(edge, "SetColorTexture", function()
                                    if ns.IsEnabled(module) then Paint() end
                                end)
                            end
                        end
                    end
                end
            end
        end
    end
    if borderless and S.SquareIcon then
        proxy.SquareIcon = function(icon, parent, quality)
            return S.SquareIcon(icon, parent and not borderless(parent) and parent or nil, quality)
        end
    end
    function proxy.RefreshSoftBorders()
        for _, Paint in ipairs(paints) do Paint() end
    end
    return setmetatable(proxy, {__index = S})
end

local function ButtonLabels(button)
    if type(button) ~= "table" and type(button) ~= "userdata" then return {} end
    local found, seen = {}, {}
    local candidates = {
        button.GetFontString and button:GetFontString(),
        button.Text, button.text, button.label, button._label,
    }
    for _, label in ipairs(candidates) do
        if label and not seen[label] and label.GetObjectType and label:GetObjectType() == "FontString"
            and (not label.IsShown or label:IsShown()) then
            seen[label] = true
            found[#found + 1] = label
        end
    end
    return found
end

local function HookMethod(object, method, callback)
    if object and type(object[method]) == "function" then hooksecurefunc(object, method, callback) end
end

local function HookButtonScript(btn, script, callback)
    if btn.HookScript and (not btn.HasScript or btn:HasScript(script)) then btn:HookScript(script, callback) end
end

-- Enable, Disable and SetEnabled are post-hooked, not OnEnable/OnDisable: those scripts run before
-- the button switches its label to the new state's font colour, so a repaint there copies the old
-- colour (BugSack's Previous/Next showed the previous state). The method hooks run after the switch.
local BUTTON_METHODS = {"Enable", "Disable", "SetEnabled", "SetText", "SetFormattedText",
    "SetNormalFontObject", "SetDisabledFontObject", "SetHighlightFontObject"}
local STATE_SCRIPTS = {"OnShow"}
local HOVER_SCRIPTS = {"OnEnter", "OnLeave"}

local function ValidStyle(style) return style == "gamemenu" or style == "window" end

-- Effective button style ("window" or "gamemenu") for a skin id, or the global default.
function ns.ButtonStyle(id)
    local db = EUIAdditionalSkinningDB
    local own = id and db and type(db.buttonStyles) == "table" and db.buttonStyles[id]
    if ValidStyle(own) then return own end
    return db and db.buttonStyle == "gamemenu" and "gamemenu" or "window"
end

-- Configured per-skin override ("gamemenu", "window", or "default").
function ns.SkinButtonSetting(id)
    local db = EUIAdditionalSkinningDB
    local own = db and type(db.buttonStyles) == "table" and db.buttonStyles[id]
    return ValidStyle(own) and own or "default"
end

-- EllesmereUI's Popup Menu button fill until the player picks one.
local GAME_MENU_FILL = {r = 0.1, g = 0.1, b = 0.1, a = 0.8}
local buttonState = setmetatable({}, {__mode = "k"})
local buttonInsets = setmetatable({}, {__mode = "k"})
local buttonOwners = setmetatable({}, {__mode = "k"})
local borderlessButtons = setmetatable({}, {__mode = "k"})

-- Suppress our game-menu inset border when an adapter renders its own selection frame.
function ns.SkipButtonBorder(button)
    borderlessButtons[button] = true
end

local function PaintButton(btn)
    local menu = not borderlessButtons[btn]
        and ns.ButtonStyle(buttonOwners[btn]) == "gamemenu"
        and ns.EUI.HasGameMenuBorder()
    local style = menu and "gamemenu" or "window"
    if buttonState[btn] == style then return end
    buttonState[btn] = style
    local inset = buttonInsets[btn]
    if not (menu or inset) then return end
    if menu then
        if not inset then
            if InCombatLockdown and InCombatLockdown() and btn.IsProtected and btn:IsProtected() then
                buttonState[btn] = "window"
                return
            end
            inset = CreateFrame("Frame", nil, btn)
            inset:SetPoint("TOPLEFT", GAME_MENU_INSET, -GAME_MENU_INSET)
            inset:SetPoint("BOTTOMRIGHT", -GAME_MENU_INSET, GAME_MENU_INSET)
            inset:SetFrameLevel(btn:GetFrameLevel() + 2)
            inset:EnableMouse(false)
            -- Paint the fill directly on `btn` (BACKGROUND) so child frames never paint over `btn`'s FontStrings.
            inset.bg = btn:CreateTexture(nil, "BACKGROUND", nil, -5)
            inset.bg:SetAllPoints(inset)
            ns.EUI.Call("RoundedAttach", btn, inset.bg)
            local alphaLock = false
            HookMethod(inset.bg, "SetAlpha", function(tex, value)
                if alphaLock or buttonState[btn] ~= "gamemenu" then return end
                if value ~= 1 then alphaLock = true; tex:SetAlpha(1); alphaLock = false end
            end)
            buttonInsets[btn] = inset
            ns.OwnFrames[inset] = true
        end
        local c = ns.EUI.Setting("popupMenuButtonBackgroundColor") or GAME_MENU_FILL
        local d = GAME_MENU_FILL
        inset.bg:SetColorTexture(c.r or d.r, c.g or d.g, c.b or d.b, c.a == nil and d.a or c.a)
        inset.bg:SetAlpha(1)
        inset.bg:Show()
        ns.EUI.ApplyGameMenuBorder(inset)
        inset:Show()
        local data = ns.NativeButtonData(btn)
        if data and data.hover then data.hover:ClearAllPoints(); data.hover:SetAllPoints(inset) end
        ns.SetNativeButtonPartsShown(btn, false)
    elseif inset then
        if inset.bg then inset.bg:Hide() end
        inset:Hide()
        local data = ns.NativeButtonData(btn)
        if data and data.hover then data.hover:ClearAllPoints(); data.hover:SetAllPoints(btn) end
        ns.SetNativeButtonPartsShown(btn, true)
    end
end

local labelContrast = setmetatable({}, {__mode = "kv"})
local hookedButtonContrast = setmetatable({}, {__mode = "k"})
local buttonOverlays = setmetatable({}, {__mode = "k"})
local overlayLockedSources = setmetatable({}, {__mode = "k"})

-- Anchors the overlay to the source label's own anchors (or the button) only when they changed:
-- entry.anchors keeps the last flat list (point, rel, relPoint, x, y per anchor), reused in place.
local function SyncOverlayGeometry(entry, source, btn)
    local fs, host, last = entry.fs, entry.host, entry.anchors
    local count, n, custom = 0, 0, false
    if source.GetNumPoints and source.GetPoint then
        count = source:GetNumPoints() or 0
        for i = 1, count do
            local _, rel = source:GetPoint(i)
            if rel ~= nil and rel ~= btn then custom = true; break end
        end
    end
    local changed = false
    if custom then
        for i = 1, count do
            local point, rel, relPoint, x, y = source:GetPoint(i)
            if point and not (issecretvalue and (issecretvalue(point) or issecretvalue(x) or issecretvalue(y))) then
                x, y = x or 0, y or 0
                if last[n + 1] ~= point or last[n + 2] ~= rel or last[n + 3] ~= relPoint
                    or last[n + 4] ~= x or last[n + 5] ~= y then
                    changed = true
                    last[n + 1], last[n + 2], last[n + 3], last[n + 4], last[n + 5] = point, rel, relPoint, x, y
                end
                n = n + 5
            end
        end
    end
    if n == 0 then
        local width = btn.GetWidth and btn:GetWidth()
        local small = type(width) == "number" and ns.PlainNumber(width) and width <= 24
        local mode = small and "center" or "fill"
        if last[1] ~= mode then changed = true; last[1] = mode end
        n = 1
    end
    if entry.anchorCount ~= n then changed = true; entry.anchorCount = n end
    if changed then
        if fs.ClearAllPoints then fs:ClearAllPoints() end
        if last[1] == "center" then
            fs:SetPoint("CENTER", host, "CENTER", 0, 0)
        elseif last[1] == "fill" then
            fs:SetPoint("LEFT", host, "LEFT", 4, 0)
            fs:SetPoint("RIGHT", host, "RIGHT", -4, 0)
        else
            for i = 1, n, 5 do fs:SetPoint(last[i], last[i + 1], last[i + 2], last[i + 3], last[i + 4]) end
        end
    end
    local justifyH = source.GetJustifyH and source:GetJustifyH()
    justifyH = (justifyH == "LEFT" or justifyH == "RIGHT") and justifyH or "CENTER"
    if fs.SetJustifyH and (not fs.GetJustifyH or fs:GetJustifyH() ~= justifyH) then fs:SetJustifyH(justifyH) end
    local wrap = source.GetWordWrap and source:GetWordWrap() or false
    if fs.SetWordWrap and (not fs.GetWordWrap or fs:GetWordWrap() ~= wrap) then fs:SetWordWrap(wrap) end
end

local function SyncOverlayFont(fs, source, S)
    local path, flags = S.GetFont and S.GetFont()
    local _, size = source.GetFont and source:GetFont()
    size = ns.PlainNumber(size) and size >= 8 and size or 12
    local curPath, curSize, curFlags = fs.GetFont and fs:GetFont()
    if not path then return end
    if curPath ~= path or curSize ~= size or (curFlags or "") ~= (flags or "") then
        if S.Font then
            S.Font(fs, nil, nil, nil, size)
        elseif fs.SetFont then
            fs:SetFont(path, size, flags or "")
        end
    end
end

local function SyncButtonOverlay(btn, source, S, r, g, b)
    if not (CreateFrame and btn.CreateFontString and source) then return end
    local entry = buttonOverlays[btn]
    if not entry then
        local host = CreateFrame("Frame", nil, btn)
        if not (host and host.CreateFontString) then return end
        ns.OwnFrames[host] = true
        if host.EnableMouse then host:EnableMouse(false) end
        if host.SetAllPoints then host:SetAllPoints(btn) end
        local function LevelHost()
            if btn.GetFrameLevel and host.SetFrameLevel then
                local level = math.max((btn:GetFrameLevel() or 1) + 4, 5)
                if not host.GetFrameLevel or host:GetFrameLevel() ~= level then host:SetFrameLevel(level) end
            end
        end
        LevelHost()
        HookMethod(btn, "SetFrameLevel", LevelHost)
        local fs = host:CreateFontString(nil, "OVERLAY", nil, 7)
        if not fs then return end
        if fs.SetMaxLines then fs:SetMaxLines(1) end
        entry = {host = host, fs = fs, level = LevelHost, anchors = {}}
        buttonOverlays[btn] = entry
    end
    if not overlayLockedSources[source] then
        overlayLockedSources[source] = true
        local lock = false
        HookMethod(source, "SetAlpha", function(region, value)
            if lock or buttonOverlays[btn] == nil or value == 0 then return end
            lock = true
            region:SetAlpha(0)
            lock = false
        end)
    end
    -- Every write below is compared first: a warm repaint (hover, unchanged text) writes nothing.
    if source.SetAlpha and (not source.GetAlpha or source:GetAlpha() ~= 0) then source:SetAlpha(0) end
    entry.level()
    SyncOverlayGeometry(entry, source, btn)
    SyncOverlayFont(entry.fs, source, S)
    local fs = entry.fs
    local text = (source.GetText and source:GetText()) or (btn.GetText and btn:GetText())
    if text ~= nil and not (issecretvalue and issecretvalue(text)) and fs.SetText
        and (not fs.GetText or fs:GetText() ~= text) then
        fs:SetText(text)
    end
    if fs.SetTextColor and (entry.r ~= r or entry.g ~= g or entry.b ~= b) then
        entry.r, entry.g, entry.b = r, g, b
        fs:SetTextColor(r, g, b, 1)
    end
    if fs.SetAlpha and (not fs.GetAlpha or fs:GetAlpha() ~= 1) then fs:SetAlpha(1) end
end

local function EnsureButtonContrast(btn, S, id)
    local labels = ButtonLabels(btn)
    if #labels == 0 then return end
    local function PaintAll()
        for _, label in ipairs(ButtonLabels(btn)) do
            local paint = labelContrast[label]
            if paint then paint() end
        end
    end
    for index, label in ipairs(labels) do
        if label.GetTextColor and label.SetTextColor then
            local paint = labelContrast[label]
            if not paint then
                local painting
                paint = function()
                    if painting or not ns.IsEnabled() or (id and ns.IsSwitchedOn and not ns.IsSwitchedOn(id))
                        or (S.IsEnabled and not S.IsEnabled()) or (label.IsForbidden and label:IsForbidden())
                        or (btn.IsForbidden and btn:IsForbidden()) or (btn.IsProtected and btn:IsProtected())
                        or (InCombatLockdown and InCombatLockdown()) then return end
                    local r, g, b, a = label:GetTextColor()
                    if not (ns.PlainNumber(r) and ns.PlainNumber(g) and ns.PlainNumber(b)) then return end
                    -- The source label is hidden and the overlay draws at full opacity, so only r, g, b
                    -- count. A colour alpha of 0 reads as 1: in game, labels recoloured through
                    -- EllesmereUI's S.Font (which writes r, g, b only) report alpha 0, and skipping them
                    -- left the overlay on an old colour (BugSack's Previous stayed yellow when disabled).
                    a = ns.PlainNumber(a) and a > 0 and a or 1
                    local enabled = not btn.IsEnabled or btn:IsEnabled()
                    if issecretvalue and issecretvalue(enabled) then return end
                    local nr, ng, nb = Palette.ButtonText(r, g, b, a, enabled)
                    if not nr then
                        nr, ng, nb = r, g, b
                    else
                        painting = true
                        label:SetTextColor(nr, ng, nb, 1)
                        painting = false
                    end
                    if index == 1 then SyncButtonOverlay(btn, label, S, nr, ng, nb) end
                end
                labelContrast[label] = paint
                HookMethod(label, "SetTextColor", paint)
                HookMethod(label, "SetFontObject", paint)
                HookMethod(label, "SetText", paint)
                HookMethod(label, "SetFormattedText", paint)
                HookMethod(label, "SetFont", paint)
            end
            paint()
        end
    end
    if not hookedButtonContrast[btn] then
        hookedButtonContrast[btn] = true
        -- State changes repaint after Enable/Disable/SetEnabled (BUTTON_METHODS); label colour and
        -- text changes reach the label hooks above. Hover matters only with a highlight font, which
        -- the engine swaps in without a Lua call: hook OnEnter/OnLeave for those buttons alone.
        local hovering = false
        local function WatchHover()
            if hovering or not (btn.GetHighlightFontObject and btn:GetHighlightFontObject()) then return end
            hovering = true
            for _, script in ipairs(HOVER_SCRIPTS) do HookButtonScript(btn, script, PaintAll) end
        end
        for _, method in ipairs(BUTTON_METHODS) do HookMethod(btn, method, PaintAll) end
        HookMethod(btn, "SetHighlightFontObject", WatchHover)
        for _, script in ipairs(STATE_SCRIPTS) do HookButtonScript(btn, script, PaintAll) end
        WatchHover()
    end
end

local shelledFrames = setmetatable({}, {__mode = "k"})
local shellBorderSubscribed = false

local function SyncShellBorder(frame, entry)
    if not entry or (entry.opts and entry.opts.noBorder) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if (frame.IsForbidden and frame:IsForbidden()) or (frame.IsProtected and frame:IsProtected()) then return end
    local domain = (entry.opts and entry.opts.borderKind) or "window"
    local nativeBorder = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
    if nativeBorder then ns.OwnFrames[nativeBorder] = true end
    local mode = ns.ResolvedBorderMode and ns.ResolvedBorderMode(entry.id, domain) or "blizzWin"
    if mode == "off" then
        if nativeBorder and nativeBorder.Hide then nativeBorder:Hide() end
        if entry.manualHost and entry.manualHost.Hide then entry.manualHost:Hide() end
        return
    end
    if mode == "manual" and ns.ApplyConfiguredBorder then
        if nativeBorder and nativeBorder.Hide then nativeBorder:Hide() end
        local host = entry.manualHost
        if not host and CreateFrame then
            host = ns.CreateLayerHost and ns.CreateLayerHost(frame, 6) or CreateFrame("Frame", nil, frame)
            if host.SetAllPoints then host:SetAllPoints(frame) end
            ns.OwnFrames[host] = true
            entry.manualHost = host
        end
        if host then
            if host.Show then host:Show() end
            ns.ApplyConfiguredBorder(host, entry.id, domain)
        end
    else
        if entry.manualHost and entry.manualHost.Hide then entry.manualHost:Hide() end
        if nativeBorder and nativeBorder.Show then nativeBorder:Show() end
    end
end

local function WatchShellBorders()
    if shellBorderSubscribed or not ns.OnBorderStyleChanged then return end
    shellBorderSubscribed = true
    ns.OnBorderStyleChanged(function(targetId, _, kind)
        for frame, entry in pairs(shelledFrames) do
            local domain = (entry.opts and entry.opts.borderKind) or "window"
            if (not targetId or entry.id == targetId) and (not kind or kind == domain) then
                SyncShellBorder(frame, entry)
            end
        end
    end)
end

-- Wrap skin's S facade so S.Shell tracks EUI window border frames and S.Button enforces button style & contrast.
function ns.StyledFacade(S, id)
    if type(S) ~= "table" or type(S.Button) ~= "function" then return S end
    local button = S.Button
    local shell = (S.apiVersion or 0) >= 4 and S.Shell or nil
    return setmetatable({
        Shell = shell and function(frame, opts)
            local result = shell(frame, opts)
            if type(frame) == "table" and frame.GetObjectType then
                local entry = shelledFrames[frame]
                if not entry then
                    entry = {id = id, opts = opts}
                    shelledFrames[frame] = entry
                else
                    entry.id, entry.opts = id, opts
                end
                WatchShellBorders()
                SyncShellBorder(frame, entry)
            end
            return result
        end,
        Button = function(btn, ...)
            local result = button(btn, ...)
            if type(btn) == "table" and btn.GetObjectType then
                buttonOwners[btn] = id
                PaintButton(btn)
                if borderlessButtons[btn] and ns.SetNativeButtonBorderAlpha then
                    ns.SetNativeButtonBorderAlpha(btn, 0)
                end
                EnsureButtonContrast(btn, S, id)
            end
            return result
        end,
    }, {__index = S})
end

-- Re-apply the active button style for skin id (or all styled buttons when id is nil).
function ns.RefreshButtonStyle(id)
    for btn in pairs(buttonState) do
        if not id or buttonOwners[btn] == id then
            buttonState[btn] = buttonState[btn] and "stale" or nil
            PaintButton(btn)
        end
    end
end
