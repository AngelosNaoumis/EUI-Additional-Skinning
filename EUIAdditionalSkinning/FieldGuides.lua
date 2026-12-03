local ADDON, ns = ...
local SPELLBOOK_PLATE = "spellbook-list-backplate"
-- UIPanelButtonTemplate is 22 high; with EUI's small button font the edge sat far from the label.
local NATIVE_ACTION_HEIGHT = 22
local ACTION_HEIGHT = 18
-- EUI's window-button edge sits outside the face with a wide margin, so it is hidden. In its
-- place, as on GearQuest's buttons: four 1px black lines on the button's own edges. The Game Menu
-- button style draws its own border inside the button and gets no lines.
local EDGE_ALPHA = 0
local LINE_R, LINE_G, LINE_B, LINE_A = 0, 0, 0, 1
local lines = setmetatable({}, {__mode = "k"}) -- button -> {four textures, id = skin}
local styleHooked = false

local function PlainNumber(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

-- Show the lines unless the skin's buttons use the Game Menu style.
local function ShowLines(set)
    local shown = ns.ButtonStyle(set.id) ~= "gamemenu"
    for i = 1, 4 do
        if set[i]:IsShown() ~= shown then set[i]:SetShown(shown) end
    end
end

local function RestyleLines(id)
    for _, set in pairs(lines) do
        if id == nil or set.id == id then ShowLines(set) end
    end
end

local function Lines(button, id)
    local set = {id = id}
    for i = 1, 4 do
        local line = button:CreateTexture(nil, "BORDER", nil, 7)
        line:SetColorTexture(LINE_R, LINE_G, LINE_B, LINE_A)
        set[i] = line
    end
    set[1]:SetPoint("TOPLEFT"); set[1]:SetPoint("TOPRIGHT"); set[1]:SetHeight(1)
    set[2]:SetPoint("BOTTOMLEFT"); set[2]:SetPoint("BOTTOMRIGHT"); set[2]:SetHeight(1)
    set[3]:SetPoint("TOPLEFT"); set[3]:SetPoint("BOTTOMLEFT"); set[3]:SetWidth(1)
    set[4]:SetPoint("TOPRIGHT"); set[4]:SetPoint("BOTTOMRIGHT"); set[4]:SetWidth(1)
    lines[button] = set
    ShowLines(set)
    -- The button style can change without a reload.
    if not styleHooked then
        styleHooked = true
        hooksecurefunc(ns, "RefreshButtonStyle", RestyleLines)
    end
end

-- A text action button at the compact height, EUI's wide edge swapped for 1px black lines on its
-- own edges. Once per button.
function ns.CompactGuideButton(H, button, id)
    if H.Allowed(button) and H.Once(button, "compactGuideButton") then
        button:SetHeight(ACTION_HEIGHT)
        ns.SetNativeButtonBorderAlpha(button, EDGE_ALPHA)
        Lines(button, id)
    end
end

local function TextAction(frame)
    local label = frame.GetFontString and frame:GetFontString()
    local height = frame:GetHeight()
    return label ~= nil and PlainNumber(height) and math.abs(height - NATIVE_ACTION_HEIGHT) < 0.5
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
                local compact = setmetatable({}, {__mode = "k"})

                local function Discover()
                    local main = _G[target.journal]
                    if H.Allowed(main) then H.InsetPortraitContainer(main) end
                    C.AddRoot(main, "window")
                    C.AddRoot(_G[target.export], "window")
                    for _, name in ipairs(target.popups) do
                        local frame = _G[name]
                        if H.Allowed(frame) then
                            popups[frame] = true
                            H.FloatingPanel(frame)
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
                        if kind == "Button" and TextAction(frame) then compact[frame] = true end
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
                    -- Compact after the walk, once EUI has drawn the button's edge.
                    after = function()
                        for button in pairs(compact) do
                            compact[button] = nil
                            ns.CompactGuideButton(H, button, id)
                        end
                        if target.after then target.after(C) end
                    end,
                    visit = Visit,
                }
            end,
        })
    end)
end
