local ADDON, ns = ...
ns.PanelSources = setmetatable({}, {__mode = "k"})

local EVENTS = {"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD"}
local NO_ROOTS = {}

-- Older adapters supply a scoped visitor. They share the same session and queue
-- as window skins, while retaining their immediate, targeted redraw callbacks.
function ns.RegisterScopedSkin(id, label, config)
    ns.RegisterModule(id, label, config.available, function(S, module)
        if config.softBorders then S = ns.CreateSoftSkin(S, module, config.borderlessButtons) end
        if config.preserveTextColors or config.font then
            local font, original = S.Font, S
            S = setmetatable({Font = function(text, r, g, b)
                if config.font then return config.font(original, text, r, g, b) end
                if r == nil and text.GetTextColor then
                    local cr, cg, cb, ca = text:GetTextColor()
                    font(text, cr, cg, cb)
                    text:SetTextColor(cr, cg, cb, ca)
                else font(text, r, g, b) end
            end}, {__index = S})
        end
        ns.StartSkinSession(id, S, module, function(C)
            local H, refresh = C.H, C.refresh
            local styled, panels = {}, {}
            function C.MenuOwner(owner)
                if ns.BindPopupOwner then ns.BindPopupOwner(S, module, owner) end
            end
            local function PaintPanel(f, why)
                if not H.Allowed(f) then return end
                if panels[f] then
                    if f.SetBackdrop then f:SetBackdrop(nil) end
                    return
                end
                panels[f] = true
                ns.PanelSources[f] = id .. " " .. (why or "skin")
                -- Keep foreground artwork and icons when replacing panel backgrounds.
                local keep = {}
                for _, r in ipairs({f:GetRegions()}) do
                    if r.GetTexture and r.GetDrawLayer and r:GetDrawLayer() ~= "BACKGROUND" and r:GetDrawLayer() ~= "BORDER" then
                        keep[r] = r:GetAlpha()
                    end
                end
                S.Panel(f, config.panelOptions)
                for r, a in pairs(keep) do r:SetAlpha(a) end
                if f.SetBackdrop then
                    f:SetBackdrop(nil)
                    H.Hook(f, "SetBackdrop", function(_, value) if value then refresh() end end)
                end
            end
            C.Panel = PaintPanel
            local CLOSE_KEYS = {"CloseButton", "closeButton"}
            local function FontRegions(...)
                for index = 1, select("#", ...) do H.Font((select(index, ...))) end
            end
            local function Visit(f, kind)
                if kind == "Frame" and type(f.initialize) == "function" then C.MenuOwner(f) end
                if config.visit and config.visit(C, f, kind, refresh) then return true end
                if kind == "Button" and f.GetParent and styled[f:GetParent()] and f.GetPoint
                    and not (f.GetFontString and f:GetFontString()) then
                    local point, _, _, x, y = f:GetPoint(1)
                    local w, h = f:GetWidth(), f:GetHeight()
                    if point == "TOPRIGHT" and x and y and math.abs(x) <= 8 and math.abs(y) <= 8
                        and w >= 18 and w <= 36 and h >= 18 and h <= 36 then
                        S.CloseButton(f); return true
                    end
                end
                for _, key in ipairs(CLOSE_KEYS) do
                    if H.Allowed(f[key]) then S.CloseButton(f[key]) end
                end
                if H.Allowed(f.NineSlice) then
                    S.FadeNineSlice(f.NineSlice)
                    if f.Bg then H.Fade(f.Bg) end
                end
                if H.Allowed(f.ScrollBar) then S.ScrollBar(f.ScrollBar) end
                if H.Allowed(f.scrollbar) then S.ScrollBar(f.scrollbar) end
                if f.Inset and H.Allowed(f.Inset) then PaintPanel(f.Inset, "Inset") end
                -- A NineSlice is border art (faded above), never a panel: PortraitFrameTemplate lays it
                -- hundreds of levels up, so a panel there covered the whole window (Attune; local change).
                local owner = f.GetParent and f:GetParent()
                if kind == "Frame" and config.panels ~= false and not f.icon and not f.Icon
                    and f.GetBackdrop and not styled[f] and not (owner and owner.NineSlice == f) then
                    local backdrop = f:GetBackdrop()
                    if backdrop and backdrop.bgFile and not backdrop.bgFile:lower():find("icons") then PaintPanel(f, "backdrop") end
                end
                FontRegions(f:GetRegions())
                -- Output text panes keep their existing scrolling/selection geometry.
                if kind == "EditBox" and f.IsMultiLine and f:IsMultiLine() then
                    if f.SetFont and S.GetFont then
                        local _, size = f:GetFont()
                        local font, flags = S.GetFont()
                        f:SetFont(font, size or 12, flags or "")
                    end
                    H.Script(f, "OnShow", refresh)
                    return true
                end
                if kind == "Button" and not f.icon and not f.Icon and not f.itemId and not f.itemID and not f.spellId then
                    local text = (f.GetFontString and f:GetFontString()) or f.Text or f.text
                    if text and text.GetObjectType and text:GetObjectType() == "FontString" then
                        S.Button(f, {"Text", "text"})
                        if S.StateButtonLabel then S.StateButtonLabel(f) end
                        if f.SetBackdrop then f:SetBackdrop(nil) end
                    end
                end
                if kind == "Button" and (f.icon or f.Icon) and f.GetWidth and f:GetWidth() == f:GetHeight() then
                    S.Button(f, {"icon", "Icon", "Count", "IconBorder", "Cooldown"})
                end
                -- AceGUI dropdowns and checkboxes wrap their actual control (Helpers.lua H.Ace).
                H.Ace(f, refresh)
            end
            function C.RefreshControlsNow(root, exclude)
                C.WalkNow(root, Visit, exclude)
            end

            local shown = config.immediateShow and C.RefreshNow or refresh
            return {events = EVENTS, render = function()
                if config.hooks then config.hooks(C, refresh) end
                for _, target in ipairs(config.roots(C) or NO_ROOTS) do
                    local frame = target.frame or target
                    if H.Allowed(frame) then
                        if target.mode ~= "controls" and not styled[frame] then
                            styled[frame] = true
                            H.Shell(frame, shown, target.options)
                            H.Hook(frame, "SetBackdrop", function(_, backdrop)
                                if backdrop then refresh() end
                            end)
                        end
                        if styled[frame] and frame.SetBackdrop then frame:SetBackdrop(nil) end
                        H.Script(frame, "OnShow", shown)
                        C.WalkVisible(frame, Visit, target.exclude)
                    end
                end
            end}
        end)
    end)
end

function ns.SkinRoots(names, options)
    local result = {}
    for _, name in ipairs(names) do
        if _G[name] then result[#result + 1] = {frame = _G[name], options = options} end
    end
    return result
end
