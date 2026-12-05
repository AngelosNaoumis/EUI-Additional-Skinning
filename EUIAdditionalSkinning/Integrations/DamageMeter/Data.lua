local _, ns = ...
-- The damage meter card's numbers: the game's own damage meter (C_DamageMeter), the same one
-- EllesmereUI's damage meters show. In a fight they can be secret: then they go straight into
-- bars and SetFormattedText, and the skill list waits for the fight's end.

local K = ns.Meter.Kit
local D = {}
ns.Meter.Data = D

D.SEEN_MAX = 100 -- enemies remembered (then it starts over)

-- Shared fight state (Runtime.lua writes it): in a fight, when it began, the fight picked.
local state = {inFight = false, fightStart = nil, chosen = nil}
D.state = state

local Plain, Num = K.Plain, K.Num
local Secret = ns.IsSecret

-- Fights and enemies -------------------------------------------------------------------------

-- The game's fights, oldest first as it gives them (nil without the meter).
function D.Fights()
    local get = C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions
    if not get then return nil end
    local ok, list = pcall(get)
    return ok and type(list) == "table" and not Secret(list) and list or nil
end

-- A fight's name: what the game calls it (usually what was fought).
function D.FightName(f)
    local n = f and f.name
    if type(n) ~= "string" or Secret(n) or n == "" then return "Combat" end
    return n
end

-- The fight shown out of a fight: the one picked, else the latest.
local function ShownFight()
    local list = D.Fights()
    if not list or #list == 0 then return nil end
    if state.chosen then
        for _, f in ipairs(list) do
            if type(f) == "table" and f.sessionID == state.chosen then return f end
        end
    end
    return list[#list]
end

local RANK = {elite = "Elite", rare = "Rare", rareelite = "Rare Elite", worldboss = "Boss"}
local seen, seenCount = {}, 0 -- enemy name -> "Lv 12 Elite Beast . 1,234 health"

local function Whole(n) return BreakUpLargeNumbers(math.floor(n + 0.5)) end
D.Whole = Whole

-- Notes what an enemy is while you target it, when the game says it openly.
function D.Note(unit)
    if not UnitExists(unit) then return end
    local foe, name = UnitCanAttack("player", unit), UnitName(unit)
    if not (Plain(foe) and foe == true and Plain(name) and type(name) == "string") then return end
    local level, rank, kind, max = UnitLevel(unit), UnitClassification(unit), UnitCreatureType(unit), UnitHealthMax(unit)
    local words = ""
    if Num(level) then words = level < 0 and "Lv ??" or ("Lv " .. level) end
    if Plain(rank) and RANK[rank] then words = words .. " " .. RANK[rank] end
    if Plain(kind) and type(kind) == "string" then words = words .. " " .. kind end
    if Num(max) and max > 0 then words = words .. "  .  " .. Whole(max) .. " health" end
    if seen[name] == nil then
        seenCount = seenCount + 1
        if seenCount > D.SEEN_MAX then seen, seenCount = {}, 1 end
    end
    seen[name] = words
end

function D.Seen(name) return seen[name] end

-- Reading the meter --------------------------------------------------------------------------

-- What the card shows, reused: plain numbers, or live (secret) ones in a fight.
local data = {spells = {}, pool = {}}
D.data = data
local function Biggest(a, b) return a.amount > b.amount end

-- Your own entry in one fight (get, where: by its type or its id) of one meter type.
local function Mine(get, where, kind)
    if not get then return nil end
    local ok, session = pcall(get, where, kind)
    if not ok or type(session) ~= "table" or not Plain(session.combatSources) then return nil end
    for _, src in ipairs(session.combatSources) do
        if type(src) == "table" and Plain(src.isLocalPlayer) and src.isLocalPlayer == true then return src end
    end
end

local function Spells(getSource, where, kind)
    local guid = UnitGUID("player")
    local ok, detail = false, nil
    if getSource and Plain(guid) then ok, detail = pcall(getSource, where, kind, guid) end
    if not ok or type(detail) ~= "table" or not Plain(detail.combatSpells) then return end
    for _, s in ipairs(detail.combatSpells) do
        if type(s) ~= "table" or Secret(s.spellID) or Secret(s.totalAmount) or Secret(s.creatureName) then
            data.live = true
            for i = #data.spells, 1, -1 do data.spells[i] = nil end
            return
        end
        if type(s.spellID) == "number" and type(s.totalAmount) == "number" and s.totalAmount > 0 then
            local n = #data.spells + 1
            local e = data.pool[n] or {}
            data.pool[n] = e
            e.id, e.amount = s.spellID, s.totalAmount
            e.pet = type(s.creatureName) == "string" and s.creatureName ~= ""
            if e.pet then
                data.pet = data.pet + e.amount
                data.petName = data.petName or s.creatureName
            else
                data.me = data.me + e.amount
            end
            data.spells[n] = e
        end
    end
    table.sort(data.spells, Biggest)
end

-- Reads the fight to show (record: the fight that just ended, totals only).
local function Read(record)
    data.live, data.ok, data.hasDps, data.hasTaken = false, false, false, false
    data.me, data.pet, data.total, data.dps, data.taken, data.petName = 0, 0, 0, nil, nil, nil
    for i = #data.spells, 1, -1 do data.spells[i] = nil end
    data.fight, data.session, data.overall = nil, nil, false
    local E, api = Enum, C_DamageMeter
    local ST, DT = E and E.DamageMeterSessionType, E and E.DamageMeterType
    if not (api and ST and DT and ST.Current and DT.DamageDone) then return data end
    -- In a fight its own numbers; after it the fight shown (by id), else the current.
    local overall = not record and (state.inFight or not state.chosen) and K.Get("session") == "overall" and ST.Overall ~= nil
    data.overall = overall == true
    data.session = overall and ST.Overall or ST.Current
    if not overall and not state.inFight then
        if record then
            local list = D.Fights()
            data.fight = list and list[#list]
        else
            data.fight = ShownFight()
        end
    end
    local getSession, getSource, where = api.GetCombatSessionFromType, api.GetCombatSessionSourceFromType, data.session
    local id = data.fight and data.fight.sessionID
    if Num(id) and api.GetCombatSessionFromID and api.GetCombatSessionSourceFromID then
        getSession, getSource, where = api.GetCombatSessionFromID, api.GetCombatSessionSourceFromID, id
    end
    local src = Mine(getSession, where, DT.DamageDone)
    local taken = not (overall or record) and DT.DamageTaken and Mine(getSession, where, DT.DamageTaken)
    if taken then
        data.taken = taken.totalAmount
        data.hasTaken = type(data.taken) == "number"
    end
    if not src then return data end
    data.total, data.dps = src.totalAmount, src.amountPerSecond
    data.ok = type(data.total) == "number"
    data.hasDps = type(data.dps) == "number"
    if not data.ok or record then return data end
    if Secret(data.total) or Secret(data.dps) then
        data.live = true
        return data
    end
    Spells(getSource, where, DT.DamageDone)
    return data
end

-- /eas perf (Debug Mode) times each read of the game's damage meter; off, it costs one check.
D.PERF_READ, D.PERF_RECORD = "Damage Meter Card: game data read", "Damage Meter Card: best DPS read"
function D.Read(record)
    local started = ns.profiling and debugprofilestop()
    local result = Read(record)
    if started then ns.RecordPass(record and D.PERF_RECORD or D.PERF_READ, debugprofilestop() - started) end
    return result
end

-- The fight's length in seconds, or nil.
function D.Duration()
    if state.inFight and state.fightStart and not data.overall then return GetTime() - state.fightStart end
    if data.fight and Num(data.fight.durationSeconds) then return data.fight.durationSeconds end
    local api = C_DamageMeter
    if data.session ~= nil and api and api.GetSessionDurationSeconds then
        local ok, d = pcall(api.GetSessionDurationSeconds, data.session)
        if ok and Num(d) then return d end
    end
end

function D.Clock(s)
    s = math.max(0, math.floor(s or 0))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
