local ADDON, ns = ...
ns.PanelSources = setmetatable({}, {__mode = "k"})

-- A dialog shell's button row height, as on Blizzard's dialogs.
local DIALOG_FOOTER = 32
local SHELLS = {window = {}, content = {noTopBar = true}, dialog = {bottomBar = DIALOG_FOOTER}}
-- An unnamed close button: a top-right button this near the corner and in this size range.
local CLOSE_CORNER, CLOSE_MIN, CLOSE_MAX = 8, 18, 36
local EVENTS = {"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD"}
local CLOSE_KEYS = {"CloseButton", "closeButton"}
local EMPTY = {}

local function Listen(callback, extra)
    ns.OnEvent("PLAYER_REGEN_ENABLED", callback)
    for _, name in ipairs(extra or EMPTY) do ns.OnEvent(name, callback) end
end

local function Visible(frame)
    if not frame.IsVisible then return true end
    return ns.IsVisible(frame)
end

-- Children an EllesmereUI primitive creates on a frame (border, fill and hover hosts) are its
-- decoration, not the target's content: they go in ns.Decorations, so the walk neither visits
-- them on every pass nor paints one that carries a backdrop as a panel. Only the first call per
-- frame and primitive compares children; later calls go straight through.
local DECORATING = {"Shell", "Panel", "Button", "CloseButton", "EditBox", "Dropdown", "Checkbox",
    "ScrollBar", "PageButton", "SoftPageButton", "Tab", "ItemButton", "SortHeaderBar"}

local function MarkNew(frame, before, ...)
    for _, child in ipairs(ns.FrameReads.Children(frame)) do
        if not before[child] then ns.Decorations[child] = frame end
    end
    return ...
end

-- Wrap a facade so. Window skins get it from ns.Skin; an ns.SkinModule that walks windows passes it
-- as spec.style.
local function TrackDecorations(S)
    local proxy = {}
    for _, name in ipairs(DECORATING) do
        if type(S[name]) == "function" then
            local checked = setmetatable({}, {__mode = "k"})
            proxy[name] = function(frame, ...)
                if checked[frame] or not ns.ValidFrame(frame, true) or not frame.GetChildren then
                    return S[name](frame, ...)
                end
                checked[frame] = true
                local before = {}
                for _, child in ipairs(ns.FrameReads.Children(frame)) do before[child] = true end
                return MarkNew(frame, before, S[name](frame, ...))
            end
        end
    end
    return setmetatable(proxy, {__index = S})
end

ns.TrackDecorations = TrackDecorations

local function WrapFacade(S, module, spec)
    if spec.softBorders then S = ns.CreateSoftSkin(S, module) end
    return TrackDecorations(S)
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

-- Start one rendering session: a coalesced queue, combat deferral, looks changes and pass timing.
-- Every skin runs on one (ns.Skin for window walks, ns.SkinModule for hook-driven skins).
function ns.StartSkinSession(id, S, module, define)
    local H = ns.CreateSkinHelper(S, module)
    local C = {H = H, S = S, module = module}
    local seen = setmetatable({}, {__mode = "k"})
    local waiting = {} -- key -> work held until combat ends (C.Defer)
    local deferred, busy, pass, runInCombat

    local function Run(callback, ...)
        if busy or not ns.IsEnabled(module) then return end
        if not runInCombat and InCombat() then
            deferred = true
            return
        end
        busy = true
        H.Safe(callback, ...)
        busy = false
    end

    local function Draw()
        deferred = nil
        local started = ns.profiling and debugprofilestop()
        pass.render()
        if S.RefreshSoftBorders then S.RefreshSoftBorders() end
        if started then ns.RecordPass(id, debugprofilestop() - started) end
    end

    local function RefreshNow()
        Run(Draw)
    end

    function C.refresh()
        H.Queue(module, RefreshNow)
    end
    C.RefreshNow = RefreshNow

    -- Run fn now, or once combat ends when it would touch protected state; a later call with the
    -- same key replaces the waiting one. Returns true when it ran now.
    function C.Defer(key, fn)
        if not ns.IsEnabled(module) then return false end
        if InCombat() then
            waiting[key] = fn
            return false
        end
        waiting[key] = nil
        H.Safe(fn)
        return true
    end

    function C.WalkVisible(root, visit, exclude)
        if not H.Allowed(root) then return end
        if seen[root] and not Visible(root) then return end
        seen[root] = true
        H.Scan(root, C.refresh, visit, exclude)
    end

    pass = define(C)
    runInCombat = pass.runInCombat
    Listen(function(event, ...)
        if event == "PLAYER_REGEN_ENABLED" then
            if next(waiting) and ns.IsEnabled(module) then
                local batch = waiting
                waiting = {}
                for _, fn in pairs(batch) do H.Safe(fn) end
            end
            if not deferred then return end
        end
        if ns.IsEnabled(module) and (not pass.event or pass.event(C, event, ...) ~= false) then C.refresh() end
    end, pass.events)
    if pass.setup then pass.setup(C) end
    module.refresh = C.refresh
    -- A skin with a cheaper repaint for new colours and fonts uses it instead of a full pass.
    if S.OnLooksChanged then
        S.OnLooksChanged(pass.looks and function() if ns.IsEnabled(module) then H.Safe(pass.looks, C) end end
            or C.refresh)
    end
    C.refresh()
end

local function FontRegions(H, ...)
    for index = 1, select("#", ...) do H.Font((select(index, ...))) end
end

local function BuildWindowSkin(id, C, spec)
    local H, S, refresh = C.H, C.S, C.refresh
    local fixed, shelled, panels = {}, {}, {}

    function C.AddRoot(frame, mode, options)
        if not (frame and frame.GetObjectType) then return end
        if options then
            fixed[frame] = {mode = mode or "window", options = options}
        else
            fixed[frame] = mode or fixed[frame] or "controls"
        end
    end

    function C.MenuOwner(owner)
        ns.BindPopupOwner(S, C.module, owner)
    end

    function C.Panel(f, why)
        if not H.Allowed(f) then return end
        if panels[f] then
            if f.SetBackdrop then f:SetBackdrop(nil) end
            return
        end
        panels[f] = true
        ns.PanelSources[f] = id .. " " .. (why or "skin")
        local keep = {}
        for _, r in ipairs(H.Regions(f)) do
            if r.GetTexture and r.GetDrawLayer and r:GetDrawLayer() ~= "BACKGROUND" and r:GetDrawLayer() ~= "BORDER" then
                keep[r] = r:GetAlpha()
            end
        end
        S.Panel(f, spec.panelOptions)
        for r, a in pairs(keep) do r:SetAlpha(a) end
        if f.SetBackdrop then
            f:SetBackdrop(nil)
            H.Hook(f, "SetBackdrop", function(_, value) if value then refresh() end end)
        end
    end

    local handlers = spec.build and spec.build(C) or {}
    setmetatable(handlers, {__index = spec})

    local visit
    if handlers.autoControls then
        visit = function(f, kind)
            if kind == "Frame" and type(f.initialize) == "function" then C.MenuOwner(f) end
            if handlers.visit and handlers.visit(C, f, kind, refresh) then return true end
            if kind == "Button" and f.GetParent and shelled[f:GetParent()] and f.GetPoint
                and not (f.GetFontString and f:GetFontString()) then
                local point, _, _, x, y = f:GetPoint(1)
                local w, h = f:GetWidth(), f:GetHeight()
                if point == "TOPRIGHT" and x and y and math.abs(x) <= CLOSE_CORNER and math.abs(y) <= CLOSE_CORNER
                    and w >= CLOSE_MIN and w <= CLOSE_MAX and h >= CLOSE_MIN and h <= CLOSE_MAX then
                    S.CloseButton(f)
                    return true
                end
            end
            for _, key in ipairs(CLOSE_KEYS) do
                if H.Allowed(f[key]) then S.CloseButton(f[key]) end
            end
            if H.Allowed(f.NineSlice) then
                S.FadeNineSlice(f.NineSlice)
                if f.Bg then H.Fade(f.Bg) end
            end
            if H.Allowed(f.ScrollBar) then S.ScrollBar(f.ScrollBar) end
            if H.Allowed(f.scrollbar) then S.ScrollBar(f.scrollbar) end
            if f.Inset and H.Allowed(f.Inset) then C.Panel(f.Inset, "Inset") end
            local owner = f.GetParent and f:GetParent()
            if kind == "Frame" and not f.icon and not f.Icon
                and f.GetBackdrop and not shelled[f] and not (owner and owner.NineSlice == f) then
                if ns.HasBackdropFill(f:GetBackdrop()) then C.Panel(f, "backdrop") end
            end
            FontRegions(H, f:GetRegions())
            if kind == "EditBox" and f.IsMultiLine and f:IsMultiLine() then
                if f.SetFont and S.GetFont then
                    local _, size = f:GetFont()
                    local font, flags = S.GetFont()
                    f:SetFont(font, size or 12, flags or "")
                end
                H.Script(f, "OnShow", handlers.immediateShow and C.RefreshNow or refresh)
                return true
            end
            if kind == "Button" and not f.icon and not f.Icon and not f.itemId and not f.itemID and not f.spellId then
                local text = (f.GetFontString and f:GetFontString()) or f.Text or f.text
                if text and text.GetObjectType and text:GetObjectType() == "FontString" then
                    S.Button(f, {"Text", "text"})
                    if S.StateButtonLabel then S.StateButtonLabel(f) end
                    if f.SetBackdrop then f:SetBackdrop(nil) end
                end
            end
            if kind == "Button" and (f.icon or f.Icon) and f.GetWidth and f:GetWidth() == f:GetHeight() then
                S.Button(f, {"icon", "Icon", "Count", "IconBorder", "Cooldown"})
            end
            H.Ace(f, refresh)
        end
    elseif handlers.visit or handlers.ace then
        visit = function(frame, kind)
            if handlers.ace and H.Ace(frame, refresh) then return true end
            if handlers.visit then return handlers.visit(C, frame, kind, refresh) end
        end
    end

    local shown = handlers.immediateShow and C.RefreshNow or refresh

    local function DrawRoot(frame, mode, rootOptions, exclude)
        if not H.Allowed(frame) then return end
        local opts = rootOptions or SHELLS[mode or "window"]
        if (mode ~= "controls" and (opts or handlers.autoControls)) and not shelled[frame] then
            shelled[frame] = true
            H.Shell(frame, shown, opts)
            if handlers.autoControls then
                H.Hook(frame, "SetBackdrop", function(_, backdrop)
                    if backdrop then refresh() end
                end)
            end
        end
        if shelled[frame] and frame.SetBackdrop then frame:SetBackdrop(nil) end
        if handlers.autoControls then H.Script(frame, "OnShow", shown) end
        C.WalkVisible(frame, visit, exclude)
    end

    return {
        setup = handlers.setup,
        events = handlers.events or (handlers.autoControls and EVENTS or nil),
        event = handlers.event,
        render = function()
            if handlers.active and not handlers.active(C) then return end
            if handlers.hooks then handlers.hooks(C, refresh) end
            if handlers.before then handlers.before(C) end
            for frame, target in pairs(fixed) do
                if type(target) == "table" then DrawRoot(frame, target.mode, target.options)
                else DrawRoot(frame, target) end
            end
            if handlers.roots then
                for _, root in ipairs(handlers.roots(C) or EMPTY) do
                    if root.GetObjectType then
                        DrawRoot(root, handlers.autoControls and "window" or "controls")
                    else
                        DrawRoot(root.frame, root.mode, root.options, root.exclude)
                    end
                end
            end
            if handlers.after then handlers.after(C) end
        end,
    }
end

-- Both entry points: register the module under its catalog label, wrap the facade with
-- spec.style, then start(S, module) the shared session.
local function Register(id, spec, start)
    local entry = ns.skinCatalogByID and ns.skinCatalogByID[id]
    ns.RegisterModule(id, spec.label or (entry and entry.label) or id, spec.available, function(S, module)
        if spec.style then S = spec.style(S, module) or S end
        start(S, module)
    end)
end

-- Register an addon skin using shared root, control, panel, and lifecycle handling.
function ns.Skin(id, spec)
    Register(id, spec, function(S, module)
        S = WrapFacade(S, module, spec)
        ns.StartSkinSession(id, S, module, function(C) return BuildWindowSkin(id, C, spec) end)
    end)
end

-- Register a hook-driven skin on the shared session. spec: available(), install(C) once (hooks and
-- listeners), refresh(C) for a full pass (queued by C.refresh; held through combat unless
-- runInCombat, for skins that only touch unprotected frames), events and event as in ns.Skin,
-- style(S, module) to wrap the facade first (C.S and C.H use the wrapped one), and looks(C) to
-- repaint new colours and fonts in place of a full pass.
function ns.SkinModule(id, spec)
    Register(id, spec, function(S, module)
        ns.StartSkinSession(id, S, module, function(C)
            return {
                setup = spec.install,
                render = function() if spec.refresh then spec.refresh(C) end end,
                events = spec.events,
                event = spec.event,
                runInCombat = spec.runInCombat,
                looks = spec.looks,
            }
        end)
    end)
end

-- Build a roots list from global frame names paired with optional S.Shell options.
function ns.SkinRoots(names, options)
    local result = {}
    for _, name in ipairs(names) do
        if _G[name] then result[#result + 1] = {frame = _G[name], options = options} end
    end
    return result
end
