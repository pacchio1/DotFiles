# TODO

## Da fare
- [ ] Personalizzare lo script per installazione tipo dispositivo es rasp / daily / vm ....

## Test su VM openSUSE Leap 16.1 Micro — `opensuse16.0` (QEMU/KVM, 2026-12-14)

Metodo: SSH `mark@192.168.122.121` (chiave ed25519) + sudo con password, verifica via
DBus `org.gnome.Shell.Extensions`, `journalctl --user` e screenshot QEMU
(`virsh qemu-monitor-command --hmp "screendump"` → `convert` → PNG).

### Ambiente (fatto)
- [x] Accesso SSH + sudo; rilevato root **read-only** (`/@/.snapshots/1/snapshot`),
      `transactional-update` in `/usr/sbin`
- [x] Baseline: GNOME Shell **48.8 Wayland**, nessun pacchetto base, nessuna estensione
- [x] Sessione grafica verificata: login GDM fatto a mano con `virsh send-key`
      (vedi note: l'autologin non funziona su Leap 16)

### 1. Bootstrap pacchetti (sistema immutabile) — FATTO
- [x] `transactional-update --non-interactive pkg install git neovim tmux bat fzf eza fish
      plocate fastfetch i3 terminator` → snapshot #2, tutto attivo **dopo il reboot**
- [x] Confermato: `neofetch` e `exa` **non esistono** su Leap 16.1 → usati `fastfetch` e
      `eza`; `locate` esiste (fornito da `plocate`)
- [ ] **README**: aggiornare `git neovim neofetch tmux bat fzf exa fish locate` →
      `fastfetch`/`eza` + nota "su immutable usare `transactional-update pkg install`"
- [ ] **README**: `i3status` non è disponibile su Leap 16 (c'è solo `i3status-rust`) →
      la bar di i3 non parte; scegliere `i3status-rust` o rimuoverlo dall'elenco
- [ ] Rilevamento distro + `transactional-update` automatico dove serve (oggi va fatto a mano)

### 2. Installazione repo — FATTO
- [x] Repo portato in `~/git/DotFiles` (rsync, submodule inclusi)
- [x] `./autorun.sh --yes` completo → **exit 0**, rieseguito dopo reset completo →
      **idempotente** (stessi symlink, nessun errore)
- [x] Symlink verificati (0 rotti): `bashrc`, `.bash_aliases`, `.gitconfig`, `.tmux.conf`,
      `.gtkrc-2.0`, i3, i3status, terminator, neofetch, ghostty, opencode (jsonc/README/skills)
- [x] Submodule `silentnotification_opencode` inizializzato e **`install-linux.sh` eseguito**
      (prima non partiva mai: path raddoppiato `.../silentnotification_opencode/silentnotification_opencode/`)
      → tray + estensione `opencode-tray@local` + autostart + listener
- [x] Clone `tpm` ok; font copiati **piatti** in `~/.local/share/fonts/` (110 .tf);
      rimossa la vecchia sottocartella `fonts/fonts/` creata dal precedente `cp -r`
- [x] GTK2: link di `.config/.gtkrc-2.0` → `~/.gtkrc-2.0`
      (prima copiava `.gtkrc-2.0.mine`, file che **non esiste** nella repo)
- [ ] `.config/opencode/.gitignore` è richiesto da `links()` ma **non esiste nella repo** →
      aggiungerlo **o** toglierlo (oggi esce il warning "sorgente mancante, salto")
- [ ] `bashrc/.bash_aliases` ha ancora path `/home/mark/...` hardcoded
      (`riordina`, `downloadf`, `distro-note`, `music-sync`, …)
- [ ] `.config/neofetch/config.conf` viene linkato ma su Leap 16 si usa `fastfetch`
      (formato config diverso) → migrare o rimuovere il link

### 3. GNOME extensions — FATTO
- [x] `restore.sh` copiava le 11 cartelle ma **non abilitava nulla**: `settings.dconf` è
      un dump di `/org/gnome/shell/extensions/`, mentre `enabled-extensions` sta in
      `/org/gnome/shell/enabled-extensions` → non veniva mai catturato
- [x] `backup.sh` ora salva anche `enabled-extensions.dconf` (nuovo file versionato);
      `restore.sh` lo riscrive con `dconf write` e poi fa `gnome-extensions enable` per
      ogni estensione presente, riportando stato e errori
- [x] Round-trip verificato da zero: `rm -rf ~/.local/share/gnome-shell/extensions` +
      `dconf reset /org/gnome/shell/enabled-extensions` → `restore.sh` → **logout/login
      pulito** → **10 estensioni su 11 `ACTIVE`**
- [x] `ACTIVE`: `advanced-media-controller`, `AlphabeticalAppGrid`, `auto-move-windows`,
      `clipboard-history`, `logomenu`, `middleclickclose`, `opencode-tray`,
      `quick-settings-audio-panel`, `vscode-search-provider` (+10° in `enabled-extensions`)
- [x] Confermato visivamente sul desktop: logo `logomenu` in alto a sinistra, widget
      media, icona `clipboard-history` in alto a destra
- [ ] `alttab-list@matheus-inacio.com` → **OUT OF DATE**: `metadata.json` dichiara
      `shell-version: ['50','51']` e la VM gira GNOME **48** → aggiornare o rimuovere
- [ ] `Advanced-media-controller-themes` **non è un'estensione** (manca `metadata.json` in
      cima): la crea a runtime `advanced-media-controller` → warning a ogni login
      (`Could not load extension … Missing metadata.json`); già esclusa da
      `backup.sh`/`restore.sh`, va anche rimossa dal repo
- [ ] `advanced-media-controller` genera JS ERROR ripetuti in `ProgressSlider.js:273`
      su GNOME 48 (da verificare/upstreamare)
- [ ] `vscode-search-provider` logga `Failed to find vscode application` quando VS Code
      non è installato (non fatale, ma rumoroso)
- [ ] Valutare un check in `restore.sh` che segnali le estensioni `OUT OF DATE` in modo
      più evidente (oggi lo stato è stampato ma non blocca)

### 4. Miglioramenti installer — FATTO
- [x] Flag `-y/--yes/--non-interactive`, `--help`, e step selezionabili
      (`links|nvim|wallpapers|extensions|daily`)
- [x] `REPO_DIR` ricavato da `BASH_SOURCE` → niente `$HOME/git/DotFiles` hardcoded
- [x] Verifica prerequisiti con errore chiaro (`die`/`warn`) invece di
      `2>/dev/null || true` silenziosi
- [x] Nuovo step **`extensions`** che lancia `gnome-extensions/restore.sh`
- [x] `nvimconf()`: backup **prima** del `rm -rf` (prima era dead code); copia dei plugin
      **piatta** in `lua/plugins/` (prima creava `lua/plugins/nvim/` e lazy.nvim non
      caricava `colourscheme.lua`); salta l'avvio interattivo se non c'è un TTY
      (prima l'installer si bloccava per sempre in pipe/CI)
- [x] `daily()` non è più un duplicato inutile dentro `links()`
- [x] `install-linux.sh` cercato nei path giusti, con warning se assente
- [x] Alias: `ls` → `eza` con fallback `exa`, `neofetch` → `fastfetch`, e `daily.sh` non
      sovrascrive più l'alias `ls` definito in `.bash_aliases`
- [x] `nvim` di openSUSE **non è compilato con LuaJIT** (Lua 5.1: lazy.nvim rifiuta di
      partire) → `ensure_nvim_luajit()` in `autorun.sh` scarica il build ufficiale
      dalla release `stable` di Neovim in `~/.local/opt/nvim` + symlink
      `~/.local/bin/nvim` (già nel PATH di `daily.sh`). Verificato nella VM:
      `NVIM v0.13.0`, `LuaJIT 2.1`, LazyVim si avvia e i plugin vengono scaricati.
      Niente root, compatibile con il sistema immutabile.
- [ ] `daily()` duplica comunque la riga di `links()` se lanci entrambi gli step
      (innocuo, ma da decidere)

### 5. Cosa si versiona in `gnome-extensions/` (2026-12-14)
- [x] `logomenu@aryan_k` (**l'estensione "blu efin/uBlue"**, icona UU + logo ublue)
      **non è più versionata**: aggiunta a `SKIP`, la sezione `[Logo-menu]` viene
      rimossa da `settings.dconf` e l'UUID è escluso da `enabled-extensions.dconf`
- [x] `dash-to-dock@micxgx.gmail.com` **ora è versionata**: rimossa da `SKIP`, e
      `backup.sh` copia anche le estensioni di sistema (`/usr/share/gnome-shell/extensions`)
      che non sono in SKIP perché dash-to-dock su Bluefin/openSUSE è un rpm.
      `restore.sh` non sovrascrive mai una estensione già installata a livello di sistema.
- [x] `backup.sh` aggiornato eseguito sulla macchina attuale: `extensions/` contiene
      dash-to-dock, `logomenu` rimossa dal repo, nessun `__pycache__`
- [ ] Ricordarsi di aggiungere nuovi UUID di sistema da versionare a `SKIP`/non-SKIP
      e la loro sezione dconf in `SKIP_SETTINGS` se non va versionata

### Note operative (non bug della repo)
- **GDM 48 ignora `AutomaticLoginEnable`** in `/etc/gdm/custom.conf`: su Leap 16 manca
  `/etc/pam.d/gdm-autologin`, quindi l'autologin non parte. Login manuale via
  `virsh send-key` + click sul campo password (QMP `input-send-event`).
  Nota 2026-12-14: dopo il logout la tastiera QEMU (PS/2) ha smesso di arrivare al
  campo password del greeter (provato send-key, HMP `sendkey`, QMP `input-send-event`
  con qcode, holdtime, click diretto): la verifica grafica va fatta al primo login
  dopo il boot, oppure via SSH con `gnome-extensions info`.
- La sessione va in **lock dopo 5 min di idle** (default GNOME): per screenshotare
  serve sbloccare (Super → password).
- La schermata può sembrare ferma sul greeter: è la shield di sblocco, non un login
  fallito (`loginctl show-session N -p Active` → `yes`).
- Verifica estensioni senza GUI:
  `gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell --method org.gnome.Shell.Extensions.GetExtensionInfo <uuid>`
  (la CLI `gnome-extensions info` è più leggibile: `State: ACTIVE | OUT OF DATE | …`)

## Fatto (2026-09-14, verificato in Docker Fedora)
- [x] Fix typo in `autorun.sh` (`thouch` → `touch`, `eccho` → `echo`, `Ghosty` → `ghostty`, `logut` → `logout`)
- [x] Sostituiti path hardcoded `/home/mark/` con `$HOME` (autorun.sh, daily.sh, riordina.sh, riordina.php)
- [x] `credential.helper = cache` → `store` (credenziali persistenti)
- [x] Rimosso side-effect `git config --global` da `daily.sh` (sovrascriveva il .gitconfig versionato a ogni shell)
- [x] Aggiunto `set -euo pipefail` e gestione errori; rimossi `source ~/.bashrc` fragili dalle funzioni
- [x] Consolidate 4 funzioni `ask_confirmation*` in una sola parametrizzata
- [x] Guard `BASH_SOURCE` in `autorun.sh`: si può fare `source` senza eseguire i prompt
- [x] Fix typo `firefoxhttps://` in i3 config
- [x] Rimosso duplicato `tar` in `riordina.sh`; aggiunte estensioni `tar.xz/tgz/xz` a `riordina.php`
- [x] Rimosso fish config e `.bash_profile` (non più usati)
- [x] `.gitignore` ampliato; screenshot PNG mantenuti nel repo
- [x] README: aggiunti capitoli Script Disponibili, Struttura File, Fix Applicati, Sicurezza, Contributing, License
