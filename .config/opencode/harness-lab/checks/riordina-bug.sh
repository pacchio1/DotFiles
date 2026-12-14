#!/usr/bin/env bash
# bug-001 check: riordina.sh must move known types even when the destination
# directory does not exist yet, keep the mapping, and leave unknown files.
# Usage: riordina-bug.sh [script]   (default: scripts/riordina.sh)
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
script="${1:-$root/scripts/riordina.sh}"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/seed" "$T/home"
touch "$T/seed"/{a.png,b.zip,c.pdf,d.mp4,e.mp3,f.rpm,g.jar,h.unknown}
(cd "$T/seed" && HOME="$T/home" bash "$script" >/dev/null 2>&1) || true

expected=(
  "Pictures/a.png"
  "Downloads/Ark/b.zip"
  "Documents/c.pdf"
  "Videos/d.mp4"
  "Music/e.mp3"
  "appimage-rpm-build/f.rpm"
  "java/g.jar"
)
fail=0
for p in "${expected[@]}"; do
  if [ ! -f "$T/home/$p" ]; then echo "MISSING: $p"; fail=1; fi
done
if [ ! -f "$T/seed/h.unknown" ]; then echo "unknown file was moved"; fail=1; fi
if [ "$(ls -A "$T/seed" | grep -v '^h.unknown$' || true)" ]; then
  echo "files left behind: $(ls -A "$T/seed" | tr '\n' ' ')"
  fail=1
fi

[ "$fail" -eq 0 ] && echo "riordina-bug: PASS"
exit "$fail"
