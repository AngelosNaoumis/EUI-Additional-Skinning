local ADDON, ns = ...
-- Popup and dropdown menu skinning for menus whose owner was bound with ns.BindPopupOwner.
local owners = setmetatable({}, {__mode = "k"})
local records = setmetatable({}, {__mode = "k"})
local hooks, lookHooks, queued = {}, {}, false
local unpack = unpack or table.unpack
local applying = false

local MENU_HOVER_ALPHA = 0.1 -- white row highlight on a skinned dropdown

local function Allowed(f)
    return f and f.GetObjectType and not (f.IsForbidden and f:IsForbidden())
        and not (f.IsProtected and f:IsProtected())
end
local function Enabled(binding)
    return binding and ns.IsEnabled(binding.module)
end
local function Restore(f)
    local r = records[f]
    if not r or not r.active then return end
    for object, value in pairs(r.alpha) do
        if object:GetAlpha() == 0 then object:SetAlpha(value) end
    end
    for text, value in pairs(r.fonts) do
        local font, size, flags = text:GetFont()
        local applied = r.appliedFonts[text]
        if applied and font == applied[1] and size == applied[2] and (flags or "") == applied[3] then
            text:SetFont(unpack(value))
        end
    end
    for texture, value in pairs(r.colors) do
        local current = {texture:GetVertexColor()}
        local applied = r.appliedColors[texture]
        local same = applied ~= nil
        for i = 1, 4 do if current[i] ~= applied[i] then same = false end end
        if same then texture:SetVertexColor(unpack(value)) end
    end
    if r.layer then r.layer:SetAlpha(0) end
    for _, marker in pairs(r.markers or {}) do marker:SetAlpha(0) end
    r.active = false
end

local function Hook(object, method, callback)
    if not object or type(object[method]) ~= "function" then return end
    local entry = hooks[object]
    if not entry then entry = {}; hooks[object] = entry end
    if entry[method] == object[method] then return end
    hooksecurefunc(object, method, callback)
    entry[method] = object[method]
end

local function Font(r, text, S)
    if not text or not text.GetFont or not text.SetFont then return end
    if not r.fonts[text] then r.fonts[text] = {text:GetFont()} end
    local current, size, currentFlags = text:GetFont()
    local path, flags = S.GetFont()
    flags = flags or ""
    if current ~= path or (currentFlags or "") ~= flags then text:SetFont(path, size or 12, flags) end
    r.appliedFonts[text] = {path, size or 12, flags}
end

local function Fade(r, object)
    if not object or not object.GetAlpha or not object.SetAlpha then return end
    if r.alpha[object] == nil then r.alpha[object] = object:GetAlpha() end
    if object:GetAlpha() ~= 0 then object:SetAlpha(0) end
end

local function Tint(r, texture, red, green, blue, alpha)
    if not texture or not texture.GetVertexColor or not texture.SetVertexColor then return end
    if not r.colors[texture] then r.colors[texture] = {texture:GetVertexColor()} end
    texture:SetVertexColor(red, green, blue, alpha)
    r.appliedColors[texture] = {red, green, blue, alpha}
end

local function Marker(r, button, native, checked, S)
    if not native or not native.IsShown or not button.CreateTexture then return end
    r.markers = r.markers or {}
    local marker = r.markers[native]
    if not marker then
        marker = button:CreateTexture(nil, "OVERLAY")
        marker:SetSize(8, 8); marker:SetPoint("CENTER", native, "CENTER")
        r.markers[native] = marker
    end
    local red, green, blue
    if checked then red, green, blue = S.GetAccentColor() else red, green, blue = ns.Palette.Grey("menuUnchecked") end
    marker:SetColorTexture(red, green, blue, 1)
    marker:SetAlpha(native:IsShown() and 1 or 0)
    Fade(r, native)
end

local function Style(f, binding)
    if not Allowed(f) or not Enabled(binding) then Restore(f); return end
    if InCombatLockdown and InCombatLockdown() then return end
    local r = records[f]
    if not r then
        r = {layers = {}, rowHooks = {}}; records[f] = r
        f:HookScript("OnHide", function() Restore(f); ns.RefreshPopupMenus() end)
        f:HookScript("OnShow", function() ns.RefreshPopupMenusNow() end)
    end
    local owner = f.dropdown
    if r.active and (r.binding ~= binding or r.owner ~= owner) then Restore(f) end
    if not r.active then
        r.alpha, r.fonts, r.colors = {}, {}, {}
        r.appliedFonts, r.appliedColors = {}, {}
        r.binding, r.owner, r.active = binding, owner, true
    end
    local S = binding.S
    local key = binding.module
    local layer = r.layers[key]
    if not layer then
        layer = CreateFrame("Frame", nil, f)
        layer:SetAllPoints(f)
        layer:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
        layer:EnableMouse(false)
        S.Shell(layer, {noTopBar = true})
        layer:SetAlpha(0)
        r.layers[key] = layer
    end
    if r.layer and r.layer ~= layer then r.layer:SetAlpha(0) end
    r.layer = layer
    layer:SetAlpha(1)
    local name = f.GetName and f:GetName() or ""
    Fade(r, f.Backdrop or _G[name .. "Backdrop"])
    Fade(r, f.MenuBackdrop or _G[name .. "MenuBackdrop"])
    for _, region in ipairs({f:GetRegions()}) do
        if region.GetObjectType and region:GetObjectType() == "Texture" and region.GetDrawLayer then
            local drawLayer = region:GetDrawLayer()
            if drawLayer == "BACKGROUND" or drawLayer == "BORDER" then Fade(r, region) end
        end
    end
    for _, button in ipairs({f:GetChildren()}) do
        if Allowed(button) and button:GetObjectType() == "Button" then
            local text = button.GetFontString and button:GetFontString()
            Font(r, text, S)
            for _, region in ipairs({button:GetRegions()}) do
                if region.GetObjectType and region:GetObjectType() == "FontString" then Font(r, region, S) end
            end
            local arrow = button.ExpandArrow or _G[(button.GetName and button:GetName() or "") .. "ExpandArrow"]
            if arrow and arrow.GetNormalTexture then arrow = arrow:GetNormalTexture() end
            local red, green, blue = S.GetAccentColor()
            Tint(r, arrow, red, green, blue, 1)
            local highlight = button.Highlight or (button.GetHighlightTexture and button:GetHighlightTexture())
            Tint(r, highlight, 1, 1, 1, MENU_HOVER_ALPHA)
            Marker(r, button, button.Check, true, S)
            Marker(r, button, button.UnCheck, false, S)
            if not r.rowHooks[button] and button.HookScript then
                r.rowHooks[button] = true
                button:HookScript("OnClick", ns.RefreshPopupMenusNow)
            end
        end
    end
end

local LEGACY_MENU_PREFIX = "DropDownList"
local CHAIN_DEPTH = 8

local Shown = ns.IsShown

local function RenderMenus()
    if InCombatLockdown and InCombatLockdown() then return end
    local root = _G[LEGACY_MENU_PREFIX .. "1"]
    local owner = root and root.dropdown
    local binding = ns.IsPlain(owner) and owner and Shown(root) and owners[owner]
    local enabled = Enabled(binding)
    for level = 1, CHAIN_DEPTH do
        local menu = _G[LEGACY_MENU_PREFIX .. level]
        if menu then
            if enabled and Shown(menu) then Style(menu, binding) else Restore(menu) end
        end
    end
end

function ns.RefreshPopupMenusNow()
    if applying then return end
    applying = true
    local ok, errorMessage = pcall(RenderMenus)
    applying = false
    if not ok then geterrorhandler()(ADDON .. " / popup menus: " .. tostring(errorMessage)) end
end

local function RenderQueued()
    queued = false
    ns.RefreshPopupMenusNow()
end

function ns.RefreshPopupMenus()
    if queued then return end
    queued = true
    C_Timer.After(0, RenderQueued)
end

local EnsureHooks
function ns.BindPopupOwner(S, module, owner)
    if not owner then return end
    EnsureHooks()
    if not lookHooks[module] and S.OnLooksChanged then
        lookHooks[module] = true
        S.OnLooksChanged(ns.RefreshPopupMenus)
    end
    local previous = owners[owner]
    if previous and previous.module == module and previous.S == S then return end
    owners[owner] = {S = S, module = module}
    ns.RefreshPopupMenusNow()
end

local function Needed()
    local root = _G[LEGACY_MENU_PREFIX .. "1"]
    local owner = root and root.dropdown
    if ns.IsPlain(owner) and owner and owners[owner] and Shown(root) then return true end
    for _, record in pairs(records) do
        if record.active then return true end
    end
    return false
end

local function OnRender()
    if Needed() then ns.RefreshPopupMenusNow() end
end

local function InstallHooks()
    Hook(_G, "ToggleDropDownMenu", OnRender)
    Hook(_G, "UIDropDownMenu_AddButton", OnRender)
end

local listening
EnsureHooks = function()
    if listening then return end
    listening = true
    local function RefreshIfNeeded()
        if Needed() then ns.RefreshPopupMenus() end
    end
    ns.OnEvent("ADDON_LOADED", RefreshIfNeeded)
    ns.OnEvent("PLAYER_REGEN_ENABLED", RefreshIfNeeded)
    InstallHooks()
end
