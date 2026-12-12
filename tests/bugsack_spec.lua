-- BugSack: window built on first OpenSack is shelled in the same call (default window shell, square portrait, close button), BugSack's own layout is never moved, the bottom buttons are flat with their red three-slice faded, the title-bar send button keeps its size and gets a glyph that follows enabled and hover, the search box and scroll bar are styled, the error log keeps its font, tabs follow PanelTemplates selection without a skin pass, options controls are styled, warm passes create nothing.
local T = dofile('tests/support.lua')
local ns = T.Load('Skins/BugSack.lua')

-- Frames as BugSack's sack.lua builds them on WoW Forever (PortraitFrameTemplate window).
local frames = {}
local function Button(parent, name, label)
    local button = T.Frame('Button', parent, name)
    if label then button.label = T.FontString(button, label) end
    return button
end
local function ThreeSlice(button)
    for _, key in ipairs({'Left', 'Center', 'Right'}) do
        button[key] = T.Texture(button, 'BACKGROUND'); button[key].atlas = '128-RedButton-' .. key
    end
    button.highlight = T.Texture(button, 'HIGHLIGHT')
end
local function CreateSack()
    local window = T.Frame('Frame', nil, 'BugSackFrame')
    window.NineSlice = T.Frame('Frame', window)
    window.Bg = T.Texture(window, 'BACKGROUND')
    window.PortraitContainer = T.Frame('Frame', window)
    window.PortraitContainer.portrait = T.Texture(window.PortraitContainer, 'OVERLAY')
    window.PortraitContainer.portrait.path = 133642
    window.CloseButton = Button(window)
    window.CloseButton:SetPoint('TOPRIGHT', window, 'TOPRIGHT', 1, 0)
    window.TitleContainer = T.Frame('Frame', window)

    local send = Button(window, 'BugSackSendButton')
    send:SetSize(24, 24)
    send:SetPoint('RIGHT', window.CloseButton, 'LEFT', -1, 0)
    for _, key in ipairs({'normal', 'pushed', 'disabledTexture', 'highlight'}) do
        send[key] = T.Texture(send, 'ARTWORK'); send[key].atlas = 'RedButton-Expand'
    end

    local search = T.Frame('EditBox', window.TitleContainer)
    search:SetSize(200, 16)
    search:SetPoint('RIGHT', send, 'LEFT', -6, 0)
    local count = T.FontString(window.TitleContainer, '2/2')
    count:SetPoint('RIGHT', search, 'LEFT', -11, 0)
    local title = T.FontString(window.TitleContainer, 'Today (9)')
    title:SetPoint('LEFT', window.TitleContainer, 'LEFT', 40, 0)
    title:SetPoint('RIGHT', count, 'LEFT', -8, 0)

    local nextButton = Button(window, 'BugSackNextButton', 'Next >')
    nextButton:SetPoint('BOTTOMRIGHT', window, -8, 8); nextButton:SetSize(200, 40)
    local prev = Button(window, 'BugSackPrevButton', '< Previous')
    prev:SetPoint('BOTTOMLEFT', window, 8, 8); prev:SetSize(200, 40)
    local highlight = Button(window, 'BugSackHighlightButton', 'Highlight')
    highlight:SetPoint('LEFT', prev, 'RIGHT'); highlight:SetPoint('RIGHT', nextButton, 'LEFT'); highlight:SetHeight(40)
    local wipe = Button(window, 'BugSackWipeButton', 'Wipe saved bugs')
    wipe:SetPoint('LEFT', prev, 'RIGHT'); wipe:SetPoint('RIGHT', nextButton, 'LEFT'); wipe:SetHeight(40)
    wipe:Hide()
    for _, button in ipairs({nextButton, prev, highlight, wipe}) do ThreeSlice(button) end

    local scroll = T.Frame('ScrollFrame', window)
    scroll:SetPoint('TOPLEFT', window, 'TOPLEFT', 8, -42)
    scroll:SetPoint('BOTTOMRIGHT', nextButton, 'TOPRIGHT', -20, 2)
    scroll.ScrollBar = T.Frame('Frame', scroll)
    local text = T.Frame('EditBox', scroll, 'BugSackScrollText')
    text:SetMultiLine(true); text:SetFont('GameFontHighlightSmall', 10, '')

    local options = T.Frame('Frame', window)
    options:SetAllPoints(scroll); options:Hide()
    local check = T.Frame('CheckButton', options)

    local tabs = {}
    for i, name in ipairs({'BugSackTabAll', 'BugSackTabSession', 'BugSackTabLast', 'BugSackTabOptions'}) do
        local tab = Button(window, name, name)
        tab.Text = tab.label
        if i == 1 then tab:SetPoint('BOTTOMLEFT', 10, -30) else tab:SetPoint('LEFT', tabs[i - 1], 'RIGHT', 4, 0) end
        tabs[i] = tab
        if i == 1 then PanelTemplates_SelectTab(tab) else PanelTemplates_DeselectTab(tab) end
    end
    frames = {window = window, send = send, search = search, count = count, title = title, next = nextButton,
        prev = prev, highlight = highlight, wipe = wipe, scroll = scroll, text = text, check = check, tabs = tabs}
end

local opened = 0
BugSack = {
    OpenSack = function()
        opened = opened + 1
        if not frames.window then CreateSack() end
    end,
    OpenConfig = function() end,
}
PanelTemplates_SelectTab = function() end
PanelTemplates_DeselectTab = function() end

-- Nothing exists until the sack first opens.
T.Install('BugSack')

-- First open: built and skinned within the same call (no queued frame).
BugSack.OpenSack()
local f = frames
assert(opened == 1, 'OpenSack original not run')
assert(type(f.window.skin.Shell) == 'table' and f.window.skin.Shell.bottomBar == nil,
    'window not shelled on first open, or given a footer strip')
assert(f.window.CloseButton.skin.CloseButton, 'close button not styled')
assert(f.window.PortraitContainer.portrait.alpha == 0, 'round portrait not replaced')

-- Record BugSack's layout and watch for any later geometry change on its frames.
local function Points(frame)
    local copy = {}
    for i, p in ipairs(frame.points or {}) do copy[i] = table.concat({tostring(p[1]), tostring(p[2]), tostring(p[3]),
        tostring(p[4]), tostring(p[5])}, ',') end
    return table.concat(copy, ';') .. '|' .. tostring(frame.width) .. 'x' .. tostring(frame.height)
end
local laidOut = {f.send, f.search, f.count, f.title, f.next, f.prev, f.highlight, f.wipe, f.scroll,
    f.window.CloseButton, f.tabs[1], f.tabs[2], f.tabs[3], f.tabs[4]}
local before = {}
for i, frame in ipairs(laidOut) do before[i] = Points(frame) end
local geometry = 0
for _, frame in ipairs(laidOut) do
    for _, method in ipairs({'ClearAllPoints', 'SetPoint', 'SetSize', 'SetWidth', 'SetHeight'}) do
        local original = frame[method]
        frame[method] = function(self, ...) geometry = geometry + 1; return original(self, ...) end
    end
end

-- The layout from creation is exactly BugSack's (the first pass moved nothing either).
assert(f.send.points[1][1] == 'RIGHT' and f.send.points[1][2] == f.window.CloseButton and f.send.width == 24,
    'send button left the title bar or changed size')
assert(f.search.points[1][2] == f.send and #f.search.points == 1, 'search box left the title bar')
assert(#f.title.points == 2 and f.title.points[2][2] == f.count, 'title lost its native width')
assert(f.prev.points[1][1] == 'BOTTOMLEFT' and f.prev.width == 200 and f.prev.height == 40, 'Previous moved')
assert(f.next.points[1][1] == 'BOTTOMRIGHT' and f.next.width == 200 and f.next.height == 40, 'Next moved')
assert(f.scroll.points[2][2] == f.next and f.scroll.points[2][5] == 2, 'error log area moved')
assert(f.tabs[1].points[1][1] == 'BOTTOMLEFT' and f.tabs[1].points[1][3] == -30, 'tabs moved inside the window')

-- Bottom buttons: EllesmereUI buttons, red three-slice and state art faded.
for _, button in ipairs({f.prev, f.next, f.highlight, f.wipe}) do
    assert(button.skin.Button and button.skin.StateButtonLabel, 'bottom button not styled')
    assert(button.Left.alpha == 0 and button.Center.alpha == 0 and button.Right.alpha == 0 and button.highlight.alpha == 0,
        'red button art still shows')
end

-- Send button: not boxed, red atlases faded, an EllesmereUI glyph that follows state and hover.
assert(not f.send.skin.Button, 'send button boxed as a text button')
for _, key in ipairs({'normal', 'pushed', 'disabledTexture', 'highlight'}) do
    assert(f.send[key].alpha == 0, 'send button red art still shows: ' .. key)
end
local glyph = f.send.regions[#f.send.regions]
assert(glyph.path and glyph.path:find('export'), 'send glyph missing')
local icon = ns.Palette.GREYS.icon
assert(glyph.vertex[1] == icon[1] and glyph.alpha == 1, 'enabled send glyph not the icon grey')
f.send.scripts.OnEnter(f.send)
assert(glyph.vertex[1] == 1, 'send glyph not white on hover')
f.send.scripts.OnLeave(f.send)
f.send:Disable()
assert(glyph.alpha < 1 and glyph.vertex[1] == ns.Palette.GREYS.muted[1], 'disabled send glyph not dimmed')
f.send:Enable()
assert(glyph.alpha == 1 and glyph.vertex[1] == icon[1], 'send glyph stayed dim after Enable')

-- Title bar search box and the log's scroll bar are styled; the log keeps BugSack's font and no box.
assert(f.search.skin.EditBox, 'search box not styled')
assert(f.scroll.ScrollBar.skin.ScrollBar, 'scroll bar not styled')
assert(f.text.font == 'GameFontHighlightSmall' and not f.text.skin.EditBox, 'error log font or box changed')
assert(f.title.font == 'eui', 'title not in the EllesmereUI font')

-- Options tab controls (built hidden) are styled.
assert(f.check.skin.Checkbox, 'options checkbox not styled')

-- Tabs: house tabs, not boxed buttons; selection follows PanelTemplates without a skin pass.
for _, tab in ipairs(f.tabs) do assert(tab.skin.Tab and not tab.skin.Button, 'tab not styled as a tab') end
assert(f.tabs[1].selected == true and f.tabs[2].selected == false, 'initial tab selection not applied')
local queued = #T.timers
PanelTemplates_DeselectTab(f.tabs[1]); PanelTemplates_SelectTab(f.tabs[2])
assert(f.tabs[2].selected == true and f.tabs[1].selected == false, 'tab selection not followed')
assert(#T.timers == queued, 'tab selection queued a skin pass')
local writes = 0
local set = T.S.SetTabSelection
T.S.SetTabSelection = function(...) writes = writes + 1; return set(...) end
PanelTemplates_SelectTab(f.tabs[2]); PanelTemplates_DeselectTab(f.tabs[3])
assert(writes == 0, 'unchanged tab selection repainted')
T.S.SetTabSelection = set

-- Warm passes and later opens create nothing and move nothing.
local regions = #f.window.regions + #f.send.regions
BugSack.OpenSack(); T.Refresh('BugSack'); T.Refresh('BugSack')
assert(opened == 2, 'OpenSack original not run on a later open')
assert(#f.window.regions + #f.send.regions == regions, 'warm pass created regions')
assert(geometry == 0, 'skin changed BugSack geometry')
for i, frame in ipairs(laidOut) do assert(Points(frame) == before[i], 'layout changed on a warm pass') end
print('PASS: BugSack first-open shell, native layout kept, flat bottom buttons, send glyph states, search and scroll bar, log font kept, tab selection without a pass, options controls, warm passes')
