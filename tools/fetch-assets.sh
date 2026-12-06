#!/usr/bin/env bash
set -euo pipefail
root="$(pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git clone --depth 1 --filter=blob:none --no-checkout https://github.com/Hidencod/tge-assets.git "$tmp/mirror"
cd "$tmp/mirror"
git ls-tree -r --name-only HEAD > "$tmp/files"
mkdir -p "$root/assets/cc0"
python3 - "$tmp/files" "$tmp/selection" <<'PY'
import sys, re
from pathlib import PurePosixPath
paths=[x.strip() for x in open(sys.argv[1]) if x.strip().endswith('.glb')]
rules={
 'vehicle': ('car', ['pickup','truck','van','sedan']),
 'house': ('suburban', ['house','building']),
 'shop': ('commercial', ['building','shop']),
 'road': ('road', ['road-straight','road_straight','straight']),
 'cone': ('road', ['cone']),
 'barrier': ('road', ['barrier','block']),
 'pizza': ('food', ['pizza']),
 'box': ('furniture', ['box','crate','cardboard']),
}
with open(sys.argv[2],'w') as out:
 for label,(pack,terms) in rules.items():
  candidates=[p for p in paths if pack in str(PurePosixPath(p).parent).lower()]
  found=next((p for term in terms for p in candidates if term in PurePosixPath(p).stem.lower()),None)
  if found: print(label+'\t'+found,file=out)
  else: print('Optional model missing:',label)
PY
git rev-parse HEAD > "$root/assets/cc0/REVISION.txt"
printf 'Kenney models, CC0 1.0. Source: https://github.com/Hidencod/tge-assets ; original https://kenney.nl/assets ; https://creativecommons.org/publicdomain/zero/1.0/\n' > "$root/assets/cc0/SOURCES.txt"
while IFS=$'\t' read -r label path; do
  git show "HEAD:$path" > "$root/assets/cc0/$label.glb"
  printf '%s\t%s\n' "$label" "$path" >> "$root/assets/cc0/SOURCES.txt"
done < "$tmp/selection"
for required in vehicle house road; do
  test -s "$root/assets/cc0/$required.glb"
done
cd "$root/assets/cc0"
sha256sum *.glb > SHA256SUMS.txt
