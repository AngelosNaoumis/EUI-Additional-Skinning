local ADDON, ns = ...

-- The helper H every skin gets: queue, scoped walk, hooks, fades, fonts. Walks only the skin's roots, never UIParent.
function ns.CreateSkinHelper(S, module)
    local H = {}
    local known, hooks, shells, tabs = {}, {}, {}, {}
    local pending, queued = {}, false
    local failures = {}
    local empty, faded, scrolls = {}, {}, {}
    -- A frame's children as a list (a shared empty list when it has none).
    function H.Children(f)
        if f.GetNumChildren and f:GetNumChildren() == 0 then return empty end
        return {f:GetChildren()}
    end
    -- A frame's regions as a list (a shared empty list when it has none).
    function H.Regions(f)
        if f.GetNumRegions and f:GetNumRegions() == 0 then return empty end
        return {f:GetRegions()}
    end
    -- A real UI object that is neither forbidden nor protected, nor one of this addon's own border
    -- frames (ns.OwnFrames, Naowh Runtime.lua); check before touching any frame. A scan stops there,
    -- so a skin never styles our borders (Attune painted an EllesmereUI window border's backdrop
    -- frame, raised above the window's content, as a panel: the dark overlay; local change).
    function H.Allowed(f)
        local kind = type(f)
        return (kind == "table" or kind == "userdata") and type(f.GetObjectType) == "function"
            and not (ns.OwnFrames and ns.OwnFrames[f])
            and not (f.IsForbidden and f:IsForbidden())
            and not (f.IsProtected and f:IsProtected())
    end
    -- Call fn, reporting each distinct error once instead of breaking the caller.
    function H.Safe(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok and not failures[tostring(err)] then
            failures[tostring(err)] = true
            geterrorhandler()(ADDON .. ": " .. tostring(err))
        end
    end
    -- Post-hook object.name once; runs only while the skin is enabled, errors isolated.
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
    -- Run callback once on the next frame, coalescing repeats under key (C.refresh uses this).
    function H.Queue(key, callback)
        if not ns.IsEnabled(module) then return end
        pending[key] = callback
        if queued then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            local batch = pending; pending = {}
            if not ns.IsEnabled(module) then return end
            for key, fn in pairs(batch) do
                -- A queued full skin pass already covers scroll subtrees.
                if not (batch[module] and scrolls[key]) then H.Safe(fn) end
            end
        end)
    end
    -- Alpha 0, kept at 0 if the target re-shows it. Never Hide another addon's art.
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
    -- Fonts are re-checked on every pass; re-apply only when the EUI font, its
    -- flags or the requested colour are not already in place.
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
    -- value when it is a Texture region, else nil.
    function H.Texture(value)
        local kind = type(value)
        if (kind == "table" or kind == "userdata") and H.Allowed(value)
            and value:GetObjectType() == "Texture" then return value end
    end
    -- A button's icon Texture (.icon or .Icon), else nil.
    function H.Icon(f)
        -- Some addons store an asset ID in .icon and the Texture in .Icon.
        return H.Texture(f.icon) or H.Texture(f.Icon)
    end
    -- Themed window shell, once; refresh queued on show.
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
            -- BackdropTemplate backgrounds are separate from the engine's new shell.
            if f.SetBackdrop then f:SetBackdrop(nil) end
            if f.NineSlice then S.FadeNineSlice(f.NineSlice) end
        end
        H.Script(f, "OnShow", refresh)
    end
    -- House tab with an explicit selected state (true, false, or nil for native).
    function H.Tab(f, selected)
        if not H.Allowed(f) or not S.Tab then return false end
        if not tabs[f] then S.Tab(f); tabs[f] = true end
        if S.SetTabSelection then S.SetTabSelection(f, selected) end
        return true
    end
    local scanRoots = setmetatable({}, {__mode = "k"})
    local ignoredKinds = {GameTooltip = true, PlayerModel = true, ModelScene = true}
    local MAX_DEPTH = 16

    local function Plain(value)
        return not (issecretvalue and issecretvalue(value))
    end

    local function PaintButton(frame)
        local label = frame.GetFontString and frame:GetFontString()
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

    local function Initialize(frame, kind, claimed, refresh)
        if not claimed then
            local primitive = paint[kind]
            if primitive then primitive(frame) end
            local icon = kind == "Button" and H.Icon(frame)
            if icon and S.SquareIcon then
                local width = frame.GetWidth and frame:GetWidth()
                local height = frame.GetHeight and frame:GetHeight()
                local square = Plain(width) and Plain(height) and width ~= nil and width == height
                S.SquareIcon(icon, square and frame or nil)
            end
        end
        for _, region in ipairs(H.Regions(frame)) do
            if region:GetObjectType() == "FontString" then S.Font(region) end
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

    -- Paint only the supplied frame tree. Scroll callbacks share its current visitor and exclusions.
    function H.Scan(root, refresh, visit, exclude)
        if not root or not ns.IsEnabled(module) then return end
        local scan = scanRoots[root]
        if not scan then scan = {root = root}; scanRoots[root] = scan end
        scan.refresh, scan.visit, scan.exclude = refresh, visit, exclude
        VisitTree(root, scan, 0)
    end
    -- Legacy controls (backdrop buttons, classic sliders). Preserve actions.
    local actions, sliders = {}, {}
    -- Flat button for backdrop-template buttons, keeping the named regions.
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
    -- Classic Slider scroll bar: thin track, accent thumb, page arrows.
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
        -- A horizontal slider (a zoom or value slider, not a scroll bar) keeps a compact handle:
        -- its native thumb art is 32x32, which as a solid block covered the value labels.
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
        if track then track:SetColorTexture(0.2, 0.2, 0.22, 1) end
        local name = f.GetName and f:GetName()
        local up = f.ScrollUpButton or (name and _G[name .. "ScrollUpButton"])
        local down = f.ScrollDownButton or (name and _G[name .. "ScrollDownButton"])
        if up and S.PageButton then S.PageButton(up, "^") end
        if down and S.PageButton then S.PageButton(down, "v") end
    end
    -- The building blocks in Helpers.lua (Strip, Glyph, Squared, Pooled, Ace, ...).
    if ns.AddSkinHelpers then ns.AddSkinHelpers(H, S) end
    return H
end

-- Opt-in treatment for owned addon controls. Keep EUI primitives and their
-- fills/hover states; soften only their newly created pixel-border containers.
-- borderless(f): true for controls whose soft edge (and square-icon edge) stays hidden.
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
                                    edge:SetColorTexture(0.055, 0.055, 0.055, borderless and borderless(f) and 0 or 1)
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
    -- ScrollBar/PageButton/SquareIcon and accent/status primitives pass through.
    return setmetatable(proxy, {__index = S})
end

local function PlainNumber(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function ButtonLabel(button)
    if type(button) ~= "table" and type(button) ~= "userdata" then return end
    local label = button.GetFontString and button:GetFontString() or button.Text or button.text or button.label
    if label and label.GetObjectType and label:GetObjectType() == "FontString" then return label end
end

local function HookMethod(object, method, callback)
    if object and type(object[method]) == "function" then hooksecurefunc(object, method, callback) end
end

-- Button style (Skins page): "window" (the default) keeps EllesmereUI's window button; "gamemenu"
-- draws every button a skin styles through
-- the facade like EllesmereUI's Game Menu buttons: an inset 2px inside the button, filled with the
-- Popup Menu button colour and given its configured border (the calls the Game Menu uses);
-- EllesmereUI's window-button fill and border are hidden, not removed. Each skin can override the default (buttonStyles[id]). Switching is live
-- (ns.RefreshButtonStyle). Without those EllesmereUI calls every button keeps the window style.
local function Valid(style) return style == "gamemenu" or style == "window" end
-- The style for a skin's buttons (id), or the default (no id).
function ns.ButtonStyle(id)
    local db = EUIAdditionalSkinningDB
    local own = id and db and type(db.buttonStyles) == "table" and db.buttonStyles[id]
    if Valid(own) then return own end
    return db and db.buttonStyle == "gamemenu" and "gamemenu" or "window"
end
-- A skin's own setting: "gamemenu", "window", or "default" (follows the default style).
function ns.SkinButtonSetting(id)
    local db = EUIAdditionalSkinningDB
    local own = db and type(db.buttonStyles) == "table" and db.buttonStyles[id]
    return Valid(own) and own or "default"
end

local buttonState = setmetatable({}, {__mode = "k"}) -- button -> applied style
local buttonInsets = setmetatable({}, {__mode = "k"}) -- button -> its Game Menu inset
local buttonOwners = setmetatable({}, {__mode = "k"}) -- button -> the skin id that styled it

local function ButtonParts(btn)
    local E = _G.EllesmereUI
    local bs = E and E._ModuleNS and E._ModuleNS.EllesmereUIBlizzardSkin
    local ws = bs and bs.WSkin
    local data = ws and ws.GetFFD and ws.GetFFD(btn)
    -- btnBorder: the window engine's own dark edge frame around the button (WSkin.ButtonBorder).
    return E, data and data.bg, E and (E.PanelPP or E.PP), data and data.hover, data and data.btnBorder
end

local borderlessButtons = setmetatable({}, {__mode = "k"})

-- Keep the native button face and hover while letting an adapter draw its own selection edge.
function ns.SkipButtonBorder(button)
    borderlessButtons[button] = true
end

local function PaintButton(btn)
    local E = _G.EllesmereUI
    local menu = not borderlessButtons[btn] and ns.ButtonStyle(buttonOwners[btn]) == "gamemenu" and E and E._applyBlizzardConfiguredBorder ~= nil
    local style = menu and "gamemenu" or "window"
    if buttonState[btn] == style then return end
    local inset = buttonInsets[btn]
    if not (menu or inset) then
        buttonState[btn] = style
        return
    end
    local _, fill, pp, hover, edge = ButtonParts(btn)
    if menu then
        if not inset then
            -- A new child of a protected button can't be made in combat; the next pass does it.
            if InCombatLockdown and InCombatLockdown() and btn.IsProtected and btn:IsProtected() then return end
            inset = CreateFrame("Frame", nil, btn)
            inset:SetPoint("TOPLEFT", 2, -2)
            inset:SetPoint("BOTTOMRIGHT", -2, 2)
            inset:SetFrameLevel(btn:GetFrameLevel())
            inset:EnableMouse(false)
            inset.bg = inset:CreateTexture(nil, "BACKGROUND", nil, -6)
            inset.bg:SetAllPoints()
            buttonInsets[btn] = inset
            ns.OwnFrames = ns.OwnFrames or setmetatable({}, {__mode = "k"})
            ns.OwnFrames[inset] = true
        end
        local db = EllesmereUIDB
        local c = db and db.popupMenuButtonBackgroundColor or {r = 0.1, g = 0.1, b = 0.1, a = 0.8}
        inset.bg:SetColorTexture(c.r or 0.1, c.g or 0.1, c.b or 0.1, c.a == nil and 0.8 or c.a)
        E._applyBlizzardConfiguredBorder(inset, "popupMenuButton", 1)
        inset:Show()
        -- The hover wash covers the inset only, as on the Game Menu: on the whole button it showed
        -- in the 2px margin around the inset's border (the corners).
        if hover then hover:ClearAllPoints(); hover:SetAllPoints(inset) end
        if fill then fill:SetAlpha(0) end
        if pp and pp.HideBorder then pp.HideBorder(btn) end
        -- The Game Menu style has no black edge: the engine's button edge frame goes too. Shown or
        -- hidden only; its alpha stays the adapter's (Field Guides set it to 0).
        if edge and edge.Hide then edge:Hide() end
    else
        if inset then
            inset:Hide()
            if hover then hover:ClearAllPoints(); hover:SetAllPoints(btn) end
            if fill then fill:SetAlpha(1) end
            if pp and pp.ShowBorder then pp.ShowBorder(btn) end
            if edge and edge.Show then edge:Show() end
        end
    end
    buttonState[btn] = style
end

local labelContrast = setmetatable({}, {__mode = "kv"})

local function EnsureButtonContrast(btn, S, id)
    local label = ButtonLabel(btn)
    if not (label and label.GetTextColor and label.SetTextColor) then return end
    local paint = labelContrast[label]
    if not paint then
        local painting
        paint = function()
            if painting or not ns.IsEnabled() or (id and ns.IsSwitchedOn and not ns.IsSwitchedOn(id))
                or (S.IsEnabled and not S.IsEnabled()) or (label.IsForbidden and label:IsForbidden())
                or (btn.IsForbidden and btn:IsForbidden()) or (btn.IsProtected and btn:IsProtected())
                or (InCombatLockdown and InCombatLockdown()) then return end
            local r, g, b, a = label:GetTextColor()
            if not (PlainNumber(r) and PlainNumber(g) and PlainNumber(b) and PlainNumber(a) and a > 0) then return end
            local enabled = not btn.IsEnabled or btn:IsEnabled()
            if issecretvalue and issecretvalue(enabled) then return end
            local minimum = enabled and 0.76 or 0.63
            local light = 0.2126 * r + 0.7152 * g + 0.0722 * b
            local chroma = math.max(r, g, b) - math.min(r, g, b)
            if (light >= minimum and a >= 0.9) or (chroma > 0.18 and light * a >= 0.44) then return end
            local mix = light < minimum and (minimum - light) / (1 - light) or 0
            painting = true
            label:SetTextColor(r + (1 - r) * mix, g + (1 - g) * mix, b + (1 - b) * mix, 1)
            painting = false
        end
        labelContrast[label] = paint
        HookMethod(label, "SetTextColor", paint)
        HookMethod(label, "SetFontObject", paint)
        if btn.HookScript then
            for _, script in ipairs({"OnEnable", "OnDisable"}) do
                if not btn.HasScript or btn:HasScript(script) then btn:HookScript(script, paint) end
            end
        end
    end
    paint()
end

-- The facade skin id receives, with S.Button drawing that skin's button style afterwards.
function ns.StyledFacade(S, id)
    if type(S) ~= "table" or type(S.Button) ~= "function" then return S end
    local button = S.Button
    local shell = (S.apiVersion or 0) >= 4 and S.Shell or nil
    return setmetatable({Shell = shell and function(frame, opts)
        local result = shell(frame, opts)
        local border = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
        if border then ns.OwnFrames[border] = true end
        return result
    end, Button = function(btn, ...)
        local result = button(btn, ...)
        if type(btn) == "table" and btn.GetObjectType then
            buttonOwners[btn] = id
            PaintButton(btn)
            if borderlessButtons[btn] and ns.SetNativeButtonBorderAlpha then ns.SetNativeButtonBorderAlpha(btn, 0) end
            EnsureButtonContrast(btn, S, id)
        end
        return result
    end}, {__index = S})
end

-- Re-draws every styled button in the current style (the Skins page's Button style setting).
function ns.RefreshButtonStyle(id)
    for btn in pairs(buttonState) do
        if not id or buttonOwners[btn] == id then
            buttonState[btn] = buttonState[btn] and "stale" or nil
            PaintButton(btn)
        end
    end
end
