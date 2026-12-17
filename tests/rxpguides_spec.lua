local T = dofile('tests/support.lua')
T.Load('Skins/RXPGuides.lua')
local root = T.Frame('Frame', nil, 'RXPFrame')
local function child(parent) return T.Frame('Frame', parent) end
root.GuideName, root.Footer, root.BottomFrame = child(root), child(root), child(root)
local title = root.GuideName
title.bg, title.icon = T.Texture(title, 'BACKGROUND'), T.Texture(title, 'ARTWORK')
root.Footer.bg = T.Texture(root.Footer, 'BACKGROUND')
local list, steps = child(root.BottomFrame), child(root)
root.ScrollChild, root.CurrentStepFrame = list, steps
local line, step = child(list), child(steps)
list.framePool, steps.framePool = {line}, {step}
step.number = child(step)
local check = T.Frame('CheckButton', step)
T.Install('RXPGuides')
assert(root.BottomFrame.backdrop and title.backdrop and root.Footer.backdrop, 'guide surfaces')
assert(title.bg:GetAlpha() == 0 and root.Footer.bg:GetAlpha() == 0 and title.icon:GetAlpha() == 1, 'banner only')
assert(step.backdrop and step.number.backdrop and not check.skin.Checkbox, 'step badge and native check')
local before = line.backdropColor
line.mouseOver = true
line:SetBackdropColor(1, 0, 1, 1)
T.Flush()
assert(line.backdropColor[1] ~= 1 and line.backdropColor[1] ~= before[1], 'hover tint')
local extra = child(steps)
steps.framePool[2] = extra
steps:SetHeight(80)
T.Flush()
assert(extra.backdrop, 'late active step')
title:SetBackdrop({bgFile = 'restored'})
T.Flush()
assert(title.backdrop.bgFile ~= 'restored', 'theme reset')
print('PASS: RestedXP guide, hover, step pools and native icons')
