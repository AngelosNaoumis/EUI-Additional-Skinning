local ADDON, ns = ...
local SHELLS = {window = {}, content = {noTopBar = true}, dialog = {bottomBar = 32}}
local EMPTY = {}

local function Listen(callback, extra)
    if ns.OnEvent then
        ns.OnEvent("PLAYER_REGEN_ENABLED", callback)
        for _, name in ipairs(extra or EMPTY) do ns.OnEvent(name, callback) end
        return
    end
    -- Standalone adapters can be exercised without the addon bootstrap.
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    for _, name in ipairs(extra or EMPTY) do frame:RegisterEvent(name) end
    frame:SetScript("OnEvent", function(_, ...) callback(...) end)
end

local function Visible(frame)
    if not frame.IsVisible then return true end
    local ok, shown = pcall(frame.IsVisible, frame)
    return ok and not (issecretvalue and issecretvalue(shown)) and shown
end

-- Start one rendering session with a coalesced queue, a combat barrier and owned roots.
function ns.StartSkinSession(id, S, module, define)
    local H = ns.CreateSkinHelper(S, module)
    local C = {H = H, S = S, module = module}
    local seen = setmetatable({}, {__mode = "k"})
    local deferred, busy, pass

    local function Run(callback, ...)
        if busy or not ns.IsEnabled(module) then return end
        if InCombatLockdown and InCombatLockdown() then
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

    function C.WalkVisible(root, visit, exclude)
        if not H.Allowed(root) then return end
        if seen[root] and not Visible(root) then return end
        seen[root] = true
        H.Scan(root, C.refresh, visit, exclude)
    end

    function C.WalkNow(root, visit, exclude)
        if H.Allowed(root) then Run(H.Scan, root, C.refresh, visit, exclude) end
    end

    pass = define(C)
    Listen(function(event, ...)
        if event == "PLAYER_REGEN_ENABLED" and not deferred then return end
        if ns.IsEnabled(module) and (not pass.event or pass.event(C, event, ...) ~= false) then C.refresh() end
    end, pass.events)
    if pass.setup then pass.setup(C) end
    module.refresh = C.refresh
    if S.OnLooksChanged then S.OnLooksChanged(C.refresh) end
    C.refresh()
end

local function BuildWindowSkin(C, spec)
    local H = C.H
    local fixed, shelled = {}, {}

    function C.AddRoot(frame, mode)
        if frame and frame.GetObjectType then fixed[frame] = mode or fixed[frame] or "controls" end
    end

    local handlers = spec.build and spec.build(C) or {}
    setmetatable(handlers, {__index = spec})

    local visit
    if handlers.visit or handlers.ace then
        visit = function(frame, kind)
            if handlers.ace and H.Ace(frame, C.refresh) then return true end
            if handlers.visit then return handlers.visit(C, frame, kind) end
        end
    end

    local function DrawRoot(frame, mode)
        if not H.Allowed(frame) then return end
        local opts = SHELLS[mode]
        if opts and not shelled[frame] then
            H.Shell(frame, C.refresh, opts)
            shelled[frame] = true
        end
        C.WalkVisible(frame, visit)
    end

    return {setup = handlers.setup, events = handlers.events, event = handlers.event, render = function()
        if handlers.active and not handlers.active(C) then return end
        if handlers.before then handlers.before(C) end
        for frame, mode in pairs(fixed) do DrawRoot(frame, mode) end
        if handlers.roots then
            for _, root in ipairs(handlers.roots(C) or EMPTY) do
                if root.GetObjectType then DrawRoot(root, "controls")
                else DrawRoot(root.frame, root.mode) end
            end
        end
        if handlers.after then handlers.after(C) end
    end}
end

-- Register a window adapter using shared root, control and lifecycle handling.
function ns.Skin(id, spec)
    local entry = ns.skinCatalogByID and ns.skinCatalogByID[id]
    ns.RegisterModule(id, spec.label or entry and entry.label or id, spec.available, function(S, module)
        if spec.style then S = spec.style(S, module) or S end
        ns.StartSkinSession(id, S, module, function(C) return BuildWindowSkin(C, spec) end)
    end)
end
