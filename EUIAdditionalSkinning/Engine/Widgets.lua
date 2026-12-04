local ADDON, ns = ...

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function SoftEdgeColor(S)
    local pr, pg, pb = 0.06, 0.06, 0.06
    if S.GetPanelColor then
        local r, g, b = S.GetPanelColor()
        if ns.PlainNumber(r) and ns.PlainNumber(g) and ns.PlainNumber(b) then
            pr, pg, pb = r, g, b
        end
    end
    local lum = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb
    local factor = lum < 0.2 and 0.8 or 0.55
    return pr * factor, pg * factor, pb * factor
end

local function TrackColor(S)
    local pr, pg, pb = 0.06, 0.06, 0.08
    if S.GetPanelColor then
        local r, g, b = S.GetPanelColor()
        if ns.PlainNumber(r) and ns.PlainNumber(g) and ns.PlainNumber(b) then
            pr, pg, pb = r, g, b
        end
    end
    return math.min(1, pr + 0.14), math.min(1, pg + 0.14), math.min(1, pb + 0.16), 1
end

-- Helper surface H given to every skin: queued callbacks, scoped walk, safe hooks, fades, fonts.
function ns.CreateSkinHelper(S, module)
    local H = {}
    local known, hooks, shells, tabs = {}, {}, {}, {}
    local pending, queued = {}, false
    local failures = {}
    local empty, faded, scrolls = {}, {}, {}

    function H.Children(f)
        if f.GetNumChildren and f:GetNumChildren() == 0 then return empty end
        return {f:GetChildren()}
    end

    function H.Regions(f)
        if f.GetNumRegions and f:GetNumRegions() == 0 then return empty end
        return {f:GetRegions()}
    end

    -- Real UI object that is neither forbidden, protected, nor an EUIAdditionalSkinning border host.
    function H.Allowed(f)
        local kind = type(f)
        return (kind == "table" or kind == "userdata") and type(f.GetObjectType) == "function"
            and not (ns.OwnFrames and ns.OwnFrames[f])
            and not (f.IsForbidden and f:IsForbidden())
            and not (f.IsProtected and f:IsProtected())
    end

    -- Execute fn, reporting each distinct error once through WoW's error handler.
    function H.Safe(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok and not failures[tostring(err)] then
            failures[tostring(err)] = true
            geterrorhandler()(ADDON .. ": " .. tostring(err))
        end
    end

    -- Post-hook object.name once; executes only while module is enabled.
    function H.Hook(object, name, callback)
        local kind = type(object)
        if (kind ~= "table" and kind ~= "userdata") or type(object[name]) ~= "function" then return end
        local h = hooks[object]
        if not h then h = {}; hooks[object] = h end
        if h[name] then return end
        h[name] = true
        hooksecurefunc(object, name, function(...)
            if ns.IsEnabled(module) then H.Safe(callback, ...) end
        end)
    end

    -- Post-hook a frame script once (HookScript, never SetScript); enabled-only, errors isolated.
    function H.Script(f, name, callback)
        if not H.Allowed(f) or not f.HookScript then return end
        if f.HasScript and not f:HasScript(name) then return end
        local h = hooks[f]
        if not h then h = {}; hooks[f] = h end
        local key = "script:" .. name
        if h[key] then return end
        h[key] = true
        f:HookScript(name, function(...)
            if ns.IsEnabled(module) then H.Safe(callback, ...) end
        end)
    end

    -- Coalesce callbacks under key onto the next frame.
    function H.Queue(key, callback)
        if not ns.IsEnabled(module) then return end
        pending[key] = callback
        if queued then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            local batch = pending; pending = {}
            if not ns.IsEnabled(module) then return end
            for k, fn in pairs(batch) do
                if not (batch[module] and scrolls[k]) then H.Safe(fn) end
            end
        end)
    end

    -- Keep texture alpha at 0 without calling Hide() on another addon's artwork.
    function H.Fade(texture)
        local kind = type(texture)
        if (kind ~= "table" and kind ~= "userdata") or type(texture.SetAlpha) ~= "function" then return end
        if not texture.GetAlpha or texture:GetAlpha() ~= 0 then texture:SetAlpha(0) end
        if faded[texture] then return end
        faded[texture] = true
        local lock = false
        H.Hook(texture, "SetAlpha", function(_, value)
            if value == 0 or lock then return end
            lock = true; texture:SetAlpha(0); lock = false
        end)
    end

    -- Apply EUI font and optional text color only when not already matching.
    function H.Font(text, r, g, b)
        if not (H.Allowed(text) and text:GetObjectType() == "FontString") then return end
        if S.GetFont and text.GetFont then
            local path, flags = S.GetFont()
            local current, _, currentFlags = text:GetFont()
            if path and current == path and (currentFlags or "") == (flags or "") then
                if r == nil then return end
                local cr, cg, cb = text:GetTextColor()
                if cr == r and cg == g and cb == b then return end
            end
        end
        S.Font(text, r, g, b)
    end

    function H.Texture(value)
        local kind = type(value)
        if (kind == "table" or kind == "userdata") and H.Allowed(value)
            and value:GetObjectType() == "Texture" then return value end
    end

    function H.Icon(f)
        return H.Texture(f.icon) or H.Texture(f.Icon)
    end

    -- Apply EUI window shell once per frame and hook OnShow to refresh.
    function H.Shell(f, refresh, options)
        if not H.Allowed(f) then return end
        if not shells[f] then
            shells[f] = true
            local icons = {}
            for _, region in ipairs(H.Regions(f)) do
                if region.GetTexture then
                    local path = region:GetTexture()
                    if type(path) == "string" and path:lower():find("interface[/\\]icons") then
                        icons[region] = region:GetAlpha()
                    end
                end
            end
            S.Shell(f, options)
            for region, alpha in pairs(icons) do region:SetAlpha(alpha) end
            if f.SetBackdrop then f:SetBackdrop(nil) end
            if f.NineSlice then S.FadeNineSlice(f.NineSlice) end
        end
        H.Script(f, "OnShow", refresh)
    end

    function H.Tab(f, selected)
        if not H.Allowed(f) or not S.Tab then return false end
        if not tabs[f] then S.Tab(f); tabs[f] = true end
        if S.SetTabSelection then S.SetTabSelection(f, selected) end
        return true
    end

    local scanRoots = setmetatable({}, {__mode = "k"})
    local ignoredKinds = {GameTooltip = true, PlayerModel = true, ModelScene = true}
    local MAX_DEPTH = 16

    local function PaintButton(frame)
        local label = (frame.GetFontString and frame:GetFontString()) or frame.Text or frame.text
        if label and not frame.icon and not frame.Icon then
            S.Button(frame)
            if S.StateButtonLabel then S.StateButtonLabel(frame) end
            return
        end
        local art = frame.GetNormalTexture and frame:GetNormalTexture()
        local path = art and art.GetTexture and art:GetTexture()
        if type(path) == "string" and Plain(path) and path:find("UI%-Panel%-MinimizeButton") then
            S.CloseButton(frame)
        end
    end

    local function PaintBar(frame)
        if not S.ApplyBarFill then return end
        S.ApplyBarFill(frame)
        local repainting = false
        H.Hook(frame, "SetStatusBarColor", function()
            if repainting then return end
            repainting = true
            S.ApplyBarFill(frame)
            repainting = false
        end)
    end

    local paint = {
        StatusBar = PaintBar,
        Button = PaintButton,
        CheckButton = function(frame) S.Checkbox(frame) end,
        DropdownButton = function(frame) S.Dropdown(frame) end,
        EditBox = function(frame) S.EditBox(frame, {padInput = true}) end,
        Slider = function(frame)
            if frame.GetThumbTexture and frame.GetOrientation and frame:GetOrientation() == "VERTICAL" then
                S.ScrollBar(frame)
            end
        end,
    }

    local function SquareButtonIcon(frame, icon)
        if not (icon and S.SquareIcon) then return end
        local width = frame.GetWidth and frame:GetWidth()
        local height = frame.GetHeight and frame:GetHeight()
        local square = Plain(width) and Plain(height) and type(width) == "number" and width > 0 and width == height
        if square then
            S.SquareIcon(icon, frame)
            return
        end
        local iw = icon.GetWidth and icon:GetWidth()
        local ih = icon.GetHeight and icon:GetHeight()
        if not (Plain(iw) and Plain(ih) and type(iw) == "number" and iw > 0 and math.abs(iw - ih) < 0.5) then
            return
        end
        if icon.GetTexCoord then
            local ulx, uly, _, _, _, _, lrx, lry = icon:GetTexCoord()
            if Plain(ulx) and Plain(uly) and Plain(lrx) and Plain(lry)
                and type(ulx) == "number" and type(uly) == "number"
                and type(lrx) == "number" and type(lry) == "number"
                and not (math.abs(ulx) < 0.01 and math.abs(uly) < 0.01
                    and math.abs(lrx - 1) < 0.01 and math.abs(lry - 1) < 0.01)
                and not (math.abs(ulx - 0.08) < 0.01 and math.abs(lrx - 0.92) < 0.01) then
                return
            end
        end
        S.SquareIcon(icon, nil)
    end

    local function Initialize(frame, kind, claimed, refresh)
        if not claimed then
            local primitive = paint[kind]
            if primitive then primitive(frame) end
            if kind == "Button" then
                SquareButtonIcon(frame, H.Icon(frame))
            end
            for _, region in ipairs(H.Regions(frame)) do
                if region:GetObjectType() == "FontString" then H.Font(region) end
            end
        end
        if kind == "Button" or kind == "CheckButton" then
            H.Script(frame, "OnClick", refresh)
            H.Script(frame, "OnEnable", refresh)
            H.Script(frame, "OnDisable", refresh)
        end
        H.Script(frame, "OnShow", refresh)
        if kind == "ScrollFrame" and frame.ScrollBar then S.ScrollBar(frame.ScrollBar) end
    end

    local function AttachScroll(frame, scan)
        local context = scrolls[frame]
        if context then
            if scan.root ~= frame then context.scan = scan end
            return
        end
        context = {scan = scan}
        scrolls[frame] = context
        local function Restyle()
            local owner = context.scan
            H.Scan(frame, owner.refresh, owner.visit, owner.exclude)
        end
        H.Script(frame, "OnVerticalScroll", function()
            local owner = context.scan
            if owner.exclude then owner.refresh() else H.Queue(frame, Restyle) end
        end)
    end

    local function VisitTree(frame, scan, depth)
        if depth > MAX_DEPTH or not H.Allowed(frame) or (scan.exclude and scan.exclude[frame]) then return end
        local kind = frame:GetObjectType()
        if ignoredKinds[kind] then return end
        if kind == "ScrollFrame" then AttachScroll(frame, scan) end
        local claimed = scan.visit and scan.visit(frame, kind)
        if not known[frame] then
            known[frame] = true
            Initialize(frame, kind, claimed, scan.refresh)
        end
        if S.SortHeaderBar and frame.HeaderContainer and frame.HeaderContainer.GetChildren then
            S.SortHeaderBar(frame)
        end
        for _, child in ipairs(H.Children(frame)) do VisitTree(child, scan, depth + 1) end
    end

    -- Walk only the supplied frame subtree; never scans UIParent.
    function H.Scan(root, refresh, visit, exclude)
        if not root or not ns.IsEnabled(module) then return end
        local scan = scanRoots[root]
        if not scan then scan = {root = root}; scanRoots[root] = scan end
        scan.refresh, scan.visit, scan.exclude = refresh, visit, exclude
        VisitTree(root, scan, 0)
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
        if thumb.SetColorTexture then thumb:SetColorTexture(r, g, b, 0.8) end
        local horizontal = f.GetOrientation and f:GetOrientation() == "HORIZONTAL"
        if horizontal and thumb.SetSize and thumb.GetWidth and thumb:GetWidth() ~= 8 then thumb:SetSize(8, 14) end
        local track = sliders[f]
        if not track and f.CreateTexture then
            track = f:CreateTexture(nil, "BACKGROUND"); sliders[f] = track
            if horizontal then
                track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(2)
            else
                track:SetPoint("TOP"); track:SetPoint("BOTTOM"); track:SetWidth(2)
            end
        end
        if track then track:SetColorTexture(TrackColor(S)) end
        local name = f.GetName and f:GetName()
        local up = f.ScrollUpButton or (name and _G[name .. "ScrollUpButton"])
        local down = f.ScrollDownButton or (name and _G[name .. "ScrollDownButton"])
        if up and S.PageButton then S.PageButton(up, "^") end
        if down and S.PageButton then S.PageButton(down, "v") end
    end

    if ns.AddSkinHelpers then ns.AddSkinHelpers(H, S, module) end
    return H
end

-- Wrap S so borderless(f) controls suppress decorative pixel borders while keeping EUI fills and hovers.
function ns.CreateSoftSkin(S, module, borderless)
    local H = ns.CreateSkinHelper(S, module)
    local proxy, inspected, paints = {}, {}, {}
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
                if not H.Allowed(f) then return end
                if native and not (borderless and borderless(f)) then return S[method](f, ...) end
                local before
                if not inspected[f] then
                    before = {}
                    for _, child in ipairs(H.Children(f)) do before[child] = true end
                end
                S[method](f, ...)
                if not before then return end
                inspected[f] = true
                for _, child in ipairs(H.Children(f)) do
                    if not before[child] and H.Allowed(child) and child:GetObjectType() == "Frame" then
                        local edges = H.Regions(child)
                        local border = #edges == 4
                        for _, edge in ipairs(edges) do
                            local layer = edge.GetDrawLayer and edge:GetDrawLayer()
                            local w, h = edge.GetWidth and edge:GetWidth(), edge.GetHeight and edge:GetHeight()
                            if not H.Texture(edge) or layer ~= "BORDER" or not w or not h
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
                                    local er, eg, eb = SoftEdgeColor(S)
                                    edge:SetColorTexture(er, eg, eb, borderless and borderless(f) and 0 or 1)
                                    painting = false
                                end
                                paints[#paints + 1] = Paint
                                Paint()
                                H.Hook(edge, "SetColorTexture", Paint)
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

local buttonState = setmetatable({}, {__mode = "k"})
local buttonInsets = setmetatable({}, {__mode = "k"})
local buttonOwners = setmetatable({}, {__mode = "k"})
local borderlessButtons = setmetatable({}, {__mode = "k"})

-- Suppress our game-menu inset border when an adapter renders its own selection frame.
function ns.SkipButtonBorder(button)
    borderlessButtons[button] = true
end

local function PaintButton(btn)
    local E = _G.EllesmereUI
    local menu = not borderlessButtons[btn]
        and ns.ButtonStyle(buttonOwners[btn]) == "gamemenu"
        and E and E._applyBlizzardConfiguredBorder ~= nil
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
            inset:SetPoint("TOPLEFT", 2, -2)
            inset:SetPoint("BOTTOMRIGHT", -2, 2)
            inset:SetFrameLevel(btn:GetFrameLevel() + 2)
            inset:EnableMouse(false)
            -- Paint the fill directly on `btn` (BACKGROUND) so child frames never paint over `btn`'s FontStrings.
            inset.bg = btn:CreateTexture(nil, "BACKGROUND", nil, -5)
            inset.bg:SetAllPoints(inset)
            if E.RoundedAttach then pcall(E.RoundedAttach, btn, inset.bg) end
            local alphaLock = false
            HookMethod(inset.bg, "SetAlpha", function(tex, value)
                if alphaLock or buttonState[btn] ~= "gamemenu" then return end
                if value ~= 1 then alphaLock = true; tex:SetAlpha(1); alphaLock = false end
            end)
            buttonInsets[btn] = inset
            ns.OwnFrames = ns.OwnFrames or setmetatable({}, {__mode = "k"})
            ns.OwnFrames[inset] = true
        end
        local db = EllesmereUIDB
        local c = db and db.popupMenuButtonBackgroundColor or {r = 0.1, g = 0.1, b = 0.1, a = 0.8}
        inset.bg:SetColorTexture(c.r or 0.1, c.g or 0.1, c.b or 0.1, c.a == nil and 0.8 or c.a)
        inset.bg:SetAlpha(1)
        inset.bg:Show()
        E._applyBlizzardConfiguredBorder(inset, "popupMenuButton", 1)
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

local function SyncOverlayGeometry(fs, source, btn, host)
    if fs.ClearAllPoints then fs:ClearAllPoints() end
    local anchored = false
    if source.GetNumPoints and source.GetPoint then
        local count = source:GetNumPoints()
        if count and count > 0 then
            local custom = false
            for i = 1, count do
                local _, rel = source:GetPoint(i)
                if rel ~= nil and rel ~= btn then custom = true; break end
            end
            if custom then
                for i = 1, count do
                    local point, rel, relPoint, x, y = source:GetPoint(i)
                    if point and not (issecretvalue and (issecretvalue(point) or issecretvalue(x) or issecretvalue(y))) then
                        fs:SetPoint(point, rel, relPoint, x or 0, y or 0)
                        anchored = true
                    end
                end
            end
        end
    end
    if not anchored then
        local width = btn.GetWidth and btn:GetWidth()
        if type(width) == "number" and ns.PlainNumber(width) and width <= 24 then
            fs:SetPoint("CENTER", host, "CENTER", 0, 0)
        else
            fs:SetPoint("LEFT", host, "LEFT", 4, 0)
            fs:SetPoint("RIGHT", host, "RIGHT", -4, 0)
        end
    end
    local justifyH = source.GetJustifyH and source:GetJustifyH()
    if fs.SetJustifyH then
        fs:SetJustifyH((justifyH == "LEFT" or justifyH == "RIGHT") and justifyH or "CENTER")
    end
    if fs.SetWordWrap then fs:SetWordWrap(source.GetWordWrap and source:GetWordWrap() or false) end
    if fs.SetMaxLines then fs:SetMaxLines(1) end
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
        ns.OwnFrames = ns.OwnFrames or setmetatable({}, {__mode = "k"})
        ns.OwnFrames[host] = true
        if host.EnableMouse then host:EnableMouse(false) end
        if host.SetAllPoints then host:SetAllPoints(btn) end
        local function LevelHost()
            if btn.GetFrameLevel and host.SetFrameLevel then
                host:SetFrameLevel(math.max((btn:GetFrameLevel() or 1) + 4, 5))
            end
        end
        LevelHost()
        HookMethod(btn, "SetFrameLevel", LevelHost)
        local fs = host:CreateFontString(nil, "OVERLAY", nil, 7)
        if not fs then return end
        entry = {host = host, fs = fs, level = LevelHost}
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
    if source.SetAlpha then source:SetAlpha(0) end
    entry.level()
    SyncOverlayGeometry(entry.fs, source, btn, entry.host)
    SyncOverlayFont(entry.fs, source, S)
    local text = (source.GetText and source:GetText()) or (btn.GetText and btn:GetText())
    if text ~= nil and not (issecretvalue and issecretvalue(text)) and entry.fs.SetText then
        entry.fs:SetText(text)
    end
    if entry.fs.SetTextColor then entry.fs:SetTextColor(r, g, b, 1) end
    if entry.fs.SetAlpha then entry.fs:SetAlpha(1) end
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
                    a = ns.PlainNumber(a) and a or 1
                    if a <= 0 then return end
                    local enabled = not btn.IsEnabled or btn:IsEnabled()
                    if issecretvalue and issecretvalue(enabled) then return end
                    local minimum = enabled and 0.90 or 0.62
                    local light = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    local chroma = math.max(r, g, b) - math.min(r, g, b)
                    local nr, ng, nb = r, g, b
                    if not ((light >= minimum and a >= 0.95) or (chroma > 0.18 and light * a >= 0.44)) then
                        if not enabled then
                            nr, ng, nb = minimum, minimum, minimum
                        else
                            local mix = light < minimum and (minimum - light) / math.max(0.01, 1 - light) or 0
                            nr, ng, nb = r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix
                        end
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
        for _, method in ipairs({"Enable", "Disable", "SetEnabled", "SetText", "SetFormattedText",
            "SetNormalFontObject", "SetDisabledFontObject", "SetHighlightFontObject"}) do
            HookMethod(btn, method, PaintAll)
        end
        if btn.HookScript then
            for _, script in ipairs({"OnEnable", "OnDisable", "OnShow", "OnEnter", "OnLeave", "OnMouseUp"}) do
                if not btn.HasScript or btn:HasScript(script) then btn:HookScript(script, PaintAll) end
            end
        end
    end
end

local shelledFrames = setmetatable({}, {__mode = "k"})
local shellBorderSubscribed = false

local function SyncShellBorder(frame, entry)
    if not entry or (entry.opts and entry.opts.noBorder) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if (frame.IsForbidden and frame:IsForbidden()) or (frame.IsProtected and frame:IsProtected()) then return end
    local nativeBorder = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
    if nativeBorder then ns.OwnFrames[nativeBorder] = true end
    local manual = ns.ResolvedBorderMode and ns.ResolvedBorderMode(entry.id) == "manual"
    if manual and ns.ApplyConfiguredBorder then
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
            ns.ApplyConfiguredBorder(host, entry.id)
        end
    else
        if entry.manualHost and entry.manualHost.Hide then entry.manualHost:Hide() end
        if nativeBorder and nativeBorder.Show then nativeBorder:Show() end
    end
end

local function WatchShellBorders()
    if shellBorderSubscribed or not ns.OnBorderStyleChanged then return end
    shellBorderSubscribed = true
    ns.OnBorderStyleChanged(function(targetId)
        for frame, entry in pairs(shelledFrames) do
            if not targetId or entry.id == targetId then SyncShellBorder(frame, entry) end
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
