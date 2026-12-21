#!/usr/bin/env bash
# oc-tier — cambia il tier di routing dei modelli OpenCode.
#
#   oc-tier opencode     free tier OpenCode + crediti Console (default)
#   oc-tier openrouter   provider OpenRouter (quando i crediti OpenCode sono finiti)
#   oc-tier free         complete free: mix di modelli free OpenCode e OpenRouter :free
#   oc-tier status       mostra tier attivo e modello per ogni slot
#
# Il routing vive in ~/.config/opencode/routing/active/<slot>: ogni file contiene
# il riferimento provider/model usato dagli agenti in opencode.jsonc ({file:...}).
set -euo pipefail

ROUTING="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/routing"

usage() {
	sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
}

show_status() {
	local target
	target="$(readlink "$ROUTING/active")"
	printf 'tier attivo: %s\n\n' "$target"
	local f
	for f in "$ROUTING/active"/*; do
		printf '  %-16s %s\n' "$(basename "$f")" "$(cat "$f")"
	done
}

case "${1:-}" in
	opencode|credits)
		target="opencode"
		;;
	openrouter|or)
		target="openrouter"
		;;
	free|complete-free|cf)
		target="free"
		;;
	status|show)
		show_status
		exit 0
		;;
	-h|--help|help)
		usage
		exit 0
		;;
	*)
		usage >&2
		exit 1
		;;
esac

if [ ! -d "$ROUTING/$target" ]; then
	printf 'oc-tier: manca %s\n' "$ROUTING/$target" >&2
	exit 1
fi

ln -sfn "$target" "$ROUTING/active"
printf 'tier -> %s\n' "$target"
if command -v opencode >/dev/null 2>&1; then
	opencode reload || printf 'oc-tier: opencode reload fallito, ricarica a mano (/reload)\n' >&2
fi
show_status
