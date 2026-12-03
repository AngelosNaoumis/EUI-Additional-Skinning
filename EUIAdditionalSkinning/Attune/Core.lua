local ADDON, root = ...
-- Attune skin core, ported 1:1 from BeautifulSkins_Attune (MIT, HeartOfD2).
-- Portions Copyright (c) 2026 HeartOfD2 (BeautifulSkins), MIT License:
-- Permission is hereby granted, free of charge, to any person obtaining a copy of this software
-- and associated documentation files (the "Software"), to deal in the Software without
-- restriction, including without limitation the rights to use, copy, modify, merge, publish,
-- distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
-- Software is furnished to do so, subject to the following conditions:
-- The above copyright notice and this permission notice shall be included in all copies or
-- substantial portions of the Software.
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
-- BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
-- NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
-- DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

local P = {}
root.AttunePort = P

local MAX_ERRORS = 3
local readyCallbacks = {}

P.L = setmetatable({}, {
    __index = function(_, key) return key end,
})

function P.IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) and true or false
end

function P.CanAccess(value)
    if type(canaccessvalue) == "function" then return canaccessvalue(value) and true or false end
    return not P.IsSecret(value)
end

function P.SafeString(value, fallback)
    if value == nil or P.IsSecret(value) then return fallback end
    return tostring(value)
end

function P.Say(text)
    if root.Print then root.Print(text) end
end

function P.Version()
    return root.VERSION or "?"
end

function P.Setting(key, default)
    if root.SkinSetting then return root.SkinSetting("Attune", key, default) end
    return default
end

function P.SetSetting(key, value, default)
    if root.SetSkinSetting then root.SetSkinSetting("Attune", key, value, default) end
end

function P.OpenOptions()
    local EUI = _G.EllesmereUI
    if EUI and EUI.OpenPlugin then
        return EUI.OpenPlugin(ADDON)
    end
    return false
end

function P.RegisterMine(object)
    if root.OwnFrames and object ~= nil then
        root.OwnFrames[object] = true
    end
end

function P.OnReady(callback)
    if P.ready then
        callback()
    else
        readyCallbacks[#readyCallbacks + 1] = callback
    end
end

function P.OnEvent(event, callback)
    if root.OnEvent then root.OnEvent(event, callback) end
end

function P.IsLive()
    return not P.easModule or root.IsEnabled(P.easModule)
end

---------------------------------------------------------------------------
-- Module registry and error guard
---------------------------------------------------------------------------

local Modules = { order = {}, byId = {} }
P.Modules = Modules

function Modules.Register(id, def)
    if Modules.byId[id] then return Modules.byId[id] end
    def.id = id
    def.requires = def.requires or {}
    def.status = "registered"
    def.errors = 0
    def.time = { at = nil, burst = 0, calls = 0, max = 0, total = 0 }
    Modules.byId[id] = def
    Modules.order[#Modules.order + 1] = def
    return def
end

function Modules.IsActive(id)
    local def = Modules.byId[id]
    return def ~= nil and def.status == "active"
end

function Modules.Fail(id, err)
    local def = Modules.byId[id]
    if not def then
        geterrorhandler()(err)
        return
    end
    def.errors = def.errors + 1
    if def.errors == 1 then
        def.firstError = tostring(err)
        geterrorhandler()(("%s [Attune:%s]: %s"):format(ADDON, id, tostring(err)))
    end
    if def.errors >= MAX_ERRORS and def.status == "active" then
        def.status = "failed"
        if def.Disable then pcall(def.Disable) end
    end
end

local frameTime = { at = nil, ms = 0, max = 0 }
local running = {}

local function Clock()
    return type(debugprofilestop) == "function" and debugprofilestop() or nil
end

local function FrameStamp()
    return type(GetTime) == "function" and GetTime() or 0
end

local function Account(def, ms)
    local t, stamp = def.time, FrameStamp()
    if t.at ~= stamp then t.at, t.burst, t.calls = stamp, 0, 0 end
    t.burst, t.calls, t.total = t.burst + ms, t.calls + 1, t.total + ms
    if t.burst > t.max then t.max, t.maxCalls = t.burst, t.calls end
    if frameTime.at ~= stamp then frameTime.at, frameTime.ms = stamp, 0 end
    frameTime.ms = frameTime.ms + ms
    if frameTime.ms > frameTime.max then frameTime.max = frameTime.ms end
end

local function Timed(def, fn, ...)
    local outer = running[#running]
    if outer and outer.def == def then return pcall(fn, ...) end
    local entry = { def = def, child = 0 }
    running[#running + 1] = entry
    local start = Clock()
    local ok, err = pcall(fn, ...)
    local stop = Clock()
    running[#running] = nil
    if start and stop then
        Account(def, (stop - start) - entry.child)
        if outer then outer.child = outer.child + (stop - start) end
    end
    return ok, err
end

function Modules.Run(id, handler, ...)
    if not P.IsLive() or not Modules.IsActive(id) then return end
    local ok, err = Timed(Modules.byId[id], handler, ...)
    if not ok then Modules.Fail(id, err) end
end

function Modules.Timing()
    local list = {}
    for _, def in ipairs(Modules.order) do
        local t = def.time
        if t.at ~= nil then
            list[#list + 1] = {
                id = def.id, burst = t.burst, calls = t.calls,
                max = t.max, maxCalls = t.maxCalls or 0, total = t.total,
            }
        end
    end
    return { modules = list, frame = frameTime.ms, frameMax = frameTime.max }
end

local function Enable(def)
    def.status = "active"
    if not def.Enable then return end
    local ok, err = Timed(def, def.Enable)
    if not ok then
        Modules.Fail(def.id, err)
        def.status = "failed"
    end
end

local function Check(def)
    if def.status == "active" or def.status == "failed" or def.status == "off" then return end
    local missing, waiting = {}, false
    for _, cap in ipairs(def.requires) do
        local has = P.Attune.Has(cap)
        if has == false then
            missing[#missing + 1] = cap
        elseif has == nil then
            waiting = true
        end
    end
    def.missing = #missing > 0 and missing or nil
    if def.missing then
        def.status = "missing"
    elseif waiting then
        def.status = "waiting"
    else
        Enable(def)
    end
end

function Modules.CheckAll()
    if not P.Attune or not P.ready or not P.IsLive() then return end
    for _, def in ipairs(Modules.order) do Check(def) end
end

---------------------------------------------------------------------------
-- Install entry point (called once from Skins/Attune.lua when active)
---------------------------------------------------------------------------

local installed = false

function P.Install(S, easModule)
    P.S = S
    P.easModule = easModule
    if not installed then
        installed = true
        P.ready = true
        local list = readyCallbacks
        readyCallbacks = {}
        for i = 1, #list do list[i]() end
        root.OnEvent("PLAYER_LOGIN", function()
            if not P.IsLive() then return end
            if C_Timer and C_Timer.After then
                C_Timer.After(0, function()
                    if P.IsLive() then Modules.CheckAll() end
                end)
            else
                Modules.CheckAll()
            end
        end)
    end
    Modules.CheckAll()
    if P.Theme and P.Theme.CheckLive then P.Theme.CheckLive() end
    easModule.refresh = function()
        if not P.IsLive() then return end
        if P.Theme and P.Theme.CheckLive then P.Theme.CheckLive() end
        Modules.CheckAll()
    end
end
