local ADDON, ns = ...

-- Art helpers on H: fades, fonts, shells, icons, portraits, backdrops and floating panels.
local Palette = ns.Palette
-- H.Portrait: the icon size, its left inset, and the frame height it is centred in when smaller.
local PORTRAIT_SIZE, PORTRAIT_LEFT, PORTRAIT_ROW, PORTRAIT_TOP = 28, 8, 25, -6

-- One screen pixel in the units of region (a frame, or a texture: then its parent's scale), for
-- lines and gaps that must be exactly one pixel, like EllesmereUI's borders: Blizzard's pixel
-- size (PixelUtil) divided by the region's effective scale. Read it when the line is drawn; 1
-- (one UI unit) when either is not known.
function ns.OnePixel(region)
    local factor = PixelUtil and type(PixelUtil.GetPixelToUIUnitFactor) == "function"
        and PixelUtil.GetPixelToUIUnitFactor()
    if not ns.PlainNumber(factor) or factor <= 0 then return 1 end
    local scaled = region
    if scaled and not scaled.GetEffectiveScale and scaled.GetParent then scaled = scaled:GetParent() end
    local scale = scaled and scaled.GetEffectiveScale and scaled:GetEffectiveScale()
    if not ns.PlainNumber(scale) or scale <= 0 then return 1 end
    return factor / scale
end

-- Prepare texture as a one-pixel line and return its width (ns.OnePixel). Pixel-grid snapping is
-- turned off, as on EllesmereUI's own edges: with it, a one-pixel line at a fractional position
-- can round to nothing and vanish.
function ns.PixelLine(texture)
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    return ns.OnePixel(texture)
end

function ns.AddArtHelpers(H, S, module)
    local skinId = module and module.id
    local faded, shells, squared, squaring = {}, {}, {}, {}
    local thin, portraits = {}, {}

    -- Keep texture alpha at 0 without calling Hide() on another addon's artwork.
    function H.Fade(texture)
        local kind = type(texture)
        if (kind ~= "table" and kind ~= "userdata") or type(texture.SetAlpha) ~= "function" then return end
        if not texture.GetAlpha or texture:GetAlpha() ~= 0 then texture:SetAlpha(0) end
        if faded[texture] then return end
        faded[texture] = true
        local lock = false
        H.Hook(texture, "SetAlpha", function(_, value)
            if value == 0 or lock then return end
            lock = true; texture:SetAlpha(0); lock = false
        end)
    end

    -- Apply EUI font and optional text color only when not already matching.
    function H.Font(text, r, g, b)
        if not (H.Allowed(text) and text:GetObjectType() == "FontString") then return end
        if S.GetFont and text.GetFont then
            local path, flags = S.GetFont()
            local current, _, currentFlags = text:GetFont()
            if path and current == path and (currentFlags or "") == (flags or "") then
                if r == nil then return end
                local cr, cg, cb = text:GetTextColor()
                if cr == r and cg == g and cb == b then return end
            end
        end
        S.Font(text, r, g, b)
    end

    function H.Icon(f)
        return H.Texture(f.icon) or H.Texture(f.Icon)
    end

    -- Apply EUI window shell once per frame and hook OnShow to refresh.
    function H.Shell(f, refresh, options)
        if not H.Allowed(f) then return end
        if not shells[f] then
            shells[f] = true
            local icons = {}
            for _, region in ipairs(H.Regions(f)) do
                if region.GetTexture then
                    local path = region:GetTexture()
                    if type(path) == "string" and path:lower():find("interface[/\\]icons") then
                        icons[region] = region:GetAlpha()
                    end
                end
            end
            S.Shell(f, options)
            for region, alpha in pairs(icons) do region:SetAlpha(alpha) end
            if f.SetBackdrop then f:SetBackdrop(nil) end
            if f.NineSlice then S.FadeNineSlice(f.NineSlice) end
        end
        H.Script(f, "OnShow", refresh)
    end

    H.Pixel = ns.OnePixel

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
        local nr, ng, nb = Palette.ReadableText(r, g, b)
        if nr then text:SetTextColor(nr, ng, nb, a) end
    end

    function H.Strip(f)
        if not H.Allowed(f) or not H.Once(f, "strip") then return end
        local artwork = H.Artwork(f)
        S.Inset(f)
        for region, alpha in pairs(artwork) do region:SetAlpha(alpha) end
        if f.SetBackdrop then f:SetBackdrop(nil) end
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

    function H.Portrait(f, player, size)
        if not H.Allowed(f) or (InCombatLockdown and InCombatLockdown()) then return end
        local pc = f.PortraitContainer
        local original = pc and pc.portrait or f.Portrait or f.portrait
        if type(original) == "table" and not original.GetTexture then original = original.portrait end
        if not original or not original.GetTexture or not f.CreateTexture then return end
        local entry = portraits[f]
        if not entry then
            local icon = f:CreateTexture(nil, "OVERLAY", nil, 6)
            size = size or PORTRAIT_SIZE
            icon:SetSize(size, size)
            icon:SetPoint("TOPLEFT", f, "TOPLEFT", PORTRAIT_LEFT,
                size < PORTRAIT_ROW and -math.floor((PORTRAIT_ROW - size) / 2) or PORTRAIT_TOP)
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

    function H.FloatingPanel(frame, kind)
        if not H.Allowed(frame) then return end
        local domain = kind or "window"
        local off = ns.ResolvedBorderMode and ns.ResolvedBorderMode(skinId, domain) == "off"
        if off then
            S.Panel(frame, {noBorder = true})
            if ns.ApplyConfiguredBorder then ns.ApplyConfiguredBorder(frame, skinId, domain) end
        elseif ns.HasConfiguredBorder and ns.HasConfiguredBorder(skinId, domain) then
            S.Panel(frame, {noBorder = true})
            ns.ApplyConfiguredBorder(frame, skinId, domain)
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
end
