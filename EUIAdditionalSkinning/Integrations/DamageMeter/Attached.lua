local _, ns = ...
-- Hide Attached Elements: another addon's frames anchored to a damage meter hide with it, directly
-- or through other frames anchored to them. Two switches, both off by default: EllesmereUI's damage
-- meter windows (attachedEUI) and the card (attachedCard).
--   * Once per meter, at login (or when its switch is turned on), one scan of the UI's frames
--     (ns.EachFrame) finds what is anchored to the meter (or to anything inside it), what
--     EllesmereUI's Unlock Mode anchored to it (Anchor To, ns.EUI.UnlockAnchoredFrames), and what
--     is anchored to those. The list is kept: when the meter hides, the shown ones on it (and what
--     Unlock Mode links to it now) are hidden at once, and shown again when it shows. No later scan
--     (a scan of every frame was a visible hitch), so frames anchored after login are not found
--     until /eas attached or a /reload.
--   * While the meter is hidden, one its addon shows again is hidden again (an OnShow post-hook).
--   * Left alone: secure frames themselves (explicitly protected), forbidden frames, our own frames
--     (ns.OwnFrames), and the meter's own children (they hide with it). A frame protected only
--     through a secure child (EllesmereUI's data bars with their Hearth button) is hidden and given
--     back out of combat only; in combat it waits, and combat's end catches up.
-- The player asks for these frames to be hidden: the one case where other addons' frames are
-- hidden instead of faded. Every read of another addon's frame goes through ns.SafeRead.
-- Both switches off: no hooks and no scans.

local K = ns.Meter.Kit
local A = {}
ns.Meter.Attached = A

local Read = ns.SafeRead
local MAX_DEPTH = 40 -- levels of a meter's own tree walked to find what is inside it

local unlockHooked = false -- the Unlock Mode registration post-hook (ns.EUI.AfterUnlockRegistered)
local Resync -- below

local watched = setmetatable({}, {__mode = "k"})  -- meter -> its switch key
local hiddenBy = setmetatable({}, {__mode = "k"}) -- frame we hid -> the meter it is attached to
local hooked = setmetatable({}, {__mode = "k"})   -- frames with our OnShow post-hook

local function On(meter)
    local key = watched[meter]
    return key ~= nil and ns.IsEnabled() and K.Get(key) == true
end

local function Shown(frame)
    local ok, shown = Read(frame, "IsShown")
    return ok and shown == true
end

-- Why a frame is left alone, or nil: ours, forbidden or unreadable, protected itself (a secure
-- button), or in combat protected only through a secure child (out of combat it may be hidden).
local function Refusal(frame)
    if ns.OwnFrames[frame] then return "ours" end
    local ok, forbidden = Read(frame, "IsForbidden")
    if not ok or forbidden then return "forbidden or unreadable" end
    local okProtected, protected, explicit = Read(frame, "IsProtected")
    if not okProtected or explicit then return "protected" end
    if protected and InCombatLockdown() then return "protected in combat" end
end

-- True when a frame may be hidden or shown now. One that combat holds marks the catch-up for
-- combat's end (held), so a fight that held nothing ends with no work at all.
local held = false
local function Allowed(frame)
    local why = Refusal(frame)
    if why == "protected in combat" then held = true end
    return why == nil
end

-- Everything inside a meter, marked with it: its child frames and regions, all the way down. One
-- walk of the meter's own (small) tree, so the scan below asks nothing of the other frames' parents.
local function MarkInside(object, meter, inside, depth)
    inside[object] = meter
    if depth >= MAX_DEPTH then return end
    local regions = {Read(object, "GetRegions")}
    if regions[1] then for i = 2, #regions do inside[regions[i]] = meter end end
    local children = {Read(object, "GetChildren")}
    if children[1] then for i = 2, #children do MarkInside(children[i], meter, inside, depth + 1) end end
end

-- One scan for every meter given: each one's attached frames (anchored to it or into it, linked to
-- it in Unlock Mode, then anchored to those), as meter -> list.
local function Scan(meters)
    local inside, below, owner, queue, found = {}, {}, {}, {}, {}
    for _, meter in ipairs(meters) do
        MarkInside(meter, meter, inside, 0)
        found[meter] = {}
    end
    local function Seed(frame, meter)
        if owner[frame] or inside[frame] then return end
        owner[frame] = meter
        queue[#queue + 1] = frame
    end
    ns.EachFrame(function(frame)
        if inside[frame] then return end
        local ok, count = Read(frame, "GetNumPoints")
        if not ok or type(count) ~= "number" then return end
        for i = 1, count do
            local okPoint, _, relative = Read(frame, "GetPoint", i)
            if okPoint and relative and relative ~= frame then
                local meter = inside[relative]
                if meter then
                    Seed(frame, meter)
                else
                    local list = below[relative]
                    if not list then list = {}; below[relative] = list end
                    list[#list + 1] = frame
                end
            end
        end
    end)
    -- Linked in EllesmereUI's Unlock Mode (Anchor To): placed against UIParent, so no anchor shows it.
    for _, meter in ipairs(meters) do
        for _, frame in ipairs(ns.EUI.UnlockAnchoredFrames(meter)) do Seed(frame, meter) end
    end
    local i = 1
    while queue[i] do
        local frame = queue[i]
        local meter = owner[frame]
        local list = found[meter]
        list[#list + 1] = frame
        for _, other in ipairs(below[frame] or {}) do Seed(other, meter) end
        i = i + 1
    end
    return found
end

-- Each meter's attached frames, found by one scan when it is first watched after login (or its
-- switch is turned on) and kept: hiding and showing a meter never scans. /eas attached scans again.
local lists = setmetatable({}, {__mode = "k"})
local worldReady = false -- the first PLAYER_ENTERING_WORLD: other addons' frames exist by then
-- /eas perf (Debug Mode) times each scan; off, it costs one check.
A.PERF = "Attached Elements: scan"
local function Snapshot(meters)
    if #meters == 0 then return end
    local started = ns.profiling and debugprofilestop()
    local found = Scan(meters)
    if started then ns.RecordPass(A.PERF, debugprofilestop() - started) end
    for _, meter in ipairs(meters) do lists[meter] = found[meter] end
end

-- The kept list, plus what Unlock Mode links to the meter now (read live: no scan).
local function Members(meter)
    local members, seen = {}, {}
    for _, frame in ipairs(lists[meter] or {}) do members[#members + 1] = frame; seen[frame] = true end
    for _, frame in ipairs(ns.EUI.UnlockAnchoredFrames(meter)) do
        if not seen[frame] then members[#members + 1] = frame; seen[frame] = true end
    end
    return members
end

-- An attached frame its addon shows while the meter is still hidden goes away again.
local function Rehide(frame)
    local meter = hiddenBy[frame]
    if meter and On(meter) and not Shown(meter) and Allowed(frame) then pcall(frame.Hide, frame) end
end

local function HideWith(meter)
    if not On(meter) then return end
    for _, frame in ipairs(Members(meter)) do
        if not hiddenBy[frame] and Shown(frame) and Allowed(frame) then
            hiddenBy[frame] = meter
            if not hooked[frame] and pcall(frame.HookScript, frame, "OnShow", Rehide) then hooked[frame] = true end
            pcall(frame.Hide, frame)
        end
    end
end

-- Gives a frame back. One that combat locks stays listed and is given back when combat ends.
local function GiveBack(frame)
    local why = Refusal(frame)
    if why == "protected in combat" then held = true; return end
    hiddenBy[frame] = nil
    if not why then pcall(frame.Show, frame) end
end

local function ShowWith(meter)
    for frame, owner in pairs(hiddenBy) do
        if owner == meter then GiveBack(frame) end
    end
end

local function Watch(meter, key)
    if not meter or watched[meter] then return end
    watched[meter] = key
    meter:HookScript("OnHide", function() HideWith(meter) end)
    meter:HookScript("OnShow", function() ShowWith(meter) end)
end

-- After a setting change or the card's build, when the world loads, when EllesmereUI registers
-- Unlock Mode elements (its windows are made after login) and when combat held a frame:
-- watches the meters whose switch is on, scans (once, together) those with no list yet, hides what
-- is attached to a hidden meter and gives back what a switch now off, or a meter now shown, had hidden.
function A.Sync(card)
    -- EllesmereUI's windows are made after login, a frame apart: watch them once they register.
    if not unlockHooked and (K.Get("attachedCard") or K.Get("attachedEUI")) then
        unlockHooked = ns.EUI.AfterUnlockRegistered(function() Resync() end)
    end
    if K.Get("attachedCard") and card then Watch(card, "attachedCard") end
    if K.Get("attachedEUI") then
        for i = 1, ns.EUI.DAMAGE_METER_WINDOWS do
            local window = ns.EUI.DamageMeterWindow(i)
            if not window then break end
            Watch(window, "attachedEUI")
        end
    end
    for frame, meter in pairs(hiddenBy) do
        if not On(meter) or Shown(meter) then GiveBack(frame) end
    end
    if worldReady then
        local missing = {}
        for meter in pairs(watched) do
            if not lists[meter] and On(meter) then missing[#missing + 1] = meter end
        end
        Snapshot(missing)
    end
    for meter in pairs(watched) do
        if not Shown(meter) then HideWith(meter) end
    end
end

-- /eas attached (Debug Mode): scans every watched meter again (new lists), hides what it finds
-- while that meter is hidden, and reports each frame found and what was done with it.
local function NameOf(frame)
    local ok, name = Read(frame, "GetName")
    if ok and type(name) == "string" then return name end
    local okType, kind = Read(frame, "GetObjectType")
    return "unnamed " .. (okType and tostring(kind) or "frame")
end

local function Why(frame)
    if hiddenBy[frame] then return "hidden by us" end
    local why = Refusal(frame)
    if why then return why .. ", left" end
    return Shown(frame) and "shown" or "hidden"
end

ns.SlashCommands = ns.SlashCommands or {}
ns.SlashCommands.attached = function(_, Print)
    if not ns.DebugMode() then
        return Print("Debug Mode is off: turn on Enable Debug Mode on the Skins page (/eas options).")
    end
    A.Sync(A.card)
    if next(watched) == nil then return Print("Attached: no meter watched (both Attached Elements switches are off, or no meter yet).") end
    local meters = {}
    for meter in pairs(watched) do meters[#meters + 1] = meter end
    Snapshot(meters)
    A.Sync(A.card)
    for meter, key in pairs(watched) do
        local _, own, linked = ns.EUI.UnlockAnchoredFrames(meter)
        local found = Members(meter)
        Print(string.format("Attached: %s (%s %s, %s); Unlock Mode keys: %s; linked: %s; %d attached",
            NameOf(meter), key, K.Get(key) and "on" or "off", Shown(meter) and "shown" or "hidden",
            #own > 0 and table.concat(own, ", ") or "none", #linked > 0 and table.concat(linked, ", ") or "none", #found))
        for i, frame in ipairs(found) do Print(string.format("  %d. %s: %s", i, NameOf(frame), Why(frame))) end
    end
end

function Resync()
    if K.Get("attachedEUI") or K.Get("attachedCard") then A.Sync(A.card) end
end
-- The first world load is the one scan: meters watched by then are scanned now, later windows when
-- they register. Later loading screens scan nothing.
ns.OnEvent("PLAYER_ENTERING_WORLD", function()
    worldReady = true
    Resync()
end)
-- Frames protected through a secure child can only be hidden or shown out of combat: when combat
-- held one, its end catches up (one A.Sync from the kept lists, never a scan). Otherwise nothing runs.
ns.OnEvent("PLAYER_REGEN_ENABLED", function()
    if not held then return end
    held = false
    Resync()
end)
