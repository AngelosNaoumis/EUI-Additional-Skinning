-- Popup menus: scoped legacy/library/modern menus, submenu ownership, native restoration, combat deferral, texture-only dialogs.
local timers, errors, looks = {}, {}, {}
local combat, accent = false, 0.4
local ns = {IsEnabled = function(module) return module and module.enabled end}
dofile('tests/core_stub.lua')(ns) -- Core's helpers, which the real TOC loads first (its OnEvent is replaced below)
-- Core's shared event delivery and own-frame set, which the real TOC loads first.
local listeners = {}
function ns.OnEvent(event, callback)
    listeners[event] = listeners[event] or {}
    listeners[event][#listeners[event] + 1] = callback
end
local function Fire(event, ...)
    for _, callback in ipairs(listeners[event] or {}) do callback(event, ...) end
end
ns.OwnFrames = {}
C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}
InCombatLockdown = function() return combat end
geterrorhandler = function() return function(e) errors[#errors + 1] = e end end
hooksecurefunc = function(obj, name, callback)
    local original = obj[name]
    obj[name] = function(...)
        local values = table.pack(original(...)); callback(...); return table.unpack(values, 1, values.n)
    end
end
local function flush()
    local rounds = 0
    while #timers > 0 do
        local batch = timers; timers = {}; for _, fn in ipairs(batch) do fn() end
        rounds = rounds + 1; assert(rounds < 15, 'menu refresh loop')
    end
end
local function region(kind)
    local r = {kind = kind or 'Texture', alpha = 0.8, color = {1, 0.82, 0, 1}, font = {'native-font', 13, 'OUTLINE'}, text = '|Temote-art:0|t xqcA'}
    function r:GetObjectType() return self.kind end
    function r:IsShown() return self.shown ~= false end
    function r:SetSize() end
    function r:SetHeight() end
    function r:SetAllPoints() end
    function r:SetDrawLayer(value) self.layer = value end
    function r:SetPoint() end
    function r:SetColorTexture(...) self.color = {...} end
    function r:SetTexture(path) self.path = path end
    function r:GetAlpha() return self.alpha end
    function r:SetAlpha(a) self.alpha = a end
    function r:GetDrawLayer() return self.layer or 'BACKGROUND' end
    function r:GetVertexColor() return table.unpack(self.color) end
    function r:SetVertexColor(...) self.color = {...} end
    function r:GetFont() return table.unpack(self.font) end
    function r:SetFont(...) self.font = {...} end
    return r
end
local function frame(kind, name, parent)
    local f = {kind = kind or 'Frame', name = name, shown = false, alpha = 1, children = {}, regions = {}, hooks = {}, scripts = {}}
    function f:GetObjectType() return self.kind end
    function f:CreateTexture(_, layer) local r = region(); r.layer = layer; self.regions[#self.regions + 1] = r; return r end
    function f:GetName() return self.name end
    function f:IsProtected() return self.protected end
    function f:IsForbidden() return self.forbidden end
    function f:GetRegions() return table.unpack(self.regions) end
    function f:GetChildren() return table.unpack(self.children) end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetFrameLevel() return 5 end
    function f:SetFrameLevel(v) self.level = v end
    function f:SetAllPoints() end
    function f:EnableMouse(v) self.mouse = v end
    function f:IsShown() return self.shown end
    function f:HookScript(event, callback) self.hooks[event] = callback end
    function f:RegisterEvent() end
    function f:SetScript(event, callback) self.scripts[event] = callback end
    function f:Hide() self.shown = false; if self.hooks.OnHide then self.hooks.OnHide() end end
    if parent then parent.children[#parent.children + 1] = f end
    if name then _G[name] = f end
    return f
end
CreateFrame = function(kind, _, parent)
    return frame(kind, nil, parent)
end
ToggleDropDownMenu = function() return 'native-original', nil, 9 end
UIDropDownMenu_AddButton = function() end
local S = {GetFont = function() return 'eui-font', '' end, GetAccentColor = function() return accent, 0.5, 0.6 end,
    GetPanelColor = function() return 0.03, 0.03, 0.03, 0.95 end,
    OnLooksChanged = function(fn) looks[#looks + 1] = fn end}
function S.Shell(f, options) f.shell = true; assert(options.noTopBar) end
local module = {enabled = true}
assert(loadfile('EUIAdditionalSkinning/Engine/EUI.lua'))('EUIAdditionalSkinning', ns)
assert(loadfile('EUIAdditionalSkinning/Engine/Palette.lua'))('EUIAdditionalSkinning', ns)
assert(loadfile('EUIAdditionalSkinning/Engine/Menus.lua'))('EUIAdditionalSkinning', ns)
local owner, unrelated = frame(), frame()
DropDownList1 = frame('Frame', 'DropDownList1')
DropDownList1.MenuBackdrop = frame('Frame', nil, DropDownList1)
local button = frame('Button', 'DropDownList1Button1', DropDownList1)
local text, highlight, arrow = region('FontString'), region(), region()
button.regions = {text}
button.GetFontString = function() return text end
button.GetHighlightTexture = function() return highlight end
button.ExpandArrow = arrow
button.callback = function() return 'emote-insert-original' end
button.disabled = true
DropDownList1.dropdown, DropDownList1.shown = owner, true
ns.BindPopupOwner(S, module, owner); flush()
assert(DropDownList1.MenuBackdrop.alpha == 0 and text.font[1] == 'eui-font')
assert(text.color[2] == 0.82 and text.text == '|Temote-art:0|t xqcA' and button.callback() == 'emote-insert-original' and button.disabled)
assert(arrow.color[1] == accent and highlight.color[4] == 0.1)
local layer = DropDownList1.children[#DropDownList1.children]
assert(layer.shell and not layer.accent and layer.mouse == false and layer.level < DropDownList1:GetFrameLevel(),
    'legacy menu acquired a retired top accent stripe')
-- Submenus inherit root ownership, retaining independent content/actions.
DropDownList2 = frame('Frame', 'DropDownList2'); DropDownList2.shown = true; DropDownList2.dropdown = button
DropDownList2.Backdrop = frame('Frame', nil, DropDownList2)
local sub = frame('Button', nil, DropDownList2); sub.regions = {region('FontString')}
local a, b, c = ToggleDropDownMenu(); assert(a == 'native-original' and b == nil and c == 9)
assert(DropDownList2.Backdrop.alpha == 0 and sub.regions[1].font[1] == 'eui-font', 'submenu exposed native style until timer')
flush()
assert(DropDownList2.Backdrop.alpha == 0 and sub.regions[1].font[1] == 'eui-font')
-- Clicks inside a skinned submenu still run the native handler.
sub.scripts.OnClick = function() return 'native nested selection' end
ns.RefreshPopupMenusNow()
assert(sub.scripts.OnClick() == 'native nested selection' and layer.alpha == 1)
accent = 0.9; for _, fn in ipairs(looks) do fn() end; flush(); assert(arrow.color[1] == 0.9)
DropDownList1:Hide(); DropDownList2:Hide()
assert(layer.alpha == 0 and DropDownList1.MenuBackdrop.alpha == 1 and text.font[1] == 'native-font')
assert(arrow.color[2] == 0.82 and highlight.color[4] == 1)
-- A refresh while the menu is hidden leaves it native.
ns.RefreshPopupMenusNow()
assert(DropDownList1.MenuBackdrop.alpha == 1 and text.font[1] == 'native-font', 'a hidden menu was styled again')
-- Reuse for an unrelated addon must not inherit our overlay or font.
DropDownList1.dropdown, DropDownList1.shown = unrelated, true
ToggleDropDownMenu(); flush()
assert(layer.alpha == 0 and text.font[1] == 'native-font' and DropDownList1.MenuBackdrop.alpha == 1)
-- Native changes during owner replacement win over old snapshot values.
DropDownList1.dropdown = owner; ToggleDropDownMenu(); flush()
DropDownList1.dropdown = unrelated; text:SetFont('other-native-font', 17, 'THICKOUTLINE')
ToggleDropDownMenu(); flush(); assert(text.font[1] == 'other-native-font' and text.font[2] == 17)
-- Independent module toggles and combat deferral.
local emoteOwner = frame()
local emoteModule = {enabled = true}
DropDownList1.dropdown, DropDownList1.shown = emoteOwner, true
ns.BindPopupOwner(S, emoteModule, emoteOwner); ToggleDropDownMenu(); flush()
assert(DropDownList1.MenuBackdrop.alpha == 0, 'menu of a second module not styled')
emoteModule.enabled = false; for _, fn in ipairs(looks) do fn() end; flush()
assert(DropDownList1.MenuBackdrop.alpha == 1, 'menu kept our style with its module off')
emoteModule.enabled = true; combat = true; ns.RefreshPopupMenus(); flush()
assert(DropDownList1.MenuBackdrop.alpha == 1, 'menu styled in combat')
combat = false; Fire('PLAYER_REGEN_ENABLED'); flush()
assert(DropDownList1.MenuBackdrop.alpha == 0, 'menu not styled after combat')
DropDownList1:Hide(); DropDownList1.dropdown = unrelated; ns.RefreshPopupMenusNow()
-- A menu list (a fresh DropDownList1): plain 8x8 check markers in the accent, restored when the
-- skin is off or the list is reused by an unrelated owner.
local previousLibList = DropDownList1
local libOwner, libModule = frame(), {enabled = true}
local libList = frame('Frame', 'DropDownList1'); DropDownList1 = libList
libList.Backdrop = frame('Frame', nil, libList)
local libRow = frame('Button', nil, libList)
local libText = region('FontString'); libRow.regions = {libText}
libRow.GetFontString = function() return libText end
libRow.Check, libRow.UnCheck = region(), region()
libRow.Check.shown, libRow.UnCheck.shown = false, true
libList.dropdown, libList.shown = libOwner, true
ns.BindPopupOwner(S, libModule, libOwner)
local libLayer = libList.children[#libList.children]
assert(libLayer.shell and not libLayer.accent and libList.Backdrop.alpha == 0)
local checkedMarker, uncheckedMarker = libRow.regions[2], libRow.regions[3]
assert(#libRow.regions == 3, 'a library row gained more than its two markers')
assert(checkedMarker.alpha == 0 and uncheckedMarker.alpha == 1 and uncheckedMarker.color[1] == 0.3)
libRow.Check.shown, libRow.UnCheck.shown = true, false
libRow.hooks.OnClick()
assert(checkedMarker.alpha == 1 and uncheckedMarker.alpha == 0 and checkedMarker.color[1] == accent)
for _ = 1, 100 do libRow.hooks.OnClick() end
assert(#libRow.regions == 3, 'repeated clicks recreated markers')
libModule.enabled = false; ns.RefreshPopupMenusNow()
assert(checkedMarker.alpha == 0 and uncheckedMarker.alpha == 0 and libRow.Check.alpha == 0.8)
libModule.enabled = true; ns.RefreshPopupMenusNow()
libList.dropdown = unrelated; ns.RefreshPopupMenusNow()
assert(checkedMarker.alpha == 0 and libRow.Check.alpha == 0.8)
assert(libText.font[1] == 'native-font' and libText.color[2] == 0.82)
libList:Hide(); DropDownList1 = previousLibList
flush()
assert(#errors == 0, table.concat(errors, '\n'))
print('PASS: scoped dropdown/submenu styling, native reuse/restoration, no top accents, preserved actions/colors, independent toggles and combat deferral')
