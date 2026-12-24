local ADDON, ns = ...
-- GearQuest Forever's guide arrow, ported from BeautifulSkins_Extras (UI/Arrow.lua and
-- Modules/GearQuestArrow.lua; art in Media/GearQuest). Portions Copyright (c) 2026 HeartOfD2, MIT
-- License; the full notice is in GearQuest/Kit.lua. Notes: docs/skins/GearQuestForever.md.
-- GearQuest keeps computing the direction: every frame it picks one of 32 cells of its arrow sheet
-- (SetTexCoord); a post-hook turns that cell into an angle for our arrow. GearQuest's own arrow and
-- distance text are made invisible (alpha 0), never removed.

local ID = "GearQuestForever"
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\GearQuest\\"
local WIDTH = 160
local GAP = 2

-- Per style: height of the glyph area, size of the arrowhead inside it, size of the state symbol.
local STYLE = {
    CHEVRON = {hub = 64, glyph = 64, symbol = 56},
    RING = {hub = 72, glyph = 44, symbol = 40},
    PILL = {hub = 40, glyph = 28, symbol = 28},
    CLASSIC = {hub = 64, glyph = 64, symbol = 56},
}
local PILL_W = 150
local ROWS = {dist = {20, 24}, name = {13, 16}} -- font size, row height
local PILL_DIST = {16, 20}

local GREEN = {0x3F / 255, 0xBF / 255, 0x5F / 255}
local YELLOW = {0xF0 / 255, 0xC8 / 255, 0x60 / 255}
local RED = {0xE5 / 255, 0x53 / 255, 0x4B / 255}
local GREEN_LIMIT, YELLOW_LIMIT = math.rad(30), math.rad(110)

local SHEET_FRAMES = 32
local HERE = "Here"
local YARDS_PER_METER = 1.0936
local NAME_RETRY = 1 -- seconds
local MULTIPLY = "\195\151" -- the multiplication sign

-- The arrow's settings (the GearQuest Forever row's three-dot menu).
local function Setting(key, default)
    return ns.SkinSetting(ID, key, default)
end

local IsSecret = ns.IsSecret

-- Returns the arrow for one skin install; K is the GearQuest kit, Guard wraps hooks.
function ns.GearQuestArrow(K, Guard)
    local C, Skin = K.Colors, K.Skin
    local Arrow = {}

    -- Colour of the arrowhead for a style and an angle (radians, 0 = straight ahead).
    local function ColorFor(style, angle)
        local mode = Setting("arrowColor", "ACCENT")
        if style == "CLASSIC" then mode = "DIRECTION" end
        if mode == "DIRECTION" and angle then
            local off = math.abs((angle + math.pi) % (2 * math.pi) - math.pi)
            local c = off <= GREEN_LIMIT and GREEN or (off <= YELLOW_LIMIT and YELLOW or RED)
            return c[1], c[2], c[3]
        end
        return K.Accent()
    end

    -- Creates the arrow as a child of parent. The frame never takes the mouse, so dragging still
    -- reaches the parent.
    function Arrow.Create(parent)
        local self = {}
        local f = CreateFrame("Frame", nil, parent)
        f:SetSize(WIDTH, 64)
        f:EnableMouse(false)
        self.frame = f

        local hub = CreateFrame("Frame", nil, f)
        hub:SetSize(64, 64)
        hub:SetPoint("TOP", f, "TOP", 0, 0)

        local function MakeTex(layer, file, sublevel)
            local tex = f:CreateTexture(nil, layer, nil, sublevel or 0)
            if file then tex:SetTexture(MEDIA .. file .. ".tga") end
            tex:SetPoint("CENTER", hub, "CENTER", 0, 0)
            tex:Hide()
            return tex
        end

        local ringFace = MakeTex("BACKGROUND", "ring")
        ringFace:SetVertexColor(10 / 255, 12 / 255, 12 / 255, 0.55)
        local ringEdge = MakeTex("BORDER", "ring_edge")
        ringEdge:SetVertexColor(1, 1, 1, 0.25)
        local ringNorth = MakeTex("BORDER")
        ringNorth:SetColorTexture(1, 1, 1, 0.6)
        ringNorth:SetSize(2, 8)
        ringNorth:ClearAllPoints()
        ringNorth:SetPoint("TOP", hub, "TOP", 0, -3)

        local pillBg = f:CreateTexture(nil, "BACKGROUND")
        pillBg:SetColorTexture(0x12 / 255, 0x0F / 255, 0x0C / 255, 0.88)
        pillBg:Hide()
        local pillEdges = {}
        for i = 1, 4 do
            local edge = f:CreateTexture(nil, "BORDER")
            edge:SetColorTexture(1, 1, 1, 0.10)
            edge:Hide()
            ns.PixelLine(edge)
            pillEdges[i] = edge
        end
        local pillField = f:CreateTexture(nil, "BORDER", nil, 1)
        pillField:Hide()

        local cOutline = MakeTex("BACKGROUND", "chevron_outline", 1)
        cOutline:SetVertexColor(0, 0, 0, 0.7)
        local cFill = MakeTex("ARTWORK", "chevron")
        local cRelief = MakeTex("OVERLAY", "chevron_relief")
        cRelief:SetVertexColor(0, 0, 0, 0.22)
        local bOutline = MakeTex("BACKGROUND", "block_outline", 1)
        bOutline:SetVertexColor(0, 0, 0, 0.7)
        local bFill = MakeTex("ARTWORK", "block")

        local symbolBack = MakeTex("BACKGROUND", nil, 2)
        symbolBack:SetVertexColor(0, 0, 0, 0.6)
        local symbol = MakeTex("ARTWORK", nil, 1)

        local chevronParts = {cOutline, cFill, cRelief}
        local blockParts = {bOutline, bFill}
        local symbolParts = {symbolBack, symbol}

        local function SetParts(list, shown)
            for i = 1, #list do list[i]:SetShown(shown) end
        end

        local function MakeRow()
            local fs = f:CreateFontString(nil, "OVERLAY")
            fs:SetFont(STANDARD_TEXT_FONT, 14, "OUTLINE")
            fs:SetWidth(WIDTH)
            fs:SetJustifyH("CENTER")
            fs:SetWordWrap(false)
            return fs
        end
        local distText, nameText = MakeRow(), MakeRow()
        nameText:SetTextColor(1, 1, 1, 0.75)

        local style = "CHEVRON"
        local lastColor

        local function ApplyColor(angle)
            local r, g, b = ColorFor(style, angle)
            local key = ("%.3f:%.3f:%.3f"):format(r, g, b)
            if key == lastColor then return end
            lastColor = key
            cFill:SetVertexColor(r, g, b, 1)
            bFill:SetVertexColor(r, g, b, 1)
            symbol:SetVertexColor(r, g, b, 1)
            pillField:SetColorTexture(r, g, b, 0.15)
        end

        -- Sizes, style and fonts from the settings (after a setting, accent or font change).
        function self.Layout()
            local wanted = Setting("arrowStyle", "CHEVRON")
            style = STYLE[wanted] and wanted or "CHEVRON"
            local spec = STYLE[style]
            local pill = style == "PILL"
            local offset = (WIDTH - PILL_W) / 2
            f:SetScale(K.Clamp(Setting("arrowScale", 80), 50, 200, 80) / 100)
            lastColor = nil

            hub:ClearAllPoints()
            hub:SetSize(spec.hub, spec.hub)
            if pill then
                hub:SetPoint("TOPLEFT", f, "TOPLEFT", offset, 0)
            else
                hub:SetPoint("TOP", f, "TOP", 0, 0)
            end
            for _, part in ipairs(chevronParts) do part:SetSize(spec.glyph, spec.glyph) end
            for _, part in ipairs(blockParts) do part:SetSize(spec.glyph, spec.glyph) end
            for _, part in ipairs(symbolParts) do part:SetSize(spec.symbol, spec.symbol) end
            symbolBack:SetSize(spec.symbol * 1.12, spec.symbol * 1.12)
            local ring = style == "RING"
            ringFace:SetShown(ring); ringEdge:SetShown(ring); ringNorth:SetShown(ring)
            if ring then
                ringFace:SetSize(spec.hub, spec.hub)
                ringEdge:SetSize(spec.hub, spec.hub)
            end
            pillBg:SetShown(pill); pillField:SetShown(pill)
            for _, edge in ipairs(pillEdges) do edge:SetShown(pill) end
            if pill then
                pillBg:ClearAllPoints(); pillBg:SetPoint("TOPLEFT", f, "TOPLEFT", offset, 0); pillBg:SetSize(PILL_W, spec.hub)
                pillField:ClearAllPoints(); pillField:SetPoint("TOPLEFT", pillBg, "TOPLEFT", 0, 0)
                pillField:SetSize(spec.hub, spec.hub)
                local e, px = pillEdges, ns.OnePixel(pillBg)
                e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT", pillBg); e[1]:SetPoint("TOPRIGHT", pillBg); e[1]:SetHeight(px)
                e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT", pillBg); e[2]:SetPoint("BOTTOMRIGHT", pillBg); e[2]:SetHeight(px)
                e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT", pillBg); e[3]:SetPoint("BOTTOMLEFT", pillBg); e[3]:SetWidth(px)
                e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT", pillBg); e[4]:SetPoint("BOTTOMRIGHT", pillBg); e[4]:SetWidth(px)
            end

            local path, flags = K.Font()
            if flags == "" then flags = "OUTLINE" end -- readable over the game world
            local y = -spec.hub - GAP
            distText:ClearAllPoints()
            if Setting("arrowDistance", true) then
                if pill then
                    K.SetFont(distText, path, PILL_DIST[1], flags)
                    distText:SetWidth(PILL_W - spec.hub - 14)
                    distText:SetJustifyH("LEFT")
                    distText:SetPoint("LEFT", hub, "RIGHT", 8, 0)
                    distText:SetHeight(PILL_DIST[2])
                else
                    K.SetFont(distText, path, ROWS.dist[1], flags)
                    distText:SetWidth(WIDTH)
                    distText:SetJustifyH("CENTER")
                    distText:SetPoint("TOP", f, "TOP", 0, y)
                    distText:SetHeight(ROWS.dist[2])
                    y = y - ROWS.dist[2]
                end
                distText:Show()
            else
                distText:Hide()
            end
            nameText:ClearAllPoints()
            K.SetFont(nameText, path, ROWS.name[1], flags)
            if Setting("arrowName", true) then
                nameText:SetWidth(WIDTH)
                nameText:SetPoint("TOP", f, "TOP", 0, y)
                nameText:SetHeight(ROWS.name[2])
                nameText:Show()
                y = y - ROWS.name[2]
            else
                nameText:Hide()
            end
            f:SetHeight(-y)
            distText:SetTextColor(1, 1, 1, 1)
        end

        -- kind: "ARROW" (rotated by angle, radians, counter-clockwise positive), "CHECK" or "NONE".
        function self.Draw(kind, angle)
            if kind == "ARROW" then
                local classic = style == "CLASSIC"
                SetParts(symbolParts, false)
                SetParts(chevronParts, not classic)
                SetParts(blockParts, classic)
                for _, part in ipairs(classic and blockParts or chevronParts) do part:SetRotation(angle or 0) end
            elseif kind == "CHECK" then
                SetParts(chevronParts, false)
                SetParts(blockParts, false)
                if symbol.file ~= "check" then
                    symbol.file = "check"
                    symbol:SetTexture(MEDIA .. "check" .. ".tga")
                    symbolBack:SetTexture(MEDIA .. "check" .. ".tga")
                end
                SetParts(symbolParts, true)
            else
                SetParts(chevronParts, false)
                SetParts(blockParts, false)
                SetParts(symbolParts, false)
            end
            -- direction colours measure the turn clockwise-positive, like the player sees it
            ApplyColor(kind == "ARROW" and -(angle or 0) or nil)
        end

        -- Only touches a row when its text really changed (GearQuest calls this every frame).
        function self.SetRows(dist, name)
            dist, name = dist or "", name or ""
            if distText.lastText ~= dist then
                distText.lastText = dist
                distText:SetText(dist)
            end
            if nameText.lastText ~= name then
                nameText.lastText = name
                nameText:SetText(name)
            end
        end

        self.Layout()
        return self
    end

    -- ---------------------------------------------------------------------------- GearQuest's guide

    local arrow, guide, holder, closeBtn
    local names = {} -- entry id -> display name
    local missedId, retryAt -- entry without a name yet, and when to ask GearQuest again
    local lastIndex

    local function GQ()
        local gq = rawget(_G, "GearQuest")
        return type(gq) == "table" and gq or nil
    end

    local function EntryName(id)
        if not id then return "" end
        if names[id] then return names[id] end
        -- The arrow draws every frame: a name GearQuest doesn't have yet is asked for once a second.
        local now = GetTime()
        if id == missedId and now < retryAt then return "" end
        local gq = GQ()
        local data = gq and gq.Data
        if not (data and type(data.GetEntryById) == "function") then return "" end
        local ok, name = pcall(function()
            local entry = data:GetEntryById(id)
            if not entry then return nil end
            if type(data.GetEntryDisplayName) == "function" then return data:GetEntryDisplayName(entry) end
            return entry.questName
        end)
        if ok and type(name) == "string" and name ~= "" then
            names[id] = name
            return name
        end
        missedId, retryAt = id, now + NAME_RETRY
        return ""
    end

    -- GearQuest's line ("123 yards", "Here", a zone name) in our words and unit.
    local function DistanceRow(text)
        if type(text) ~= "string" or text == "" or text == " " then return "" end
        if text == HERE then return "Arrived" end
        if text == "No pin" then return "No location" end
        local yards = tonumber(text:match("^(%d+) yards$"))
        if yards then
            if Setting("arrowUnit", "yd") == "m" then
                return ("%d m"):format(math.floor(yards / YARDS_PER_METER + 0.5))
            end
            return ("%d yd"):format(yards)
        end
        return text
    end

    local function Draw(left)
        if not (arrow and guide) then return end
        if type(left) ~= "number" or IsSecret(left) then return end
        local index = math.floor(left * SHEET_FRAMES + 0.5) % SHEET_FRAMES
        local text = guide.distanceText
        if text == HERE then
            if lastIndex ~= HERE then arrow.Draw("CHECK") end
            lastIndex = HERE
        elseif index ~= lastIndex then
            -- GearQuest's cells turn clockwise from "straight ahead"; textures rotate counter-clockwise
            arrow.Draw("ARROW", -(index / SHEET_FRAMES) * 2 * math.pi)
            lastIndex = index
        end
        arrow.SetRows(DistanceRow(text), EntryName(guide.entryId))
    end

    -- GearQuest's close button ("X"): our font and colours.
    local function StyleClose(frame)
        for _, child in ipairs({frame:GetChildren()}) do
            if child:GetObjectType() == "Button" and child ~= (arrow and arrow.frame) then
                for _, region in ipairs({child:GetRegions()}) do
                    if region:GetObjectType() == "FontString" and region:GetText() == "X" then
                        local path = K.Font()
                        K.SetFont(region, path, 13, "OUTLINE")
                        region:SetText(MULTIPLY)
                        region:SetTextColor(C.soft[1], C.soft[2], C.soft[3])
                        child:HookScript("OnEnter", function() region:SetTextColor(K.Accent()) end)
                        child:HookScript("OnLeave", function() region:SetTextColor(C.soft[1], C.soft[2], C.soft[3]) end)
                        return
                    end
                end
            end
        end
    end

    -- Free mode: the arrow sits on its own movable frame instead of above GearQuest's tracker;
    -- GearQuest's guide frame keeps working invisibly (alpha 0, no mouse) and its visibility is mirrored.
    local function Detached()
        return Setting("arrowFree", false)
    end

    local function Locked()
        return Setting("arrowLocked", true)
    end

    -- The free arrow's position: "point|relativePoint|x|y".
    local function SavedPoint()
        local point, relPoint, x, y = Setting("arrowPoint", ""):match("^(%u+)|(%u+)|(-?[%d.]+)|(-?[%d.]+)$")
        if point then return point, relPoint, tonumber(x), tonumber(y) end
    end

    local function SavePoint()
        local point, _, relPoint, x, y = holder:GetPoint(1)
        if point and type(x) == "number" and type(y) == "number" and not IsSecret(x) and not IsSecret(y) then
            ns.SetSkinSetting(ID, "arrowPoint", ("%s|%s|%.1f|%.1f"):format(point, relPoint, x, y), "")
        end
    end

    local function BuildHolder()
        holder = CreateFrame("Frame", "EUIASGearQuestArrow", UIParent)
        ns.OwnFrames[holder] = true
        holder:SetSize(160, 110)
        holder:SetClampedToScreen(true)
        holder:SetMovable(true)
        holder:RegisterForDrag("LeftButton")
        holder:SetScript("OnDragStart", function(self)
            if not Locked() and not InCombatLockdown() then self:StartMoving() end
        end)
        holder:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            SavePoint()
        end)
        holder:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(EntryName(guide and guide.entryId))
            GameTooltip:AddLine("Drag to move the arrow", ns.Palette.Grey("tooltipHint"))
            GameTooltip:Show()
        end)
        holder:SetScript("OnLeave", function() GameTooltip:Hide() end)
        closeBtn = CreateFrame("Button", nil, holder)
        closeBtn:SetSize(16, 16)
        closeBtn:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -18, 0)
        local x = closeBtn:CreateFontString(nil, "OVERLAY")
        K.SetFont(x, STANDARD_TEXT_FONT, 14, "OUTLINE")
        x:SetPoint("CENTER")
        x:SetText(MULTIPLY)
        x:SetTextColor(C.soft[1], C.soft[2], C.soft[3])
        closeBtn:SetScript("OnEnter", function(self)
            x:SetTextColor(K.Accent())
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Remove the guide")
            GameTooltip:Show()
        end)
        closeBtn:SetScript("OnLeave", function()
            x:SetTextColor(C.soft[1], C.soft[2], C.soft[3])
            GameTooltip:Hide()
        end)
        closeBtn:SetScript("OnClick", function()
            local gq = GQ()
            if gq and gq.Guide and type(gq.Guide.Dismiss) == "function" then gq.Guide:Dismiss() end
        end)
    end

    -- Puts the arrow above GearQuest's tracker or on its own frame (after a setting changed).
    local function Place()
        if not (holder and guide) then return end
        holder:ClearAllPoints()
        if Detached() then
            holder:SetParent(UIParent)
            holder:SetFrameStrata("MEDIUM")
            local point, relPoint, x, y = SavedPoint()
            if point then
                holder:SetPoint(point, UIParent, relPoint, x, y)
            else
                holder:SetPoint("TOP", UIParent, "TOP", 0, -160)
            end
            holder:EnableMouse(not Locked())
            holder:SetShown(guide:IsShown())
            closeBtn:Show()
            Skin.Quiet(guide, guide.SetAlpha, 0)
            guide:EnableMouse(false)
        else
            holder:SetParent(guide)
            holder:SetPoint("TOP", guide, "TOP", 0, -4)
            holder:SetFrameLevel(guide:GetFrameLevel() + 2)
            holder:EnableMouse(false)
            holder:Show()
            closeBtn:Hide()
            Skin.Quiet(guide, guide.SetAlpha, 1)
            guide:EnableMouse(true)
        end
    end

    local function Setup()
        local gq = GQ()
        local frame = gq and gq.Guide and gq.Guide.frame
        if not frame or guide then return guide ~= nil end
        guide = frame
        BuildHolder()
        arrow = Arrow.Create(holder)
        arrow.frame:SetPoint("TOP", holder, "TOP", 0, 0)
        if frame.arrow then
            Skin.Hide(frame.arrow) -- GearQuest sets alpha 1 every frame; the hook puts 0 back
            hooksecurefunc(frame.arrow, "SetTexCoord", Guard(function(_, left) Draw(left) end))
        end
        Skin.Hide(K.T(frame.distance))
        -- in free mode GearQuest's (invisible) guide frame still decides when there is something to show
        frame:HookScript("OnShow", function() if Detached() and holder then holder:Show() end end)
        frame:HookScript("OnHide", function() if Detached() and holder then holder:Hide() end end)
        Skin.Hook(frame, "SetAlpha", function(self, a)
            if Skin.IsBusy(self) or not Detached() or a == 0 then return end
            Skin.Quiet(self, self.SetAlpha, 0)
        end)
        StyleClose(frame)
        arrow.Draw("NONE")
        Place()
        return true
    end

    local G = {}

    function G.Enable()
        if Setup() then return end
        local gq = GQ()
        if gq and gq.Guide and type(gq.Guide.Init) == "function" then
            Skin.Hook(gq.Guide, "Init", Guard(Setup))
        end
    end

    -- After a setting, accent or font change.
    function G.Refresh()
        if not arrow then return end
        arrow.Layout()
        lastIndex = nil
        Place()
    end

    function G.ResetPosition()
        ns.SetSkinSetting(ID, "arrowPoint", "", "")
        Place()
    end

    return G
end
