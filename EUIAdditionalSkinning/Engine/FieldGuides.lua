local ADDON, ns = ...
local SPELLBOOK_PLATE = "spellbook-list-backplate"
local NATIVE_ACTION_HEIGHT = 22
local ACTION_HEIGHT = 18
local EDGE_ALPHA = 0
local lines = setmetatable({}, {__mode = "k"})
local styleHooked = false

local function ShowLines(set)
    local compact = ns.SkinSetting(set.id, "compactButtons", true)
    local shown = compact and ns.ButtonStyle(set.id) ~= "gamemenu"
    for i = 1, 4 do
        if set[i]:IsShown() ~= shown then set[i]:SetShown(shown) end
    end
end

local function RestyleLines(id)
    for button, set in pairs(lines) do
        if id == nil or set.id == id then
            local compact = ns.SkinSetting(set.id, "compactButtons", true)
            button:SetHeight(compact and ACTION_HEIGHT or NATIVE_ACTION_HEIGHT)
            ns.SetNativeButtonBorderAlpha(button, compact and EDGE_ALPHA or 1)
            ShowLines(set)
        end
    end
end

-- One screen pixel in the button's units, never less: a plain 1 can be under a pixel at
-- EllesmereUI's pixel-perfect scale and round away on some buttons.
local function OnePixel(button)
    local scale = button.GetEffectiveScale and button:GetEffectiveScale()
    if PixelUtil and type(PixelUtil.GetNearestPixelSize) == "function" and ns.PlainNumber(scale) then
        return PixelUtil.GetNearestPixelSize(1, scale, 1)
    end
    return 1
end

local function EnsureLines(button, id)
    local set = lines[button]
    if not set then
        set = {id = id}
        local px = OnePixel(button)
        -- 1px black lines on the button's own edges, as on GearQuest's buttons.
        for i = 1, 4 do
            set[i] = button:CreateTexture(nil, "BORDER", nil, 7)
            set[i]:SetColorTexture(0, 0, 0, 1)
            if set[i].SetSnapToPixelGrid then set[i]:SetSnapToPixelGrid(true) end
            if set[i].SetTexelSnappingBias then set[i]:SetTexelSnappingBias(0) end
        end
        set[1]:SetPoint("TOPLEFT"); set[1]:SetPoint("TOPRIGHT"); set[1]:SetHeight(px)
        set[2]:SetPoint("BOTTOMLEFT"); set[2]:SetPoint("BOTTOMRIGHT"); set[2]:SetHeight(px)
        set[3]:SetPoint("TOPLEFT"); set[3]:SetPoint("BOTTOMLEFT"); set[3]:SetWidth(px)
        set[4]:SetPoint("TOPRIGHT"); set[4]:SetPoint("BOTTOMRIGHT"); set[4]:SetWidth(px)
        lines[button] = set
    end
    ShowLines(set)
    if not styleHooked then
        styleHooked = true
        if ns.RefreshButtonStyle then hooksecurefunc(ns, "RefreshButtonStyle", RestyleLines) end
    end
end

-- Style a guide action button at compact 18px height when enabled, synced to configured borders and button style.
function ns.CompactGuideButton(H, button, id)
    if not (H.Allowed(button) and H.Once(button, "compactGuideButton")) then return end
    local compact = ns.SkinSetting(id, "compactButtons", true)
    button:SetHeight(compact and ACTION_HEIGHT or NATIVE_ACTION_HEIGHT)
    ns.SetNativeButtonBorderAlpha(button, compact and EDGE_ALPHA or 1)
    EnsureLines(button, id)
end

local function TextAction(frame)
    local label = frame.GetFontString and frame:GetFontString()
    local height = frame:GetHeight()
    return label ~= nil and ns.PlainNumber(height) and math.abs(height - NATIVE_ACTION_HEIGHT) < 0.5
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
    ns.RegisterSkinSettings(id, {
        {
            title = "LAYOUT",
            rows = {
                {
                    type = "toggle", key = "compactButtons", default = true,
                    text = "Compact Action Buttons",
                    tooltip = "Shrink guide panel buttons to 18px with a tight hairline border.",
                    apply = function() RestyleLines(id) end,
                },
            },
        },
    })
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
