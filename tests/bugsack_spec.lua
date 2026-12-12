-- BugSack: window built on first OpenSack is shelled in the same call (default window shell, square portrait, close button), BugSack's own layout is never moved, the bottom buttons are flat with their red three-slice faded, the title-bar send button keeps its size and gets a glyph that follows enabled and hover and an accent tint while held, the send dialog (found from the keyboard focus after a Send click) gets the window shell, a square portrait and flat buttons and keeps its layout, the search box and scroll bar are styled, the error log keeps its font, tabs follow PanelTemplates selection without a skin pass, options controls are styled, warm passes create nothing.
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
UIParent = UIParent or T.Frame('Frame', nil, 'UIParent')
local focus
GetCurrentKeyBoardFocus = function() return focus end

-- The send dialog as showSendPopup builds it on WoW Forever: unnamed, on UIParent, built on the
-- first Send click, its recipient box focused.
local popup
local sendClickFocuses = true
local function ShowSendPopup()
    if not popup then
        popup = {frame = T.Frame('Frame', UIParent)}
        local p = popup.frame
        p:Hide()
        p.NineSlice = T.Frame('Frame', p)
        p.TitleContainer = T.Frame('Frame', p)
        p.TitleContainer.TitleText = T.FontString(p.TitleContainer, 'BugSack')
        p.PortraitContainer = T.Frame('Frame', p)
        p.PortraitContainer.portrait = T.Texture(p.PortraitContainer, 'OVERLAY')
        p.PortraitContainer.portrait.path = 133642
        popup.text = T.FontString(p, 'Send all bugs ...')
        popup.text:SetPoint('TOP', 0, -40)
        popup.box = T.Frame('EditBox', p)
        popup.box:SetSize(220, 20); popup.box:SetPoint('TOP', popup.text, 'BOTTOM', 2, -12)
        popup.send = Button(p, nil, 'Send')
        popup.send:SetSize(128, 32); popup.send:SetPoint('BOTTOMRIGHT', p, 'BOTTOM', -6, 16)
        popup.close = Button(p, nil, 'Close')
        popup.close:SetSize(128, 32); popup.close:SetPoint('LEFT', popup.send, 'RIGHT', 12, 0)
        ThreeSlice(popup.send); ThreeSlice(popup.close)
    end
    popup.frame:Show()
    if sendClickFocuses then focus = popup.box; popup.box:SetFocus() end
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
    send:SetScript('OnClick', ShowSendPopup)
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
local glyph, press
for _, region in ipairs(f.send.regions) do
    if type(region.path) == 'string' and region.path:find('export') then glyph = region end
    if region.all == f.send then press = region end
end
assert(glyph.path and glyph.path:find('export'), 'send glyph missing')
local icon = ns.Palette.GREYS.icon
assert(glyph.vertex[1] == icon[1] and glyph.alpha == 1, 'enabled send glyph not the icon grey')
f.send.scripts.OnEnter(f.send)
assert(glyph.vertex[1] == 1, 'send glyph not white on hover')
f.send.scripts.OnLeave(f.send)
f.send:Disable()
assert(glyph.alpha < 1 and glyph.vertex[1] == ns.Palette.GREYS.muted[1], 'disabled send glyph not dimmed')
f.send.scripts.OnMouseDown(f.send)
assert(not press or press.shown == false, 'disabled send button shows the press tint')
f.send:Enable()
assert(glyph.alpha == 1 and glyph.vertex[1] == icon[1], 'send glyph stayed dim after Enable')
-- Held down: an accent tint over the button (its pushed art stays faded); released: gone.
assert(press and press.shown == false, 'send press tint missing or shown at rest')
f.send.scripts.OnMouseDown(f.send)
local ar, ag, ab = ns.Palette.Accent(T.S)
assert(press.shown and press.color[1] == ar and press.color[2] == ag and press.color[3] == ab
    and press.color[4] == 0.12, 'send press tint not the accent while held')
f.send.scripts.OnMouseUp(f.send)
assert(press.shown == false, 'send press tint stayed after release')

-- Send dialog: a click whose focus is not a box on a UIParent dialog adopts nothing.
sendClickFocuses = false
local strayParent = T.Frame('Frame', f.window)
strayParent.TitleContainer, strayParent.PortraitContainer = {}, {}
focus = T.Frame('EditBox', strayParent)
f.send.scripts.OnClick(f.send)
assert(not (strayParent.skin and strayParent.skin.Shell) and not popup.frame.skin.Shell, 'send dialog adopted from a box that is not on UIParent')
popup.frame:Hide()

-- The next click focuses the dialog's box: it is shelled in the same click, its layout kept.
sendClickFocuses = true
f.send.scripts.OnClick(f.send)
local d = popup
assert(type(d.frame.skin.Shell) == 'table', 'send dialog not shelled on the Send click')
assert(d.frame.PortraitContainer.portrait.alpha == 0, 'send dialog portrait not replaced')
assert(d.box.skin.EditBox, 'send dialog recipient box not styled')
for _, button in ipairs({d.send, d.close}) do
    assert(button.skin.Button and button.skin.StateButtonLabel, 'send dialog button not styled')
    assert(button.Left.alpha == 0 and button.Center.alpha == 0 and button.Right.alpha == 0,
        'send dialog button red art still shows')
end
assert(d.send.points[1][1] == 'BOTTOMRIGHT' and d.send.width == 128 and d.close.points[1][2] == d.send
    and d.box.points[1][2] == d.text, 'send dialog layout changed')
assert(d.frame.TitleContainer.TitleText.font == 'eui', 'send dialog title not in the EllesmereUI font')
-- Reopening creates nothing new.
local dialogRegions = #d.frame.regions
d.frame:Hide(); f.send.scripts.OnClick(f.send)
assert(#d.frame.regions == dialogRegions, 'send dialog reopen created regions')
d.frame:Hide(); focus = nil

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
print('PASS: BugSack first-open shell, native layout kept, flat bottom buttons, send glyph states and press tint, send dialog, search and scroll bar, log font kept, tab selection without a pass, options controls, warm passes')
