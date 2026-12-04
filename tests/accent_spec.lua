-- The shared shell adds no top accent texture or look-change callback.
local T = dofile('tests/support.lua')
local ns = T.Load()
local frame = T.Frame('Frame', nil, 'AccentRegressionWindow')
local regionCount, callbackCount = #frame.regions, #T.looks

local H = ns.CreateSkinHelper(T.S, {})
H.Shell(frame, function() end)
H.Shell(frame, function() end)
assert(frame.skin.Shell, 'removing the accent also removed the window shell')
assert(#frame.regions == regionCount, 'shell attached a top accent or duplicated a region')

assert(#T.looks == callbackCount, 'shell added a look-change callback')

print('PASS: shared shell adds no top accent texture/callback and remains idempotent')

-- Soft skins keep their nested surfaces but use the native window edge when supported.
local ffd, edges = {}, 0
local function AtlasBorder(owner)
    edges = edges + 1
    local host = T.Frame('Frame', owner)
    ffd[owner] = {atlasBorderFrame = host}
    ffd[host] = {windowBorderBody = owner}
end
EllesmereUI._ModuleNS = {EllesmereUIBlizzardSkin = {WSkin = {
    FFD = ffd, RegisterWindowBorder = function() end, AtlasBorder = AtlasBorder,
}}}
local iconCall
local raw = {apiVersion = 4, Button = T.S.Button, Panel = T.S.Panel, EditBox = T.S.EditBox,
    SquareIcon = function(...) iconCall = {...} end, Shell = function(owner, opts)
    owner.skin.Shell = opts
    if not opts.noBorder then AtlasBorder(owner) end
end}
local modern = ns.CreateSoftSkin(ns.StyledFacade(raw), {})
local window = T.Frame('Frame')
modern.Shell(window, {noTopBar = true})
local host = ns.NativeWindowBorder(window)
assert(window.skin.Shell.noTopBar and not window.skin.Shell.noBorder and host and ns.OwnFrames[host],
    'soft skin suppressed the native window border or exposed its host to scans')

local toast = T.Frame('Frame')
toast.Center = T.Texture(toast, 'BACKGROUND')
modern.Panel(window, {inset = true})
modern.EditBox(window, {padInput = true})
assert(window.skin.Panel.inset and not window.skin.Panel.noBorder,
    'soft skin suppressed the panel border explicitly requested from EllesmereUI')
assert(window.skin.EditBox.padInput and not window.skin.EditBox.noBorder,
    'soft skin did not pass the documented edit box options to EllesmereUI')
local icon = T.Texture(window, 'ARTWORK')
local iconFacade = ns.CreateSoftSkin(raw, {}, function() return true end)
iconFacade.SquareIcon(icon, window, 4)
assert(iconCall[1] == icon and iconCall[2] == nil and iconCall[3] == 4,
    'soft icon adapter lost the rarity when leaving a decorative slot border alone')

T.S.apiVersion = 1
-- A border turned off (size 0; a nil style falls back to the EllesmereUI Windows border).
local providerStyle = {size = 0}
ns.SetConfiguredBorderStyleProvider(function() return providerStyle end)
ns.CreateSkinHelper(T.S, {}).FloatingPanel(toast)
assert(toast.skin.Panel == true and not toast.skin.Shell and toast.Center:GetAlpha() == 0,
    'animated panel did not use the public bordered panel primitive in place')
-- With a configured border style, a floating panel (Field Guide toasts and target panel) gets that
-- border instead of the panel's own 1px grey edge.
local configured = {}
EllesmereUI.ApplyBorderStyle = function(frame, size) configured[frame] = size end
providerStyle = {size = 2, texture = 'pixel', r = 0, g = 0, b = 0, a = 1}
local note = T.Frame('Frame'); note.Center = T.Texture(note, 'BACKGROUND')
ns.CreateSkinHelper(T.S, {}).FloatingPanel(note)
assert(type(note.skin.Panel) == 'table' and note.skin.Panel.noBorder and configured[note] == 2 and note.Center:GetAlpha() == 0,
    'floating panel kept the grey edge instead of the configured border')

-- Soft skin on an older EllesmereUI: a borderless control's new 1px edges are cleared and stay
-- cleared when EllesmereUI repaints them; a bordered control keeps them. The repaint hook does
-- nothing while the skin is off.
local on = true
local softModule = {id = 'SoftSpec', skin = {IsEnabled = function() return on end}}
local edgeHosts = {}
local legacy = {apiVersion = 1, Button = function(button)
    local host = T.Frame('Frame', button); edgeHosts[button] = host
    for i = 1, 4 do
        local edge = T.Texture(host, 'BORDER'); edge:SetSize(i <= 2 and 1 or 20, i <= 2 and 20 or 1)
        edge:SetColorTexture(1, 1, 1, 1)
    end
end}
local plainButton, keptButton = T.Frame('Button'), T.Frame('Button')
local soft = ns.CreateSoftSkin(legacy, softModule, function(f) return f == plainButton end)
soft.Button(plainButton); soft.Button(keptButton)
local function Alphas(button)
    local out = {}
    for _, edge in ipairs(edgeHosts[button].regions) do out[#out + 1] = edge.color[4] end
    return table.concat(out, ',')
end
assert(Alphas(plainButton) == '0,0,0,0' and Alphas(keptButton) == '1,1,1,1',
    'soft skin did not clear the borderless edges or cleared a bordered control: '
    .. Alphas(plainButton) .. ' / ' .. Alphas(keptButton))
local edge = edgeHosts[plainButton].regions[1]
edge:SetColorTexture(1, 1, 1, 1)
assert(edge.color[4] == 0, 'a repaint by EllesmereUI brought the borderless edge back')
on = false; edge:SetColorTexture(1, 1, 1, 1)
assert(edge.color[4] == 1, 'the soft border hook still ran while the skin was off')
print('PASS: soft skin clears borderless 1px edges, keeps bordered ones, holds them through repaints, idle while off')
