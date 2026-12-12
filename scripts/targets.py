"""Compare the installed target addons with the versions our skins were last checked against.

docs/targets.json records, per skin, the version of each target it was checked against. This reads
the installed versions (the "## Version" line of each target's TOC) and lists what changed.

    python scripts/targets.py --addons "D:/World of Warcraft/_forever_/Interface/AddOns"
    python scripts/targets.py --names        # also list names a changed skin reads that the target lacks
    python scripts/targets.py --names --all  # names for every skin, changed or not

EAS_ADDONS can stand in for --addons. Local only: it needs the game's AddOns folder.

--names is a hint, not a verdict: it lists quoted identifiers and .field / :Method names in our
skin that appear nowhere in the target (with its <name>_* modules), EllesmereUI or our own code.
WoW API names the list of common widget methods lacks show up too. Read each one.
It never reads Auctionator (its repository asks AI tools not to use it as a reference) or the
installed BattlegroundEnemiesFixed (its AGENTS.md forbids use for other projects; use the GitHub copy).
"""
import argparse
import json
import os
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ADDON = root / 'EUIAdditionalSkinning'
NO_SOURCE = {'Auctionator': 'its repository asks AI tools not to use it as a reference',
             'BattlegroundEnemiesFixed': 'the installed copy forbids reuse; compare with the GitHub copy'}
# Skins whose code also lives in Integrations/<folder>.
INTEGRATIONS = {'Attune': 'Attune', 'GearQuestForever': 'GearQuest', 'NaowhForever': 'NaowhForever'}
# WoW widget methods, Lua built-ins and keywords: never the target's own names.
COMMON = set("""GetName GetParent GetChildren GetRegions GetObjectType IsShown IsVisible Show Hide SetShown
SetPoint ClearAllPoints SetSize SetWidth SetHeight GetWidth GetHeight GetSize SetAlpha GetAlpha SetTexture
GetTexture SetVertexColor GetVertexColor SetColorTexture SetTexCoord GetTexCoord SetAtlas GetAtlas SetFont GetFont
SetText GetText SetTextColor GetTextColor SetFontObject GetFontObject CreateTexture CreateFontString HookScript
SetScript GetScript IsEnabled Enable Disable SetEnabled GetNormalTexture GetPushedTexture GetDisabledTexture
GetHighlightTexture GetCheckedTexture GetDisabledCheckedTexture SetNormalTexture SetPushedTexture SetDisabledTexture
SetHighlightTexture SetCheckedTexture SetDisabledCheckedTexture GetFontString SetFrameLevel GetFrameLevel
SetFrameStrata GetFrameStrata SetDrawLayer GetDrawLayer SetAllPoints GetPoint GetNumPoints EnableMouse IsProtected
IsForbidden GetID SetID SetBackdrop GetBackdrop SetJustifyH SetJustifyV SetRotation SetSnapToPixelGrid
SetTexelSnappingBias GetStatusBarTexture SetStatusBarTexture SetStatusBarColor GetLeft GetRight GetTop GetBottom
GetCenter GetEffectiveScale GetScale SetScale IsMouseOver RegisterForClicks SetFormattedText GetStringWidth
GetStringHeight SetWordWrap SetMaxLines IsObjectType SetClipsChildren GetClipsChildren SetParent IsPlaying
CreateAnimationGroup SetDesaturated SetBlendMode SetHitRectInsets SetMask AddMaskTexture SetGradient
GetTextureFilePath GetTextureFileID SetIgnoreParentAlpha SetIgnoreParentScale SetChecked GetChecked Click
SetOwner AddLine AddDoubleLine SetMinMaxValues SetValue GetValue GetMinMaxValues SetOrientation GetOrientation
EnumerateActive GetNumChildren GetNumRegions ipairs pairs type select string table math format upper lower
match gsub find sub rep byte char len tonumber tostring next rawget setmetatable getmetatable pcall error
assert unpack wipe insert remove sort concat floor ceil abs min max huge sqrt and break do else elseif end
false for function if in local nil not or repeat return then true until while self""".split())


def catalog():
    """Skin id -> target folders, from Core/Catalog.lua."""
    text = (ADDON / 'Core' / 'Catalog.lua').read_text(encoding='utf-8')
    found = {}
    for match in re.finditer(r'\{id = "(\w+)".*?targets = \{([^}]*)\}', text):
        found[match.group(1)] = re.findall(r'"([^"]+)"', match.group(2))
    return found


def folder(addons, name):
    """The installed folder for a target, matched without regard to case (Windows is case-blind)."""
    exact = addons / name
    if exact.is_dir():
        return exact
    for entry in addons.iterdir():
        if entry.is_dir() and entry.name.lower() == name.lower():
            return entry
    return None


def installed_version(path):
    tocs = [path / f'{path.name}.toc', path / f'{path.name}_Mainline.toc'] + sorted(path.glob('*.toc'))
    for toc in tocs:
        if toc.is_file():
            for line in toc.read_text(encoding='utf-8', errors='replace').splitlines():
                if line.lower().startswith('## version:'):
                    return line.split(':', 1)[1].strip()
    return None


def source(paths):
    parts = []
    for path in paths:
        files = [path] if path.is_file() else sorted(path.rglob('*.lua')) + sorted(path.rglob('*.xml'))
        for file in files:
            parts.append(file.read_text(encoding='utf-8', errors='replace'))
    return '\n'.join(parts)


def skin_files(skin):
    if skin == 'EllesmereUI':
        return [ADDON / 'Engine' / 'EUI.lua']
    files = [ADDON / 'Skins' / f'{skin}.lua']
    if skin in INTEGRATIONS:
        files.append(ADDON / 'Integrations' / INTEGRATIONS[skin])
    return [file for file in files if file.exists()]


def missing_names(skin, targets, addons):
    code = source(skin_files(skin))
    code = re.sub(r'--\[\[.*?\]\]', '', code, flags=re.S)
    code = '\n'.join(line.split('--', 1)[0] for line in code.splitlines())
    names = set(re.findall(r'"([A-Za-z_]\w{2,})"', code)) | set(re.findall(r'[.:]([A-Za-z_]\w{2,})\b', code))
    # A target's modules (NaowhForever_*, GearQuestForever_*) and EllesmereUI, which skins also read.
    extra = [entry for entry in addons.iterdir() if entry.is_dir() and (entry.name.startswith('EllesmereUI')
             or any(entry.name.lower().startswith(path.name.lower() + '_') for path in targets))]
    known = set(re.findall(r'\w+', source(targets + extra)))
    known |= set(re.findall(r'\w+', source([ADDON / 'Engine', ADDON / 'Core'])))
    return sorted(name for name in names - COMMON - known - ours()
                  if not name.isupper() and not name.lower().startswith(('eui', 'eas')))


DEFINED = [r'local\s+function\s+(\w+)', r'function\s+[\w.:]*?[.:](\w+)\s*\(', r'local\s+(\w+)\s*=',
           r'[.](\w+)\s*=[^=]', r'[{,]\s*(\w+)\s*=[^=]', r'^\s*(\w+)\s*=[^=]', r'key\s*=\s*"(\w+)"',
           r'Setting\w*\([^)]*?"(\w+)"']
_ours = None


def ours():
    """Names this addon defines itself (functions, locals, fields, table keys, settings keys, art files)."""
    global _ours
    if _ours is None:
        code = source([ADDON])
        _ours = {name for pattern in DEFINED for name in re.findall(pattern, code, flags=re.M)}
        _ours |= {file.stem for file in (ADDON / 'Media').rglob('*') if file.is_file()}
    return _ours


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--addons', default=os.environ.get('EAS_ADDONS'), help="the game's Interface/AddOns folder")
    parser.add_argument('--names', action='store_true', help='list names a changed skin reads that its target lacks')
    parser.add_argument('--all', action='store_true', help='with --names: every skin, not only changed ones')
    args = parser.parse_args()
    if not args.addons:
        sys.exit('Give --addons <Interface/AddOns folder> or set EAS_ADDONS.')
    addons = Path(args.addons)
    if not addons.is_dir():
        sys.exit(f'Not a folder: {addons}')
    checked = json.loads((root / 'docs' / 'targets.json').read_text(encoding='utf-8'))
    skins = {'EllesmereUI': list(checked['EllesmereUI'])} | catalog()
    changed = 0
    for skin, targets in skins.items():
        record = checked.get(skin)
        if record is None:
            print(f'{skin}: no entry in docs/targets.json')
            changed += 1
            continue
        paths, drift = [], False
        for target in targets:
            path = folder(addons, target)
            was = record.get(target)
            if not path:
                print(f'{skin}: {target} not installed (checked {was})')
                continue
            paths.append(path)
            now = installed_version(path)
            if was is None:
                print(f'{skin}: {target} {now}, never checked from source')
            elif now != was:
                print(f'{skin}: {target} changed: checked {was}, installed {now}')
                drift = True
            else:
                print(f'{skin}: {target} {now} ok')
        changed += drift
        if args.names and paths and (drift or args.all):
            if skin in NO_SOURCE:
                print(f'  names not compared: {NO_SOURCE[skin]}')
            else:
                gone = missing_names(skin, paths, addons)
                print('  names not found in the target: ' + (' '.join(gone) if gone else 'none'))
    print(f'{changed} skin(s) to check' if changed else 'Every installed target matches the checked version')


if __name__ == '__main__':
    main()
