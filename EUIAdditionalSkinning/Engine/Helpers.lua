local ADDON, ns = ...

local function AceCheckColors(S)
    local pr, pg, pb = 0.06, 0.06, 0.06
    if S.GetPanelColor then
        local r, g, b = S.GetPanelColor()
        if ns.PlainNumber(r) and ns.PlainNumber(g) and ns.PlainNumber(b) then
            pr, pg, pb = r, g, b
        end
    end
    -- Fill (darker than the panel), then edge (lighter); no tables, as this runs every pass.
    return math.max(0.01, pr * 0.32), math.max(0.01, pg * 0.32), math.max(0.01, pb * 0.32),
        math.min(1, pr + 0.18), math.min(1, pg + 0.18), math.min(1, pb + 0.18)
end

-- Register building-block helpers on H for each skin instance.
function ns.AddSkinHelpers(H, S, module)
    local skinId = module and module.id
    local once, glyphs, squared, squaring, pooled, aceChecks = {}, {}, {}, {}, {}, {}

    function H.Once(f, key)
        local done = once[f]
        if not done then done = {}; once[f] = done end
        if done[key] then return false end
        done[key] = true
        return true
    end

    function H.Pixel(f)
        if PixelUtil and f.GetEffectiveScale then return PixelUtil.GetNearestPixelSize(1, f:GetEffectiveScale(), 1) end
        return 1
    end

    function H.Shift(f, dx, dy)
        local points = {}
        for index = 1, f:GetNumPoints() do points[index] = {f:GetPoint(index)} end
        f:ClearAllPoints()
        for _, p in ipairs(points) do f:SetPoint(p[1], p[2], p[3], (p[4] or 0) + dx, (p[5] or 0) + dy) end
    end

    function H.Artwork(f)
        local artwork = {}
        for _, region in ipairs(H.Regions(f)) do
            if region.GetTexture and region.GetDrawLayer then
                local layer = region:GetDrawLayer()
                if layer == "ARTWORK" or layer == "OVERLAY" then artwork[region] = region:GetAlpha() end
            end
        end
        return artwork
    end

    -- Lift dark ink drawn for light parchment onto readable EUI tones without overriding colored labels.
    function H.Readable(text)
        if not text or not text.GetTextColor or not text.SetTextColor then return end
        local r, g, b, a = text:GetTextColor()
        if not (ns.PlainNumber(r) and ns.PlainNumber(g) and ns.PlainNumber(b) and (a == nil or ns.PlainNumber(a))) then
            return
        end
        if r * 0.299 + g * 0.587 + b * 0.114 >= 0.3 then return end
        local high, low = math.max(r, g, b), math.min(r, g, b)
        if high - low < 0.2 or high <= 0 then text:SetTextColor(1, 1, 1, a); return end
        r, g, b = r / high, g / high, b / high
        text:SetTextColor(r + (1 - r) * 0.4, g + (1 - g) * 0.4, b + (1 - b) * 0.4, a)
    end

    function H.Strip(f)
        if not H.Allowed(f) or not H.Once(f, "strip") then return end
        local artwork = H.Artwork(f)
        S.Inset(f)
        for region, alpha in pairs(artwork) do region:SetAlpha(alpha) end
        if f.SetBackdrop then f:SetBackdrop(nil) end
    end

    function H.ScrollBar(bar)
        if not H.Allowed(bar) then return end
        if bar.GetThumbTexture then H.LegacySlider(bar); return end
        if H.Once(bar, "trim") then
            for _, region in ipairs(H.Regions(bar)) do if region.GetTexture then H.Fade(region) end end
            if H.Allowed(bar.Background) then
                for _, region in ipairs(H.Regions(bar.Background)) do if region.GetTexture then H.Fade(region) end end
            end
        end
        S.ScrollBar(bar)
    end

    function H.Glyph(button)
        if glyphs[button] or not (H.Allowed(button) and button.CreateTexture) then return glyphs[button] end
        if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo("UI-RefreshButton") then return end
        for _, region in ipairs(H.Regions(button)) do if H.Texture(region) then H.Fade(region) end end
        local glyph = button:CreateTexture(nil, "OVERLAY")
        glyph:SetAtlas("UI-RefreshButton", false); glyph:SetSize(16, 16); glyph:SetPoint("CENTER")
        glyph:SetDesaturated(true); glyph:SetVertexColor(1, 1, 1, 0.9)
        glyphs[button] = glyph
        H.Script(button, "OnEnter", function() glyph:SetVertexColor(1, 1, 1, 1) end)
        H.Script(button, "OnLeave", function() glyph:SetVertexColor(1, 1, 1, 0.9) end)
        return glyph
    end

    local function Square(f, icon, inset)
        if squaring[f] then return end
        squaring[f] = true
        if icon.GetNumMaskTextures then
            for index = icon:GetNumMaskTextures(), 1, -1 do icon:RemoveMaskTexture(icon:GetMaskTexture(index)) end
        end
        if f.IconMask and f.IconMask.Hide then f.IconMask:Hide() end
        icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", inset, -inset); icon:SetPoint("BOTTOMRIGHT", -inset, inset)
        S.SquareIcon(icon, f)
        squaring[f] = nil
    end

    function H.Squared(f, icon, inset)
        inset = inset or 2
        if not squared[f] then
            squared[f] = true
            if f.GetNormalTexture and f:GetNormalTexture() then H.Fade(f:GetNormalTexture()) end
            for _, method in ipairs({"SetTexture", "SetAtlas", "AddMaskTexture", "SetTexCoord", "SetAllPoints"}) do
                H.Hook(icon, method, function() Square(f, icon, inset) end)
            end
        end
        Square(f, icon, inset)
    end

    function H.Pooled(box, styleRow)
        if not (H.Allowed(box) and box.ForEachFrame) or pooled[box] then return end
        pooled[box] = true
        H.Hook(box, "Update", function() box:ForEachFrame(styleRow) end)
    end

    function H.Ace(f, refresh)
        local widget = f.obj
        if not (type(widget) == "table" and widget.frame == f) then return false end
        if widget.type == "Dropdown" and H.Allowed(widget.dropdown) then
            S.Dropdown(widget.dropdown)
            if H.Allowed(widget.button) then
                for _, region in ipairs(H.Regions(widget.button)) do if region.GetTexture then H.Fade(region) end end
            end
            return true
        end
        if widget.type == "CheckBox" and widget.checkbg and widget.check then
            local fr, fg, fb, er, eg, eb = AceCheckColors(S)
            widget.checkbg:SetColorTexture(fr, fg, fb, 1)
            local r, g, b = S.GetAccentColor()
            if widget.disabled then widget.check:SetVertexColor(0.5, 0.5, 0.5, 1)
            else widget.check:SetVertexColor(r, g, b, 1) end
            local edges = aceChecks[f]
            if not edges and f.CreateTexture then
                edges = {}
                aceChecks[f] = edges
                for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
                    local edge = f:CreateTexture(nil, "ARTWORK")
                    if side == "TOP" or side == "BOTTOM" then
                        edge:SetPoint(side .. "LEFT", widget.checkbg, side .. "LEFT")
                        edge:SetPoint(side .. "RIGHT", widget.checkbg, side .. "RIGHT")
                        edge:SetHeight(1)
                    else
                        edge:SetPoint("TOP" .. side, widget.checkbg, "TOP" .. side)
                        edge:SetPoint("BOTTOM" .. side, widget.checkbg, "BOTTOM" .. side)
                        edge:SetWidth(1)
                    end
                    edges[#edges + 1] = edge
                end
                if refresh then H.Hook(widget, "SetType", refresh); H.Hook(widget, "SetDisabled", refresh) end
            end
            if edges then
                for _, edge in ipairs(edges) do
                    edge:SetColorTexture(er, eg, eb, 1)
                end
            end
            H.Font(widget.text)
            return true
        end
        return false
    end

    local thin, toggles, portraits, grips = {}, {}, {}, {}
    local BUTTON_TEXTURES = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}

    function H.ThinBackdrop(f)
        if not H.Allowed(f) or not f.SetBackdrop or not f.GetBackdrop then return end
        local backdrop = f:GetBackdrop()
        if not backdrop then return end
        if backdrop.edgeFile == "Interface/Buttons/WHITE8X8" and backdrop.edgeSize == 1 then return end
        local color = f.GetBackdropColor and {f:GetBackdropColor()}
        local border = f.GetBackdropBorderColor and {f:GetBackdropBorderColor()}
        f:SetBackdrop({
            bgFile = backdrop.bgFile,
            edgeFile = "Interface/Buttons/WHITE8X8",
            edgeSize = 1,
            insets = {left = 1, right = 1, top = 1, bottom = 1},
        })
        local unpack = unpack or table.unpack
        if color and f.SetBackdropColor then f:SetBackdropColor(unpack(color)) end
        if border and f.SetBackdropBorderColor then f:SetBackdropBorderColor(unpack(border)) end
        if not thin[f] then
            thin[f] = true
            H.Hook(f, "SetBackdrop", function(_, value) if value then H.ThinBackdrop(f) end end)
        end
    end

    function H.Selection(f, selected)
        if not H.Allowed(f) then return end
        if not f.euiSelection and f.CreateTexture then
            local fill = f:CreateTexture(nil, "BACKGROUND", nil, 6)
            fill:SetAllPoints(f); f.euiSelection = fill
        end
        H.Action(f, {"icon", "Icon", "euiSelection"})
        if f.euiSelection then
            local r, g, b = S.GetAccentColor()
            f.euiSelection:SetColorTexture(r, g, b, selected and 0.2 or 0)
        end
    end

    function H.Toggle(f, expanded)
        if not H.Allowed(f) then return end
        H.Action(f)
        local text = toggles[f]
        if not text and f.CreateFontString then
            text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); toggles[f] = text
            text:SetPoint("CENTER")
        end
        if text then
            H.Font(text, 1, 1, 1)
            text:SetText(expanded and "-" or "+")
        end
        for _, getter in ipairs(BUTTON_TEXTURES) do
            local t = f[getter] and f[getter](f)
            if t then H.Fade(t) end
        end
    end

    function H.Portrait(f, player, size)
        if not H.Allowed(f) or (InCombatLockdown and InCombatLockdown()) then return end
        local pc = f.PortraitContainer
        local original = pc and pc.portrait or f.Portrait or f.portrait
        if type(original) == "table" and not original.GetTexture then original = original.portrait end
        if not original or not original.GetTexture or not f.CreateTexture then return end
        local entry = portraits[f]
        if not entry then
            local icon = f:CreateTexture(nil, "OVERLAY", nil, 6)
            size = size or 28
            icon:SetSize(size, size)
            icon:SetPoint("TOPLEFT", f, "TOPLEFT", 8, size < 25 and -math.floor((25 - size) / 2) or -6)
            entry = {icon = icon}; portraits[f] = entry
        end
        if player and SetPortraitTexture then SetPortraitTexture(entry.icon, "player")
        else entry.icon:SetTexture(original:GetTexture()) end
        entry.icon:SetAlpha(1)
        S.SquareIcon(entry.icon, f)
        if player and entry.icon.SetTexCoord then entry.icon:SetTexCoord(0.2, 0.8, 0.2, 0.8) end
        if pc and pc.GetRegions then
            for _, t in ipairs(H.Regions(pc)) do if t.GetTexture then H.Fade(t) end end
        end
        H.Fade(original)
        return entry.icon
    end

    local BACKDROP_EDGES = {"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner",
        "TopRightCorner", "BottomLeftCorner", "BottomRightCorner"}

    function H.FloatingPanel(frame)
        if not H.Allowed(frame) then return end
        if ns.HasConfiguredBorder and ns.HasConfiguredBorder(skinId) then
            S.Panel(frame, {noBorder = true})
            ns.ApplyConfiguredBorder(frame, skinId)
        else
            S.Panel(frame)
        end
        H.Fade(frame.Center)
        for _, key in ipairs(BACKDROP_EDGES) do H.Fade(frame[key]) end
    end

    function H.InsetPortraitContainer(frame)
        local insetX, insetY = 8, -8
        local portrait = frame and frame.PortraitContainer
        if not (portrait and portrait.GetPoint and portrait.GetNumPoints
            and portrait.ClearAllPoints and portrait.SetPoint) then return end
        local point, relative, relativePoint, x, y = portrait:GetPoint(1)
        if portrait:GetNumPoints() == 1 and point == "TOPLEFT" and relative == frame
            and relativePoint == "TOPLEFT" and x == insetX and y == insetY then return end
        portrait:ClearAllPoints()
        portrait:SetPoint("TOPLEFT", frame, "TOPLEFT", insetX, insetY)
    end

    function H.Resize(f, force)
        if not H.Allowed(f) then return end
        local found = force
        for _, region in ipairs(H.Regions(f)) do
            local path = region.GetTexture and region:GetTexture()
            if region.GetTexture and (force or (type(path) == "string" and path:find("SizeGrabber"))) then
                H.Fade(region); found = true
            end
        end
        if not found and not grips[f] then return end
        if not grips[f] and f.CreateFontString then
            local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); label:SetPoint("BOTTOMRIGHT", -2, 2)
            H.Font(label, 0.65, 0.65, 0.68)
            label:SetText("+"); grips[f] = label
        end
        if grips[f] then H.Font(grips[f], 0.65, 0.65, 0.68) end
    end
end
