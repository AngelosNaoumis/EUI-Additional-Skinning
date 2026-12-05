local _, ns = ...
-- When the damage meter card shows, what it listens to, and EllesmereUI's damage meters.
--   * Show Solo: the card shows while you play solo; Show Everywhere: always. In a Fight (When It
--     Shows) adds: only in a fight and a few seconds after it (the wait is the fade's own start
--     delay, not a timer).
--   * Hide EllesmereUI Damage Meters: where the card shows, EllesmereUI's damage meter windows are
--     hidden with their own hide-all toggle (the one their hotkey flips; runtime only, never
--     saved). The card switched off gives them back.
--   * With them hidden, a small tab on the threat meter's outer edge (by its Position) takes threat
--     (Threat.lua) out or in.
--   * Moved in EllesmereUI's Unlock Mode. Anchor Point pins one corner, and the card grows away from it.
-- Off: no frames, no events. Shown, it redraws on the game's damage meter events, a burst
-- coalesced into one redraw (a one-shot timer, never a repeating one).

local K, D, C, T, Att = ns.Meter.Kit, ns.Meter.Data, ns.Meter.Card, ns.Meter.Threat, ns.Meter.Attached
local R = {}
ns.Meter.Runtime = R

R.REDRAW_DELAY = 0.5 -- in a fight: a burst of meter events waits this long for one redraw
R.SETTLE = 1         -- after a fight: seconds before its numbers are read for the record
R.TAB_W, R.TAB_H = 30, 10 -- the threat tab under the card
R.TAB_IDLE = 0.5     -- its alpha while the mouse is away
R.TAB_GAP = 1        -- the tab overlaps the frame above it by this much
R.GLYPH = {2, 4, 2}  -- the tab's little meter mark: bar width, height, gap
-- Where the tab sits on the threat meter (or on the card while threat is put away), by the threat
-- Position: its point, the frame's point, and which way it overlaps the frame by R.TAB_GAP. On the
-- sides it stands upright.
R.TAB_PLACES = {
    bottom = {"TOP", "BOTTOM", 0, 1}, top = {"BOTTOM", "TOP", 0, -1},
    leftTop = {"TOPRIGHT", "TOPLEFT", 1, 0}, leftBottom = {"BOTTOMRIGHT", "BOTTOMLEFT", 1, 0},
    rightTop = {"TOPLEFT", "TOPRIGHT", -1, 0}, rightBottom = {"BOTTOMLEFT", "BOTTOMRIGHT", -1, 0},
}
R.HOME = {"RIGHT", "RIGHT", -40, -100} -- the card's spot before it is moved
R.UNLOCK_KEY = "EUIAdditionalSkinning_MeterCard"

local frame, tab, events
local state = D.state
local lingering = false -- In a Fight: still shown for a while after the fight
local hidingEUI = false -- EllesmereUI's meters are hidden by us (and come back when we stop)
local registered = false
local widthHooked = false -- Match EllesmereUI Meter Width follows window 1's resizes

-- The master switch and the card's own.
function R.On()
    return ns.IsEnabled() and K.Get("on") == true
end

-- The card belongs on screen now: on, and solo for Show Solo.
local function Wanted()
    return R.On() and (K.Get("mode") == "everywhere" or not IsInGroup())
end
R.Wanted = Wanted

-- EllesmereUI's meters hidden where the card shows (Hide EllesmereUI Damage Meters).
local function SyncEUI()
    if Wanted() and K.Get("hideEUI") then
        if ns.EUI.SetDamageMetersHidden(true) then hidingEUI = true end
    elseif hidingEUI then
        ns.EUI.SetDamageMetersHidden(false)
        hidingEUI = false
    end
end

-- The threat tab ------------------------------------------------------------------------------

local function ThreatTab()
    return frame ~= nil and frame:IsShown() and T.Active()
end

local function BuildTab()
    tab = CreateFrame("Button", nil, UIParent)
    tab:SetSize(R.TAB_W, R.TAB_H)
    tab:SetFrameStrata(frame:GetFrameStrata())
    tab:SetFrameLevel(frame:GetFrameLevel() + 5)
    K.Panel(tab)
    local w, h, gap = R.GLYPH[1], R.GLYPH[2], R.GLYPH[3]
    tab.glyph = {}
    for i = 1, 3 do -- a tiny meter mark: three bars, shortest first
        local t = tab:CreateTexture(nil, "OVERLAY")
        t:SetSize(w, h - 3 + i)
        t:SetPoint("BOTTOM", tab, "CENTER", (i - 2) * (w + gap), -h / 2)
        tab.glyph[i] = t
    end
    tab:SetAlpha(R.TAB_IDLE)
    tab:SetScript("OnClick", function() T.Toggle() end)
    tab:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Threat")
        GameTooltip:AddLine("Click: show or hide it.", 1, 1, 1, true)
        if K.Get("threatCombat") then
            GameTooltip:AddLine("It opens in every fight and goes back as it was after.", ns.Palette.Grey("tooltipHint"))
        else
            GameTooltip:AddLine("Only this button shows or hides it (Show on Combat is off).", ns.Palette.Grey("tooltipHint"))
        end
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function(self)
        self:SetAlpha(R.TAB_IDLE)
        GameTooltip:Hide()
    end)
end

-- Puts the tab on the threat meter's outer edge, by its Position (on the card while it is away).
local function PlaceTab()
    if not ThreatTab() then
        if tab then tab:Hide() end
        return
    end
    if not tab then BuildTab() end
    local pos = T.Position()
    local over = T.Shown() and T.frame or frame
    if tab.over ~= over or tab.pos ~= pos then
        tab.over, tab.pos = over, pos
        local place = R.TAB_PLACES[pos]
        if place[3] ~= 0 then tab:SetSize(R.TAB_H, R.TAB_W) else tab:SetSize(R.TAB_W, R.TAB_H) end
        tab:ClearAllPoints()
        tab:SetPoint(place[1], over, place[2], place[3] * R.TAB_GAP, place[4] * R.TAB_GAP)
    end
    local r, g, b = K.Accent()
    for _, t in ipairs(tab.glyph) do t:SetColorTexture(r, g, b, 1) end
    tab:Show()
end
T.OnChanged = PlaceTab

-- Listening -----------------------------------------------------------------------------------

local queued = false
local function Flush()
    queued = false
    C.Draw()
end

-- One redraw for a burst of events.
local function Queue()
    if queued then return end
    queued = true
    C_Timer.After(state.inFight and R.REDRAW_DELAY or 0, Flush)
end

local OnEvent -- below

-- On: the fight's start and end and the group. Shown: also the meter, your target and pet, and
-- in a fight the health of you and your target.
local function Listen()
    if not events then
        if not R.On() then return end
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(_, event) OnEvent(event) end)
    end
    events:UnregisterAllEvents()
    if not R.On() then return end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    if not (frame and frame:IsShown()) then return end
    events:RegisterEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED")
    events:RegisterEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED")
    events:RegisterEvent("DAMAGE_METER_RESET")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterUnitEvent("UNIT_PET", "player")
    events:RegisterUnitEvent("UNIT_PORTRAIT_UPDATE", "pet")
    if state.inFight and K.Get("duel") then events:RegisterUnitEvent("UNIT_HEALTH", "player", "target") end
end

-- Shown while it belongs on screen and, for In a Fight, in or just after a fight.
local function Visible()
    if not frame then return end
    SyncEUI()
    local away = K.Get("show") == "auto" and not state.inFight and not lingering
    local want = Wanted() and not away
    if frame:IsShown() ~= want then frame:SetShown(want) end
    Listen()
    if want then C.Draw() end
    T.Use(want and hidingEUI and K.Get("threat"), frame)
    PlaceTab()
end
R.Visible = Visible

-- In a Fight: the fight is over; the card stays for the seconds picked, then fades.
local function Linger()
    if K.Get("show") ~= "auto" then return end
    lingering = true
    frame.fade:Stop()
    frame:SetAlpha(1)
    frame.fadeOut:SetStartDelay(math.max(0, K.Get("hideAfter")))
    frame.fade:Play()
end

-- A fight starts: back at once, whole.
local function Wake()
    lingering = false
    frame.fade:Stop()
    frame:SetAlpha(1)
end

local function Faded()
    lingering = false
    Visible()
    frame:SetAlpha(1) -- ready for the next fight
end

local function Settled()
    if frame and frame:IsShown() and not state.inFight then C.FightEnded() end
end

function OnEvent(event)
    if event == "PLAYER_REGEN_DISABLED" then
        state.inFight, state.fightStart, state.chosen = true, GetTime(), nil
        C.Relayout()
        Wake()
        return Visible()
    elseif event == "PLAYER_REGEN_ENABLED" then
        state.inFight, state.chosen = false, nil
        C.Relayout()
        Linger()
        Visible()
        C_Timer.After(R.SETTLE, Settled)
        return
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        if event == "PLAYER_ENTERING_WORLD" then
            state.inFight = InCombatLockdown() or UnitAffectingCombat("player") == true
        end
        return Visible()
    elseif event == "PLAYER_TARGET_CHANGED" then
        D.Note("target")
        if not state.inFight then return end
    elseif event == "DAMAGE_METER_RESET" then
        state.chosen = nil
    elseif event == "UNIT_PET" or event == "UNIT_PORTRAIT_UPDATE" then
        C.FacesChanged()
    end
    Queue()
end

-- Position and Unlock Mode --------------------------------------------------------------------

-- Anchor Point: the corner that stays put; the card grows away from it.
R.CORNERS = {topLeft = "TOPLEFT", topRight = "TOPRIGHT", bottomLeft = "BOTTOMLEFT", bottomRight = "BOTTOMRIGHT"}
R.CORNER_ORDER = {"placed", "topLeft", "topRight", "bottomLeft", "bottomRight"}

-- Where a point lies on a frame: 0 to 1 from left to right, and from bottom to top.
local function Across(point)
    local x = point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5
    local y = point:find("BOTTOM") and 0 or point:find("TOP") and 1 or 0.5
    return x, y
end

-- The saved spot, or the card's home before it is moved.
local function Spot()
    local pos = K.Get("pos")
    if type(pos) == "table" and type(pos.point) == "string" and K.Num(pos.x) and K.Num(pos.y) then return pos end
    return {point = R.HOME[1], relPoint = R.HOME[2], x = R.HOME[3], y = R.HOME[4]}
end

-- With a corner picked, a spot on another point is moved onto that corner (the card stays where it
-- is at its size now) and saved; then a change of size grows away from the corner.
local function OnCorner(pos)
    local corner = R.CORNERS[K.Get("anchor")]
    if not corner or pos.point == corner then return pos end
    local fromX, fromY = Across(pos.point)
    local toX, toY = Across(corner)
    local moved = {point = corner, relPoint = pos.relPoint or pos.point,
        x = pos.x + (toX - fromX) * frame:GetWidth(), y = pos.y + (toY - fromY) * frame:GetHeight()}
    K.Set("pos", moved)
    return moved
end

local function Position()
    if not frame then return end
    local pos = OnCorner(Spot())
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
end

local function RegisterUnlock()
    if registered then return end
    registered = ns.EUI.RegisterUnlockElement({
        key = R.UNLOCK_KEY, label = "Damage Meter Card", noResize = true,
        getFrame = function() return frame end,
        getSize = function() return frame:GetWidth(), frame:GetHeight() end,
        isHidden = function() return not R.On() end,
        savePos = function(_, point, relPoint, x, y)
            if point and x and y then K.Set("pos", {point = point, relPoint = relPoint or point, x = x, y = y}) end
            Position()
        end,
        loadPos = function()
            local pos = K.Get("pos")
            if type(pos) == "table" then return {point = pos.point, relPoint = pos.relPoint, x = pos.x, y = pos.y} end
        end,
        clearPos = function() K.Set("pos", nil) end,
        applyPos = Position,
    })
end

-- Applying ------------------------------------------------------------------------------------

-- Reads the settings and puts everything in place; after any change of the card's settings.
-- Match EllesmereUI Meter Width: window 1 resized (or its first size) lays the card out again.
local function FollowWidth()
    if widthHooked or not K.Get("matchEUI") then return end
    local window = ns.EUI.DamageMeterWindow(1)
    if not window then return end
    widthHooked = true
    window:HookScript("OnSizeChanged", function()
        if frame and R.On() and K.Get("matchEUI") then
            C.Relayout()
            Visible() -- redraws the card and hangs threat again at the new width
        end
    end)
end

function R.Apply()
    if not R.On() then
        if frame then frame:Hide() end
        T.Use(false)
        PlaceTab()
        SyncEUI()
        Listen()
        Att.Sync(frame)
        return
    end
    if not frame then
        frame = C.Build(Faded)
        RegisterUnlock()
    end
    state.inFight = InCombatLockdown() or UnitAffectingCombat("player") == true
    Wake()
    K.Panel(frame)
    C.FacesChanged()
    FollowWidth()
    C.Relayout()
    Position()
    Visible()
    Att.card = frame
    Att.Sync(frame)
end

-- A border or look change: the panels again.
function R.Restyle()
    if not frame then return end
    K.Panel(frame)
    if tab then K.Panel(tab) end
    T.Restyle()
    C.Relayout()
    C.Draw()
end

-- Forgets your best fight.
function R.ResetRecord()
    K.Set("record", nil)
    C.Draw()
end

ns.OnEvent("PLAYER_LOGIN", function()
    if R.On() then R.Apply() end
end)
if ns.OnBorderStyleChanged then ns.OnBorderStyleChanged(function() R.Restyle() end) end
