local ADDON, ns = ...

local ACTION_HEIGHT = 18
local EDGE_ALPHA = 0.65
local FOOTER_MARGIN = 10
local HEADER_CLEARANCE = 48
local welcomeShift = setmetatable({}, {__mode = "k"})
local WELCOME_ACTIONS = {"next", "back2", "done", "markNext", "newYes", "newNo"}

local function PlainNumber(value)
    return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local function Compact(H, button)
    if H.Allowed(button) and H.Once(button, "compactGuideButton") then
        button:SetHeight(ACTION_HEIGHT)
        ns.SetNativeButtonBorderAlpha(button, EDGE_ALPHA)
    end
end

local function Layout(C)
    local H, journal = C.H, _G.FieldGuideFrame
    if not H.Allowed(journal) then return end
    Compact(H, journal.filter)
    local welcome = journal.modeChoice
    if not H.Allowed(welcome) then return end

    local lowest
    for _, key in ipairs(WELCOME_ACTIONS) do
        local action = welcome[key]
        if H.Allowed(action) then
            Compact(H, action)
            local visible = action:IsVisible()
            if not (issecretvalue and issecretvalue(visible)) and visible then
                local bottom = action:GetBottom()
                if PlainNumber(bottom) then lowest = math.min(lowest or bottom, bottom) end
            end
        end
    end

    local oldShift = welcomeShift[welcome] or 0
    local visible = welcome:IsVisible()
    if not (lowest or (oldShift > 0 and not (issecretvalue and issecretvalue(visible)) and visible)) then return end
    local bottom, top, welcomeTop = journal:GetBottom(), journal:GetTop(), welcome:GetTop()
    if not (PlainNumber(bottom) and PlainNumber(top) and PlainNumber(welcomeTop)) then return end
    local shift = 0
    if lowest then
        local overflow = bottom + FOOTER_MARGIN - (lowest - oldShift)
        local headroom = top - HEADER_CLEARANCE - (welcomeTop - oldShift)
        shift = math.max(0, math.min(overflow, headroom))
    end
    if math.abs(shift - oldShift) < 0.5 or welcome:GetNumPoints() ~= 1 then return end
    local point, parent, anchor, x, y = welcome:GetPoint(1)
    if issecretvalue and (issecretvalue(point) or issecretvalue(parent) or issecretvalue(anchor)
        or issecretvalue(x) or issecretvalue(y)) then return end
    if point ~= "TOPLEFT" or (parent and parent ~= journal) or (anchor and anchor ~= point)
        or not PlainNumber(y) then return end
    welcome:ClearAllPoints()
    welcome:SetPoint(point, journal, anchor or point, x or 0, y - oldShift + shift)
    welcomeShift[welcome] = shift
end

ns.DefineFieldGuide("HuntersFieldGuide", {
    after = Layout,
    journal = "FieldGuideFrame",
    export = "FieldGuideExport",
    popups = {"FieldGuideTargetPanel", "FieldGuideToast"},
    methods = {"CreateUI", "ToggleUI", "RefreshUI", "OpenBeast", "OpenAbility",
        "OpenJournalSettings", "ShowModel", "CreateTargetPanel", "ShowTargetPanel", "CreateToast",
        "ShowExport", "UpdateFilterButton"},
})
