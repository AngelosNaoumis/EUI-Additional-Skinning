-- Button labels (ns.StyledFacade): readable colour follows the enabled state through OnEnable/OnDisable alone,
-- no hover or mouse-up hooks unless the button has a highlight font (then OnEnter/OnLeave, also when set later),
-- and a warm repaint writes nothing to the overlay label while text and anchor changes still reach it.
local T = dofile('tests/support.lua')
local ns = T.Load()
local facade = ns.StyledFacade(T.S, 'LabelSpec')

local function Button(text)
    local btn = T.Frame('Button', T.Frame('Frame'))
    btn.label = T.FontString(btn, text)
    btn.label:SetTextColor(0.15, 0.15, 0.15, 0.3)
    return btn
end

-- State: a disabled button reads as disabled, an enabled one as enabled, with no method hooks
-- on Enable/Disable/SetEnabled (OnEnable/OnDisable cover all three).
local plain = Button('Search')
local hooked = {}
local hook = hooksecurefunc
hooksecurefunc = function(object, name, ...)
    if object == plain then hooked[name] = true end
    return hook(object, name, ...)
end
facade.Button(plain)
hooksecurefunc = hook
assert(not hooked.Enable and not hooked.Disable and not hooked.SetEnabled,
    'Enable/Disable/SetEnabled are hooked although OnEnable/OnDisable already fire for them')
assert(plain.label.textColor[1] >= 0.75, 'enabled label not readable')
-- The engine applies the disabled font's colour without a Lua call; only OnDisable sees it.
plain.label.textColor = {0.05, 0.05, 0.05, 0.2}
plain:Disable()
assert(plain.label.textColor[1] >= 0.62 and plain.label.textColor[1] < 0.75,
    'OnDisable did not repaint the label as disabled: ' .. plain.label.textColor[1])
plain.label.textColor = {0.2, 0.2, 0.2, 0.4}
plain:Enable()
assert(plain.label.textColor[1] >= 0.75, 'OnEnable did not repaint the label as enabled')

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
local overlay
for _, child in ipairs(framed.children) do
    if ns.OwnFrames[child] then
        for _, region in ipairs(child.regions) do if region.kind == 'FontString' then overlay = region end end
    end
end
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

print('PASS: button labels: state repaint through OnEnable/OnDisable, hover hooks only with a highlight font, warm repaints write nothing')
