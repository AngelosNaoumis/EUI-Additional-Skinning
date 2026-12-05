local _, ns = ...
-- The damage meter card: your own side of the fight, in EllesmereUI's damage meter look.
-- Two faces:
--   * in a fight: you and your pet on one bar, your DPS big with the total beside it, you
--     against your target (health, damage taken and done) and the DPS gauge;
--   * after it: the enemy you fought (a click picks another of your fights; after each fight it
--     goes back to the last one), the same bar with your pet's share, the total, your skills,
--     "Fight over" with your DPS, and the gauge with your best fight.
-- Thin lines part the sections. Ported from the author's own AUI meter card.

local K, D = ns.Meter.Kit, ns.Meter.Data
local C = {}
ns.Meter.Card = C

C.PAD = 8
C.GAP = 4            -- between sections
C.LINE_H = 16        -- a line of words
C.SPLIT_H = 30       -- the you / pet bar
C.FACE = 24          -- your icon and your pet's portrait on it
C.BIG_H = 26         -- the big DPS line
C.DUEL_H = 102       -- you against your target
C.RULE_PAD = 3       -- extra room above and below a line between sections
C.VS = 24            -- the VS ring
C.VS_GAP = 8         -- between the middle line and each side
C.VS_INSET = 2       -- the ring's dark middle, inside its edge
C.PILL_H = 18        -- "Fight over"
C.ENEMY_H = 30       -- the enemy you fought
C.RULE_ALPHA = 0.12  -- the lines between sections
C.FIGHTS = 25        -- fights the picker lists
C.CHEVRON = 10       -- the fight picker's arrow
C.WASH_ALPHA = 0.06  -- the fight picker's line under the mouse
C.SPLIT_BACK = 0.85  -- the pet's side of the you / pet bar
C.GAUGE_H = 8
C.GAUGE_BLOCK = 40   -- the gauge with its words
C.TICKS = {0.25, 0.5, 0.75}
C.TICK_ALPHA = 0.6
C.MARK_W = 3         -- the record mark
C.SCALE = 1.35       -- the gauge's top, as a share of the record
C.FLOOR = 10         -- the gauge's top before there's a record
C.SKILL_HEAD_H = 12
C.FADE_OUT = 0.6     -- seconds the card takes to fade after a fight (In a Fight)
C.ICON_CROP = 0.08   -- spell icon border trimmed off each side
C.DEFAULT_ICON = 134400
C.CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local frame
local faces = true -- the faces need drawing again
local Whole, Clock = D.Whole, D.Clock
local Num = K.Num

function C.Frame() return frame end
function C.FacesChanged() faces = true end

local function SpellName(id) return (C_Spell and C_Spell.GetSpellName(id)) or ("#" .. id) end
local function SpellIcon(id) return (C_Spell and C_Spell.GetSpellTexture(id)) or C.DEFAULT_ICON end

-- Building ------------------------------------------------------------------------------------

local rows = {}
-- Lays a skill row out for the look's height and text size (only when they change).
local function Shape(r, look)
    if r.shapedH ~= look.rowH then
        r.shapedH = look.rowH
        r:SetHeight(look.rowH)
        r.icon:SetSize(look.rowH, look.rowH)
        r.bar:SetHeight(look.rowH)
    end
    if r.shapedText ~= look.text then
        r.shapedText = look.text
        K.TextSize(r.name, look.text)
        K.TextSize(r.amount, look.text)
    end
end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, frame)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetPoint("LEFT")
    r.icon:SetTexCoord(C.ICON_CROP, 1 - C.ICON_CROP, C.ICON_CROP, 1 - C.ICON_CROP)
    r.bar = K.Bar(r)
    r.bar:SetPoint("LEFT", r.icon, "RIGHT", 1, 0)
    r.bar:SetPoint("RIGHT")
    r.name = K.Text(r.bar, "small", "LEFT")
    r.name:SetPoint("LEFT", 5, 0)
    r.amount = K.Text(r.bar, "small", "RIGHT")
    r.amount:SetPoint("RIGHT", -5, 0)
    r.name:SetPoint("RIGHT", r.amount, "LEFT", -6, 0)
    r.name:SetWordWrap(false)
    rows[i] = r
    return r
end

-- One side of the you / pet bar: a face, a name and an amount.
local function Side(parent, justify)
    local s = {}
    s.face = parent:CreateTexture(nil, "OVERLAY")
    s.face:SetSize(C.FACE, C.FACE)
    s.name = K.Text(parent, "small", justify)
    s.amount = K.Text(parent, "tiny", justify)
    local left = justify == "LEFT"
    local edge, toward, step = left and "LEFT" or "RIGHT", left and "RIGHT" or "LEFT", left and 5 or -5
    s.face:SetPoint(edge, left and 3 or -3, 0)
    s.name:SetPoint("TOP" .. edge, s.face, "TOP" .. toward, step, 0)
    s.amount:SetPoint("BOTTOM" .. edge, s.face, "BOTTOM" .. toward, step, 0)
    return s
end

-- One side of the duel: a heading, a name, health and a damage number; the target's side reads
-- from the right.
local function Box(parent, head, damage, tone, right)
    local b = CreateFrame("Frame", nil, parent)
    local justify = right and "RIGHT" or "LEFT"
    local function Under(t, above, gap)
        t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -gap)
        t:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -gap)
    end
    b.head = K.Text(b, "tiny", justify, "label")
    b.head:SetPoint("TOPLEFT", 0, -2)
    b.head:SetPoint("TOPRIGHT", 0, -2)
    b.head:SetText(head)
    b.name = K.Text(b, "small", justify, tone)
    Under(b.name, b.head, 2)
    b.name:SetWordWrap(false)
    local hp = K.Text(b, "tiny", justify, "label")
    Under(hp, b.name, 6)
    hp:SetText("Health")
    b.bar = K.Bar(b, C.GAUGE_H)
    Under(b.bar, hp, 2)
    if right then b.bar:SetReverseFill(true) end
    b.pct = K.Text(b, "small", justify)
    Under(b.pct, b.bar, 2)
    local dmg = K.Text(b, "tiny", justify, "label")
    Under(dmg, b.pct, 4)
    dmg:SetText(damage)
    b.dmg = K.Text(b, "body", justify)
    Under(b.dmg, dmg, 1)
    return b
end

-- The VS ring between the two sides of the duel, on a line down the middle.
local function Versus(parent, beside)
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 1, 1, C.RULE_ALPHA)
    rule:SetWidth(1)
    rule:SetPoint("TOP")
    rule:SetPoint("BOTTOM")
    local badge = CreateFrame("Frame", nil, parent)
    badge:SetSize(C.VS, C.VS)
    badge:SetPoint("CENTER")
    badge:SetFrameLevel(beside:GetFrameLevel() + 5)
    local function Round(tex)
        local circle = badge:CreateMaskTexture()
        circle:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        circle:SetAllPoints(tex)
        tex:AddMaskTexture(circle)
    end
    badge.ring = badge:CreateTexture(nil, "ARTWORK")
    badge.ring:SetAllPoints()
    Round(badge.ring)
    badge.inner = badge:CreateTexture(nil, "OVERLAY")
    badge.inner:SetPoint("TOPLEFT", C.VS_INSET, -C.VS_INSET)
    badge.inner:SetPoint("BOTTOMRIGHT", -C.VS_INSET, C.VS_INSET)
    Round(badge.inner)
    badge.text = K.Text(badge, "tiny", "CENTER")
    badge.text:SetPoint("CENTER")
    badge.text:SetText("VS")
    return badge
end

-- An unseen bar filled to a share of the gauge: whatever hangs on the end of its fill sits
-- there, without reading a width.
local function Marker(parent, over)
    local m = CreateFrame("StatusBar", nil, parent)
    m:SetAllPoints(over)
    m:SetStatusBarTexture(K.FLAT)
    m:GetStatusBarTexture():SetAlpha(0)
    m:SetMinMaxValues(0, 1)
    return m
end

local function BuildEnemy()
    local enemy = CreateFrame("Button", nil, frame)
    enemy.chevron = enemy:CreateTexture(nil, "ARTWORK")
    enemy.chevron:SetSize(C.CHEVRON, C.CHEVRON)
    enemy.chevron:SetPoint("TOPLEFT", 0, -3)
    enemy.chevron:SetTexture(ns.EUI.Icon("eui-arrow-down3"))
    enemy.wash = enemy:CreateTexture(nil, "BACKGROUND")
    enemy.wash:SetPoint("TOPLEFT", -4, 2)
    enemy.wash:SetPoint("BOTTOMRIGHT", 4, -2)
    enemy.wash:SetColorTexture(1, 1, 1, C.WASH_ALPHA)
    enemy.wash:Hide()
    enemy.name = K.Text(enemy, "body", "LEFT", "bad")
    enemy.name:SetPoint("TOPLEFT", enemy.chevron, "TOPRIGHT", 5, 3)
    enemy.name:SetWordWrap(false)
    enemy.time = K.Text(enemy, "small", "RIGHT", "label")
    enemy.time:SetPoint("TOPRIGHT")
    enemy.name:SetPoint("RIGHT", enemy.time, "LEFT", -6, 0)
    enemy.info = K.Text(enemy, "tiny", "LEFT", "label")
    enemy.info:SetPoint("BOTTOMLEFT")
    enemy.hit = K.Text(enemy, "tiny", "RIGHT", "label")
    enemy.hit:SetPoint("BOTTOMRIGHT")
    enemy:SetScript("OnEnter", function(self)
        self.wash:Show()
        self.chevron:SetVertexColor(K.Accent())
        local list = D.Fights()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Damage Session")
        GameTooltip:AddLine("Show this fight, overall damage, or a past fight.", 1, 1, 1, true)
        if list and #list > 0 then
            GameTooltip:AddLine(#list .. (#list == 1 and " fight" or " fights") .. " kept. After each new one, the card shows it.",
                ns.Palette.Grey("tooltipHint"))
        end
        GameTooltip:Show()
    end)
    enemy:SetScript("OnLeave", function(self)
        self.wash:Hide()
        self.chevron:SetVertexColor(K.Tone("label"))
        GameTooltip:Hide()
    end)
    enemy:SetScript("OnClick", function(self) C.Pick(self) end)
    return enemy
end

local function BuildGauge()
    local g = CreateFrame("Frame", nil, frame)
    g.label = K.Text(g, "tiny", "LEFT", "label")
    g.label:SetPoint("TOPLEFT")
    g.label:SetText("DPS")
    g.now = K.Text(g, "small", "RIGHT", "good")
    g.now:SetPoint("TOPRIGHT")
    g.bar = K.Bar(g, C.GAUGE_H)
    g.bar:SetPoint("TOPLEFT", 0, -14)
    g.bar:SetPoint("RIGHT")
    for _, share in ipairs(C.TICKS) do
        local t = Marker(g, g.bar)
        t:SetValue(share)
        local line = t:CreateTexture(nil, "OVERLAY")
        line:SetColorTexture(0, 0, 0, C.TICK_ALPHA)
        line:SetSize(1, C.GAUGE_H)
        line:SetPoint("CENTER", t:GetStatusBarTexture(), "RIGHT", 0, 0)
    end
    g.rec = Marker(g, g.bar)
    g.mark = g.rec:CreateTexture(nil, "OVERLAY")
    g.mark:SetSize(C.MARK_W, C.GAUGE_H + 8)
    g.mark:SetPoint("CENTER", g.rec:GetStatusBarTexture(), "RIGHT", 0, 0)
    g.mark:SetColorTexture(K.Tone("gold"))
    g.zero = K.Text(g, "tiny", "LEFT", "label")
    g.zero:SetPoint("TOPLEFT", g.bar, "BOTTOMLEFT", 0, -3)
    g.zero:SetText("0")
    g.top = K.Text(g, "tiny", "RIGHT", "label")
    g.top:SetPoint("TOPRIGHT", g.bar, "BOTTOMRIGHT", 0, -3)
    g.record = K.Text(g, "tiny", "CENTER", "gold")
    g.record:SetPoint("TOP", g.mark, "BOTTOM", 0, -1)
    return g
end

-- Builds the card (once, when it is first switched on). onFaded runs when the fade ends.
function C.Build(onFaded)
    frame = CreateFrame("Frame", "EUIAdditionalSkinningMeterCard", UIParent)
    frame:SetSize(K.Width(), 60)
    frame:SetPoint("CENTER")
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")

    local split = K.Bar(frame, C.SPLIT_H)
    split.you = Side(split, "LEFT")
    split.pet = Side(split, "RIGHT")
    split.seam = split:CreateTexture(nil, "OVERLAY")
    split.seam:SetColorTexture(1, 1, 1, 0.8)
    split.seam:SetSize(2, C.SPLIT_H)
    split.seam:SetPoint("CENTER", split:GetStatusBarTexture(), "RIGHT", 0, 0)
    frame.split = split

    local big = CreateFrame("Frame", nil, frame)
    big.dps = K.Text(big, "title", "LEFT")
    big.dps:SetPoint("LEFT")
    big.unit = K.Text(big, "tiny", "LEFT", "label")
    big.unit:SetPoint("BOTTOMLEFT", big.dps, "BOTTOMRIGHT", 3, 2)
    big.unit:SetText("DPS")
    big.total = K.Text(big, "small", "RIGHT", "good")
    big.total:SetPoint("RIGHT")
    frame.big = big

    frame.total = K.Text(frame, "small", "LEFT", "label")
    frame.skills = K.Text(frame, "tiny", "LEFT", "label")
    frame.skills:SetText("SKILLS")

    local duel = CreateFrame("Frame", nil, frame)
    duel.you = Box(duel, "You", "Damage taken", "value")
    duel.them = Box(duel, "Target", "Damage done", "bad", true)
    local side = C.VS / 2 + C.VS_GAP
    duel.you:SetPoint("TOPLEFT")
    duel.you:SetPoint("BOTTOMRIGHT", duel, "BOTTOM", -side, 0)
    duel.them:SetPoint("TOPRIGHT")
    duel.them:SetPoint("BOTTOMLEFT", duel, "BOTTOM", side, 0)
    duel.vs = Versus(duel, duel.you)
    frame.duel = duel

    frame.enemy = BuildEnemy()
    local pill = CreateFrame("Frame", nil, frame)
    pill.text = K.Text(pill, "small", "CENTER", "good")
    pill.text:SetPoint("CENTER")
    frame.pill = pill
    frame.gauge = BuildGauge()

    -- In a Fight: the fade after a fight; its start delay is the wait.
    frame.fade = frame:CreateAnimationGroup()
    if frame.fade.SetToFinalAlpha then frame.fade:SetToFinalAlpha(true) end
    local out = frame.fade:CreateAnimation("Alpha")
    out:SetFromAlpha(1)
    out:SetToAlpha(0)
    out:SetDuration(C.FADE_OUT)
    frame.fadeOut = out
    frame.fade:SetScript("OnFinished", onFaded)
    K.Panel(frame)
    return frame
end

-- Drawing -------------------------------------------------------------------------------------

-- Shows or hides a region only when that changes.
local function Shown(region, on)
    if region:IsShown() ~= on then region:SetShown(on) end
end
local function Hide(region) Shown(region, false) end

local y -- where the next section goes, down from the top
local rules, ruled = {}, 0 -- the lines between sections, reused; how many are placed
local function Place(region, h)
    if region.y ~= y then
        region.y = y
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", frame, "TOPLEFT", C.PAD, -y)
        region:SetPoint("RIGHT", frame, "RIGHT", -C.PAD, 0)
    end
    if h and region.h ~= h then
        region.h = h
        region:SetHeight(h)
    end
    Shown(region, true)
    y = y + (h or C.LINE_H) + C.GAP
end

-- A thin line across the card before the next section.
local function Rule()
    ruled = ruled + 1
    local r = rules[ruled]
    if not r then
        r = frame:CreateTexture(nil, "ARTWORK")
        r:SetColorTexture(1, 1, 1, C.RULE_ALPHA)
        rules[ruled] = r
    end
    y = y + C.RULE_PAD
    Place(r, 1)
    y = y + C.RULE_PAD
end

-- Your class icon, else your portrait.
local function MyFace(tex)
    local _, class = UnitClass("player")
    local coords = CLASS_ICON_TCOORDS and K.Plain(class) and CLASS_ICON_TCOORDS[class]
    if coords then
        tex:SetTexture(C.CLASS_ICONS)
        tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        return
    end
    SetPortraitTexture(tex, "player")
end

-- You and your pet on one bar: your share in your colour, your pet's in its own.
local function DrawSplit(d, look)
    local s = frame.split
    local pet = UnitExists("pet")
    K.Paint(s)
    s.back:SetColorTexture(K.Tone("pet"))
    s.back:SetAlpha(C.SPLIT_BACK)
    if d.ok and not d.live and d.me + d.pet > 0 then
        s:SetMinMaxValues(0, d.me + d.pet)
        s:SetValue(d.me)
    else
        s:SetMinMaxValues(0, 2)
        s:SetValue(pet and 1 or 2)
    end
    if faces then
        faces = false
        MyFace(s.you.face)
        if pet then SetPortraitTexture(s.pet.face, "pet") end
    end
    s.you.name:SetText((UnitName("player")))
    s.you.amount:SetText((d.ok and not d.live) and Whole(d.me) or "")
    local petShown = pet or d.pet > 0
    Shown(s.pet.face, pet and true or false)
    Shown(s.pet.name, petShown)
    Shown(s.pet.amount, petShown)
    Shown(s.seam, petShown)
    if petShown then
        if pet then s.pet.name:SetText((UnitName("pet"))) else s.pet.name:SetText(d.petName or "Pet") end
        s.pet.amount:SetText((d.ok and not d.live and d.pet > 0) and Whole(d.pet) or "")
    end
    Place(s, C.SPLIT_H)
end

-- The enemy of the fight shown: its name, the fight's length, what it was and how hard it hit you.
local function DrawEnemy(d)
    local e, f = frame.enemy, d.fight
    e.chevron:SetVertexColor(K.Tone("label"))
    if d.overall or not (f and d.ok) then
        e.name:SetText(d.overall and "Overall" or "This Fight")
        e.time:SetText(d.ok and Clock(D.Duration()) or "")
        e.info:SetText("")
        e.hit:SetText("")
        Place(e, C.LINE_H)
        return
    end
    local name = D.FightName(f)
    e.name:SetText(name)
    e.time:SetText(Clock(D.Duration()))
    e.info:SetText(D.Seen(name) or "")
    e.hit:SetText((d.hasTaken and Num(d.taken) and d.taken > 0) and ("Hit you for " .. Whole(d.taken)) or "")
    Place(e, C.ENEMY_H)
end

local function DrawBig(d)
    local big = frame.big
    if d.hasDps then big.dps:SetFormattedText("%.1f", d.dps) else big.dps:SetText("0") end
    if d.ok then big.total:SetFormattedText("%s", AbbreviateNumbers(d.total)) else big.total:SetText("") end
    Place(big, C.BIG_H)
end

local function DrawTotal(d)
    local t = frame.total
    if not d.ok or d.live then return Hide(t) end
    if Num(d.dps) then t:SetText(string.format("Total  %s  (%.1f)", Whole(d.total), d.dps))
    else t:SetText("Total  " .. Whole(d.total)) end
    Place(t)
end

local function DrawSkills(d, look)
    local want = (not d.live) and math.min(K.Get("skills"), #d.spells) or 0
    if want > 0 then Place(frame.skills, C.SKILL_HEAD_H) else Hide(frame.skills) end
    local top = d.spells[1] and d.spells[1].amount or 1
    local total = math.max(d.me + d.pet, 1)
    local pr, pg, pb = K.Tone("pet")
    for i = 1, want do
        local s, w = d.spells[i], Row(i)
        Shape(w, look)
        w.icon:SetTexture(SpellIcon(s.id))
        w.name:SetText(SpellName(s.id))
        w.amount:SetText(Whole(s.amount) .. "   " .. math.floor(s.amount / total * 100 + 0.5) .. "%")
        w.bar:SetMinMaxValues(0, top)
        w.bar:SetValue(s.amount)
        if s.pet then K.Paint(w.bar, pr, pg, pb) else K.Paint(w.bar) end
        Place(w, look.rowH)
    end
    for i = want + 1, #rows do Hide(rows[i]) end
end

local function Health(b, unit)
    b.bar:SetMinMaxValues(0, UnitHealthMax(unit))
    b.bar:SetValue(UnitHealth(unit))
    if UnitHealthPercent and CurveConstants then
        b.pct:SetFormattedText("%.0f%%", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
    end
end

local function DrawDuel(d)
    local duel = frame.duel
    -- (Whether you can attack it may be a secret: then it's shown.)
    local foe = UnitExists("target") and UnitCanAttack("player", "target")
    if not (K.Get("duel") and (not K.Plain(foe) or foe == true)) then return Hide(duel) end
    local you, them = duel.you, duel.them
    you.name:SetFormattedText("%s   Lv %s", UnitName("player"), UnitLevel("player"))
    you.bar:SetStatusBarColor(K.Tone("good"))
    Health(you, "player")
    if d.hasTaken then you.dmg:SetFormattedText("%s", AbbreviateNumbers(d.taken)) else you.dmg:SetText("0") end
    you.dmg:SetTextColor(K.Tone("bad"))
    them.name:SetText((UnitName("target")))
    D.Note("target")
    them.bar:SetStatusBarColor(K.Tone("bad"))
    Health(them, "target")
    if d.ok then them.dmg:SetFormattedText("%s", AbbreviateNumbers(d.total)) else them.dmg:SetText("0") end
    them.dmg:SetTextColor(K.Tone("good"))
    duel.vs.ring:SetColorTexture(K.Tone("gold"))
    duel.vs.inner:SetColorTexture(ns.Palette.ShadeOf("inset", ns.Palette.Panel()))
    duel.vs.text:SetTextColor(K.Tone("gold"))
    Place(duel, C.DUEL_H)
end

local function DrawPill(d)
    local p = frame.pill
    if d.ok and Num(d.dps) then
        p.text:SetTextColor(K.Tone("good"))
        p.text:SetText(string.format("Fight over  %s  .  you %.1f DPS", Clock(D.Duration()), d.dps))
    else
        p.text:SetTextColor(K.Tone("label"))
        p.text:SetText("No fight yet")
    end
    Place(p, C.PILL_H)
end

local function DrawGauge(d)
    local g = frame.gauge
    if not K.Get("gauge") then return Hide(g) end
    local record = tonumber(K.Get("record")) or 0
    local top = math.max(record * C.SCALE, C.FLOOR)
    if Num(d.dps) and d.dps > top then top = d.dps end
    top = math.ceil(top / 10) * 10
    g.bar:SetMinMaxValues(0, top)
    if d.hasDps then g.bar:SetValue(d.dps) else g.bar:SetValue(0) end
    K.Paint(g.bar)
    g.rec:SetValue(record / top)
    Shown(g.mark, record > 0)
    if d.hasDps then g.now:SetFormattedText("%.1f", d.dps) else g.now:SetText("0") end
    g.top:SetText(tostring(top))
    g.record:SetText(record > 0 and string.format("Record %.1f", record) or "")
    Place(g, C.GAUGE_BLOCK)
end

local function DrawCard()
    local d, look = D.Read(), K.ReadLook()
    y, ruled = C.PAD, 0
    local width = K.Width()
    if frame.w ~= width then
        frame.w = width
        frame:SetWidth(width)
    end
    if D.state.inFight and not d.overall then
        Hide(frame.enemy)
        DrawSplit(d, look)
        Rule()
        DrawBig(d)
        Hide(frame.total)
        Hide(frame.skills)
        for i = 1, #rows do Hide(rows[i]) end
        Rule()
        DrawDuel(d)
        Hide(frame.pill)
    else
        Hide(frame.duel)
        DrawEnemy(d)
        Rule()
        DrawSplit(d, look)
        if d.overall and d.live then
            Hide(frame.total)
            DrawBig(d)
        else
            Hide(frame.big)
            DrawTotal(d)
        end
        if d.ok and not d.live and K.Get("skills") > 0 and #d.spells > 0 then Rule() end
        DrawSkills(d, look)
        if d.overall then Hide(frame.pill) else Rule(); DrawPill(d) end
    end
    if K.Get("gauge") then Rule() end
    DrawGauge(d)
    for i = ruled + 1, #rules do Hide(rules[i]) end
    local h = y - C.GAP + C.PAD
    if frame.h ~= h then
        frame.h = h
        frame:SetHeight(h)
    end
end

-- /eas perf (Debug Mode) times each draw, by face; off, it costs one check.
C.PERF_FIGHT, C.PERF_AFTER = "Damage Meter Card: draw in a fight", "Damage Meter Card: draw after a fight"
function C.Draw()
    if not (frame and frame:IsShown()) then return end
    local started = ns.profiling and debugprofilestop()
    DrawCard()
    if started then ns.RecordPass(D.state.inFight and C.PERF_FIGHT or C.PERF_AFTER, debugprofilestop() - started) end
end

-- Forces a full relayout on the next draw (after a fight starts or ends, or a setting changes).
function C.Relayout()
    if frame then frame.h, frame.w = nil, nil end
end

-- A fight that ended: a new best DPS is kept (only plain numbers, and only a fight long enough).
C.MIN_FIGHT = 10 -- seconds a fight must last to set a record
function C.FightEnded()
    local d = D.Read(true)
    local secs = D.Duration()
    if Num(d.dps) and Num(secs) and secs >= C.MIN_FIGHT and d.dps > (tonumber(K.Get("record")) or 0) then
        K.Set("record", math.floor(d.dps * 10 + 0.5) / 10)
    end
    C.Draw()
end

-- The fight picker ------------------------------------------------------------------------------

-- Your last fights, newest first; This Fight goes back to following each new fight.
local function Choices()
    local list = D.Fights() or {}
    local out = {{key = "current", text = "This Fight"}, {key = "overall", text = "Overall"}}
    for i = #list, math.max(1, #list - C.FIGHTS + 1), -1 do
        local f = list[i]
        if type(f) == "table" and Num(f.sessionID) then
            out[#out + 1] = {key = f.sessionID, text = D.FightName(f) .. "  [" .. Clock(Num(f.durationSeconds) and f.durationSeconds or 0) .. "]"}
        end
    end
    return out
end

local function Picked(key)
    if key == "current" or key == "overall" then
        D.state.chosen = nil
        K.Set("session", key)
    else
        D.state.chosen = key
    end
    C.Relayout()
    C.Draw()
end

local function IsPicked(key)
    if D.state.chosen then return key == D.state.chosen end
    return key == K.Get("session")
end

local dropdown
function C.Pick(owner)
    local choices = Choices()
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, c in ipairs(choices) do
                root:CreateRadio(c.text, function() return IsPicked(c.key) end, function() Picked(c.key) end)
            end
        end)
        return
    end
    if not (UIDropDownMenu_Initialize and ToggleDropDownMenu) then return end
    dropdown = dropdown or CreateFrame("Frame", "EUIAdditionalSkinningMeterPicker", UIParent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(dropdown, function()
        for _, c in ipairs(choices) do
            local info = UIDropDownMenu_CreateInfo()
            info.text, info.checked = c.text, IsPicked(c.key)
            info.func = function() Picked(c.key) end
            UIDropDownMenu_AddButton(info)
        end
    end, "MENU")
    ToggleDropDownMenu(1, nil, dropdown, owner, 0, 0)
end
