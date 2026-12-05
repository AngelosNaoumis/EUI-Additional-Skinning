local ADDON, ns = ...
local SPELLBOOK_PLATE = "spellbook-list-backplate"
local ACTION_HEIGHT = 22 -- the guides' text action buttons
local EDGE_DEPTH = 3 -- child levels searched for the button's highest frame
local guideButtons = setmetatable({}, {__mode = "k"}) -- button -> {id, host}
local styleHooked = false
local facade -- EllesmereUI's skin facade, for the edge colour

-- The edge grey: the palette's shade for control edges, so it follows EllesmereUI's panel colour.
local function EdgeColor(host)
    local r, g, b = ns.Palette.Shade(facade, "track")
    if host.r == r and host.g == g and host.b == b then return end
    host.r, host.g, host.b = r, g, b
    for i = 1, 4 do host[i]:SetColorTexture(r, g, b, 1) end
end

-- Lines with the window button style; the Game Menu style keeps its own inner border.
local function ShowEdges(entry)
    local shown = ns.ButtonStyle(entry.id) ~= "gamemenu"
    if entry.host:IsShown() ~= shown then entry.host:SetShown(shown) end
end

local function Restyle()
    for _, entry in pairs(guideButtons) do
        EdgeColor(entry.host)
        ShowEdges(entry)
    end
end

-- Four one-pixel grey lines just inside the button's edges, on a host frame above every child of
-- the button. Lines on the button's own layers sat below EllesmereUI's button background frame and
-- vanished; EllesmereUI's edge sits outside the button and overlapped its neighbours.
local function Edges(button)
    local offset = ns.HighestFrameLevel(button, EDGE_DEPTH) - button:GetFrameLevel() + 1
    local host = ns.CreateLayerHost(button, offset)
    host:SetAllPoints(button)
    local px
    for i = 1, 4 do
        local line = host:CreateTexture(nil, "OVERLAY")
        px = ns.PixelLine(line)
        host[i] = line
    end
    EdgeColor(host)
    host[1]:SetPoint("TOPLEFT"); host[1]:SetPoint("TOPRIGHT"); host[1]:SetHeight(px)
    host[2]:SetPoint("BOTTOMLEFT"); host[2]:SetPoint("BOTTOMRIGHT"); host[2]:SetHeight(px)
    host[3]:SetPoint("TOPLEFT"); host[3]:SetPoint("BOTTOMLEFT"); host[3]:SetWidth(px)
    host[4]:SetPoint("TOPRIGHT"); host[4]:SetPoint("BOTTOMRIGHT"); host[4]:SetWidth(px)
    return host
end

-- A guide action button keeps its own size; EllesmereUI's edge is hidden and one-pixel grey lines
-- are drawn inside its own edges instead (window button style only). C is the skin's context (C.H, C.S).
function ns.GuideActionButton(C, button, id)
    local H = C.H
    if not (H.Allowed(button) and H.Once(button, "guideActionButton")) then return end
    if not facade then
        facade = C.S
        if facade.OnLooksChanged then facade.OnLooksChanged(Restyle) end
    end
    local entry = {id = id, host = Edges(button)}
    guideButtons[button] = entry
    ns.SetNativeButtonBorderAlpha(button, 0)
    ShowEdges(entry)
    if not styleHooked then
        styleHooked = true
        if ns.RefreshButtonStyle then hooksecurefunc(ns, "RefreshButtonStyle", Restyle) end
    end
end

local function TextAction(frame)
    local label = frame.GetFontString and frame:GetFontString()
    local height = frame:GetHeight()
    return label ~= nil and ns.PlainNumber(height) and math.abs(height - ACTION_HEIGHT) < 0.5
end

local function NativeArt(frame, parent)
    return frame.backplate or frame.band or frame.active or (parent and parent.home == frame)
end

local function ReadableRegions(H, frame)
    for _, region in ipairs(H.Regions(frame)) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then H.Readable(region) end
    end
end

function ns.DefineFieldGuide(id, target)
    ns.DefineSkin(id, function()
        ns.Skin(id, {
            available = function() return _G[id] ~= nil end,
            build = function(C)
                local H, S = C.H, C.S
                local popups = setmetatable({}, {__mode = "k"})
                local actions = setmetatable({}, {__mode = "k"})

                local function Discover()
                    local main = _G[target.journal]
                    if H.Allowed(main) then H.InsetPortraitContainer(main) end
                    C.AddRoot(main, "window")
                    C.AddRoot(_G[target.export], "window")
                    for _, name in ipairs(target.popups) do
                        local frame = _G[name]
                        if H.Allowed(frame) then
                            popups[frame] = true
                            H.FloatingPanel(frame, "hud")
                            C.AddRoot(frame)
                        end
                    end
                end

                local function Visit(_, frame, kind)
                    ReadableRegions(H, frame)
                    if popups[frame] then return true end
                    local parent = frame.GetParent and frame:GetParent()
                    if kind == "Button" or (target.checkbox and kind == "CheckButton") then
                        if parent and (parent.CloseButton == frame or (target.checkbox and parent.closeButton == frame)) then
                            S.CloseButton(frame)
                            return true
                        end
                        if NativeArt(frame, parent) or (target.keep and target.keep(frame, parent, kind)) then
                            return true
                        end
                        if kind == "Button" and TextAction(frame) then actions[frame] = true end
                    end
                    if frame.text and parent and parent.header == frame and H.Once(frame, "plate") then
                        for _, region in ipairs(H.Regions(frame)) do
                            local atlas = region.GetAtlas and region:GetAtlas()
                            if not (issecretvalue and issecretvalue(atlas)) and atlas == SPELLBOOK_PLATE then
                                H.Fade(region)
                            end
                        end
                    end
                    if kind == "Frame" and frame.GetBackdrop and H.Once(frame, "backdrop") then
                        local backdrop = frame:GetBackdrop()
                        if backdrop and backdrop.bgFile then H.ThinBackdrop(frame) end
                    end
                end

                return {
                    setup = function()
                        local guide = _G[id]
                        for _, method in ipairs(target.methods) do H.Hook(guide, method, C.refresh) end
                    end,
                    before = Discover,
                    after = function()
                        for button in pairs(actions) do
                            actions[button] = nil
                            ns.GuideActionButton(C, button, id)
                        end
                        if target.after then target.after(C) end
                    end,
                    visit = Visit,
                }
            end,
        })
    end)
end
