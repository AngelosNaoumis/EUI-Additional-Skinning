-- Button labels (ns.StyledFacade): readable colour follows the enabled state after Enable, Disable and
-- SetEnabled (the label and the overlay label), no hover or mouse-up hooks unless the button has a
-- highlight font (then OnEnter/OnLeave, also when set later), and a warm repaint writes nothing to
-- the overlay label while text and anchor changes still reach it.
local T = dofile('tests/support.lua')
local ns = T.Load()
local facade = ns.StyledFacade(T.S, 'LabelSpec')

local function Button(text)
    local btn = T.Frame('Button', T.Frame('Frame'))
    btn.label = T.FontString(btn, text)
    btn.label:SetTextColor(0.15, 0.15, 0.15, 0.3)
    return btn
end
local function Overlay(btn)
    for _, child in ipairs(btn.children) do
        if ns.OwnFrames[child] then
            for _, region in ipairs(child.regions) do if region.kind == 'FontString' then return region end end
        end
    end
end

-- State: the button switches its label to the state's font colour only after OnEnable/OnDisable ran
-- (BugSack's Previous/Next/Send). The repaint hooks the methods, so it sees the new colour.
local plain = Button('Search')
plain.normalFont = {textColor = {0.2, 0.2, 0.2, 0.4}}
plain.disabledFont = {textColor = {0.05, 0.05, 0.05, 0.2}}
local hooked = {}
local hook = hooksecurefunc
hooksecurefunc = function(object, name, ...)
    if object == plain then hooked[name] = true end
    return hook(object, name, ...)
end
facade.Button(plain)
hooksecurefunc = hook
assert(hooked.Enable and hooked.Disable and hooked.SetEnabled,
    'Enable/Disable/SetEnabled not hooked: OnEnable/OnDisable run before the state colour is applied')
assert(not plain.scripts.OnEnable and not plain.scripts.OnDisable, 'state repaints twice (scripts and methods)')
local overlay = Overlay(plain)
local function Disabled(c) return c[1] >= 0.62 and c[1] < 0.75 end
assert(plain.label.textColor[1] >= 0.75 and overlay.textColor[1] >= 0.75, 'enabled label not readable')
for _, step in ipairs({{'Disable'}, {'Enable'}, {'SetEnabled', false}, {'SetEnabled', true}, {'Disable'}}) do
    plain[step[1]](plain, step[2])
    local enabled = plain:IsEnabled()
    for _, c in ipairs({plain.label.textColor, overlay.textColor}) do
        assert(enabled and c[1] >= 0.75 or not enabled and Disabled(c),
            step[1] .. ' left the ' .. (enabled and 'enabled' or 'disabled') .. ' label at ' .. c[1])
    end
end
plain:Enable()

-- A label whose colour reports alpha 0 still drives the overlay (in game, labels recoloured through
-- EllesmereUI's S.Font report alpha 0; BugSack's disabled Previous kept a yellow overlay).
local faded = Button('Previous')
faded.normalFont = {textColor = {1, 0.82, 0, 0}}
faded.disabledFont = {textColor = {0.65, 0.65, 0.65, 0}}
facade.Button(faded)
local fadedOverlay = Overlay(faded)
faded:Disable()
assert(Disabled(fadedOverlay.textColor), 'a label colour with alpha 0 left the overlay at ' .. fadedOverlay.textColor[1])
faded:Enable()
assert(fadedOverlay.textColor[1] == 1 and fadedOverlay.textColor[2] == 0.82,
    'a label colour with alpha 0 did not bring the enabled colour back to the overlay')

-- Hover: no OnEnter/OnLeave/OnMouseUp hooks without a highlight font.
local scripts = {}
for _, name in ipairs({'OnEnter', 'OnLeave', 'OnMouseUp'}) do scripts[name] = plain.scripts[name] end
assert(not scripts.OnEnter and not scripts.OnLeave and not scripts.OnMouseUp,
    'a button without a highlight font repaints its label on hover or mouse-up')

-- With a highlight font, hover repaints (the engine swaps that font without a Lua call).
local highlit = Button('Bid')
highlit:SetHighlightFontObject('GameFontHighlight')
facade.Button(highlit)
assert(highlit.scripts.OnEnter and highlit.scripts.OnLeave and not highlit.scripts.OnMouseUp,
    'a button with a highlight font does not repaint on hover')

-- A highlight font set later adds the hover hooks once.
plain:SetHighlightFontObject('GameFontHighlight')
assert(plain.scripts.OnEnter and plain.scripts.OnLeave, 'a highlight font set later added no hover repaint')
local onEnter = plain.scripts.OnEnter
plain:SetHighlightFontObject('GameFontHighlightSmall')
assert(plain.scripts.OnEnter == onEnter, 'a second highlight font hooked hover again')

-- The overlay label: a warm repaint writes nothing; new text and new anchors still reach it.
local framed = Button('Post')
framed.label:SetPoint('LEFT', framed.parent, 'LEFT', 6, 0)
facade.Button(framed)
overlay = Overlay(framed)
assert(overlay and overlay.text == 'Post' and overlay.points[1][2] == framed.parent, 'overlay label missing or misplaced')
local writes = 0
for _, name in ipairs({'SetPoint', 'ClearAllPoints', 'SetText', 'SetTextColor', 'SetAlpha', 'SetJustifyH', 'SetWordWrap'}) do
    local original = overlay[name]
    overlay[name] = function(...) writes = writes + 1; return original(...) end
end
for _ = 1, 50 do framed.label:SetText('Post') end
assert(writes == 0, 'a warm repaint rewrote the overlay label ' .. writes .. ' times')
framed.label:SetText('Post All')
assert(overlay.text == 'Post All' and writes == 1, 'new text did not reach the overlay alone')
framed.label:ClearAllPoints(); framed.label:SetPoint('RIGHT', framed.parent, 'RIGHT', -6, 0)
framed.label:SetText('Post All')
assert(overlay.points[1][1] == 'RIGHT' and #overlay.points == 1, 'new anchors did not reach the overlay')

print('PASS: button labels: state repaint after Enable/Disable/SetEnabled (label and overlay), hover hooks only with a highlight font, warm repaints write nothing')
