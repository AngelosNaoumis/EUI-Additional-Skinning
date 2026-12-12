-- ns.Skin: target waiting, root modes and shells, auto-styled controls, pass order,
-- visible-only walking, combat deferral, gates, events, build merging, looks, fonts, no old-addon guard.
local T = dofile('tests/support.lua')
local ns = T.Load()
local calls, passes = {}, 0

FakeAddon = nil
local window = T.Frame('Frame', nil, 'FakeWindow')
local content, dialog, controls = T.Frame('Frame'), T.Frame('Frame'), T.Frame('Frame')
local button = T.Frame('Button', window); button.label = T.FontString(button, 'Go')
local input = T.Frame('EditBox', window)
local bar = T.Frame('StatusBar', window); function bar:SetStatusBarColor() end
local title = T.FontString(window, 'Title')
local hidden = T.Frame('Frame'); hidden.shown = false
local gated = false

ns.Skin('Fake', {
    label = 'Fake Addon',
    available = function() return FakeAddon ~= nil end,
    events = {'FAKE_EVENT'},
    event = function(_, event) calls[#calls + 1] = event end,
    setup = function(C)
        C.AddRoot(window, 'window'); C.AddRoot(content, 'content'); C.AddRoot(dialog, 'dialog')
        C.AddRoot(controls); C.AddRoot(hidden)
    end,
    active = function() return not gated end,
    build = function(C)
        -- Handlers returned here and fields on the spec combine.
        return {
            before = function() passes = passes + 1; calls[#calls + 1] = 'before' end,
            visit = function(_, f, kind)
                if f == window then calls[#calls + 1] = 'visit'; C.H.Font(title) end
            end,
        }
    end,
    after = function() calls[#calls + 1] = 'after' end,
})

-- Registered under the collection prefix; waits for its target addon.
local module = T.Install('Fake')
assert(module.label == 'Fake Addon' and not module.attempted, 'installed without its target')
FakeAddon = {}
T.Fire('ADDON_LOADED'); T.Flush()
assert(module.active and passes == 1, 'did not install once the target loaded')

-- Modes decide the shell; controls are styled by kind; passes run before, visit, after.
assert(window.skin.Shell and next(window.skin.Shell) == nil, 'window shell')
assert(content.skin.Shell.noTopBar and dialog.skin.Shell.bottomBar == 32, 'content/dialog shells')
assert(controls.skin.Shell == nil and hidden.skin.Shell == nil, 'controls roots must not be shelled')
assert(button.skin.Button and input.skin.EditBox.padInput, 'controls not auto-styled')
assert(calls[1] == 'before' and calls[2] == 'visit' and calls[#calls] == 'after', 'pass order')
-- A status bar gets EllesmereUI's bar fill, and again whenever its owner recolours it.
assert(bar.skin.ApplyBarFill, 'status bar not given the bar fill')
bar.skin.ApplyBarFill = nil
bar:SetStatusBarColor(1, 0, 0)
assert(bar.skin.ApplyBarFill, 'bar fill not reapplied after SetStatusBarColor')
assert(title.font == 'eui', 'visit font not applied')

-- Warm passes: fonts already in place are not rewritten.
local writes = title.fontWrites
T.Refresh('Fake'); T.Refresh('Fake')
assert(title.fontWrites == writes and passes == 3, 'warm pass rewrote a font')

-- Enabling or disabling a walked button queues no pass (its label repaints itself); a click does.
button:Disable(); button:Enable(); T.Flush()
assert(passes == 3, 'enable/disable queued a full pass')
button.scripts.OnClick(button); T.Flush()
assert(passes == 4, 'a click did not queue a pass')

-- Hidden roots are walked once, then only after they show.
local late = T.Frame('Button', hidden); late.label = T.FontString(late, 'Late')
T.Refresh('Fake'); assert(not late.skin.Button, 'hidden root walked again')
hidden:Show(); T.Flush(); assert(late.skin.Button, 'shown root not styled')

-- Combat defers the pass; leaving combat resumes it once.
T.combat = true
local before = passes
T.Refresh('Fake'); assert(passes == before, 'skinned in combat')
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush(); assert(passes == before + 1, 'deferred pass did not resume')
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush(); assert(passes == before + 1, 'idle combat end refreshed')

-- Extra events reach the skin and refresh it; EUI look changes refresh it.
T.Fire('FAKE_EVENT'); T.Flush(); assert(calls[#calls] == 'after' and passes == before + 2)
local seen = false
for _, call in ipairs(calls) do if call == 'FAKE_EVENT' then seen = true end end
assert(seen, 'skin event handler not called')
-- Broad events can reject an unrelated occurrence without queuing a pass.
local filteredRuns = 0
ns.Skin('FilteredEvent', {available = function() return true end, events = {'FILTERED_EVENT'},
    event = function(_, _, value) return value == 'wanted' end,
    before = function() filteredRuns = filteredRuns + 1 end})
T.Install('FilteredEvent')
local filteredBaseline = filteredRuns
T.Fire('FILTERED_EVENT', 'unrelated'); T.Flush()
assert(filteredRuns == filteredBaseline, 'rejected event queued a pass')
T.Fire('FILTERED_EVENT', 'wanted'); T.Flush()
assert(filteredRuns == filteredBaseline + 1, 'accepted event did not queue a pass')
for _, fn in ipairs(T.looks) do fn() end
T.Flush(); assert(passes == before + 3, 'look change did not refresh')

-- active() false leaves the target alone for that pass.
gated = true; T.Refresh('Fake'); assert(passes == before + 3, 'gated pass ran')
gated = false

-- ace = true styles AceGUI widgets before the skin's own visit sees them.
local aceRoot = T.Frame('Frame')
local aceFrame = T.Frame('Frame', aceRoot); local aceDrop = T.Frame('Button', aceFrame)
aceFrame.obj = {type = 'Dropdown', frame = aceFrame, dropdown = aceDrop}
local visitedAce = false
ns.Skin('AceUser', {ace = true, available = function() return true end,
    setup = function(C) C.AddRoot(aceRoot) end,
    visit = function(_, f) if f == aceFrame then visitedAce = true end end})
T.Install('AceUser')
assert(aceDrop.skin.Dropdown and not visitedAce, 'ace widget not handled first')

-- Another skinning addon being loaded does not stop a skin (no old-addon guard).
ns.Skin('Unguarded', {available = function() return true end,
    before = function() calls[#calls + 1] = 'unguarded' end})
T.loaded.OtherSkins = true
local unguarded = T.Install('Unguarded')
assert(unguarded.attempted and ns.IsEnabled(unguarded), 'a skin stood down beside another skinning addon')
T.loaded.OtherSkins = nil
-- ns.SkinModule: hook-driven skins on the same session. install runs once; refresh is queued,
-- coalesced and held through combat; C.Defer runs now or once after combat, latest call per key.
local installs, refreshes, ctx = 0, 0, nil
HookTarget = nil
ns.SkinModule('Hooky', {
    label = 'Hooky',
    available = function() return HookTarget ~= nil end,
    install = function(C) installs = installs + 1; ctx = C end,
    refresh = function() refreshes = refreshes + 1 end,
})
local hooky = T.Install('Hooky')
assert(installs == 0 and not hooky.attempted, 'hook-driven skin installed without its target')
HookTarget = {}
ns.Apply(); T.Flush()
assert(installs == 1 and refreshes == 1 and ctx and ctx.H and ctx.S and ctx.module == hooky, 'install or first pass missing')
hooky.refresh(); hooky.refresh(); T.Flush()
assert(refreshes == 2, 'refreshes in one frame were not combined: ' .. refreshes)
T.combat = true
hooky.refresh(); T.Flush()
assert(refreshes == 2, 'hook-driven pass ran in combat')
local ran = {}
assert(ctx.Defer('a', function() ran[#ran + 1] = 'a1' end) == false and #ran == 0, 'deferred work ran in combat')
ctx.Defer('a', function() ran[#ran + 1] = 'a2' end)
ctx.Defer('b', function() ran[#ran + 1] = 'b' end)
T.combat = false
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
table.sort(ran)
assert(#ran == 2 and ran[1] == 'a2' and ran[2] == 'b', 'deferred work not replayed once, latest per key')
assert(refreshes == 3, 'held pass did not resume after combat')
T.Fire('PLAYER_REGEN_ENABLED'); T.Flush()
assert(#ran == 2 and refreshes == 3, 'idle combat end replayed work')
assert(ctx.Defer('c', function() ran[#ran + 1] = 'c' end) == true and ran[3] == 'c', 'out of combat work did not run now')
-- runInCombat skins keep painting in combat.
local hot = 0
ns.SkinModule('HotSkin', {label = 'HotSkin', available = function() return true end, runInCombat = true,
    refresh = function() hot = hot + 1 end})
T.Install('HotSkin')
T.combat = true
T.Refresh('HotSkin')
T.combat = false
assert(hot == 2, 'runInCombat pass was held in combat: ' .. hot)

-- looks: new colours repaint in place; no full pass. Without it a looks change runs a full pass.
local repaints, full = 0, 0
ns.SkinModule('LookSkin', {label = 'LookSkin', available = function() return true end,
    refresh = function() full = full + 1 end, looks = function() repaints = repaints + 1 end})
T.Install('LookSkin')
local before = full
for _, callback in ipairs(T.looks) do callback() end
T.Flush()
assert(repaints == 1 and full == before, 'looks change ran a full pass instead of the repaint')

-- autoControls: an unnamed top-right button within 8px of the corner and 18 to 36px is a close button.
local cornerWindow = T.Frame('Frame', nil, 'CornerWindow')
local closer = T.Frame('Button', cornerWindow); closer:SetSize(36, 18); closer:SetPoint('TOPRIGHT', cornerWindow, 'TOPRIGHT', -8, 8)
local tooBig = T.Frame('Button', cornerWindow); tooBig:SetSize(37, 24); tooBig:SetPoint('TOPRIGHT', cornerWindow, 'TOPRIGHT', -2, -2)
local tooFar = T.Frame('Button', cornerWindow); tooFar:SetSize(24, 24); tooFar:SetPoint('TOPRIGHT', cornerWindow, 'TOPRIGHT', -9, 0)
ns.Skin('CornerSkin', {autoControls = true, available = function() return true end,
    setup = function(C) C.AddRoot(cornerWindow, 'window') end})
T.Install('CornerSkin'); T.Flush()
assert(closer.skin.CloseButton and not tooBig.skin.CloseButton and not tooFar.skin.CloseButton,
    'unnamed close button guessed wrong')
-- Decorations: children an EllesmereUI primitive creates on a frame are skipped by the walk (not
-- visited, not painted as panels) while they stay on that frame. A blank bgFile marks no panel.
local decoWindow = T.Frame('Frame', nil, 'DecoWindow')
local decoButton = T.Frame('Button', decoWindow); decoButton.label = T.FontString(decoButton, 'Go')
local blank = T.Frame('Frame', decoWindow); blank.backdrop = {bgFile = ' '}
local filled = T.Frame('Frame', decoWindow); filled.backdrop = {bgFile = 'Interface\\Buttons\\WHITE8X8'}
local made, visited, buttonCalls = {}, {}, 0
local plainButton = T.S.Button
T.S.Button = function(f, ...)
    buttonCalls = buttonCalls + 1
    if not made[f] then
        made[f] = T.Frame('Frame', f); made[f].backdrop = {bgFile = 'Interface\\Buttons\\WHITE8X8'}
    end
    return plainButton(f, ...)
end
ns.Skin('DecoSkin', {autoControls = true, available = function() return true end,
    setup = function(C) C.AddRoot(decoWindow, 'window') end,
    visit = function(_, f) visited[f] = (visited[f] or 0) + 1 end})
T.Install('DecoSkin'); T.Flush()
local deco = made[decoButton]
assert(deco and decoButton.skin.Button, 'decorated button not styled')
assert(not visited[deco] and not deco.skin.Panel, 'walk visited or painted an EllesmereUI decoration')
assert(not blank.skin.Panel, 'blank bgFile painted as a panel')
assert(filled.skin.Panel, 'backdrop with a fill not painted as a panel')
local calls0 = buttonCalls
T.Refresh('DecoSkin')
assert(buttonCalls > calls0 and not visited[deco], 'warm pass visited the decoration')
-- Moved to another frame, it is no longer that button's decoration.
deco:SetParent(decoWindow)
T.Refresh('DecoSkin')
assert(visited[deco], 'a decoration moved elsewhere is still skipped')
T.S.Button = plainButton
print('PASS: ns.Skin target waiting, root modes/shells, auto-styled controls, pass order, font skip, visible-only walks, combat deferral, events/looks, gates, ace flag, no old-addon guard, decorations skipped, blank backdrops; ns.SkinModule install/refresh/combat/Defer')
