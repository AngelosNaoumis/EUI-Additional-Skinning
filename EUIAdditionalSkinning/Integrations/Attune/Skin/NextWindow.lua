local _, root = ...
local ns = root.AttunePort
-- "Attune: Next" skin: Attune's second window, a small list with the next step of every
-- attunement. Ported 1:1 from BeautifulSkins_Attune (Skin/NextWindow.lua, MIT, HeartOfD2).
local A, Theme, Kit, Skin = ns.Attune, ns.Theme, ns.Kit, ns.Skin
local Paint, Bind, Box = Theme.Paint, Theme.Bind, Theme.Box

local OWN = {}
local ours
local borderWatched = false
local BAR_H = 20
local ROW_SIZE = 12
local TITLE_SIZE = 13
local HIGHLIGHT = 0.18

local function HudBorderOff()
    return root.ResolvedBorderMode and root.ResolvedBorderMode("Attune", "hud") == "off"
end

local function HasHudBorder()
    return root.HasConfiguredBorder and root.HasConfiguredBorder("Attune", "hud")
end

local function SyncHudBorder(frame)
    if not ours then return end
    if HasHudBorder() and root.ApplyConfiguredBorder then
        if not ours.borderHost then
            local host = root.CreateLayerHost and root.CreateLayerHost(frame, 6) or CreateFrame("Frame", nil, frame)
            if host.SetAllPoints then host:SetAllPoints(frame) end
            if host.EnableMouse then host:EnableMouse(false) end
            if host.SetFrameLevel then host:SetFrameLevel((frame:GetFrameLevel() or 1) + 6) end
            ours.borderHost = Skin.Mine(host)
        end
        if ours.borderHost.Show then ours.borderHost:Show() end
        root.ApplyConfiguredBorder(ours.borderHost, "Attune", "hud")
    elseif ours.borderHost and ours.borderHost.Hide then
        ours.borderHost:Hide()
    end
end

local function Text(fs, size, colorKey)
    if type(fs) ~= "table" or not Skin.Once(fs, "next-text") then return end
    Skin.NoShadow(OWN, fs)
    Bind(fs, function(self, T)
        Theme.SetFont(self, size)
        if colorKey then Paint(self, T[colorKey] or T.text) end
    end)
end

local function Glyph(button, kind, tag, hotKey)
    if type(button) ~= "table" or not Skin.Once(button, tag) then return end
    if type(button.text) == "table" then Skin.HideFrame(OWN, button.text) end
    local glyph = Skin.Mine(Kit.Glyph(button, kind, 10, "textDim"))
    glyph:SetPoint("CENTER")
    A.HookScript(button, "OnEnter", function() glyph:SetColorKey(hotKey or "text") end, "nextWindow")
    A.HookScript(button, "OnLeave", function() glyph:SetColorKey("textDim") end, "nextWindow")
end

local function StyleRow(row)
    if type(row) ~= "table" or not Skin.Once(row, "next-row") then return end
    Text(row.text, ROW_SIZE)
    for _, region in ipairs({ row:GetRegions() }) do
        if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "HIGHLIGHT" then
            Skin.Alpha(OWN, region, 0)
        end
    end
    local hl = Skin.Mine(row:CreateTexture(nil, "HIGHLIGHT"))
    hl:SetAllPoints()
    Bind(hl, function(self, T) Paint(self, T.accent, HIGHLIGHT) end)
end

local function Build(frame)
    if ours then return ours end
    local level = frame:GetFrameLevel()
    local o = {}
    o.back = Skin.Mine(CreateFrame("Frame", nil, frame))
    o.back:SetAllPoints(frame)
    o.back:SetFrameLevel(level)
    Bind(o.back, function(self, T)
        local edgeKey = (not HasHudBorder() and not HudBorderOff() and not root.HasConfiguredBorder) and "border" or nil
        Box(self, T, "bg", edgeKey)
    end)

    o.bar = Skin.Mine(CreateFrame("Frame", nil, frame))
    o.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    o.bar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    o.bar:SetHeight(BAR_H - 1)
    o.bar:SetFrameLevel(level)
    o.bar.fill = o.bar:CreateTexture(nil, "BACKGROUND")
    o.bar.fill:SetAllPoints()
    o.bar.line = Kit.Divider(o.bar)
    o.bar.line:SetPoint("BOTTOMLEFT")
    o.bar.line:SetPoint("BOTTOMRIGHT")
    Bind(o.bar, function(self, T) Paint(self.fill, T.bgAlt) end)
    ours = o
    return o
end

local function Style()
    local p = A.NextParts()
    if not p then return end
    for _, region in ipairs(p.art) do Skin.Alpha(OWN, region, 0) end
    local o = Build(p.frame)
    o.back:Show()
    o.bar:SetShown(not p.frame.minimized)
    SyncHudBorder(p.frame)
    if not borderWatched and root.OnBorderStyleChanged then
        borderWatched = true
        root.OnBorderStyleChanged(function(targetId, _, kind)
            if (not targetId or targetId == "Attune") and (not kind or kind == "hud") then
                local parts = A.NextParts()
                if parts and parts.frame and ours and ns.Modules.IsActive("nextWindow") then
                    Theme.Refresh(ours.back)
                    SyncHudBorder(parts.frame)
                end
            end
        end)
    end
    Text(p.title and p.title.text, TITLE_SIZE, "header")
    Text(p.empty, ROW_SIZE, "textDim")
    Glyph(p.close, "close", "next-close", "danger")
    Glyph(p.minBtn, "minus", "next-min")
    for _, row in ipairs(p.rows) do StyleRow(row) end
end

ns.Modules.Register("nextWindow", {
    requires = { "NextWindow" },
    setting = "nextWindow",
    Enable = function()
        A.On("nextLayout", Style, "nextWindow")
        A.On("nextUpdate", Style, "nextWindow")
        Style()
    end,
    Disable = function()
        Skin.Undo(OWN)
        if ours then
            if ours.borderHost and ours.borderHost.Hide then ours.borderHost:Hide() end
            ours.back:Hide()
            ours.bar:Hide()
        end
    end,
})
