local ADDON, A = ...
local NS = A.Naowh

local HEADER_ALPHA = 0.72
local FOOTER_ALPHA = 0.88
local ATLAS_TINT = {1, 0.94, 0.87}

-- Keep the native image's detail and soften its hue. The native Modern fill
-- still follows the background color picked in EllesmereUI.
function NS.PaintWindowShell(facade, host, noBorder, header, footer)
    facade.Shell(host, {noTopBar = not header, noBorder = noBorder, bottomBar = footer})
    local data = A.EUI.HasWindowBorders() and A.EUI.KnownFrameData(host)
    if not data then return end
    local bg = data.bg
    if bg and bg.SetDesaturated then
        bg:SetDesaturated(true)
        bg:SetVertexColor(ATLAS_TINT[1], ATLAS_TINT[2], ATLAS_TINT[3], 1)
    end
    if header and data.topBar then
        data.topBar:SetHeight(header)
        data.topBar:SetColorTexture(0, 0, 0, HEADER_ALPHA)
    end
    if data.bottomBar then data.bottomBar:SetColorTexture(0, 0, 0, FOOTER_ALPHA) end
end

-- Put the native shell below Naowh's content and keep the window's mask and opacity.
function NS.CreateWindowBackdrops(active, createHost)
    local windows = setmetatable({}, {__mode = "k"})
    local pending = setmetatable({}, {__mode = "k"})
    local facade
    local backdrops = {}

    local function Enabled()
        return facade and active() and (not facade.IsEnabled or facade.IsEnabled())
    end

    local function PlainNumber(value)
        return type(value) == "number" and not (issecretvalue and issecretvalue(value))
    end

    local function FadeNativeEdge(state, edge)
        if state.edgeHidden then return end
        state.edgeHidden = true
        edge.line:SetAlpha(0)
        edge.shadow:SetAlpha(0)
    end

    -- force: redo it after a border setting changed (SyncBorders); otherwise a window whose border
    -- already matches its mode is left alone, so opacity repaints cost nothing here.
    local function MatchWindowBorder(frame, state, force)
        local edge = state.edge
        if not (edge and edge.line and edge.shadow) then return end
        local mode = A.ResolvedBorderMode and A.ResolvedBorderMode("NaowhForever", "window") or "blizzWin"
        if not force and state.borderMode == mode then return end
        state.borderMode = nil
        local nativeHost = A.NativeWindowBorder and A.NativeWindowBorder(frame)
        if nativeHost then A.OwnFrames[nativeHost] = true end
        if mode == "off" then
            if nativeHost and nativeHost.Hide then nativeHost:Hide() end
            if state.manualBorderHost and state.manualBorderHost.Hide then state.manualBorderHost:Hide() end
            FadeNativeEdge(state, edge)
            state.borderMode = mode
            return
        end
        if mode == "manual" then
            if nativeHost and nativeHost.Hide then nativeHost:Hide() end
            if A.HasConfiguredBorder and not A.HasConfiguredBorder("NaowhForever", "window") then
                if state.manualBorderHost and state.manualBorderHost.Hide then state.manualBorderHost:Hide() end
                FadeNativeEdge(state, edge)
                return
            end
            if A.ApplyConfiguredBorder then
                local host = state.manualBorderHost
                if not host then
                    host = A.CreateLayerHost and A.CreateLayerHost(frame, 6) or CreateFrame("Frame", nil, frame)
                    if host.SetAllPoints then host:SetAllPoints(frame) end
                    A.OwnFrames[host] = true
                    state.manualBorderHost = host
                end
                if host.Show then host:Show() end
                if A.ApplyConfiguredBorder(host, "NaowhForever", "window") then
                    FadeNativeEdge(state, edge)
                    state.borderMode = mode
                end
            end
            return
        end
        if state.manualBorderHost and state.manualBorderHost.Hide then state.manualBorderHost:Hide() end
        if not (A.EUI.HasWindowBorders() and A.EUI.CanDrawAtlasBorder()) then return end
        local host = A.EUI.AtlasBorder(frame) and A.NativeWindowBorder(frame)
        if host then
            A.OwnFrames[host] = true
            if host.Show then host:Show() end
            FadeNativeEdge(state, edge)
            state.borderMode = mode
        end
    end

    local function Paint(frame, state)
        if type(state) ~= "table" or (frame.IsForbidden and frame:IsForbidden())
                or (frame.IsProtected and frame:IsProtected()) then return end
        local combat = InCombatLockdown()
        if combat and (not state.edgeHidden or not state.host) then pending[frame] = true end
        if not combat then MatchWindowBorder(frame, state) end
        if not state.host then
            if state.hostUnavailable or combat or not facade.Shell then return end
            local mask = state.body:GetMaskTexture(1)
            if not mask then return end
            local host = createHost(frame)
            NS.PaintWindowShell(facade, host, true, state.header, state.footer)
            -- The native image, tint and Modern fill live on our empty shell.
            -- Reuse Naowh's body mask so they follow the same corners as the window.
            local painted
            for _, region in ipairs({host:GetRegions()}) do
                if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BACKGROUND" then
                    region:AddMaskTexture(mask)
                    painted = true
                end
            end
            if not painted then
                state.hostUnavailable = true
                return
            end
            state.host = host
            state.body:SetAlpha(0)
        end
        if state.appliedAlpha == state.alpha then return end
        state.host:SetAlpha(state.alpha)
        state.appliedAlpha = state.alpha
    end

    local function RefreshLooks()
        if not Enabled() then return end
        for frame, state in pairs(windows) do Paint(frame, state) end
    end

    function backdrops.Attach(S)
        if facade == S then return end
        facade = S
        RefreshLooks()
    end

    function backdrops.SyncBorders()
        if not Enabled() or (InCombatLockdown and InCombatLockdown()) then return end
        for frame, state in pairs(windows) do
            if type(state) == "table" and not (frame.IsForbidden and frame:IsForbidden())
                    and not (frame.IsProtected and frame:IsProtected()) then
                MatchWindowBorder(frame, state, true)
            end
        end
    end

    A.OnEvent("PLAYER_REGEN_ENABLED", function()
        if not Enabled() then return end
        for frame in pairs(pending) do
            pending[frame] = nil
            Paint(frame, windows[frame])
        end
    end)

    function backdrops.Has(frame)
        return windows[frame] ~= nil
    end

    function backdrops.Watch(frame, body, edge, header, footer)
        if not frame or windows[frame] then return end
        windows[frame] = true
        if not (body and body.GetMaskTexture and body.GetVertexColor) then return end
        local backdrop = frame.backdrop
        local _, _, _, alpha = body:GetVertexColor()
        if backdrop and backdrop.gradient == body and backdrop.bottom and backdrop.bottom.GetRGBA then
            _, _, _, alpha = backdrop.bottom:GetRGBA()
        end
        if not PlainNumber(alpha) then return end
        local state = {body = body, alpha = alpha, edge = edge, header = header, footer = footer}
        windows[frame] = state
        if Enabled() then Paint(frame, state) end
    end

    function backdrops.Repaint(backdrop)
        local state = windows[backdrop.frame]
        if type(state) == "table" and state.body == backdrop.gradient and backdrop.bottom and backdrop.bottom.GetRGBA then
            local _, _, _, opacity = backdrop.bottom:GetRGBA()
            if PlainNumber(opacity) then
                state.alpha = opacity
                if Enabled() then Paint(backdrop.frame, state) end
            end
        end
        return state ~= nil
    end

    return backdrops
end
