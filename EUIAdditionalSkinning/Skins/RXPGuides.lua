local ADDON, ns = ...

local function DefineSkin()
    local P = ns.Palette
    local white = "Interface\\Buttons\\WHITE8X8"
    local panel = {bgFile = white, edgeFile = white, edgeSize = 1}
    local row = {bgFile = white}
    local painting = false

    -- Keep RestedXP's own backdrop regions so icons and interactive children stay intact.
    local function Paint(C, frame, shade, isRow)
        if not (C.H.Allowed(frame) and frame.SetBackdrop and frame.SetBackdropColor) then return end
        local r, g, b, alpha = P.Panel(C.S)
        painting = true
        local style = isRow and row or panel
        if frame.backdropInfo ~= style and frame:GetBackdrop() ~= style then frame:SetBackdrop(style) end
        if not isRow then frame:SetBackdropBorderColor(P.ShadeOf("line", r, g, b)) end
        if isRow and frame:IsMouseOver() then
            r, g, b = P.ShadeOf("selected", P.Accent(C.S))
        elseif shade then
            r, g, b = P.ShadeOf(shade, r, g, b)
        end
        frame:SetBackdropColor(r, g, b, alpha or 1)
        painting = false
        if C.H.Once(frame, "guidePaint") then
            C.H.Hook(frame, "SetBackdrop", function()
                if not painting then C.refresh() end
            end)
            C.H.Hook(frame, "SetBackdropColor", function()
                if not painting then
                    C.Defer(frame, function() Paint(C, frame, shade, isRow) end)
                end
            end)
        end
    end

    local function Watch(C, container)
        if not C.H.Allowed(container) then return end
        C.H.Hook(container, "SetHeight", C.refresh)
        C.H.Script(container, "OnShow", C.refresh)
    end

    ns.SkinModule("RXPGuides", {
        available = function()
            -- Unlike the auction tabs, the standalone guide has no Blizzard host.
            local profile = ns.EUI.Call("GetActiveProfileData")
            local look = ns.EUI.Call("ProfileWindowSkinLook", profile, ns.EUI.Setting("fonts"))
            if not look then
                local slots = ns.EUI.Setting("windowSkinStyleSlots")
                look = type(slots) == "table" and slots.active
            end
            return _G.RXPFrame ~= nil and look ~= "classic"
        end,
        install = function(C)
            local root = _G.RXPFrame
            C.H.Script(root, "OnShow", C.refresh)
            C.H.Hook(root, "UpdateSubTheme", C.refresh)
            C.H.Hook(root, "UpdateTheme", C.refresh)
        end,
        refresh = function(C)
            local root = _G.RXPFrame
            if not C.H.Allowed(root) then return end
            if ns.SkinFeature("RXPGuides", "guide") then
                Paint(C, root.BottomFrame, "canvas")
                Paint(C, root.GuideName, "raised")
                Paint(C, root.Footer, "raised")
                if root.GuideName then C.H.Fade(root.GuideName.bg) end
                if root.Footer then C.H.Fade(root.Footer.bg) end
                local list = root.ScrollChild
                Watch(C, list)
                if list and list.framePool then
                    for _, line in ipairs(list.framePool) do Paint(C, line, "raised", true) end
                end
            end
            if ns.SkinFeature("RXPGuides", "steps") then
                local steps = root.CurrentStepFrame
                Watch(C, steps)
                if steps and steps.framePool then
                    for _, step in ipairs(steps.framePool) do
                        Paint(C, step)
                        Paint(C, step.number, "control")
                    end
                end
            end
        end,
    })
end
ns.DefineSkin("RXPGuides", DefineSkin)
