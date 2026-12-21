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
ln -sf ~/git/DotFiles/.config/opencode/opencode.jsonc ~/.config/opencode/opencode.jsonc
ln -sf ~/git/DotFiles/.config/opencode/.gitignore ~/.config/opencode/.gitignore
ln -sf ~/git/DotFiles/.config/opencode/skills ~/.config/opencode/skills
# poi, una sola volta, reinstalla i plugin locali
cd ~/.config/opencode && npm install
```

## Routing modelli e tier

Il routing vive in `routing/`: ogni **slot** è un file di testo che contiene un riferimento `provider/model`, e in `opencode.jsonc` gli agenti lo leggono con `{file:routing/active/<slot>}`. Il symlink `routing/active` sceglie il tier attivo.

| Slot | Agenti che lo usano | Tier `opencode` (free tier + crediti) | Tier `openrouter` (BYOK via OpenCode Console) | Tier `free` (complete free) |
| ---- | ------------------- | ------------------------------------ | --------------------------------------------- | -------------------------- |
| `search` | `explore`, `plan`, `general` + tutti i custom in `agents/` (`agentic-coding-dogma`, `harness-auditor`, `security-auditor`, `vibe-phase-reviewer`, `vibecode-rescue`) | `opencode/hy4-flash-free` | `console-openrouter/tencent/hy4-flash` | `console-openrouter/nvidia/nemotron-3.5-lightning:free` |
| `coding` | `build` | `opencode/mimo-v2.6-flash-free` | `console-openrouter/xiaomi/mimo-v2.6-flash` | `opencode/subq-savant-1.4-free` |
| `coding-fast` | `coding-fast` | `opencode/muse-ember-1.1-free` | `console-openrouter/meta/muse-ember-1.1` | `console-openrouter/nvidia/nemotron-3.5-lightning:free` |
| `coding-hard` | `coding-hard` | `opencode/deepseek-v4.1-flash-free` | `console-openrouter/deepseek/deepseek-v4.1-flash-1214` | `opencode/subq-savant-1.4-free` |
| `review` | `review` | `opencode/deepseek-v4.1-flash-free` | `console-openrouter/deepseek/deepseek-v4.1-flash-1214` | `opencode/subq-savant-1.4-free` |
| `review-final` | `review-final` | `opencode/deepseek-v4.1-flash-free` | `console-openrouter/deepseek/deepseek-v4.1-flash-1214` | `opencode/subq-savant-1.4-free` |

Tutti gli slot del tier `opencode` usano modelli `-free`: non consumano crediti Console. Il tier `openrouter` usa i modelli **del provider `console-openrouter`**, cioè la chiave BYOK OpenRouter configurata dentro OpenCode Console: **non** il provider `openrouter` diretto, che richiederebbe un'API key separata e con cui i subagent falliscono con `No cookie auth credentials found`. Il tier `free` (`complete free`) mescola i modelli free di OpenCode con i modelli `:free` esposti da `console-openrouter`: resta a costo zero, ma ogni modello ha i suoi limiti giornalieri.

Il catalogo di `console-openrouter` è quello esposto lato Console (al momento: `hy4-flash`, `mimo-v2.6-flash`, `muse-ember-1.1`, `deepseek-v4.1-flash-1214`, `~deepseek/deepseek-pro-latest`, `gpt-6.2-sol`, `glm-5.3-flash`, `glm-5.3:free`, `nemotron-3.5-lightning:free`, `nemotron-3-ultra-550b-a55b:free`, `toolcall-fast:free`). Modelli abilitati solo sul account OpenRouter diretto (es. `kimi-k3.1-pro`) non compaiono qui finché la Console non li espone.

**Subagent**: `explore`, `general` e gli agenti custom in `agents/` hanno un `model` esplicito che punta allo slot `search` → `hy4-flash`; così anche quando vengono spawnati non ereditano il modello del parent (senza `model` userebbero quello della sessione parent, es. `build`/`mimo`). Nel tier `opencode`, `review` e `review-final` restano su `deepseek-v4.1-flash-free` perché è l'alternativa migliore per le review. `coding-fast` e `coding-hard` usano i rispettivi slot dedicati.

Uso:

```bash
oc-tier status       # tier attivo e modello per slot
oc-tier opencode     # finche' c'e' il free tier: solo modelli free OpenCode
oc-tier openrouter   # free tier finito: tutti i modelli su OpenRouter
oc-tier free         # complete free: mix free OpenCode + OpenRouter :free
```

`oc-tier` cambia il symlink e lancia `opencode reload` (niente restart). Anche il selettore **Tier modelli** del tray OpenCode (KDE/GNOME) fa lo stesso: legge `routing/active` e chiama `oc-tier` con il tier scelto (tre voci radio: free OpenCode, OpenRouter, complete free).

### Cosa fa (e cosa non fa) il router

Non e' un router runtime: e' solo configurazione statica. `opencode.jsonc` fissa il modello di ogni agente leggendo un file in `routing/active/`; il symlink `active` decide quale cartella (tier) leggere. Niente chiamate automatiche, niente switch a meta' sessione.

- **Cross-provider**: nessun fallback automatico OpenCode tra `opencode` e `console-openrouter`; si cambia con `oc-tier`.
- **Provider `openrouter` diretto**: non usarlo per il routing: richiede un'API key OpenRouter separata e i subagent falliscono con `No cookie auth credentials found`. Il blocco `providers.openrouter.models` in `opencode.jsonc` rimane solo per i fallback storici e non è più usato dagli slot attivi.
- **Free tier**: i modelli `opencode/*-free` funzionano solo dentro OpenCode (non via proxy/LiteLLM). Se il limite giornaliero di un modello finisce, `oc-tier openrouter`, `oc-tier free` oppure scegli a mano con `/models`.
- `review` e `review-final` sono subagent: partono **solo su richiesta esplicita** (le descrizioni lo dicono), non dopo ogni modifica.

### Review obbligatoria prima del commit

La skill `skills/pre-commit-review/SKILL.md` impone il gate: **prima di ogni `git add` e di ogni `git commit`** l'agente deve raccogliere il diff (`git diff --cached` per l'add, `git diff HEAD` + file untracked per il commit), lanciare il subagent `review` standard e procedere solo se il verdetto è pulito. In caso di problemi gravi corregge e riesegue la review.

È una guardrail a livello di istruzione (non un hook deterministico): l'agente la rispetta, ma per un obbligo hardware serve un plugin/hook pre-commit. `review-final` resta fuori da questo ciclo e va chiamato solo su richiesta esplicita.

### Spegnere il router

- **Spegnere un singolo agente** (es. `review`, `review-final`): in `opencode.jsonc` aggiungi `"disabled": true` dentro l'agente.
- **Spegnere tutto il routing** (tornare alla selezione manuale con `/models`): rimuovi da `opencode.jsonc` la chiave `model` e il blocco `agents` (e `providers.openrouter`), poi `opencode reload`. Oppure ripristina il file da git se non hai altre modifiche in sospeso: `git checkout -- .config/opencode/opencode.jsonc`.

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