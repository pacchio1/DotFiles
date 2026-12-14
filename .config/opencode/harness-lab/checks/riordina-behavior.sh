#!/usr/bin/env bash
# refactor-001 characterization: print the observable result of a riordina.sh
# implementation. Destinations are pre-created so this records the mapping,
# not the missing-directory bug.
# Usage: riordina-behavior.sh <script>
set -euo pipefail
script="${1:?usage: riordina-behavior.sh <script>}"
script="$(cd "$(dirname "$script")" && pwd)/$(basename "$script")"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/seed" "$T/home"/{Pictures,Downloads/Ark,Documents,Videos,Music,appimage-rpm-build,java}
touch "$T/seed"/{a.png,b.zip,c.pdf,d.mp4,e.mp3,f.rpm,g.jar,h.unknown}
(cd "$T/seed" && HOME="$T/home" bash "$script" >/dev/null 2>&1)

echo "moved:"
(cd "$T/home" && find . -type f | sort)
echo "left:"
(cd "$T/seed" && ls -A | sort)
