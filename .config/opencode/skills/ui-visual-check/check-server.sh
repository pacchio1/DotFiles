#!/usr/bin/env bash
# Poll a URL until it responds or timeout.
# Usage: ./check-server.sh [url] [max_seconds]
set -euo pipefail
url="${1:-http://localhost:3000}"
max="${2:-30}"
for _ in $(seq 1 "$max"); do
  code=$(curl -s -o /dev/null -w "%{http_code}" "$url" 2>/dev/null || true)
  if [ "$code" != "000" ] && [ -n "$code" ]; then
    echo "ready: $code ($url)"
    exit 0
  fi
  sleep 1
done
echo "timeout after ${max}s: $url" >&2
exit 1
