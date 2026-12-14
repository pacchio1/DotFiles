#!/bin/bash
# Restore estensioni GNOME + impostazioni dconf + stato attivo
# Su Wayland chiudi e riapri la sessione; su X11 puoi fare Alt+F2 -> r
#
# Le estensioni che esistono gia' a livello di sistema (rpm) NON vengono
# copiate in ~/.local/share: si tiene la versione del pacchetto e si
# abilita solo (dash-to-dock, blur-my-shell, ...).

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
SYSTEM_EXT_DIR="/usr/share/gnome-shell/extensions"
ENABLED_FILE="$DIR/enabled-extensions.dconf"

echo "[*] Restore impostazioni dconf ..."
if [ -f "$DIR/settings.dconf" ]; then
    if dconf load /org/gnome/shell/extensions/ < "$DIR/settings.dconf"; then
        echo "[*] dconf caricato"
    else
        echo "[!] dconf load fallito"
    fi
else
    echo "[!] settings.dconf non trovato in $DIR"
fi

echo "[*] Restore lista estensioni abilitate ..."
file_uuids=()
if [ -f "$ENABLED_FILE" ]; then
    enabled_val="$(tr -d '\n' < "$ENABLED_FILE")"
    if dconf write /org/gnome/shell/enabled-extensions "$enabled_val"; then
        echo "[*] enabled-extensions scritto: $enabled_val"
        while IFS= read -r u; do
            [ -n "$u" ] || continue
            file_uuids+=("$u")
        done < <(printf '%s\n' "$enabled_val" | tr -d '[]' | tr ',' '\n' | tr -d " '\"")
    else
        echo "[!] scrittura di enabled-extensions fallita"
    fi
else
    echo "[!] $ENABLED_FILE non trovato:"
    echo "    (file vecchio? rilancia backup.sh per generarle)"
    echo "    -> le estensioni verranno copiate ma RESTERANNO DISABILITATE"
fi

echo "[*] Restore codice estensioni ..."
mkdir -p "$EXT_DIR"
if [ -d "$DIR/extensions" ]; then
    for ext in "$DIR/extensions/"*; do
        [ -d "$ext" ] || continue
        u=$(basename "$ext")
        if [ ! -f "$ext/metadata.json" ]; then
            echo "    [skip] $u — manca metadata.json"
            continue
        fi
        if [ -d "$SYSTEM_EXT_DIR/$u" ]; then
            echo "    [skip] $u — già installata a livello di sistema (rpm)"
            continue
        fi
        cp -a "$ext" "$EXT_DIR/" || echo "[!] copia fallita: $ext"
        echo "    [ok]  $u"
    done
    echo "[*] Estensioni presenti in $EXT_DIR"
else
    echo "[!] Cartella extensions/ non trovata in $DIR"
fi

# Abilita subito quelle presenti: dconf da solo non basta se la shell
# è già partita senza la cartella delle estensioni.
# Insieme = estensioni in ~/.local/share + quelle elencate in
# enabled-extensions.dconf che esistono come pacchetto di sistema.
if command -v gnome-extensions >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    echo "[*] Abilitazione estensioni nella sessione corrente ..."
    ok=0
    ko=0
    declare -A seen=()

    enable_one() {
        local u="$1" inst=0
        if [ -f "$EXT_DIR/$u/metadata.json" ] || [ -f "$SYSTEM_EXT_DIR/$u/metadata.json" ]; then
            inst=1
        fi
        # non è un'estensione (es. cartella theme generata a runtime da
        # advanced-media-controller): non ha metadata.json in cima
        if [ "$inst" -eq 0 ]; then
            return 0
        fi
        seen["$u"]=1
        if gnome-extensions enable "$u" >/dev/null 2>&1; then
            ok=$((ok + 1))
        else
            ko=$((ko + 1))
            echo "    [!] impossibile abilitare $u"
        fi
    }

    for d in "$EXT_DIR"/*/; do
        [ -d "$d" ] || continue
        u=$(basename "$d")
        enable_one "$u"
    done
    for u in ${file_uuids[@]+"${file_uuids[@]}"}; do
        if [ -n "${seen[$u]:-}" ]; then
            continue
        fi
        enable_one "$u"
    done
    echo "[*] abilitate: $ok, non abilitabili: $ko"

    echo "[*] Stato (ACTIVE = caricata, OUT OF DATE = incompatibile con questa GNOME):"
    for d in "$EXT_DIR"/*/; do
        [ -d "$d" ] || continue
        [ -f "$d/metadata.json" ] || continue
        u=$(basename "$d")
        st=$(gnome-extensions info "$u" 2>/dev/null | sed -n 's/^  State: //p' || true)
        printf '    %-55s %s\n' "$u" "${st:-sconosciuta}"
    done
    for u in ${file_uuids[@]+"${file_uuids[@]}"}; do
        if [ -n "${seen[$u]:-}" ]; then
            continue
        fi
        [ -f "$SYSTEM_EXT_DIR/$u/metadata.json" ] || continue
        st=$(gnome-extensions info "$u" 2>/dev/null | sed -n 's/^  State: //p' || true)
        printf '    %-55s %s (sistema)\n' "$u" "${st:-sconosciuta}"
    done
else
    echo "[!] gnome-extensions/DBus non disponibile: abilitazione rimandata al prossimo login"
fi

echo "[*] Fatto. Su Wayland chiudi e riapri la sessione; su X11 puoi fare Alt+F2 -> r."
