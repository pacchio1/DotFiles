---
name: agentic-coding-dogma
description: "Use for every non-trivial coding task. Centralizes context in config files and skills, turns vague requests into a written spec (/goal or a classic agentic prompt) before writing code, avoids micro-management, and sets up an automated verification pipeline (lint + tests + mocked local services) with frozen tests the agent must never weaken. Trigger keywords: goal, spec, specifica, agentico, pipeline, test, lint, mock, verifica, contesto, AGENTS.md."
---

# Agentic Coding Dogma

Quattro dogmi, in ordine. Non salti nessuno: se un passo non è applicabile,
dichiaralo e passa al successivo.

## 1. Contesto centralizzato prima di tutto

Il contesto non vive nel prompt: vive in file di config, skill e documenti del repo.

1. **Raccogli** prima di toccare il codice: file AGENTS.md, README, config opencode (json/jsonc),
   directory .opencode, manifest di progetto (package.json / pyproject.toml / Cargo.toml / pom.xml),
   `git status`, `git log`, spec esistenti, issue o messaggi d'errore testuali.
2. **Centralizza**: ogni fatto che servirà di nuovo va scritto in un posto solo
   (AGENTS.md, una skill, un file di config), non ripetuto in ogni prompt.
   Convenzioni, comandi di build/test, path rilevanti, vincoli permanenti → AGENTS.md.
3. **Non sai qualcosa?** Prima cerca (sub agent `explore` per mappare il codice,
   `general` per indagini multi-passo), poi **CHIEDI** all'utente.
   Non inventare mai un dato critico (stack trace, accessi, log, credenziali, versioni).
4. **Elenca gli unknown** esplicitamente nella spec: fatti noti, fatti negativi
   (già esclusi), ipotesi da verificare.

Regola: una domanda all'utente costa un minuto; un'ipotesi sbagliata costa un ciclo intero.

## 2. Da richiesta vaga a spec scritta: /goal o prompt agentico

Prima di generare codice, trasforma la richiesta in una spec scritta e verificabile.
Se hai dubbi su qualsiasi fase, chiedi o esplora: non indovinare.

- Se il task ha uno **stato finale verificabile** → usa il formato `/goal`.
- Se non è esprimibile come goal (esplorazione, decisione, refactor aperto) →
  ricadi su un **prompt agentico classico**.
- Scrivi la spec su file (default `docs/specs/<slug>.md`, o la convenzione già
  presente nel repo) e mostrala all'utente prima di partire.

Evita la micro-gestione: specifica **outcome, invarianti, quando fermarti e chiedere,
budget** — non una sequenza di comandi passo-passo.

### Blueprint `/goal`

```text
/goal [[UNA frase di outcome: stato finale verificabile, non un'attività.
Verbo d'azione + oggetto + criterio di successo. Se replica runtime è
impossibile o inutile, dichiararlo qui.]]

DONE WHEN (l'agente cicla finché TUTTE le voci non sono vere;
ogni voce è booleana e verificabile, sì/no):
□ [[condizione 1: es. "tutti i test passano al 100%"]]
□ [[condizione 2: es. "nessun file fuori scope modificato"]]
□ [[condizione 3: es. "ogni ipotesi scartata è riportata con il motivo"]]
□ [[consegna prodotta: file, formato, percorso]]

INVARIANTS (validi a OGNI iterazione; violazione = revert immediato):
- [[zone vietate: file / API / schema dati da non toccare]]
- [[una modifica = un commit = una verifica verde]]
- [[regole permanenti: es. "l'utente finale vede sempre un messaggio chiaro, mai uno stack trace"]]
- [[nessuna nuova dipendenza senza elencarla e motivarla]]

ESCALATE WHEN (fermati e chiedi; NON proseguire da solo):
- [[il lavoro richiede di toccare ciò che è negli INVARIANTS]]
- [[le ipotesi si azzerano o il codice/i dati contraddicono i fatti dichiarati]]
- [[manca un dato critico (stack trace, accessi, log, credenziali): chiedi, non stimare]]

CONTEXT (fatti, non ipotesi):
- Ambiente/stack: [[versioni, OS, sistemi coinvolti]]
- File/moduli rilevanti: [[percorso → ruolo]]
- Errori/log osservati: [[incollati testuali, tra virgolette — mai parafrasati]]
- Fatti negativi: [[cosa è già stato escluso]]
- Ipotesi di lavoro (da VERIFICARE, non dare per scontate):
  1. [[ipotesi + perché la sospetti]]
  2. [[…]]

OUTPUT (la forma del risultato, oltre ai DONE WHEN):
- [[deliverable 1: file, formato, percorso]]
- Risposta finale: [[sintesi + cosa è cambiato + come è stato verificato]]

BUDGET (obbligatorio: è ciò che impedisce il loop infinito):
- Max [[N]] iterazioni / [[X]] ore.
- Se DONE WHEN non è raggiungibile nel budget: fermati, consegna il miglior
  stato raggiunto + elenco esplicito dei gap residui. Non dichiarare DONE
  "per forza".

SU RICHIESTA:
[[cosa puoi fornire se chiesto: log, accessi, screenshot, versioni]]
```

#### Limite di caratteri del `/goal`

OpenCode rifiuta un obiettivo più lungo di **4000 caratteri**: conta tutto il
testo dopo `/goal `. Un goal da 12k caratteri fallisce con
`A goal objective is limited to 4000 characters`.

- **Target: ≤ 3300 caratteri**, per margine.
- Compatta senza perdere verificabilità: outcome ≤ 300 caratteri; DONE WHEN ≤ 6
  voci da ≤ 140 caratteri ciascuna; INVARIANTS ≤ 4; ESCALATE WHEN ≤ 3;
  CONTEXT ≤ 6 bullet serrati; OUTPUT ≤ 3; BUDGET ≤ 3 righe; ON REQUEST ≤ 2 righe.
- Niente prosa, niente ripetizione delle istruzioni del blueprint, niente dump di
  log: cita solo la riga decisiva dell'errore, una per riga, tra virgolette.
- **Se non ci sta** (ordine di taglio): (1) verbosità di CONTEXT e dettagli delle
  ipotesi → nel file di spec; (2) formulazione di DONE WHEN → comprimi, non
  cancellare una condizione; (3) ON REQUEST → droppa. Mai tagliare o troncare
  DONE WHEN, INVARIANTS, ESCALATE WHEN, BUDGET.
  - I dettagli finiscono in `docs/specs/<slug>.md` e nel `/goal` resta un solo
    riferimento: `Spec completa: docs/specs/<slug>.md — leggila prima di iniziare.`
  - Se il file non è gradito, consegna il contesto esteso come **messaggio di
    follow-up** da incollare subito dopo l'avvio del goal.
- Verifica la lunghezza prima di consegnare: se non entra neppure compresso senza
  perdere verificabilità, dichiaralo e usa il template one-shot.

### Blueprint agentico classico (one-shot)

```text
## Obiettivo
[[1–3 frasi: stato finale da raggiungere. Verbo d'azione + oggetto + criterio di successo.]]

## Contesto e fatti
- Ambiente/stack: [[versioni, OS, sistemi coinvolti]]
- File/moduli rilevanti: [[percorso → ruolo]]
- Errori/log osservati: [[testuali, tra virgolette]]
- Fatti negativi: [[cosa è già stato escluso]]

## Ipotesi da verificare (non dare per scontate)
1. [[ipotesi + perché la sospetti]]
2. [[…]]

## Task (in ordine)
1. [[verbo d'azione + oggetto + risultato atteso del passo]]
2. [[…]]
3. **Checkpoint**: [[dove vuoi essere informato o approvare prima di continuare]]

## Vincoli
- [[zone vietate: file / API / schema da non toccare]]
- [[risorse non utilizzabili: no nuove dipendenze, budget, scope]]
- [[convenzioni da rispettare]]

## Risorse e strumenti
- [[percorsi rilevanti, comandi (test / build / run), documentazione, link]]

## Output atteso
- [[deliverable 1: file, formato, percorso]]
- [[deliverable 2: …]]
- Risposta finale: [[cosa deve contenere (sintesi, modifiche, verifiche eseguite)]]

## Criteri di accettazione
- [[affermazione booleana verificabile]]
- [[…]]

## Su richiesta
[[cosa puoi fornire se chiesto: log, accessi, screenshot — e istruzione:
"se un dato critico manca, chiedi: non stimarlo"]]
```

## 3. Specifica prima del codice

- Nessuna riga di codice prima che esista la spec (goal o prompt agentico).
- Ogni unknown è risolto (esplorando o chiedendo) oppure dichiarato come assunzione
  da verificare. Le assunzioni non sono fatti.
- Se durante il lavoro un fatto contraddice la spec: **aggiorna la spec** (e chiedi
  se cambia lo scope), riporta l'ipotesi scartata con il motivo.
- Una modifica = un commit = una verifica verde.

## 4. Pipeline di verifica automatizzata

L'agente deve poter rivelare e correggere i propri errori da solo, in locale.

1. **Un solo entrypoint**: script di verifica (es. scripts/verify.sh oppure `make verify`, o lo standard del
   repo) che esegue, nell'ordine: lint/formatter check → typecheck → test unitari →
   test di integrazione con servizi mockati.
2. **Mock locali, niente rete esterna**: fixture deterministiche, DB in-memory o
   container locali, niente servizi condivisi o credenziali reali nei test.
3. **Test solidi e congelati**: una volta verdi e committati, i test non si toccano.
   - Vietato: modificarli, cancellarli, disabilitarli, allentare le asserzioni,
     aggiungere `skip`/`xfail`, o cambiare la config per escluderli.
   - Registra l'impronta dei test congelati (es. `sha256sum test/**/* > tests.sha256`)
     e falla verificare dalla pipeline:
     ```bash
     # check-test-integrity.sh
     set -euo pipefail
     sha256sum -c tests.sha256
     ```
   - Se un test è sbagliato: **ESCALATE**, non lo aggiusti da solo.
4. Se la pipeline non esiste, il primo deliverable è proprio la pipeline (con almeno
   un test che fallisce per il bug/manca-feature e poi passa).
5. Se la pipeline non può essere resa affidabile in locale: dichiaralo nella spec
   come gap, con il motivo, invece di fingere una verifica.

## Checklist finale

- [ ] Contesto raccolto e centralizzato; unknown dichiarati.
- [ ] Spec scritta su file (goal o prompt agentico) e condivisa.
- [ ] `/goal` entro 4000 caratteri (target ≤ 3300): contato prima di consegnarlo.
- [ ] Pipeline `verify` eseguita: verde, con test integri.
- [ ] Nessun file fuori scope modificato.
- [ ] Ipotesi scartate riportate con il motivo.
