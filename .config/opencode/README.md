# OpenCode — config

Qui c'è la configurazione globale di OpenCode, sincronizzata dai DotFiles.

La cartella sul disco (dove OpenCode va a leggere) è `~/.config/opencode/` in Linux/macOS e WSL (Windows consigliato tramite WSL). I **symlink** creati da `autorun.sh → links()` puntano i file qui dentro verso la cartella reale.

## File tracciati (questi stanno in git)

| File / cartella            | Ruolo                                              |
| -------------------------- | -------------------------------------------------- |
| `opencode.jsonc`           | Config principale (schema `opencode.ai/config.json`) |
| `.gitignore`               | Esclude `node_modules`, `package*.json`, `bun.lock` da git |
| `agents/`                  | Agenti custom (es. `harness-evolver`, `harness-auditor`) |
| `harness-lab/`             | Workspace del Meta-Harness: benchmark, candidati, run, miglior versione |
| `harness-templates/`       | Template condivisibili (registry, knowledge, global-lab) per lo stato runtime |
| `skills/`                  | Skill custom (agent "skill")                       |
| `skills/<nome>/SKILL.md`   | Definizione di ogni singola skill                  |

## File NON tracciati (restano solo in locale)

Quelli esclusi da `.gitignore` e quindi presenti solo nella copia locale (non nel repo):

| File                      | Ruolo                                            |
| ------------------------- | ------------------------------------------------ |
| `node_modules/`           | Dipendenze dei plugin                            |
| `package.json`            | Plugin definiti via npm                          |
| `package-lock.json`       | Lock del resolvo plugin                          |

Non vanno sincronizzati: sono specifici della macchina e reinstallati tramite `npm install`.

## Dove vanno i file per piattaforma

### Linux / macOS / WSL

| Cosa                       | Path                                                    |
| -------------------------- | ------------------------------------------------------ |
| Config globale             | `~/.config/opencode/opencode.json` (o `.jsonc`)        |
| Config TUI                 | `~/.config/opencode/tui.json`                          |
| Skill                      | `~/.config/opencode/skills/<nome>/SKILL.md`            |
| Agents                     | `~/.config/opencode/agents/`                           |
| Commands                   | `~/.config/opencode/commands/`                         |
| Plugins                    | `~/.config/opencode/plugins/`                          |
| Temi / keybind / modi      | `~/.config/opencode/{themes,keybinds,modes}/`          |
| Dati di sessione (stato)   | `~/.local/share/opencode/`                             |
| **Managed (admin, Linux)** | `/etc/opencode/`                                       |

Qui sopra Linux/macOS/WSL è equivalente. Su macOS il managed system invece è `/Library/Application Support/opencode/`.

### Windows (nativo, senza WSL)

Su Windows nativo la cartella utente equivalente è contenuta in `%USERPROFILE%\.config\opencode\` (config, skills, agents, commands, plugins). Il resto si allinea ai nomi uguali visti sopra.

| Cosa                    | Path                                              |
| ----------------------- | ------------------------------------------------- |
| Config globale          | `%USERPROFILE%\.config\opencode\opencode.jsonc`   |
| TUI                     | `%USERPROFILE%\.config\opencode\tui.json`         |
| Skill                   | `%USERPROFILE%\.config\opencode\skills\<nome>\SKILL.md` |
| Agents / Commands       | `%USERPROFILE%\.config\opencode\{agents,commands}\` |
| Plugins                 | `%USERPROFILE%\.config\opencode\plugins\`         |
| Dati sessione           | `%USERPROFILE%\.local\share\opencode\` (se con WSL, dentro WSL: `~/.local/share/opencode/`) |
| **Managed** (admin+WIN) | `%ProgramData%\opencode`                            |

### Windows tramite WSL (consigliata)

Con WSL i path diventano quelli Linux, nel filesystem WSL:

- Config: `~/.config/opencode/opencode.jsonc` (dentro la distro WSL)
- Sessione/stato: `~/.local/share/opencode/` (dentro la distro WSL)

I tuoi file Windows del progetto si raggiungono da `/mnt/c/...`, ma per la config OpenCode conviene usare il filesystem WSL (più veloce).

## Setup

Per sincronizzare tutto sul sistema, esegui (dai DotFiles):

```bash
# assicurati che la cartella reale esista
mkdir -p ~/.config/opencode
# collegare i file tracciati
test -e ~/.config/opencode/opencode.jsonc || install -m 600 ~/git/DotFiles/.config/opencode/opencode.jsonc ~/.config/opencode/opencode.jsonc
ln -sf ~/git/DotFiles/.config/opencode/.gitignore ~/.config/opencode/.gitignore
ln -sf ~/git/DotFiles/.config/opencode/skills ~/.config/opencode/skills
# poi, una sola volta, reinstalla i plugin locali
cd ~/.config/opencode && npm install
```

## Routing modelli e tier

La configurazione di base viene copiata solo al primo avvio. Il routing, i tre profili e il comando `oc-tier` sono gestiti da `~/git/oc-router`. Se le due repo sono affiancate, `autorun.sh` richiama `install-routing.sh` senza cambiare lo stato del worker.

Usa **Worker ON** o **Worker OFF** in OC Router, oppure `oc-tier on`, `oc-tier off` e `oc-tier status`. Vedi `oc-router/docs/routing.md` per gli slot e la migrazione.

## Riferimenti

- Config schema: <https://opencode.ai/docs/config/>
- Skill: <https://opencode.ai/docs/skills/>
- Agenti: <https://opencode.ai/docs/agents/>
- Permessi: <https://opencode.ai/docs/permissions/>
- Windows/WSL: <https://opencode.ai/docs/windows-wsl/>

## Harness evolution

`agents/harness-evolver.md` è un agente che ottimizza l'harness di OpenCode tenendo fisso il modello: ispeziona la configurazione, misura un baseline, diagnostica i fallimenti, isola un candidato, lo valuta e promuove solo miglioramenti riproducibili. `agents/harness-auditor.md` è il revisore indipendente read-only che approva o rifiuta ogni candidato.

Per avviare una sessione:

```bash
opencode --agent harness-evolver
# oppure headless
opencode run --agent harness-evolver "initialize"
```

Il workspace persistente è `harness-lab/` (vedi `harness-lab/README.md`): comandi supportati `initialize`, `baseline`, `analyze`, `evolve`, `evolve 3`, `status`, `rollback`, `report`.

Per migliorare l'harness globale stesso (istruzioni dell'evolver, auditor, skill e procedure condivise) esiste un laboratorio globale runtime in `~/.local/share/opencode/harness/`, con `registry.yaml`, `knowledge/`, `global-lab/`, `locks/` e `sessions/`. Non è versionato e non va mai symlinkato nel repo; i template condivisibili stanno in `harness-templates/`. Le modifiche specifiche di un progetto restano nel laboratorio locale; quelle condivise vanno in quello globale.