-- Optional borders for EllesmereUI Bags and live copied action-bar styles.
local ADDON, A = ...
local NS = A.Naowh

local BAGS = "EllesmereUIBags"

-- The action-bar module has no public change callback for an individual bar.
-- Observe its per-bar apply method once and coalesce drag/picker updates.
function NS.WatchActionBarBorder(actionBars, barKey, refresh)
    if not actionBars or type(actionBars.ApplyBordersForBar) ~= "function" then return end
    local pending = false
    local function Run()
        if not pending or InCombatLockdown() then return end
        pending = false
        refresh()
    end
    hooksecurefunc(actionBars, "ApplyBordersForBar", function(_, key)
        if key ~= barKey or pending then return end
        pending = true
        C_Timer.After(0, Run)
    end)
    A.OnEvent("PLAYER_REGEN_ENABLED", Run)
end

-- EllesmereUI Bags builds these windows separately from the Blizzard window engine.
local BAG_FRAMES = {"EUI_MainBagFrame", "EUI_ReagentBagFrame", "EUI_BankFrame"}

function NS.CreateBagBorders(rules)
    local bags = {addon = BAGS, count = 0}
    local watched, hosts, pending = {}, {}, {}

    function bags.Enabled()
        return A.IsEnabled() and A.BagBordersEnabled()
    end

    local function Try(frame)
        pending[frame] = nil
        if hosts[frame] or not (bags.Enabled() and rules.ready()) then return end
        if (frame.IsForbidden and frame:IsForbidden()) or not frame:IsVisible() then return end
        if InCombatLockdown() then pending[frame] = true; return end
        local host = CreateFrame("Frame", nil, frame)
        host:EnableMouse(false)
        host:SetAllPoints(frame)
        A.OwnFrames[host] = true
        hosts[frame] = host
        local function Level() host:SetFrameLevel(rules.frameLevel(frame)) end
        Level()
        rules.applyEdge(host, nil, true)
        frame:HookScript("OnShow", Level)
        bags.count = bags.count + 1
    end

    function bags.Flush()
        if not (bags.Enabled() and A.AddOnLoaded(BAGS)) then return end
        for _, name in ipairs(BAG_FRAMES) do
            local frame = _G[name]
            if frame and not (frame.IsForbidden and frame:IsForbidden()) then
                if not watched[frame] then
                    watched[frame] = true
                    frame:HookScript("OnShow", Try)
                end
                Try(frame)
            end
        end
    end

    A.OnEvent("PLAYER_REGEN_ENABLED", function()
        for frame in pairs(pending) do Try(frame) end
    end)
    return bags
end
