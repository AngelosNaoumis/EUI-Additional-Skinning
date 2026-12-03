local ADDON, ns = ...
ns.OwnFrames = setmetatable({}, {__mode = "k"})

local provider
local layers = setmetatable({}, {__mode = "k"})
local DIVIDER_AXES = {"vertical", "horizontal"}
local STYLE_FIELDS = {"size", "px", "texture", "r", "g", "b", "a", "offX", "offY", "shiftX", "shiftY", "sizeKey"}

local function Plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function Owner(frame)
    local kind = type(frame)
    return (kind == "table" or kind == "userdata")
        and type(frame.GetObjectType) == "function"
        and not (frame.IsForbidden and frame:IsForbidden())
        and not (frame.IsProtected and frame:IsProtected())
end

-- Identify native window edges without allocating frame data for unrelated owners.
function ns.GetNativeWindowEngine()
    local E = _G.EllesmereUI
    local package = E and E._ModuleNS and E._ModuleNS.EllesmereUIBlizzardSkin
    local engine = package and package.WSkin
    if engine and type(engine.RegisterWindowBorder) == "function" and type(engine.FFD) == "table" then
        return engine
    end
end

-- Change only the host's decorative button edge. The native fill and hover stay visible.
function ns.SetNativeButtonBorderAlpha(button, alpha)
    local engine = ns.GetNativeWindowEngine()
    local edge = engine and type(engine.ButtonBorder) == "function" and engine.ButtonBorder(button)
    local current = Owner(edge) and edge:GetAlpha()
    if type(current) == "number" and Plain(current) and current ~= alpha then edge:SetAlpha(alpha) end
end

function ns.NativeWindowBorder(frame)
    local engine = ns.GetNativeWindowEngine()
    local registry = engine and engine.FFD
    local shell = registry and registry[frame]
    local host = shell and shell.atlasBorderFrame
    local data = host and registry[host]
    if data and data.windowBorderBody == frame then return host end
end

function ns.SetConfiguredBorderStyleProvider(resolve)
    if type(resolve) == "function" then provider = resolve end
end

local function Configured()
    local style = provider and provider()
    if type(style) == "table" and type(style.size) == "number" and style.size > 0 then return style end
end

-- Whether a configured border style is set (ns.ApplyConfiguredBorder can draw one).
function ns.HasConfiguredBorder()
    return Configured() ~= nil
end

local function Layer(frame)
    local record = layers[frame]
    if not record then
        record = {}
        layers[frame] = record
    end
    return record
end

-- The host can render with a pixel border or a backdrop child. Both belong to the edge.
function ns.GetConfiguredBorderHosts(frame)
    local E = _G.EllesmereUI
    local pp, bd
    if E and E.PP and E.PP.GetBorders then
        local ok, result = pcall(E.PP.GetBorders, frame)
        if ok then pp = result end
    end
    if E and E._bdBorderData then bd = E._bdBorderData[frame] end
    return pp, bd
end

local function OwnChildren(frame)
    local pp, bd = ns.GetConfiguredBorderHosts(frame)
    if pp and pp ~= frame then ns.OwnFrames[pp] = true end
    if bd and bd ~= frame then ns.OwnFrames[bd] = true end
end

-- Render the resolved configured style and record the decorative children as owned.
function ns.DrawConfiguredBorder(frame, style)
    local E = _G.EllesmereUI
    if not E then return false end
    local ok, problem
    if E.ApplyBorderStyle then
        ok, problem = pcall(E.ApplyBorderStyle, frame, style.size, style.r, style.g, style.b, style.a,
            style.texture, style.offX, style.offY, style.shiftX, style.shiftY, "actionbars",
            style.sizeKey, nil, style.px)
    elseif E.PP and E.PP.CreateBorder then
        ok, problem = pcall(E.PP.CreateBorder, frame, style.r, style.g, style.b, style.a, style.size, "OVERLAY", 7)
    end
    if ok then OwnChildren(frame) end
    return ok, problem
end

local function Recolor(frame, color)
    local E = _G.EllesmereUI
    if color and E and E.SetBorderStyleColor then
        pcall(E.SetBorderStyleColor, frame, color.r, color.g, color.b, color.a or 1)
    end
end

local function Matches(stamp, style)
    if not stamp then return false end
    for _, key in ipairs(STYLE_FIELDS) do
        if stamp[key] ~= style[key] then return false end
    end
    return true
end

-- Apply one edge in place. The host renderer may show its owner, so restore hidden owners.
function ns.ApplyConfiguredBorder(frame)
    if not Owner(frame) then return false end
    local style = Configured()
    if not style then return false end
    local data = Layer(frame)
    if Matches(data.style, style) then return true end

    local shown = frame.IsShown and frame:IsShown()
    local rendered = ns.DrawConfiguredBorder(frame, style)
    if Plain(shown) and shown == false then frame:Hide() end
    if not rendered then return false end

    local stamp = data.style or {}
    for _, key in ipairs(STYLE_FIELDS) do stamp[key] = style[key] end
    data.style = stamp
    if data.tint then Recolor(frame, data.tint) end
    return true
end

-- Tint an existing edge, or restore its configured color when called without a tint.
function ns.SetConfiguredBorderColor(frame, r, g, b, a)
    local data = layers[frame]
    if not (data and data.style) then return false end
    if type(r) == "number" and type(g) == "number" and type(b) == "number" and Plain(r) and Plain(g) and Plain(b) then
        if not Plain(a) then return false end
        local tint = data.tint or {}
        tint.r, tint.g, tint.b, tint.a = r, g, b, a or 1
        data.tint = tint
    else
        data.tint = nil
    end
    Recolor(frame, data.tint or Configured())
    return true
end

local function FlatDivider(texture, owner, style, vertical, near)
    local E = _G.EllesmereUI
    local thickness = (E.PP and E.PP.mult or 1) * math.max(1, style.size)
    texture:SetColorTexture(style.r, style.g, style.b, style.a)
    texture:ClearAllPoints()
    if vertical then
        texture:SetPoint("TOP", owner, near and "TOPLEFT" or "TOPRIGHT")
        texture:SetPoint("BOTTOM", owner, near and "BOTTOMLEFT" or "BOTTOMRIGHT")
        texture:SetWidth(thickness)
    else
        texture:SetPoint("LEFT", owner, near and "TOPLEFT" or "BOTTOMLEFT")
        texture:SetPoint("RIGHT", owner, near and "TOPRIGHT" or "BOTTOMRIGHT")
        texture:SetHeight(thickness)
    end
end

local function DrawDivider(frame, axis, near, refresh)
    if not Owner(frame) or type(frame.CreateTexture) ~= "function" then return false end
    local record = Layer(frame)
    local divider = record[axis]
    if not refresh and divider and divider.near == near then return true end
    local style = Configured()
    if not style then return false end
    if not divider then
        divider = {texture = frame:CreateTexture(nil, "OVERLAY", nil, 7)}
        record[axis] = divider
    end
    local E, texture = _G.EllesmereUI, divider.texture
    local vertical = axis == "vertical"
    local native
    if vertical and style.texture ~= "solid" and E.GetBorderCompanion and E.PlaceBorderDividerV then
        local ok, art = pcall(E.GetBorderCompanion, style.texture, "sepV")
        if ok and art then
            native = pcall(E.PlaceBorderDividerV, texture, frame, near, true, style.texture, style.size,
                style.px, frame:GetEffectiveScale())
        end
    end
    if native then texture:SetVertexColor(style.r, style.g, style.b, style.a)
    else FlatDivider(texture, frame, style, vertical, near) end
    texture:Show()
    divider.near = near
    return true
end

-- Refresh already-owned borders and seams when their host style is edited.
function ns.RefreshConfiguredBorders()
    if InCombatLockdown and InCombatLockdown() then return end
    local style = Configured()
    local hide = _G.EllesmereUI and _G.EllesmereUI.HideBorderStyle
    for frame, record in pairs(layers) do
        if Owner(frame) then
            if record.style then
                if style then
                    ns.ApplyConfiguredBorder(frame)
                elseif hide then
                    hide(frame)
                    record.style = nil
                    record.hadBorder = true
                end
            elseif record.hadBorder and style then
                ns.ApplyConfiguredBorder(frame)
            end
            for _, axis in ipairs(DIVIDER_AXES) do
                local divider = record[axis]
                if divider then
                    if style then DrawDivider(frame, axis, divider.near, true)
                    else divider.texture:Hide() end
                end
            end
        end
    end
end

function ns.ApplyConfiguredDividerV(frame, iconOnRight)
    return DrawDivider(frame, "vertical", iconOnRight and true or false)
end

function ns.ApplyConfiguredDividerH(frame, atTop)
    return DrawDivider(frame, "horizontal", atTop and true or false)
end
