"""targets.py and mutations.py: version drift is reported against a fake AddOns folder, docs/targets.json
names every catalog skin, and every mutation entry still matches its file exactly once."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'scripts'))
import mutations  # noqa: E402
import targets  # noqa: E402

# Every catalog skin has a checked-version entry.
checked = json.loads((root / 'docs' / 'targets.json').read_text(encoding='utf-8'))
for skin, folders in targets.catalog().items():
    assert skin in checked, f'docs/targets.json has no entry for {skin}'
    for folder in folders:
        assert folder in checked[skin], f'docs/targets.json: {skin} lacks {folder}'

# A fake AddOns folder: one target as checked, one updated, one missing; a _Mainline TOC, other case.
with tempfile.TemporaryDirectory() as temp:
    addons = Path(temp)
    for name, toc, version in [('BugSack', 'BugSack.toc', checked['BugSack']['BugSack']),
                               ('OneForAll', 'OneForAll.toc', '99.0.0'),
                               ('anglersfieldguide', 'anglersfieldguide_Mainline.toc',
                                checked['AnglersFieldGuide']['AnglersFieldGuide'])]:
        (addons / name).mkdir()
        (addons / name / toc).write_text(f'## Interface: 16001\n## Version: {version}\n', encoding='utf-8')
    (addons / 'OneForAll' / 'Core.lua').write_text('OneForAll = {}\n', encoding='utf-8')
    done = subprocess.run([sys.executable, str(root / 'scripts' / 'targets.py'), '--addons', temp, '--names'],
                          capture_output=True, text=True)
    out = done.stdout
    assert f"BugSack: BugSack {checked['BugSack']['BugSack']} ok" in out, out
    assert 'OneForAll: OneForAll changed: checked' in out and 'installed 99.0.0' in out, out
    assert 'AnglersFieldGuide: AnglersFieldGuide ' in out and ' ok' in out, 'case-blind folder or _Mainline TOC missed'
    assert 'ZygorGuidesViewerForever not installed' in out, out
    assert 'names not found in the target:' in out, 'names were not compared for the changed skin'
    assert '1 skin(s) to check' in out, out

# Mutation entries: each snippet is still in its file exactly once (a stale entry proves nothing).
for entry in mutations.load(root / 'tests' / 'mutations.json'):
    text = (root / mutations.ADDON / entry['file']).read_text(encoding='utf-8')
    for edit in entry['edits']:
        assert text.count(edit['find']) == 1, f"mutation {entry['id']}: snippet found {text.count(edit['find'])} times"
        text = text.replace(edit['find'], edit['replace'])
    assert (root / 'tests' / f"{entry['spec']}_spec.lua").is_file(), f"mutation {entry['id']}: no spec {entry['spec']}"
print('PASS: targets.py reports drift, missing targets and names; targets.json covers the catalog; mutation entries match')
