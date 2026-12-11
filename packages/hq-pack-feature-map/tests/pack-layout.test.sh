#!/usr/bin/env bash
# Pack layout and hygiene test for hq-pack-feature-map.
set -euo pipefail

PACK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

python3 - "$PACK_DIR" <<'PY'
import json
import os
import re
import sys

pack_dir = sys.argv[1]

required_files = [
    "package.yaml",
    "package.json",
    "README.md",
    "CHANGELOG.md",
    "cover.png",
    "knowledge/feature-map/FORMAT.md",
    "skills/feature-map-bootstrap/SKILL.md",
    "skills/feature-map-view/SKILL.md",
]

for rel in required_files:
    full = os.path.join(pack_dir, rel)
    if not os.path.isfile(full):
        raise SystemExit(f"FAIL: missing required pack file {rel}")

with open(os.path.join(pack_dir, "cover.png"), "rb") as fh:
    magic = fh.read(8)
if magic != b"\x89PNG\r\n\x1a\n":
    raise SystemExit("FAIL: cover.png does not have a valid PNG header")

with open(os.path.join(pack_dir, "package.json"), "r", encoding="utf-8") as fh:
    pkg_json = json.load(fh)

with open(os.path.join(pack_dir, "package.yaml"), "r", encoding="utf-8") as fh:
    pkg_yaml = fh.read()

m_name = re.search(r"^name:\s*(\S+)\s*$", pkg_yaml, re.MULTILINE)
m_ver = re.search(r"^version:\s*(\S+)\s*$", pkg_yaml, re.MULTILINE)
if not m_name or m_name.group(1) != "hq-pack-feature-map":
    raise SystemExit("FAIL: package.yaml name must be hq-pack-feature-map")
if not m_ver or m_ver.group(1) != pkg_json.get("version"):
    raise SystemExit("FAIL: package.yaml version must match package.json version")

prose_files = [
    "package.yaml",
    "README.md",
    "CHANGELOG.md",
    "knowledge/feature-map/FORMAT.md",
    "skills/feature-map-bootstrap/SKILL.md",
    "skills/feature-map-view/SKILL.md",
]

forbidden_patterns = [
    (r"\bhq-builder\b", "private hq-builder reference"),
    (r"\b(which-feature|health-counts|find-overlaps|record-check|serve)\.py\b", "legacy Python script reference"),
    (r"\u2014", "em dash in pack copy"),
]

for rel in prose_files:
    with open(os.path.join(pack_dir, rel), "r", encoding="utf-8") as fh:
        text = fh.read()
    for pat, label in forbidden_patterns:
        match = re.search(pat, text, re.IGNORECASE)
        if match:
            raise SystemExit(
                f"FAIL: {rel} contains forbidden {label}: {match.group(0)!r}"
            )

with open(os.path.join(pack_dir, "README.md"), "r", encoding="utf-8") as fh:
    readme = fh.read()
for expected in [
    "brew install coreyepstein/tap/feature-map",
    "cargo install feature-map",
    "hq install marketplace:feature-map",
]:
    if expected not in readme:
        raise SystemExit(f"FAIL: README.md missing expected install snippet: {expected}")

print("PASS hq-pack-feature-map layout and hygiene checks")
PY
