#!/bin/bash
set -euo pipefail

###### Install Package First ######

# Cartella reale del repo: funziona anche se non è in ~/git/DotFiles
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ASSUME_YES=0
STEP_FILTER=()

log() { printf '[*] %s\n' "$*"; }
warn() { printf '[!] %s\n' "$*" >&2; }
die() { printf '[x] %s\n' "$*" >&2; exit 1; }

usage() {
	cat <<EOF
Usage: $0 [opzioni] [step ...]

Opzioni:
  -y, --yes, --non-interactive  risponde "si" a tutte le domande (script/CI)
  -h, --help                    mostra questo aiuto

Step disponibili (se non ne indichi nessuno vengono eseguiti tutti, in ordine):
  links        symlink, submodule, font, install-linux.sh (opencode tray)
  nvim         clone LazyVim + plugin custom
  opencode     setup opencode (agents, skills, plugins), tray GNOME e avvio
  wallpapers   clone degli sfondi
  extensions   ripristina le estensioni GNOME (gnome-extensions/restore.sh)
  daily        (ri)collega ~/.bashrc su bashrc/daily.sh

Esempio: $0 --yes links extensions
EOF
}

# Link con backup di un eventuale file reale già presente e con avviso
# invece del silenzioso "2>/dev/null || true"
link_file() {
	local src="$1" dst="$2"
	if [ ! -e "$src" ]; then
		warn "sorgente mancante, salto: $src"
		return 0
	fi
	mkdir -p "$(dirname "$dst")"
	if [ -e "$dst" ] && [ ! -L "$dst" ] && [ -s "$dst" ]; then
		mv "$dst" "${dst}.bak"
		log "backup $dst -> ${dst}.bak"
	fi
	ln -sf "$src" "$dst"
}

copy_dir_contents() {
	local src="$1" dst="$2"
	if [ ! -d "$src" ]; then
		warn "cartella mancante, salto: $src"
		return 0
	fi
	mkdir -p "$dst"
	cp -r "$src/." "$dst/" || warn "copia fallita: $src -> $dst"
}

check_prereqs() {
	[ -d "$REPO_DIR" ] || die "cartella del repo non trovata: $REPO_DIR"
	local missing=()
	for c in git; do
		command -v "$c" >/dev/null 2>&1 || missing+=("$c")
	done
	if [ ${#missing[@]} -gt 0 ]; then
		die "comandi mancanti: ${missing[*]} — installa i pacchetti del README prima di lanciare lo script"
	fi
}

# Vera se la sessione desktop è GNOME
is_gnome() {
	case "${XDG_CURRENT_DESKTOP:-}${DESKTOP_SESSION:-}" in
	*GNOME* | *gnome*) return 0 ;;
	esac
	return 1
}

# Trova il repo opencode_tray: submodule dei DotFiles, poi clone in ~/git
find_tray_dir() {
	local cand
	for cand in "$REPO_DIR/silentnotification_opencode" \
		"$HOME/git/opencode_tray" \
		"$HOME/git/silentnotification_opencode"; do
		if [ -f "$cand/linux-start.sh" ] || [ -f "$cand/install-linux.sh" ]; then
			printf '%s\n' "$cand"
			return 0
		fi
	done
	return 1
}

# Collega la config opencode tracciata: file principali, agents, skills, plugins
link_opencode_config() {
	log "Config OpenCode: agents, skills, plugins"
	# La copia locale contiene anche lo stato del worker di oc-router.
	local config="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/opencode.jsonc"
	if [[ ! -e "$config" && ! -L "$config" ]]; then
		install -Dm600 "$REPO_DIR/.config/opencode/opencode.jsonc" "$config"
	fi
	link_file "$REPO_DIR/.config/opencode/.gitignore" "$HOME/.config/opencode/.gitignore"
	link_file "$REPO_DIR/.config/opencode/README.md" "$HOME/.config/opencode/README.md"
	link_file "$REPO_DIR/.config/opencode/skills" "$HOME/.config/opencode/skills"
	link_file "$REPO_DIR/.config/opencode/agents" "$HOME/.config/opencode/agents"
	if [[ -x "$REPO_DIR/../oc-router/install-routing.sh" ]]; then
		"$REPO_DIR/../oc-router/install-routing.sh"
	fi

	# plugin: uno per file, la cartella plugins resta locale (node_modules ecc.)
	mkdir -p "$HOME/.config/opencode/plugins"
	if [ -d "$REPO_DIR/.config/opencode/plugins" ]; then
		local src
		for src in "$REPO_DIR/.config/opencode/plugins"/*; do
			[ -e "$src" ] || continue
			link_file "$src" "$HOME/.config/opencode/plugins/$(basename "$src")"
		done
	fi
}

# Tray opencode su GNOME: installa l'estensione se manca e la avvia
start_opencode_tray() {
	if ! is_gnome; then
		log "desktop non GNOME (${XDG_CURRENT_DESKTOP:-sconosciuto}): tray opencode saltato"
		return 0
	fi

	local tray=""
	tray="$(find_tray_dir)" || {
		warn "repo opencode_tray non trovata: tray saltato"
		return 0
	}

	local ext_dir="$HOME/.local/share/gnome-shell/extensions/opencode-tray@local"
	if [ ! -d "$ext_dir" ] && [ -f "$tray/install-linux.sh" ]; then
		log "estensione tray assente: eseguo $tray/install-linux.sh"
		bash "$tray/install-linux.sh" || warn "install-linux.sh terminato con errori"
	fi
	if [ -f "$tray/linux-start.sh" ]; then
		log "avvio tray opencode da $tray"
		bash "$tray/linux-start.sh" || warn "linux-start.sh terminato con errori"
	else
		warn "linux-start.sh non trovato in $tray"
	fi
}

# Setup completo: config, tray (solo GNOME) e avvio di opencode
opencode_setup() {
	link_opencode_config
	start_opencode_tray

	if ! command -v opencode >/dev/null 2>&1; then
		warn "opencode non nel PATH: salto l'avvio"
		return 0
	fi
	# avviandolo, agents/skills/plugins vengono caricati
	if [ -t 0 ] && [ -t 1 ]; then
		opencode || warn "opencode terminato con errori"
	else
		log "nessun TTY: salto l'avvio interattivo di opencode"
	fi
}

links() {
	log "Collegamenti da $REPO_DIR"

	# bash
	[ -e "$HOME/.bash_aliases" ] || : >>"$HOME/.bash_aliases"
	link_file "$REPO_DIR/bashrc/daily.sh" "$HOME/.bashrc"
	link_file "$REPO_DIR/bashrc/.bash_aliases" "$HOME/.bash_aliases"

	# fish (porting degli alias bash; il resto della config fish resta locale)
	link_file "$REPO_DIR/.config/fish/conf.d/aliases.fish" "$HOME/.config/fish/conf.d/aliases.fish"

	# i3
	link_file "$REPO_DIR/.config/i3/config" "$HOME/.config/i3/config"
	link_file "$REPO_DIR/.config/i3/mine.conf" "$HOME/.config/i3/mine.conf"
	link_file "$REPO_DIR/.config/i3status/config" "$HOME/.config/i3status/config"

	# terminator
	link_file "$REPO_DIR/.config/terminator/config" "$HOME/.config/terminator/config"

	# git
	link_file "$REPO_DIR/.gitconfig" "$HOME/.gitconfig"

	# fonts: contenuti della cartella, non la cartella stessa
	copy_dir_contents "$REPO_DIR/.local/share/fonts" "$HOME/.local/share/fonts"

	# GTK2: nel repo il file è .config/.gtkrc-2.0, non .gtkrc-2.0.mine
	link_file "$REPO_DIR/.config/.gtkrc-2.0" "$HOME/.gtkrc-2.0"

	# tmux
	link_file "$REPO_DIR/.tmux.conf" "$HOME/.tmux.conf"
	if [ ! -d "$HOME/.tmux/plugins/tpm" ]; then
		git clone https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm" || warn "clone di tpm fallito"
	fi

	# neofetch / fastfetch
	link_file "$REPO_DIR/.config/neofetch/config.conf" "$HOME/.config/neofetch/config.conf"

	# ghostty
	link_file "$REPO_DIR/.config/ghostty/config" "$HOME/.config/ghostty/config"

	# opencode (i file tracciati; node_modules/package*.json restano locali)
	link_opencode_config

	# Inizializza submodule del repo
	if [ -f "$REPO_DIR/.gitmodules" ]; then
		(cd "$REPO_DIR" && git submodule update --init --recursive) || warn "git submodule update fallito"
	fi

	# Inizializza submodule silentnotification_opencode (opencode tray)
	if [ -d "$REPO_DIR/silentnotification_opencode" ]; then
		(cd "$REPO_DIR" && git submodule update --init --recursive silentnotification_opencode) || warn "submodule tray fallito"
	fi
	# Se il repo è anche clonato direttamente nella home git
	if [ ! -d "$HOME/git/silentnotification_opencode/.git" ]; then
		git clone https://github.com/pacchio1/opencode_tray.git "$HOME/git/silentnotification_opencode" 2>/dev/null || true
	fi

	# install-linux.sh: il submodule è piatto (non silentnotification_opencode/...)
	local installer="" cand
	for cand in "$REPO_DIR/silentnotification_opencode/install-linux.sh" \
		"$HOME/git/silentnotification_opencode/install-linux.sh"; do
		if [ -f "$cand" ]; then
			installer="$cand"
			break
		fi
	done
	if [ -n "$installer" ]; then
		bash "$installer" || warn "install-linux.sh terminato con errori (non fatale)"
	else
		warn "install-linux.sh non trovato: tray NON installato"
	fi
}

# Installa il build ufficiale di Neovim in ~/.local se quello di sistema
# non è compilato con LuaJIT (openSUSE Leap 16 ships Lua 5.1: lazy.nvim
# rifiuta di partire).  ~/.local/bin è già nel PATH di daily.sh.
NVIM_BIN=""
ensure_nvim_luajit() {
	local opt_dir="$HOME/.local/opt/nvim"
	local bin_dir="$HOME/.local/bin"
	local arch url tmp

	if command -v nvim >/dev/null 2>&1 &&
		nvim --headless -c 'lua os.exit(jit and 0 or 1)' -c 'qa!' >/dev/null 2>&1; then
		NVIM_BIN="$(command -v nvim)"
		log "nvim con LuaJIT trovato: $NVIM_BIN"
		return 0
	fi
	if command -v nvim >/dev/null 2>&1; then
		warn "nvim di sistema senza LuaJIT: scarico il build ufficiale in $opt_dir"
	else
		warn "nvim non installato: scarico il build ufficiale in $opt_dir"
	fi

	case "$(uname -m)" in
	x86_64 | amd64) arch="x86_64" ;;
	aarch64 | arm64) arch="arm64" ;;
	*)
		warn "architettura non gestita per il tarball di nvim: $(uname -m)"
		return 1
		;;
	esac
	url="https://github.com/neovim/neovim/releases/download/stable/nvim-linux-${arch}.tar.gz"

	tmp="$(mktemp -d)" || return 1
	if command -v curl >/dev/null 2>&1; then
		curl -fL --retry 3 -o "$tmp/nvim.tar.gz" "$url" || {
			warn "download di nvim fallito: $url"
			rm -rf "$tmp"
			return 1
		}
	else
		wget -q -O "$tmp/nvim.tar.gz" "$url" || {
			warn "download di nvim fallito: $url"
			rm -rf "$tmp"
			return 1
		}
	fi
	tar -xzf "$tmp/nvim.tar.gz" -C "$tmp" || {
		warn "estrazione del tarball di nvim fallita"
		rm -rf "$tmp"
		return 1
	}

	local extracted
	extracted="$(find "$tmp" -maxdepth 1 -type d -name 'nvim-linux-*' | head -n1)"
	if [ -z "$extracted" ] || [ ! -x "$extracted/bin/nvim" ]; then
		warn "tarball di nvim inatteso (bin/nvim non trovato)"
		rm -rf "$tmp"
		return 1
	fi

	rm -rf "$opt_dir"
	mkdir -p "$opt_dir" "$bin_dir"
	cp -a "$extracted/." "$opt_dir/"
	ln -sf "$opt_dir/bin/nvim" "$bin_dir/nvim"
	rm -rf "$tmp"
	hash -r 2>/dev/null || true

	if "$bin_dir/nvim" --headless -c 'lua os.exit(jit and 0 or 1)' -c 'qa!' >/dev/null 2>&1; then
		NVIM_BIN="$bin_dir/nvim"
		log "nvim ufficiale installato: $NVIM_BIN ($("$NVIM_BIN" --version | head -n1))"
		return 0
	fi
	warn "il nvim scaricato non passa il test LuaJIT"
	return 1
}

nvimconf() {
	local nvim_dir="$HOME/.config/nvim"

	# backup PRIMA di cancellare (prima veniva rimosso e poi "fintamente" salvato)
	if [ -e "$nvim_dir" ]; then
		rm -rf "${nvim_dir}.bak"
		mv "$nvim_dir" "${nvim_dir}.bak"
		log "backup di $nvim_dir -> ${nvim_dir}.bak"
	fi
	rm -rf "$HOME/.local/share/nvim"

	git clone https://github.com/LazyVim/starter "$nvim_dir" || warn "clone di LazyVim fallito"
	rm -rf "$nvim_dir/.git"

	# I file del repo finiscono in lua/plugins/*.lua (niente sottocartelle:
	# lazy.nvim carica solo lua/plugins/*.lua, non in profondità)
	if [ -d "$REPO_DIR/.config/neovim/nvim" ]; then
		copy_dir_contents "$REPO_DIR/.config/neovim/nvim" "$nvim_dir/lua/plugins"
	fi

	# assicura un nvim con LuaJIT (tarball ufficiale in ~/.local se serve)
	ensure_nvim_luajit || {
		warn "nvim con LuaJIT non disponibile: lazy.nvim non partirà"
		return 0
	}

	# senza TTY nvim inchioderebbe per sempre e bloccherebbe l'installer
	if [ -t 0 ] && [ -t 1 ]; then
		"$NVIM_BIN" || warn "nvim terminato con errori"
	else
		log "nessun TTY: salto l'avvio interattivo di nvim (lancialo a mano per installare lazy.nvim)"
	fi
}

wallpa() {
	mkdir -p "$HOME/wallpaper"
	cd "$HOME/wallpaper"
	git clone https://github.com/NotPacchio/WallPaper.git 2>/dev/null || true
	git clone https://github.com/AngelJumbo/gruvbox-wallpapers.git 2>/dev/null || true
}

extensions() {
	local restore="$REPO_DIR/gnome-extensions/restore.sh"
	if [ -f "$restore" ]; then
		bash "$restore"
	else
		warn "gnome-extensions/restore.sh non trovato"
	fi
}

daily() {
	link_file "$REPO_DIR/bashrc/daily.sh" "$HOME/.bashrc"
}

# Esegue lo step solo se confermato (o se --yes). Ritorna 0=ok, 1=saltato, 2=errore step
run_step() {
	local name="$1" fn="$2" prompt="$3"
	if [ ${#STEP_FILTER[@]} -gt 0 ]; then
		local keep=0 s
		for s in "${STEP_FILTER[@]}"; do
			if [ "$s" = "$name" ]; then
				keep=1
				break
			fi
		done
		[ "$keep" -eq 1 ] || return 0
	fi

	local response="" rc=0
	if [ "$ASSUME_YES" -eq 1 ]; then
		log "$prompt (y/N): sì (--yes)"
		"$fn" || rc=$?
	else
		read -rp "$prompt (y/N): " response || response=""
		case "$response" in
		[yY]) "$fn" || rc=$? ;;
		*) rc=1 ;;
		esac
	fi

	if [ "$rc" -eq 0 ]; then
		log "$name: fatto / Done!"
	elif [ "$rc" -eq 1 ]; then
		log "$name: saltato / Skipped"
	else
		warn "$name: terminato con errori (codice $rc)"
	fi
	return 0
}

###### main ######
while [ $# -gt 0 ]; do
	case "$1" in
	-y | --yes | --non-interactive)
		ASSUME_YES=1
		;;
	-h | --help)
		usage
		exit 0
		;;
	links | nvim | wallpapers | extensions | daily | opencode)
		STEP_FILTER+=("$1")
		;;
	*)
		usage >&2
		die "opzione sconosciuta: $1"
		;;
	esac
	shift
done

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
	check_prereqs

	echo "Hai già installato tutti i pacchetti? (specificati nel readme)/have you installed all packages?"
	printf '\n git neovim tmux bat fzf eza fish plocate fastfetch\n'
	printf ' (exa / neofetch / locate NON esistono su openSUSE Leap 16)\n'
	run_step links links "Confermi?"

	run_step nvim nvimconf "desideri configurare neovim? / do you want to configure neovim?"

	run_step wallpapers wallpa "desideri anche gli sfondi / wallpapers?"

	run_step extensions extensions "desideri ripristinare le estensioni GNOME? / restore gnome extensions?"

	run_step daily daily "vuoi configurare anche il daily? / do you want to configure the daily (bashrc)?"

	run_step opencode opencode_setup "desideri configurare e avviare opencode (agents/skills/plugins + tray GNOME)?"

	echo "è consigliato un logout (Wayland: chiudi la sessione; Alt+F2 r vale solo su X11)"
fi
