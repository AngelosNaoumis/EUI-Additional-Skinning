local ADDON, ns = ...
ns.VERSION = "2.4.0"
ns.OwnFrames = setmetatable({}, {__mode = "k"})
ns.modules = {}
ns.SlashCommands = ns.SlashCommands or {}

local modulesByID, pendingInstalls, combatLoads = {}, {}, {}
local characterKey, targetState = nil, {}
local initializedDB, combatInstalls

function ns.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff0cd29fEUI Additional Skinning:|r " .. message)
end

-- True when value is a Blizzard secret value that must never be branched on or compared.
function ns.IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

-- Plain numeric value that is safe to compare and use in arithmetic.
function ns.PlainNumber(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

-- EllesmereUI's panel colour from a skin facade, or r, g, b when it is missing or not plain.
-- The fourth result is its alpha when plain, else nil.
function ns.PanelColor(S, r, g, b)
    if S and S.GetPanelColor then
        local pr, pg, pb, pa = S.GetPanelColor()
        if ns.PlainNumber(pr) and ns.PlainNumber(pg) and ns.PlainNumber(pb) then
            if not ns.PlainNumber(pa) then pa = nil end
            return pr, pg, pb, pa
        end
    end
    return r, g, b, nil
end

-- True when object is a real non-forbidden UI object outside OwnFrames; protected objects
-- pass only with allowProtected.
function ns.ValidFrame(object, allowProtected)
    local kind = type(object)
    if (kind ~= "table" and kind ~= "userdata") or type(object.GetObjectType) ~= "function" then return false end
    if ns.OwnFrames[object] then return false end
    if object.IsForbidden and object:IsForbidden() then return false end
    if not allowProtected and object.IsProtected and object:IsProtected() then return false end
    return true
end

local function Report(entry, problem)
    geterrorhandler()(ADDON .. " / " .. entry.label .. ": " .. tostring(problem))
end

local function RemovePreference(db, field, id)
    local values = db[field]
    if type(values) ~= "table" then return end
    values[id] = nil
    if next(values) == nil then db[field] = nil end
end

local function UpgradeRetiredPreferences(db)
    for _, field in ipairs({"skins", "buttonStyles", "skinFeatures", "skinSettings"}) do
        RemovePreference(db, field, "LayerSwap")
    end
    local bge = type(db.skinFeatures) == "table" and db.skinFeatures.BattlegroundEnemiesFixed
    if type(bge) == "table" then
        bge.castbars = nil
        if next(bge) == nil then RemovePreference(db, "skinFeatures", "BattlegroundEnemiesFixed") end
    end
    local naowh = type(db.skinSettings) == "table" and db.skinSettings.NaowhForever
    if type(naowh) == "table" then
        naowh.buttonFontSize = nil
        naowh.autoResizeButtonText = nil
        naowh.minimumAutoFontSize = nil
        if next(naowh) == nil then RemovePreference(db, "skinSettings", "NaowhForever") end
    end
end

function ns.DB()
    if type(EUIAdditionalSkinningDB) ~= "table" then EUIAdditionalSkinningDB = {} end
    local db = EUIAdditionalSkinningDB
    if db ~= initializedDB then
        initializedDB = db
        UpgradeRetiredPreferences(db)
    end
    return db
end

-- Returns whether a target folder has finished loading in this session.
function ns.AddOnLoaded(name)
    return C_AddOns.IsAddOnLoaded(name) and true or false
end

-- The optional EllesmereUI Bags outer edge is on by default.
function ns.BagBordersEnabled()
    local db = EUIAdditionalSkinningDB
    return not (db and db.euiBags == false)
end

-- Debug tools are opt-in.
function ns.DebugMode()
    local db = EUIAdditionalSkinningDB
    return db ~= nil and db.debug == true
end

-- An unset value follows the default on state.
function ns.IsSwitchedOn(id)
    local db = EUIAdditionalSkinningDB
    return not (db and db.skins and db.skins[id] == false)
end

-- A disabled component stores false, leaving unset components on.
function ns.SkinFeature(id, key)
    local db = EUIAdditionalSkinningDB
    local flags = db and db.skinFeatures and db.skinFeatures[id]
    return not (flags and flags[key] == false)
end

-- A module, a catalog entry or a skin id.
function ns.IsEnabled(module)
    if type(module) == "string" then return ns.IsEnabled(ns.skinCatalogByID[module]) end
    local db = EUIAdditionalSkinningDB
    if db and db.disabled then return false end
    if not module then return true end
    local facade = module.skin
    return facade ~= nil and ns.IsSwitchedOn(module.id) and (not facade.IsEnabled or facade.IsEnabled())
end

-- C_AddOns only: the client (16001) and EllesmereUI both require it.
local function ReadEnabled(name, character)
    local ok, folder = pcall(C_AddOns.GetAddOnInfo, name)
    if not (ok and folder) then return false end
    return (C_AddOns.GetAddOnEnableState(name, character) or 0) > 0
end

-- Enable state is per character, keyed by the character's GUID.
function ns.TargetEnabled(entry)
    local character = UnitGUID("player")
    if not character then return false end
    if characterKey ~= character then characterKey, targetState = character, {} end
    for _, name in ipairs(entry.targets) do
        if targetState[name] == nil then targetState[name] = ReadEnabled(name, character) end
        if targetState[name] then return true end
    end
    return false
end

function ns.TargetLoaded(entry)
    for _, name in ipairs(entry.targets) do
        if ns.AddOnLoaded(name) then return true end
    end
    return false
end

local function StartModule(module)
    if not ns.IsEnabled(module) then return end
    local ok, ready = pcall(module.available)
    if ok and not ready then return end
    if ok and InCombatLockdown and InCombatLockdown() then
        combatInstalls = true
        return
    end
    pendingInstalls[module] = nil
    module.attempted = true
    if ok then ok, ready = pcall(module.install, module.skin, module) end
    module.active = ok
    if not ok then Report(module, ready) end
end

local function RetryModules()
    for module in pairs(pendingInstalls) do StartModule(module) end
end

-- A queued factory stays eligible until the host facade and target are both ready.
function ns.LoadSkin(entry)
    if not entry.factory or entry.loading or entry.failed then return end
    if not ns.IsEnabled(entry) or not ns.TargetEnabled(entry) or not ns.TargetLoaded(entry) then return end
    if InCombatLockdown and InCombatLockdown() then
        combatLoads[entry] = true
        return
    end
    entry.loading = true
    local ok, problem = pcall(entry.factory)
    entry.loading = nil
    entry.loaded, entry.failed = ok, not ok
    combatLoads[entry] = nil
    if ok then entry.factory = nil else Report(entry, problem) end
end

-- Store a lazy adapter without running any target-specific code.
function ns.DefineSkin(id, factory)
    local entry = ns.skinCatalogByID[id]
    if not entry or entry.defined then error("Unknown or duplicate skin definition: " .. tostring(id)) end
    entry.id = id
    entry.defined, entry.factory = true, factory
    ns.LoadSkin(entry)
end

function ns.RegisterModule(id, label, available, install)
    if modulesByID[id] then error("Duplicate skin module: " .. id) end
    local entry = ns.skinCatalogByID[id]
    local module = {id = id, label = label, available = available, install = install, skin = entry and entry.skin}
    modulesByID[id] = module
    ns.modules[#ns.modules + 1] = module
    pendingInstalls[module] = true
    StartModule(module)
end

local function ConnectFacade(entry, facade)
    if ns.StyledFacade then facade = ns.StyledFacade(facade, entry.id) end
    entry.skin = facade
    local module = modulesByID[entry.id]
    if module then module.skin = facade end
    if entry.onSkin then entry.onSkin(facade) end
    ns.LoadSkin(entry)
    RetryModules()
end

local function ConnectEligibleTargets()
    local host = _G.EllesmereUI
    if not (host and host.RegisterSkin) then return end
    for _, entry in ipairs(ns.skinCatalog) do
        if not entry.registered and ns.TargetEnabled(entry) then
            entry.registered = true
            host.RegisterSkin("EUI Additional Skinning - " .. entry.label, function(facade)
                ConnectFacade(entry, facade)
            end)
        end
    end
end

function ns.Apply()
    if not ns.IsEnabled() then return end
    for _, entry in ipairs(ns.skinCatalog) do ns.LoadSkin(entry) end
    RetryModules()
    for _, module in ipairs(ns.modules) do
        if module.active and module.refresh and ns.IsEnabled(module) then module.refresh() end
    end
end

-- Shared event delivery. Newly attached listeners begin with the next delivery.
local frame, listeners = CreateFrame("Frame"), {}
frame:SetScript("OnEvent", function(_, event, ...)
    local list = listeners[event]
    if not list then return end
    for index = 1, #list do
        local ok, problem = pcall(list[index], event, ...)
        if not ok then geterrorhandler()(ADDON .. " / " .. event .. ": " .. tostring(problem)) end
    end
end)

function ns.OnEvent(event, callback)
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        frame:RegisterEvent(event)
    end
    list[#list + 1] = callback
end

local function LoadTargets(event)
    ns.DB()
    if event == "PLAYER_LOGIN" and not (_G.EllesmereUI and _G.EllesmereUI.RegisterSkin) then
        ns.Print("Skin API unavailable. Update EllesmereUI.")
    end
    ConnectEligibleTargets()
    for _, entry in ipairs(ns.skinCatalog) do ns.LoadSkin(entry) end
    RetryModules()
end

ns.OnEvent("ADDON_LOADED", LoadTargets)
ns.OnEvent("PLAYER_LOGIN", LoadTargets)
ns.OnEvent("PLAYER_REGEN_ENABLED", function()
    for _, module in ipairs(ns.modules) do
        if module.combatDeferred and module.refresh and ns.IsEnabled(module) then
            module.combatDeferred = nil
            local ok, problem = pcall(module.flushCombatDeferred or module.refresh)
            if not ok then Report(module, problem) end
        end
    end
    if not (combatInstalls or next(combatLoads)) then return end
    combatInstalls = nil
    for entry in pairs(combatLoads) do ns.LoadSkin(entry) end
    RetryModules()
end)

function ns.Status(entry)
    if not ns.IsSwitchedOn(entry.id) then return "switched off" end
    if entry.failed then return "failed to load (error reported)" end
    local module = modulesByID[entry.id]
    if module and module.attempted and not module.active then return "failed to install (error reported)" end
    if (module and module.active and ns.IsEnabled(module)) or (entry.active and entry.active()) then return "active" end
    if not ns.TargetLoaded(entry) then return "addon not enabled" end
    return "inactive (off in EUI's Window Skins page)"
end

local function SetMaster(on)
    ns.DB().disabled = not on or nil
    if on then ns.Apply() end
    ns.Print((on and "Enabled." or "Disabled.") .. " Run /reload for a clean result.")
end

local function ShowStatus()
    ns.Print("v" .. ns.VERSION .. " | /eas options, on, off, refresh, euibags; /easnf for Naowh Forever")
    if ns.DebugMode() then ns.Print("Debug Mode: /eas dump <frame|mouse|clear>, probe <frame|mouse>, perf [off|reset]") end
    if not ns.IsEnabled() then ns.Print("Skinning disabled. Enable it and run /reload.") end
    for _, entry in ipairs(ns.skinCatalog) do ns.Print(entry.label .. ": " .. ns.Status(entry)) end
end

SLASH_EUIADDITIONALSKINNING1 = "/eas"
SlashCmdList.EUIADDITIONALSKINNING = function(message)
    local name, argument = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    name = name:lower()
    local command = ns.SlashCommands[name]
    if command then
        command(argument ~= "" and argument or nil, ns.Print)
    elseif name == "on" or name == "off" then
        SetMaster(name == "on")
    elseif name == "refresh" then
        if not ns.IsEnabled() then return ns.Print("Skins are inactive. Enable skinning and run /reload.") end
        ns.Apply()
        ns.Print("Refresh requested.")
    else
        ShowStatus()
    end
end
