#!/usr/bin/env bash
# Regression test for riordina.sh: it must work with a fresh, empty HOME.
set -euo pipefail

repo_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo_dir/scripts/riordina.sh"

work=$(mktemp -d "${TMPDIR:-/tmp}/riordina-work.XXXXXX")
home=$(mktemp -d "${TMPDIR:-/tmp}/riordina-home.XXXXXX")
trap 'rm -rf "$work" "$home"' EXIT

failures=0

check() {
  local file=$1 expected_dir=$2
  if [ -f "$expected_dir/$file" ]; then
    printf 'ok   %s -> %s\n' "$file" "$expected_dir"
  else
    printf 'FAIL %s not found in %s\n' "$file" "$expected_dir" >&2
    failures=$((failures + 1))
  fi
}

# One file per supported extension (plus an unmapped one).
files=(
  a.png b.jpg c.webp d.svg
  e.zip f.tar g.rar h.7z i.gz j.tgz k.xz
  l.pdf m.txt n.doc o.docx p.pptx q.ppt r.odt s.odp
  t.mp4 u.mkv v.webm w.avi x.mov y.flv
  z.mp3 aa.wav ab.ogg
  ac.rpm ad.AppImage
  ae.jar af.war
  keep.log Makefile
)
for f in "${files[@]}"; do
  : >"$work/$f"
done

cd "$work"
HOME="$home" bash "$script" >/dev/null

check a.png "$home/Pictures"
check b.jpg "$home/Pictures"
check c.webp "$home/Pictures"
check d.svg "$home/Pictures"

check e.zip "$home/Downloads/Ark"
check f.tar "$home/Downloads/Ark"
check g.rar "$home/Downloads/Ark"
check h.7z "$home/Downloads/Ark"
check i.gz "$home/Downloads/Ark"
check j.tgz "$home/Downloads/Ark"
check k.xz "$home/Downloads/Ark"

check l.pdf "$home/Documents"
check m.txt "$home/Documents"
check n.doc "$home/Documents"
check o.docx "$home/Documents"
check p.pptx "$home/Documents"
check q.ppt "$home/Documents"
check r.odt "$home/Documents"
check s.odp "$home/Documents"

check t.mp4 "$home/Videos"
check u.mkv "$home/Videos"
check v.webm "$home/Videos"
check w.avi "$home/Videos"
check x.mov "$home/Videos"
check y.flv "$home/Videos"

check z.mp3 "$home/Music"
check aa.wav "$home/Music"
check ab.ogg "$home/Music"

check ac.rpm "$home/appimage-rpm-build"
check ad.AppImage "$home/appimage-rpm-build"

check ae.jar "$home/java"
check af.war "$home/java"

for f in keep.log Makefile; do
  if [ -f "$work/$f" ]; then
    printf 'ok   %s left untouched\n' "$f"
  else
    printf 'FAIL %s should have stayed in %s\n' "$f" "$work" >&2
    failures=$((failures + 1))
  fi
done

if [ "$failures" -ne 0 ]; then
  printf '\n%d check(s) failed\n' "$failures" >&2
  exit 1
fi
printf '\nall checks passed\n'
