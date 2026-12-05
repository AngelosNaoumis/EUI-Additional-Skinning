local _, ns = ...
-- Threat beside the damage meter card (over it by default; Position), for when EllesmereUI's damage meters are hidden (their
-- threat meter hides with them). One bar per group member on your target's threat list, highest
-- first, your own marked. The tab under the card takes it out or in, and it stays as it was left.
-- Show on Combat: it comes out in every fight whatever its state (the tab can still put it away
-- for that fight), and goes back to its state from before the fight when the fight ends. Against bosses the numbers can be secret: they go straight into the bars and
-- SetFormattedText, and the rows keep the group's order. Not in use: nothing listens.
-- Ported from the author's own AUI meter threat.

local K = ns.Meter.Kit
local T = {}
ns.Meter.Threat = T

T.PAD = 8
T.NAME = "EUIAdditionalSkinningThreat" -- its global name
T.HEAD_H = 16      -- the heading: THREAT and the mob's name
T.ROW_H = 16
T.ROW_GAP = 2
T.ROWS = 5         -- players listed
T.GAP = 4          -- between the card and it
T.MINE_ALPHA = 0.18 -- the wash under your own row

local frame, card
local active = false -- the card wants it (EllesmereUI's meters hidden, the option on)
local manual = false -- the tab's choice; kept across fights (the state a fight returns to)
local fightChoice    -- the tab's choice during a fight with Show on Combat (nil: shown); ends with it
local inFight = false
local events         -- its own event frame (unit events are filtered by the client)

local Secret = ns.IsSecret

-- The group -----------------------------------------------------------------------------------

local RAID, PARTY = {}, {}
for i = 1, 40 do RAID[i] = "raid" .. i end
for i = 1, 4 do PARTY[i] = "party" .. i end
local units = {}

-- You, your pet, then the party or the raid (you not twice).
local function GroupUnits()
    for i = #units, 1, -1 do units[i] = nil end
    units[1], units[2] = "player", "pet"
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() or 0 do
            local u = RAID[i]
            if u and UnitExists(u) and not UnitIsUnit(u, "player") then units[#units + 1] = u end
        end
    elseif IsInGroup() then
        for i = 1, 4 do if UnitExists(PARTY[i]) then units[#units + 1] = PARTY[i] end end
    end
    return units
end

local list, pool = {}, {}
local function Higher(a, b) return a.scaled > b.scaled end

-- The rows and whether their numbers are secret, or nil without a mob.
local function Collect()
    for i = #list, 1, -1 do list[i] = nil end
    if not UnitExists("target") then return nil end
    local foe = UnitCanAttack("player", "target")
    if not Secret(foe) and foe ~= true then return nil end
    local hidden = false
    for _, u in ipairs(GroupUnits()) do
        local ok, tanking, status, scaled = pcall(UnitDetailedThreatSituation, u, "target")
        if ok and status ~= nil then
            if Secret(status) or Secret(scaled) or Secret(tanking) then hidden = true end
            local n = #list + 1
            local e = pool[n] or {}
            pool[n] = e
            e.unit, e.scaled = u, scaled
            list[n] = e
        end
    end
    if not hidden then
        for _, e in ipairs(list) do if type(e.scaled) ~= "number" then e.scaled = 0 end end
        table.sort(list, Higher)
    end
    for i = #list, T.ROWS + 1, -1 do list[i] = nil end
    return list, hidden
end

-- Building ------------------------------------------------------------------------------------

local rows = {}
local function Row(i)
    local r = rows[i]
    if r then return r end
    r = K.Bar(frame, T.ROW_H)
    r:SetMinMaxValues(0, 100)
    r:SetPoint("TOPLEFT", frame, "TOPLEFT", T.PAD, -(T.PAD + T.HEAD_H + (i - 1) * (T.ROW_H + T.ROW_GAP)))
    r:SetPoint("RIGHT", frame, "RIGHT", -T.PAD, 0)
    r.mine = r:CreateTexture(nil, "BORDER")
    r.mine:SetAllPoints()
    r.name = K.Text(r, "small", "LEFT")
    r.name:SetPoint("LEFT", 4, 0)
    r.pct = K.Text(r, "small", "RIGHT")
    r.pct:SetPoint("RIGHT", -4, 0)
    r.name:SetPoint("RIGHT", r.pct, "LEFT", -6, 0)
    r.name:SetWordWrap(false)
    rows[i] = r
    return r
end

local function Build()
    frame = CreateFrame("Frame", T.NAME, UIParent) -- named for /eas dump and probe
    frame:SetClampedToScreen(true)
    frame.head = K.Text(frame, "tiny", "LEFT", "label")
    frame.head:SetPoint("TOPLEFT", T.PAD, -T.PAD)
    frame.head:SetText("THREAT")
    frame.mob = K.Text(frame, "small", "RIGHT", "bad")
    frame.mob:SetPoint("TOPRIGHT", -T.PAD, -T.PAD + 2)
    frame.mob:SetPoint("LEFT", frame.head, "RIGHT", 8, 0)
    frame.mob:SetWordWrap(false)
    frame.empty = K.Text(frame, "small", "LEFT", "label")
    frame.empty:SetPoint("TOPLEFT", T.PAD, -(T.PAD + T.HEAD_H))
    frame:Hide()
    K.Panel(frame)
    T.frame = frame
end

-- Drawing -------------------------------------------------------------------------------------

local function UnitColor(u)
    local _, class = UnitClass(u == "pet" and "player" or u) -- a pet wears its owner's colour
    if type(class) == "string" and not Secret(class) then return K.ClassColor(class) end
    return K.Tone("value")
end

local function DrawRows()
    local got, hidden = Collect()
    if UnitExists("target") then frame.mob:SetText((UnitName("target"))) else frame.mob:SetText("") end
    local n = got and #got or 0
    frame.empty:SetShown(n == 0)
    if n == 0 then frame.empty:SetText(got and "No threat yet." or "No target.") end
    K.ReadLook()
    local ar, ag, ab = K.Accent()
    for i = 1, n do
        local e, r = got[i], Row(i)
        if e.scaled == nil then r:SetValue(0) else r:SetValue(e.scaled) end
        K.Paint(r, UnitColor(e.unit))
        r.name:SetText((UnitName(e.unit)))
        if e.scaled == nil then r.pct:SetText("")
        elseif hidden then r.pct:SetFormattedText("%.0f%%", e.scaled)
        else r.pct:SetText(math.floor(e.scaled + 0.5) .. "%") end
        r.mine:SetColorTexture(ar, ag, ab, e.unit == "player" and T.MINE_ALPHA or 0)
        r:Show()
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    local h = T.PAD * 2 + T.HEAD_H + math.max(1, n) * (T.ROW_H + T.ROW_GAP) - T.ROW_GAP
    if frame.h ~= h then
        frame.h = h
        frame:SetHeight(h)
    end
end
-- /eas perf (Debug Mode) times each draw; off, it costs one check.
T.PERF = "Threat meter: draw"
local function Draw()
    if not (frame and frame:IsShown()) then return end
    local started = ns.profiling and debugprofilestop()
    DrawRows()
    if started then ns.RecordPass(T.PERF, debugprofilestop() - started) end
end
T.Draw = Draw

-- Listening -----------------------------------------------------------------------------------

-- Show on Combat during a fight.
local function CombatOpen() return inFight and K.Get("threatCombat") end

-- Out in a fight with Show on Combat (unless the tab put it away for that fight); else the tab's choice.
local function Wanted()
    if not active then return false end
    if CombatOpen() then
        if fightChoice ~= nil then return fightChoice end
        return true
    end
    return manual
end

-- Where it sits against the card (Position): under or over it at its width, or beside it at its
-- width with its top edge on the card's top (Top) or its bottom edge on the card's bottom (Bottom).
T.POSITIONS = {"bottom", "top", "leftTop", "rightTop", "leftBottom", "rightBottom"}
local SIDES = {
    leftTop = {"TOPRIGHT", "TOPLEFT", -1}, leftBottom = {"BOTTOMRIGHT", "BOTTOMLEFT", -1},
    rightTop = {"TOPLEFT", "TOPRIGHT", 1}, rightBottom = {"BOTTOMLEFT", "BOTTOMRIGHT", 1},
}

-- The position in use (the default, Top, for an unknown value).
function T.Position()
    local pos = K.Get("threatPos")
    if pos == "top" or pos == "bottom" or SIDES[pos] then return pos end
    return K.DEFAULTS.threatPos
end

-- Hangs it on the card (only when the card, the position or the width changed).
local function Anchor()
    local pos, width = T.Position(), K.Width()
    if frame.card == card and frame.pos == pos and frame.width == width then return end
    frame.card, frame.pos, frame.width = card, pos, width
    frame:ClearAllPoints()
    local side = SIDES[pos]
    if side then
        frame:SetWidth(width)
        frame:SetPoint(side[1], card, side[2], side[3] * T.GAP, 0)
    elseif pos == "top" then
        frame:SetPoint("BOTTOMLEFT", card, "TOPLEFT", 0, T.GAP)
        frame:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", 0, T.GAP)
    else
        frame:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -T.GAP)
        frame:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -T.GAP)
    end
end

local Sync -- below
local function OnEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        inFight, fightChoice = event == "PLAYER_REGEN_DISABLED", nil
        return Sync()
    end
    if event == "GROUP_ROSTER_UPDATE" or event == "UNIT_PET" then return Sync() end
    Draw()
end

local function Listen(out)
    if not events then
        if not active then return end
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", OnEvent)
    end
    events:UnregisterAllEvents()
    if not active then return end
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterUnitEvent("UNIT_PET", "player")
    if out then
        events:RegisterEvent("PLAYER_TARGET_CHANGED")
        events:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
        events:RegisterUnitEvent("UNIT_THREAT_LIST_UPDATE", "target")
    end
end

-- Seen in game: after the meter has been hidden once, its panel fill could lose its anchors and its
-- border could go (cause not found), leaving rows with no background. Each time the meter comes
-- out, the fill is anchored again and the border drawn again.
local function Restore()
    frame.fill:ClearAllPoints()
    frame.fill:SetAllPoints()
    local style = ns.GetConfiguredBorderStyle and ns.GetConfiguredBorderStyle("hud", "hud")
    if style and ns.DrawConfiguredBorder then ns.DrawConfiguredBorder(frame, style) end
end

function Sync()
    local out = Wanted()
    if out and not frame then Build() end
    if frame then
        if out and card then Anchor() end
        if frame:IsShown() ~= (out and true or false) then
            frame:SetShown(out)
            if out then Restore() end
        end
    end
    Listen(out)
    Draw()
    if T.OnChanged then T.OnChanged() end
end

-- The card says whether threat is in use now (and hangs it under itself).
function T.Use(on, under)
    card = under
    on = on and true or false
    if on ~= active then manual, fightChoice = false, nil end
    active = on
    inFight = InCombatLockdown() or UnitAffectingCombat("player") == true
    Sync()
end

-- The tab: out or in by hand; during a fight with Show on Combat, for that fight only.
function T.Toggle()
    if CombatOpen() then fightChoice = not Wanted() else manual = not Wanted() end
    Sync()
end

function T.Shown() return frame ~= nil and frame:IsShown() end
function T.Active() return active end

-- Looks changed (Default HUD Border, EllesmereUI's meter fill).
function T.Restyle()
    if frame then K.Panel(frame); Draw() end
end
