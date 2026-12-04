"""The CurseForge page files in curseforge/: the description names every skin in the catalog, and
the logo is a square PNG of at least 400px (CurseForge's minimum)."""
import re
import struct
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
folder = root / 'curseforge'
failures = []

catalog = (root / 'EUIAdditionalSkinning' / 'Core' / 'Catalog.lua').read_text()
labels = re.findall(r'^\s*\{id = "\w+", label = "([^"]+)"', catalog, re.M)
if len(labels) < 10:
    failures.append(f'read only {len(labels)} skin labels from Core/Catalog.lua')
description = (folder / 'description.html').read_text()
for label in labels:
    if label not in description:
        failures.append(f'curseforge/description.html does not name {label}')

logo = (folder / 'logo.png').read_bytes()
if logo[:8] != b'\x89PNG\r\n\x1a\n':
    failures.append('curseforge/logo.png is not a PNG')
else:
    width, height = struct.unpack('>II', logo[16:24])
    if width != height or width < 400:
        failures.append(f'curseforge/logo.png is {width}x{height}: it must be square and at least 400px')

for failure in failures:
    print(f'FAIL {failure}')
if failures:
    sys.exit(1)
print(f'PASS: the CurseForge description names all {len(labels)} skins; the logo is a square PNG')
