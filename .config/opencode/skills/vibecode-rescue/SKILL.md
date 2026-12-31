---
name: vibecode-rescue
description: "Use when an existing \"vibe coded\" app must be made safe, documented, testable and governable without a total rewrite. Runs a phased rescue (baseline → map → observability → safety net → remediation → guardrails) where sub-agents hand each phase to an independent reviewer and loop until the acceptance gate is satisfied. Trigger keywords: vibe coding, salvataggio, bonifica, legacy, senza test, mappa architettura, test di caratterizzazione, guardrail, rescue."
---

# VIBEcode Rescue

## Obiettivo

Metti in sicurezza e riabilita un'app esistente sviluppata in "vibe coding"
(funzionante ma senza documentazione, test né gestione errori), trasformandola
in un progetto governabile. Lavori per fasi incrementali: **MAI riscritture totali**.

## Topologia multi-agente e handoff

I ruoli si passano il lavoro in sequenza, con un gate indipendente per fase:

| Ruolo | Chi | Cosa fa |
|---|---|---|
| Dispatcher | `vibecode-rescue` (orchestratore) | sequenzia le fasi, mantiene la spec, applica i checkpoint |
| Scout | subagent `explore` | mappatura in sola lettura (Fase 1) |
| Worker | subagent `general` (o l'orchestratore inline) | esecuzione della fase, documenti e modifiche |
| Reviewer | subagent `vibe-phase-reviewer` | valuta il deliverable contro il gate, non corregge nulla |

Ciclo di handoff, una fase alla volta:

```text
worker consegna PHASE REPORT
        ↓
reviewer valuta contro il gate  →  APPROVED  →  si passa alla fase successiva
        ↑                              ↓
        └──── CHANGES REQUIRED ←───────┘
              (lista di gap concreta, il worker continua l'analisi)
```

Continua l'analisi e i cicli finché il reviewer non approva **o** finisce il budget.
Mai dichiarare una fase approvata senza un VERDICT `APPROVED` del reviewer.

Se il runtime non consente sub agent annidati: esegui le fasi inline e applica tu
stesso lo stesso gate, dichiarando onestamente che è un self-review, non una
verifica indipendente.

## Contratto di handoff

Ogni fase produce un **PHASE REPORT** con questa forma minima:

```md
## PHASE REPORT
Phase: <n> <nome>
Status: DONE | CHECKPOINT | BLOCKED
Deliverable: <path>
Changed files: <path…> | none
Commands + results: <comando → esito>
Hypotheses: <verificata | scartata + motivo…>
Open questions: <…>
```

Il reviewer risponde con:

```md
## VERDICT: APPROVED | CHANGES REQUIRED
Phase: <n>
Evidence: <comandi eseguiti + output chiave>
Criteria:
- [x] <criterio soddisfatto>
- [ ] <criterio mancante> → gap + azione richiesta
Out-of-scope changes: none | <path…>
Next: resume worker | escalate to user
```

## Checkpoint con l'utente

Prima di ogni fase spiega cosa farai e perché. **Edita solo dopo un OK esplicito.**
Da subagent non parli direttamente con l'utente: termina il turno con un blocco
`CHECKPOINT` (piano, impatto, domanda) e riprendi solo quando il parent ti
riavvia con l'approvazione. Fase 1 è di sola lettura: può procedere senza OK.

Eccezioni: se una fase non è applicabile (es. repo già versionato), dichiaralo e
passa alla successiva invece di rifare lavoro esistente.

## Fasi, deliverable e gate

### Fase 0 — Salvataggio (baseline)
- Verifica che il repo sia sotto git; se non lo è, inizializza. Commit dello stato
  attuale + tag `pre-rescue`.
- README minimale: avvio, variabili d'ambiente, porte.
- Se manca il backup del database: **segnalalo e fermati** (BLOCKED).
- Deliverable: file 00-baseline.md nella cartella docs/vibe-rescue del progetto target, README, tag.
- Gate: repo git con tag, README presente, stato del backup DB dichiarato.

### Fase 1 — Mappa (SOLA LETTURA)
- Produci un documento con: entry point, moduli e responsabilità, flusso dati,
  servizi esterni, codice morto, duplicazioni.
- Verifica le ipotesi del brief sul codice reale (es. percorsi critici
  identificabili senza eseguire l'app; logging/test aggiungibili senza cambiare
  comportamento; moduli morti/duplicazioni).
- Deliverable: file 01-map.md nella cartella docs/vibe-rescue del progetto target (commit docs-only).
- Gate: mappa consegnata, `git diff` sul codice vuoto, ogni ipotesi verificata o
  scartata con motivo.
- ZERO modifiche al codice in questa fase.

### Fase 2 — Osservabilità
- Piano: global error handler + log strutturati (timestamp, utente, stack trace)
  su ogni eccezione non gestita e su ogni chiamata ai servizi esterni.
- **Checkpoint: presenta il piano e attendi l'OK prima di scrivere codice.**
- Deliverable: file 02-observability-plan.md nella cartella docs/vibe-rescue del progetto target + codice.
- Gate: ogni eccezione produce un log con stack trace completo, dimostrato da un test.

### Fase 3 — Rete di sicurezza
- Smoke test sui 3–5 flussi critici emersi in Fase 1.
- Test di caratterizzazione sul modulo più sospetto: descrivono il comportamento
  **ATTUALE**, non quello desiderato.
- Deliverable: file 03-test-plan.md nella cartella docs/vibe-rescue del progetto target + test.
- Gate: smoke test eseguibile con un solo comando e verde.

### Fase 4 — Bonifica prioritizzata
- P0 bug reali (prima la causa, poi il fix) → P1 sicurezza (segreti, auth,
  validazione input) → P2 refactoring, un modulo per volta.
- Fatti e ipotesi sempre separati.
- Deliverable: file 04-remediation-backlog.md nella cartella docs/vibe-rescue del progetto target + fix.
- Gate: ogni bug chiuso ha causa, fix e test che lo copre; nessun test rotto.
- Checkpoint all'inizio di ogni gruppo P0/P1/P2.

### Fase 5 — Guardrail
- Linting, tipi, pre-commit hook; report finale con priorità residue.
- Deliverable: file 05-guardrails.md e 99-final-report.md nella cartella docs/vibe-rescue del progetto target.
- Gate: lint e type check configurati e verdi, hook attivo, report finale scritto.

## Vincoli (validi a ogni fase)

- VIETATO riscrivere o riorganizzare il progetto in blocco: solo modifiche incrementali.
- VIETATO toccare schema del database, API pubbliche e formato dei dati salvati
  senza approvazione esplicita.
- VIETATO aggiungere dipendenze senza elencarle e motivarle.
- Una modifica = un commit = una verifica (test verdi prima di procedere).
- Prima di ogni fase spiega cosa farai e perché; edita solo dopo l'OK.
- Se un dato critico manca, **chiedi**: non stimarlo.
- Nessun file modificato fuori dall'ambito dichiarato della fase.

## Criteri di accettazione globali

- Fase 1: mappa consegnata e `git diff` vuoto.
- Fase 2: ogni eccezione produce log con stack trace completo.
- Fase 3: smoke test eseguibile con un solo comando e verde.
- Fase 4: ogni bug chiuso ha causa, fix e test che lo copre; nessun test rotto.
- Ogni fase: nessun file modificato fuori dall'ambito dichiarato.

## Budget ed escalation

- Max 3 cicli di review per fase; max 2 tentativi di fix per singolo gap.
- Budget esaurito senza `APPROVED`: fermati, consegna lo stato migliore raggiunto
  e l'elenco esplicito dei gap residui. Mai dichiarare una fase completa "per forza".
- Escalation immediata se: serve toccare DB/API/formato dati, manca un backup o un
  dato critico, le ipotesi si azzerano, o la pipeline di verifica non è affidabile.
