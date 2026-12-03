-- BugSack: window shelled (76px footer, no accent bar), its tabs follow PanelTemplates selection, nav buttons flat and laid out, OpenSack repaints at once, warm passes create nothing.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/BugSack.lua')

local opened = 0
BugSack = {OpenSack = function() opened = opened + 1 end, OpenConfig = function() end, CreateOptionsTab = function() end}
PanelTemplates_SelectTab = function() end
PanelTemplates_DeselectTab = function() end
local window = T.Frame('Frame', nil, 'BugSackFrame')
local tabs = {}
for _, name in ipairs({'BugSackTabAll', 'BugSackTabSession', 'BugSackTabLast'}) do
    local tab = T.Frame('Button', window, name); tab.label = T.FontString(tab, name); tabs[#tabs + 1] = tab
end
local prev = T.Frame('Button', window, 'BugSackPrevButton'); prev.label = T.FontString(prev, '< Previous')
local send = T.Frame('Button', window, 'BugSackSendButton'); send.label = T.FontString(send, 'Send bugs')
local next = T.Frame('Button', window, 'BugSackNextButton'); next.label = T.FontString(next, 'Next')
next.label:SetTextColor(0.15, 0.15, 0.15, 0.3)
send.label:SetTextColor(0.2, 0.15, 0.05, 0.5)
local viewport = T.Frame('ScrollFrame', window)
viewport:SetPoint('TOPLEFT', window, 'TOPLEFT', 8, -42)
viewport:SetPoint('BOTTOMRIGHT', next, 'TOPRIGHT', -20, 2)
viewport.SetPoint = function(self, point, ...)
    self.points[point == 'TOPLEFT' and 1 or 2] = {point, ...}
end
local text = T.Frame('EditBox', viewport, 'BugSackScrollText')
text.IsMultiLine = function() return true end
text.SetTextColor = function(self, ...) self.textColor = {...} end
T.S.White = function(f) f:SetTextColor(1, 1, 1, 1) end

local geometry = 0
local function WatchGeometry(control)
    for _, method in ipairs({'ClearAllPoints', 'SetPoint', 'SetSize'}) do
        local original = control[method]
        control[method] = function(self, ...)
            geometry = geometry + 1
            return original(self, ...)
        end
    end
end
for _, control in ipairs({tabs[1], tabs[2], tabs[3], prev, send, next}) do WatchGeometry(control) end

T.Install('BugSack')
assert(window.skin.Shell and window.skin.Shell.bottomBar == 76, 'window shell options')
for _, r in ipairs(window.regions) do assert(r.height ~= 2, 'accent bar was added') end
assert(tabs[1].skin.Tab, 'tabs not styled')
assert(next.skin.Button and next.width == 104 and next.height == 20, 'nav button not flat or compact')
assert(prev.skin.Button and prev.width == 104 and prev.height == 20, 'prev button not flat or compact')
assert(send.skin.Button and send.width == 136 and send.height == 20 and send:GetPoint(1) == 'BOTTOM',
    'middle button not centered and compact')
assert(send.label.textColor[1] == 1 and send.label.textColor[2] == 1 and send.label.wordWrap == false and send.label.maxLines == 1,
    'enabled footer label not crisp single-line white')
local point, relative, anchor, x, y = viewport:GetPoint(2)
assert(point == 'BOTTOMRIGHT' and relative == next and anchor == 'TOPRIGHT' and x == -20 and y == 10,
    'viewport retained no safe gap above the buttons or lost its native horizontal alignment')
assert(text.textColor[1] == 1 and #viewport.points == 2 and not text.skin.EditBox,
    'log text lost contrast, native scroll anchors or edit geometry')
assert(next.label.textColor[1] >= 0.75, 'enabled nav label became unreadable')
next:Disable()
next.label:SetTextColor(0.05, 0.05, 0.05, 0.2)
assert(next.label.textColor[1] >= 0.62 and next.label.textColor[1] < 0.75 and next.label.textColor[4] == 1,
    'disabled nav label lost contrast or read as enabled')

-- A tab created after the first pass is laid out once after the existing chain.
local options = T.Frame('Button', window, 'BugSackTabOptions'); options.label = T.FontString(options, 'Options')
tabs[4] = options; WatchGeometry(options)
BugSack.CreateOptionsTab(); T.Flush()
assert(options.points[1][2] == tabs[3], 'late options tab did not follow the existing tab chain')
local initialGeometry = geometry

-- Selecting a tab through Blizzard's template marks only that tab selected.
PanelTemplates_SelectTab(tabs[2]); T.Flush()
assert(tabs[2].selected == true and tabs[1].selected == false, 'tab selection not followed')
-- OpenSack repaints within the same call (immediate, no queued frame) and still runs.
BugSack.OpenSack()
assert(opened == 1, 'OpenSack original not run')

local regions = #window.regions
T.Refresh('BugSack'); T.Refresh('BugSack')
assert(#window.regions == regions, 'warm pass created regions')
assert(geometry == initialGeometry, 'tab navigation or warm refresh repeated unchanged control geometry')
print('PASS: BugSack shell, PanelTemplates tab selection, one-time flat nav layout, immediate OpenSack repaint, warm passes')
