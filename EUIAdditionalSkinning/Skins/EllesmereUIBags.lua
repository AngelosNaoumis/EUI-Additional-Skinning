local _, ns = ...
-- Outer borders for EllesmereUI Bags matching EllesmereUI Windows (blizzWin) by default,
-- falling back to per-skin Manual borders (Engine/Borders.lua) when configured or engine-less.
local BAGS = "EllesmereUIBags"
local BAG_FRAMES = {"EUI_MainBagFrame", "EUI_ReagentBagFrame", "EUI_BankFrame",
    "EUI_BagsWindowFrame", "EUI_BagsKeyringFrame"}
local CHILD_DEPTH = 2
local LEVEL_CAP = 9000

local watched, hosts, pending = {}, {}, {}
local styleSubscribed = false
local ApplyHost

local function FlushPending()
    for frame in pairs(pending) do ApplyHost(frame) end
end

local function Enabled()
    return ns.IsEnabled() and ns.BagBordersEnabled()
end

local function SetStockBorderShown(frame, show)
    local E = _G.EllesmereUI
    local pp = E and (E.PanelPP or E.PP)
    if not (pp and pp.GetBorders and pp.GetBorders(frame)) then return end
    if show and pp.ShowBorder then pp.ShowBorder(frame)
    elseif not show and pp.HideBorder then pp.HideBorder(frame) end
end

ApplyHost = function(frame)
    pending[frame] = nil
    local engine = ns.GetNativeWindowEngine and ns.GetNativeWindowEngine()
    local nativeBorder = engine and type(engine.AtlasBorder) == "function"
    local nativeHost = nativeBorder and ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
    if not (Enabled() and (nativeBorder or ns.HasConfiguredBorder(BAGS))) then
        if hosts[frame] then hosts[frame]:Hide() end
        if nativeHost and nativeHost.Hide then nativeHost:Hide() end
        SetStockBorderShown(frame, true)
        return
    end
    if not ns.ValidFrame(frame) or not (frame.IsVisible and frame:IsVisible()) then return end
    if InCombatLockdown and InCombatLockdown() then
        pending[frame] = true
        if ns.AfterCombat then ns.AfterCombat(FlushPending) end
        return
    end

    SetStockBorderShown(frame, false)
    local manual = ns.ResolvedBorderMode and ns.ResolvedBorderMode(BAGS) == "manual"
    if nativeBorder and not manual then
        if hosts[frame] then hosts[frame]:Hide() end
        pcall(engine.AtlasBorder, frame)
        local borderHost = ns.NativeWindowBorder and ns.NativeWindowBorder(frame)
        if borderHost then
            ns.OwnFrames[borderHost] = true
            if borderHost.Show then borderHost:Show() end
        end
        return
    end

    if nativeHost and nativeHost.Hide then nativeHost:Hide() end
    local host = hosts[frame]
    if not host then
        host = CreateFrame("Frame", nil, frame)
        host:EnableMouse(false)
        host:SetAllPoints(frame)
        ns.OwnFrames[host] = true
        hosts[frame] = host
    end
    local level = math.min(ns.HighestFrameLevel(frame, CHILD_DEPTH) + 1, LEVEL_CAP)
    host:SetFrameLevel(level)
    host:Show()
    ns.ApplyConfiguredBorder(host, BAGS)
end

local function FlushBags()
    if not (Enabled() and ns.AddOnLoaded(BAGS)) then return end
    if not styleSubscribed then
        styleSubscribed = true
        ns.OnBorderStyleChanged(function()
            for frame in pairs(hosts) do ApplyHost(frame) end
        end)
    end
    for _, name in ipairs(BAG_FRAMES) do
        local frame = _G[name]
        if ns.ValidFrame(frame) then
            if not watched[frame] then
                watched[frame] = true
                frame:HookScript("OnShow", ApplyHost)
            end
            ApplyHost(frame)
        end
    end
end

ns.OnEvent("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.After then C_Timer.After(0, FlushBags) else FlushBags() end
end)

ns.OnEvent("ADDON_LOADED", function(_, name)
    if name == BAGS then FlushBags() end
end)

if ns.OnBorderStyleChanged then
    ns.OnBorderStyleChanged(FlushPending)
end
