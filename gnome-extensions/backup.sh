#!/bin/bash
# Backup estensioni GNOME + impostazioni dconf
# Usa lo stesso schema di Extension Manager (impostazioni + codice + stato)
#
# Versiona sia le estensioni utente (~/.local/share) sia quelle di sistema
# (/usr/share, pacchetti rpm) che non sono in SKIP: serve per dash-to-dock,
# che su Bluefin/uBlue e openSUSE e' installato come rpm.

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
USER_EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
SYSTEM_EXT_DIR="/usr/share/gnome-shell/extensions"

# Cartelle/UUID da NON versionare: fornite dalla distro (rpm/immagine) o con
# provenienza altra dal repo.  logomenu* e' l'estensione "blu efin/uBlue"
# (icona UU + logo ublue): non la versioniamo.
# dash-to-dock* e' stato RIMOSSO da questa lista: la versioniamo.
SKIP="appindicator* apps-menu* bazaar* blur-my-shell* caffeine* gradia* gsconnect* launch-new-instance* logomenu* places-menu* search-light* window-list*"

# Sezioni del dump dconf da non versionare (stesso criterio di SKIP)
SKIP_SETTINGS="Logo-menu"

# UUID da tenere fuori da enabled-extensions.dconf
EXCLUDE_ENABLED="logomenu*"

is_skipped() {
    local base="$1" s
    for s in $SKIP; do
        case "$base" in
        $s) return 0 ;;
        esac
    done
    return 1
}

is_excluded_from_enabled() {
    local uuid="$1" s
    for s in $EXCLUDE_ENABLED; do
        case "$uuid" in
        $s) return 0 ;;
        esac
    done
    return 1
}

echo "[*] Backup impostazioni dconf (/org/gnome/shell/extensions/) ..."
dconf dump /org/gnome/shell/extensions/ > "$DIR/settings.dconf"

# Rimuove le sezioni che non versioniamo (es. [Logo-menu] dell'estensione
# blu efin/uBlue): altrimenti il restore rimetterebbe comunque la sua config
if [ -n "$SKIP_SETTINGS" ]; then
    for sec in $SKIP_SETTINGS; do
        if grep -q "^\[$sec\]$" "$DIR/settings.dconf"; then
            awk -v sec="[$sec]" '
                $0 == sec { skip = 1; next }
                /^\[/     { skip = 0 }
                !skip     { print }
            ' "$DIR/settings.dconf" >"$DIR/settings.dconf.tmp"
            mv "$DIR/settings.dconf.tmp" "$DIR/settings.dconf"
            echo "    [skip] sezione [$sec] non versionata"
        fi
    done
fi

# Senza questo file il restore rimette il codice ma le estensioni restano
# tutte disabilitate: /org/gnome/shell/enabled-extensions sta fuori dal path
# /org/gnome/shell/extensions/ e quindi non viene catturato da dconf dump.
echo "[*] Backup lista estensioni abilitate ..."
raw="$(dconf read /org/gnome/shell/enabled-extensions 2>/dev/null || true)"
if [ -z "$raw" ]; then
    echo "[!] nessuna estensione abilitata (o dconf non disponibile): enabled-extensions.dconf non scritto"
else
    uuids=()
    while IFS= read -r u; do
        [ -n "$u" ] || continue
        if is_excluded_from_enabled "$u"; then
            echo "    [skip] $u (non versionata)"
            continue
        fi
        uuids+=("$u")
    done < <(printf '%s\n' "$raw" | tr -d '[]' | tr ',' '\n' | tr -d " '\"")

    if [ ${#uuids[@]} -eq 0 ]; then
        echo "[!] nessuna estensione versionabile: enabled-extensions.dconf non scritto"
    else
        {
            printf '['
            for i in "${!uuids[@]}"; do
                if [ "$i" -gt 0 ]; then
                    printf ', '
                fi
                printf "'%s'" "${uuids[$i]}"
            done
            printf ']\n'
        } >"$DIR/enabled-extensions.dconf"
        echo "    -> $DIR/enabled-extensions.dconf"
    fi
fi

echo "[*] Backup codice estensioni ..."
rm -rf "$DIR/extensions"
mkdir -p "$DIR/extensions"
copied=()

copy_one() {
    local ext="$1" base
    base=$(basename "$ext")
    if is_skipped "$base"; then
        echo "    [skip] $base"
        return 0
    fi
    # cartelle senza metadata.json non sono estensioni (es. *-themes)
    if [ ! -f "$ext/metadata.json" ]; then
        echo "    [skip] $base (manca metadata.json)"
        return 0
    fi
    local c
    for c in ${copied[@]+"${copied[@]}"}; do
        if [ "$c" = "$base" ]; then
            return 0
        fi
    done
    cp -a "$ext" "$DIR/extensions/"
    # niente artefatti di runtime nella repo
    find "$DIR/extensions/$base" -type d -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true
    find "$DIR/extensions/$base" -type f -name '*.pyc' -delete 2>/dev/null || true
    copied+=("$base")
    echo "    [ok]  $base"
}

if [ -d "$USER_EXT_DIR" ]; then
    for ext in "$USER_EXT_DIR"/*; do
        [ -d "$ext" ] || continue
        copy_one "$ext"
    done
else
    echo "[!] Nessuna cartella estensioni utente trovata"
fi

# Le estensioni di sistema (rpm) che non sono in SKIP: dash-to-dock
if [ -d "$SYSTEM_EXT_DIR" ]; then
    for ext in "$SYSTEM_EXT_DIR"/*; do
        [ -d "$ext" ] || continue
        copy_one "$ext"
    done
fi

echo "[*] Copiate $(ls -1 "$DIR/extensions" | wc -l) estensioni (escluse quelle in SKIP)"
echo "[*] Backup completato in: $DIR"
echo "    - settings.dconf (impostazioni)"
echo "    - enabled-extensions.dconf (quali sono attive)"
echo "    - extensions/ (codice estensioni installate)"
