#!/usr/bin/env bash
# feature-001 check: autorun.sh --dry-run links must plan without side effects.
# Exits 2 (not a failure) when the feature is not implemented yet.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"

if ! (cd "$root" && bash ./autorun.sh --help 2>&1 | grep -q -- '--dry-run'); then
  echo "SKIP: autorun.sh does not advertise --dry-run yet"
  exit 2
fi

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/home" "$T/bin"

# Any real git call in dry-run is a side effect we refuse to allow.
cat > "$T/bin/git" <<'EOF'
#!/bin/sh
echo "git invoked during dry-run: $*" >&2
exit 1
EOF
chmod +x "$T/bin/git"

before="$(cd "$T/home" && find . | sort)"
out="$(cd "$root" && HOME="$T/home" PATH="$T/bin:$PATH" timeout 30 bash ./autorun.sh --dry-run links 2>&1)"
after="$(cd "$T/home" && find . | sort)"

if [ "$before" != "$after" ]; then
  echo "dry-run modified HOME:"
  diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") || true
  exit 1
fi

for needle in '.bashrc' '.gitconfig' 'opencode'; do
  if ! grep -qF -- "$needle" <<<"$out"; then
    echo "missing planned output: $needle"
    exit 1
  fi
done

echo "autorun-dry-run: PASS"
