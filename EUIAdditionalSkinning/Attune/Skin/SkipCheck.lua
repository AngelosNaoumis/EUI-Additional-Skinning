local _, root = ...
local ns = root.AttunePort
-- "Will not do" skin: Attune's checkbox at the bottom right of the chain.
-- Ported 1:1 from BeautifulSkins_Attune (Skin/SkipCheck.lua, MIT, HeartOfD2).
local A, Theme, Kit, Skin = ns.Attune, ns.Theme, ns.Kit, ns.Skin
local Bind = Theme.Bind

local OWN = {}
local HEIGHT, BOX, PAD, GAP = 24, 14, 10, 6
local RIGHT_INSET, BOTTOM_INSET = 34, 10
local LEVEL_ABOVE_CONTENT = 60

local d

local function Repaint(self, T)
    self.pill:SetColors(T.popup, self.hot and T.accent or T.border)
end

local function Build(frame)
    local o = Skin.Mine(CreateFrame("Frame", nil, frame))
    o:SetAllPoints(frame)
    o.pill = Skin.Pill(o)
    o.box = Kit.Panel(o, "inputBg", "border", "input")
    o.box:SetSize(BOX, BOX)
    o.box:SetPoint("RIGHT", o, "RIGHT", -PAD, 0)
    o.mark = Kit.Glyph(o.box, "check", 12, "accent")
    o.mark:SetPoint("CENTER")
    o.label = Kit.Text(o, 12, "text")
    o.label:SetPoint("RIGHT", o.box, "LEFT", -GAP, 0)
    Bind(o, Repaint)
    local function Hot(on)
        o.hot = on
        Repaint(o, Theme.Get())
    end
    A.HookScript(frame, "OnEnter", function() Hot(true) end, "skipCheck")
    A.HookScript(frame, "OnLeave", function() Hot(false) end, "skipCheck")
    return o
end

local function Update()
    local frame = A.SkipCheck()
    if not frame or not d then return end
    local checked, label = A.SkipCheckState(frame)
    d.mark:SetShown(checked)
    d.label:SetText(label)
    local width = d.label:GetStringWidth() or 0
    if width < 20 then width = 8 * #label end
    frame:SetWidth(PAD + width + GAP + BOX + PAD)
    d.pill:Layout()
    d:Show()
end

local function Style()
    local frame, scroll = A.SkipCheck(), A.GraphScroll()
    if not frame or not scroll then return end
    Skin.Remember(OWN, "place", function()
        local points, width, height = Skin.Points(frame), frame:GetWidth(), frame:GetHeight()
        local level = frame:GetFrameLevel()
        return function()
            Skin.RestorePoints(frame, points)
            frame:SetWidth(width)
            frame:SetHeight(height)
            frame:SetFrameLevel(level)
        end
    end)
    for _, region in ipairs({ frame:GetRegions() }) do Skin.Alpha(OWN, region, 0) end
    d = d or Build(frame)
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMRIGHT", scroll.frame, "BOTTOMRIGHT", -RIGHT_INSET, BOTTOM_INSET)
    frame:SetHeight(HEIGHT)
    frame:SetFrameLevel(scroll.content:GetFrameLevel() + LEVEL_ABOVE_CONTENT)
    Update()
end

function Skin.SkipCheckState()
    return d
end

ns.Modules.Register("skipCheck", {
    requires = { "SkipCheck", "GraphScroll" },
    setting = "graph",
    Enable = function()
        A.On("skipCheck", Style, "skipCheck")
        A.On("skipCheckUpdate", Update, "skipCheck")
        Style()
    end,
    Disable = function()
        Skin.Undo(OWN)
        if d then d:Hide() end
    end,
})
