"""scripts/lint.py [eui]: outside Engine/EUI.lua, every direct reach into EllesmereUI is reported,
and gateway calls (ns.EUI.AtlasBorder, ...) and strings that only name EllesmereUI are not.
[state]: an `_eui*`, `euias*`, `gq*` or `<name>Skin*` field on a frame is reported; the same state in a weak table is not.
[grey]: a fixed text grey in a colour call or an r, g, b assignment is reported; palette reads,
white, black, dark fills, coloured tints and texture coordinates are not.
[global]: a read or assignment of a name the file never declares is reported (the /easnf debug crash
read a table that had moved to another file); fields, table keys, known globals and locals are not."""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
BAD = [
    'local a = _G.EllesmereUI',
    'local b = EllesmereUIDB',
    'local c = rawget(_G, "EllesmereUI")',
    'local d = x._ModuleNS',
    'local e = x.WSkin',
    'local f = _G._ECHAT_DB',
    'local g = x._chatCFD',
    'local h = x._bdBorderData',
    'local i = x._applyBlizzardConfiguredBorder',
    'local j = engine.FFD[frame]',
    'local k = engine.GetFFD',
    'local l = x.PanelPP',
    'local m = PP.mult',
    'local n = engine.AtlasBorder',
    'local o = engine.RefreshBorders',
    'local p = "Interface\\\\AddOns\\\\EllesmereUI\\\\media\\\\icons\\\\x.png"',
]
STATE_BAD = ['frame._euiPlate = plate', 'if bar._euiGroups then return end', 'button.euiasGlyph = glyph',
             'box.fdjSkinAligned = true', 'frame.gqManualHost = host']
STATE_GOOD = ['marks.plate[frame] = plate', 'local s2 = "_euiPlate"', 'if box.fdjSkinAligned == nil then end',
              'local s3 = frame.gqOuterBorder']
GREY_BAD = ['H.Font(label, 0.65, 0.65, 0.68)', 'icon:SetVertexColor(0.8, 0.8, 0.82, 1)',
            'local r, g, b = 0.86, 0.86, 0.89', 'GameTooltip:AddLine(text, .75, .75, .75)']
GREY_GOOD = ['H.Font(label, ns.Palette.Grey("muted"))', 'icon:SetVertexColor(1, 1, 1, 0.25)',
             't:SetColorTexture(0.08, 0.08, 0.08, 0.7)', 'icon:SetVertexColor(0.75, 0.53, 0.32)',
             'icon:SetTexCoord(0.88, 0.88, 0.88, 0.64)']
GLOBAL_BAD = ['local z1 = bagBorders.count', 'Resync()', 'heldUp = true', 'local z2 = "n: " .. missingCount']
GLOBAL_GOOD = ['local z3 = ns.Meter and ns:GetName()', 'local z4 = {count = 1, owner = UIParent}',
               'local z5 = "x" .. tostring(1e5)', 'for z6, z7 in pairs({}) do print(z6, z7) end',
               'local function Z8(z9) return z9 end', 'local z10 = issecretvalue and InCombatLockdown()']
GOOD = [
    'local q = ns.EUI.AtlasBorder(frame)',
    'local r = A.EUI.ButtonBorderColor(frame, 1, 1, 1, 1)',
    'local s = "Use EllesmereUI colors"',
    '-- EllesmereUIDB, WSkin and _ModuleNS in a comment',
]

with tempfile.TemporaryDirectory() as temp:
    copy = Path(temp) / 'repo'
    shutil.copytree(root, copy, ignore=shutil.ignore_patterns('.git', 'dist', '__pycache__'))
    target = copy / 'EUIAdditionalSkinning' / 'Engine' / 'Dev.lua'
    before = target.read_text()
    first = before.count('\n') + 1
    target.write_text(before + '\n'.join(BAD + GOOD + STATE_BAD + STATE_GOOD + GREY_BAD + GREY_GOOD
                                     + GLOBAL_BAD + GLOBAL_GOOD) + '\n', newline='\n')
    gateway = copy / 'EUIAdditionalSkinning' / 'Engine' / 'EUI.lua'
    gateway.write_text(gateway.read_text() + 'local z = _G.EllesmereUI\n', newline='\n')
    result = subprocess.run([sys.executable, 'scripts/lint.py'], cwd=copy, capture_output=True, text=True)
    flagged = {int(line.split(':')[1]) for line in result.stdout.splitlines()
               if line.startswith('EUIAdditionalSkinning/Engine/Dev.lua:') and '[eui]' in line}
    failures = [f'not reported: {BAD[i]}' for i in range(len(BAD)) if first + i not in flagged]
    failures += [f'wrongly reported: {GOOD[i]}' for i in range(len(GOOD)) if first + len(BAD) + i in flagged]
    state = {int(line.split(':')[1]) for line in result.stdout.splitlines()
             if line.startswith('EUIAdditionalSkinning/Engine/Dev.lua:') and '[state]' in line}
    base = first + len(BAD) + len(GOOD)
    failures += [f'[state] not reported: {STATE_BAD[i]}' for i in range(len(STATE_BAD)) if base + i not in state]
    failures += [f'[state] wrongly reported: {STATE_GOOD[i]}' for i in range(len(STATE_GOOD))
                 if base + len(STATE_BAD) + i in state]
    grey = {int(line.split(':')[1]) for line in result.stdout.splitlines()
            if line.startswith('EUIAdditionalSkinning/Engine/Dev.lua:') and '[grey]' in line}
    base += len(STATE_BAD) + len(STATE_GOOD)
    failures += [f'[grey] not reported: {GREY_BAD[i]}' for i in range(len(GREY_BAD)) if base + i not in grey]
    failures += [f'[grey] wrongly reported: {GREY_GOOD[i]}' for i in range(len(GREY_GOOD))
                 if base + len(GREY_BAD) + i in grey]
    flagged_global = {int(line.split(':')[1]) for line in result.stdout.splitlines()
                      if line.startswith('EUIAdditionalSkinning/Engine/Dev.lua:') and '[global]' in line}
    base += len(GREY_BAD) + len(GREY_GOOD)
    failures += [f'[global] not reported: {GLOBAL_BAD[i]}' for i in range(len(GLOBAL_BAD))
                 if base + i not in flagged_global]
    failures += [f'[global] wrongly reported: {GLOBAL_GOOD[i]}' for i in range(len(GLOBAL_GOOD))
                 if base + len(GLOBAL_BAD) + i in flagged_global]
    others = [line for line in result.stdout.splitlines() if '[global]' in line
              and not line.startswith('EUIAdditionalSkinning/Engine/Dev.lua:')]
    failures += [f'[global] reported outside the test lines: {line}' for line in others]
    if any(line.startswith('EUIAdditionalSkinning/Engine/Palette.lua:') for line in result.stdout.splitlines()):
        failures.append('[grey] the palette itself was reported')
    if any(line.startswith('EUIAdditionalSkinning/Engine/EUI.lua:') for line in result.stdout.splitlines()):
        failures.append('the gateway itself was reported')

for failure in failures:
    print(f'FAIL {failure}')
if failures:
    sys.exit(1)
print(f'PASS: lint [eui] reports all {len(BAD)} direct EllesmereUI reaches and none of the {len(GOOD)} allowed forms; '
      f'[state] reports {len(STATE_BAD)} frame fields and none of {len(STATE_GOOD)} weak-table forms; '
      f'[grey] reports {len(GREY_BAD)} fixed greys and none of {len(GREY_GOOD)} other forms; '
      f'[global] reports {len(GLOBAL_BAD)} undeclared names and none of {len(GLOBAL_GOOD)} declared or known forms')
