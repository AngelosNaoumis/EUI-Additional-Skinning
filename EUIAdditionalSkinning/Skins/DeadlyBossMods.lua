local ADDON, ns = ...
-- Timer bars, and the session the windows run on. Notes: docs/skins/DeadlyBossMods.md.
local ID = "DeadlyBossMods"
local NATIVE_EDGES = {"Top", "Bottom", "Left", "Right"}
local MAX_LEVEL = 9000
local BORDER_LIFT = 2

local function Ready()
    local timers = _G.DBT
    return timers and type(timers.CreateBar) == "function" and type(timers.GetBar) == "function"
end

local function Read(frame, key)
    local method = frame and frame[key]
    if type(method) ~= "function" then return end
    local ok, value = pcall(method, frame)
    if ok and ns.IsPlain(value) then return value end
end

local function AddLayer(parent, offset)
    return ns.CreateLayerHost(parent, offset ~= nil and offset or BORDER_LIFT, MAX_LEVEL)
end

local function Higher(level, region)
    local regionLevel = Read(region, "GetFrameLevel")
    if type(regionLevel) == "number" and regionLevel > level then return regionLevel end
    return level
end

-- No temporary table: this runs on every DBM ApplyStyle (benchmarks/dbm.lua).
local function ContentLevel(frame, bar, left, right)
    return Higher(Higher(Higher(Read(frame, "GetFrameLevel") or 1, bar), left), right)
end

local function PlaceHull(data, left, right, vertical)
    if data.left == left and data.right == right and data.vertical == vertical then return end
    local frame = data.hull
    frame:ClearAllPoints()
    frame:SetPoint("LEFT", left, "LEFT")
    frame:SetPoint("RIGHT", right, "RIGHT")
    frame:SetPoint("TOP", vertical, "TOP")
    frame:SetPoint("BOTTOM", vertical, "BOTTOM")
    data.left, data.right, data.vertical = left, right, vertical
end

local function PlaceSeam(data, side, icon, seamLevel)
    local seam = data[side]
    if not icon then
        if seam and seam.frame:IsShown() then seam.frame:Hide() end
        return
    end
    if not seam then
        local frame = AddLayer(data.hull, 0)
        seam = {frame = frame}
        data[side] = seam
        ns.ApplyConfiguredDividerV(frame, side == "rightSeam", ID, "hud")
    end
    if ns.PlaceBelowBorder then
        ns.PlaceBelowBorder(seam.frame, data.hull, seamLevel)
    elseif seamLevel and seam.frame.SetFrameLevel then
        seam.frame:SetFrameStrata(data.hull:GetFrameStrata())
        seam.frame:SetFrameLevel(math.min(seamLevel, math.max(1, (data.hull:GetFrameLevel() or 2) - 1)))
    end
    if seam.icon ~= icon then
        seam.frame:SetAllPoints(icon)
        seam.icon = icon
    end
    if not seam.frame:IsShown() then seam.frame:Show() end
end

-- Installs the hooks once and returns the full pass (every existing timer).
local function Attach(C)
    local H, timers = C.H, _G.DBT
    local Windows, Boxes, RedrawBoxes = ns.DBMWindows(C)
    local frames = setmetatable({}, {__mode = "k"})
    local observed = setmetatable({}, {__mode = "k"})
    -- Bumped when the border style changes, so each hull is drawn again once (not on every ApplyStyle).
    local styleGeneration = 0

    local function VisibleIcon(frame)
        if H.Allowed(frame) and Read(frame, "IsShown") then return frame end
    end

    local function Paint(timer)
        if type(timer) ~= "table" or timer.isSecret or not H.Allowed(timer.frame) then return end
        local state = frames[timer]
        if not ns.SkinFeature(ID, "bars") then
            if state then state.hull:Hide() end
            return
        end
        local frame = timer.frame
        local name = Read(frame, "GetName")
        if type(name) ~= "string" then return end
        local bar = _G[name .. "Bar"]
        if not H.Allowed(bar) then return end

        local left = VisibleIcon(_G[name .. "BarIcon1"])
        local right = VisibleIcon(_G[name .. "BarIcon2"])
        local tallest = bar
        local height = Read(bar, "GetHeight") or 0
        local leftHeight, rightHeight = Read(left, "GetHeight") or 0, Read(right, "GetHeight") or 0
        if leftHeight > height then tallest, height = left, leftHeight end
        if rightHeight > height then tallest = right end

        local contentLevel = ContentLevel(frame, bar, left, right)
        local seamLevel = math.min(contentLevel + 1, MAX_LEVEL - 2)
        if not state then
            state = {hull = AddLayer(frame)}
            frames[timer] = state
        end
        state.hull:SetFrameLevel(math.max(state.hull:GetFrameLevel() or 1, math.min(seamLevel + 1, MAX_LEVEL)))
        PlaceHull(state, left or bar, right or bar, tallest)
        if state.drawn ~= styleGeneration then
            state.drawn = ns.ApplyConfiguredBorder(state.hull, ID, "hud") and styleGeneration or false
        end
        if not state.drawn then
            state.hull:Hide()
            PlaceSeam(state, "leftSeam", nil, seamLevel)
            PlaceSeam(state, "rightSeam", nil, seamLevel)
            return
        end
        state.hull:Show()
        local seams = ns.SkinFeature(ID, "icons")
        PlaceSeam(state, "leftSeam", seams and left, seamLevel)
        PlaceSeam(state, "rightSeam", seams and right, seamLevel)
        for _, suffix in ipairs(NATIVE_EDGES) do H.Fade(_G[name .. "BarBorder" .. suffix]) end
    end

    local function Watch(timer)
        if type(timer) ~= "table" then return end
        if not observed[timer] then
            observed[timer] = true
            local meta = getmetatable(timer)
            local methods = type(meta) == "table" and meta.__index
            if type(methods) == "table" and type(methods.ApplyStyle) == "function" then
                H.Hook(methods, "ApplyStyle", Paint)
            else
                H.Hook(timer, "ApplyStyle", function() Paint(timer) end)
            end
        end
        Paint(timer)
    end

    H.Hook(timers, "CreateBar", function(_, _, id)
        if ns.IsPlain(id) then Watch(timers:GetBar(id)) end
    end)
    if ns.OnBorderStyleChanged then
        ns.OnBorderStyleChanged(function(targetId, _, kind)
            if not ns.IsEnabled(C.module) then return end
            if (targetId and targetId ~= ID) or (kind and kind ~= "hud") then return end
            styleGeneration = styleGeneration + 1
            RedrawBoxes()
            C.refresh()
        end)
    end

    return function()
        Windows()
        Boxes()
        if not timers.GetBarIterator then return end
        local iterator, state, first = timers:GetBarIterator()
        if iterator then
            for timer in iterator, state, first do Watch(timer) end
        end
    end
end

-- DBM's timer bars are not protected and appear in combat, so passes run in combat too; the
-- windows wait for combat to end (Integrations/DeadlyBossMods/Windows.lua).
local function DefineSkin()
    local sweep
    ns.SkinModule(ID, {
        label = "Deadly Boss Mods",
        available = Ready,
        runInCombat = true,
        style = ns.TrackDecorations,
        events = {"ADDON_LOADED"},
        event = ns.DBMWindowsEvent,
        install = function(C) sweep = Attach(C) end,
        refresh = function() if sweep then sweep() end end,
    })
end

ns.DefineSkin(ID, DefineSkin)
