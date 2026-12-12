"""Break the code on purpose, one line at a time, and check that the named spec fails.

Each entry in tests/mutations.json replaces one exact snippet ("find"/"replace") in one addon file,
or several at once ("edits": a list of them) when two checks guard the same behaviour. The run works in
a temporary copy of the addon and tests, never in the working tree, and runs only the named spec.

    python scripts/mutations.py            # every entry, Lua 5.1
    python scripts/mutations.py --only fdj # entries whose id contains "fdj"

Per entry: CAUGHT (the spec failed with the expected message), MISSED (the spec still passed or
failed for another reason) or STALE (the snippet is no longer in the file exactly once: update it).
Exits non-zero unless every entry is CAUGHT. Needs lupa, like tests/run.py.
"""
import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ADDON = 'EUIAdditionalSkinning'


def load(path):
    entries = json.loads(path.read_text(encoding='utf-8'))
    for entry in entries:
        if 'edits' not in entry:
            entry['edits'] = [{'find': entry.get('find'), 'replace': entry.get('replace')}]
        missing = {'id', 'file', 'spec', 'expect'} - set(entry)
        if any(edit.get('find') is None or edit.get('replace') is None for edit in entry['edits']):
            missing.add('find/replace')
        if missing:
            sys.exit(f'{path.name}: entry {entry.get("id", "?")} lacks {", ".join(sorted(missing))}')
    return entries


def run(entries, lua):
    results = []
    with tempfile.TemporaryDirectory(prefix='eas-mutations-') as temp:
        copy = Path(temp)
        shutil.copytree(root / ADDON, copy / ADDON)
        shutil.copytree(root / 'tests', copy / 'tests', ignore=shutil.ignore_patterns('__pycache__'))
        for entry in entries:
            target = copy / ADDON / entry['file']
            original = target.read_text(encoding='utf-8')
            mutated = original
            stale = None
            for edit in entry['edits']:
                count = mutated.count(edit['find'])
                if count != 1:
                    stale = f'snippet found {count} times: {edit["find"].strip()[:60]}'
                    break
                mutated = mutated.replace(edit['find'], edit['replace'])
            if stale:
                results.append((entry, 'STALE', stale))
                continue
            target.write_text(mutated, encoding='utf-8', newline='\n')
            try:
                done = subprocess.run([sys.executable, 'tests/run.py', '--lua', lua, '--spec', entry['spec']],
                                      cwd=copy, capture_output=True, text=True)
            finally:
                target.write_text(original, encoding='utf-8', newline='\n')
            output = done.stdout + done.stderr
            if done.returncode and entry['expect'] in output:
                results.append((entry, 'CAUGHT', ''))
            else:
                lines = [line for line in output.splitlines() if line.startswith('FAIL')]
                results.append((entry, 'MISSED', lines[0] if lines else 'the spec passed'))
    return results


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--list', default=str(root / 'tests' / 'mutations.json'))
    parser.add_argument('--only', help='run entries whose id contains this text')
    parser.add_argument('--lua', default='5.1', choices=['5.1', '5.4'])
    args = parser.parse_args()
    entries = load(Path(args.list))
    if args.only:
        entries = [entry for entry in entries if args.only in entry['id']]
    results = run(entries, args.lua)
    for entry, verdict, detail in results:
        print(f'{verdict:6} {entry["id"]}' + (f': {detail}' if detail else ''))
    bad = sum(verdict != 'CAUGHT' for _, verdict, _ in results)
    print(f'{len(results) - bad} of {len(results)} mutations caught')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
