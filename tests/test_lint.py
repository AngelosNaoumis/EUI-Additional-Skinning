"""scripts/lint.py [eui]: outside Engine/EUI.lua, every direct reach into EllesmereUI is reported,
and gateway calls (ns.EUI.AtlasBorder, ...) and strings that only name EllesmereUI are not.
[state]: an `_eui*` field on a frame is reported; the same state in a weak table is not."""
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
STATE_BAD = ['frame._euiPlate = plate', 'if bar._euiGroups then return end']
STATE_GOOD = ['marks.plate[frame] = plate', 'local s2 = "_euiPlate"']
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
    target.write_text(before + '\n'.join(BAD + GOOD + STATE_BAD + STATE_GOOD) + '\n', newline='\n')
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
    if any(line.startswith('EUIAdditionalSkinning/Engine/EUI.lua:') for line in result.stdout.splitlines()):
        failures.append('the gateway itself was reported')

for failure in failures:
    print(f'FAIL {failure}')
if failures:
    sys.exit(1)
print(f'PASS: lint [eui] reports all {len(BAD)} direct EllesmereUI reaches and none of the {len(GOOD)} allowed forms; '
      f'[state] reports {len(STATE_BAD)} frame fields and none of {len(STATE_GOOD)} weak-table forms')
