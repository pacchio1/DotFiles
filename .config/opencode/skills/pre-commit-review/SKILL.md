---
name: pre-commit-review
description: Use before EVERY git add and EVERY git commit, without exception. Collect the diff, run the read-only `review` subagent on it, and only then proceed with staging/committing. Trigger keywords: commit, git commit, committare, committa, add, git add, stage, staging, review pre-commit, prima del commit, gate review.
---

# Pre-commit review obbligatoria

**Regola: nessun `git add` e nessun `git commit` senza aver prima eseguito questa skill e ottenuto un verdetto pulito dal subagent `review`.**

Il commit è l'ultimo passo, non il primo. La skill scatta **sia su `git add`** (review dei file appena staged) **sia su `git commit`** (review del diff completo). Se l'utente chiede di aggiungere o committare e la review non è ancora stata fatta, esegui questa procedura prima di toccare `git add` / `git commit`.

## Procedura

1. **Raccogli il diff** che sta per essere committato:
   - `git status --short`
   - `git diff --stat HEAD`
   - `git diff --cached` (solo staged → da usare quando il trigger è `git add`)
   - `git diff HEAD` (copre sia le modifiche staged sia quelle unstaged sui file tracciati → da usare quando il trigger è `git commit`)
   - Per i file **untracked**, elencali (`git ls-files --others --exclude-standard`) e passane il contenuto alla review: `git diff HEAD` non li include.
   - Se il diff è vuoto, fermati e segnala che non c'è nulla da revieware.

2. **Lancia il subagent `review`** (quello standard, slot `review` → `console-openrouter/deepseek/deepseek-v4.1-flash-1214`), passandogli il diff raccolto. Chiedi un verdetto con i problemi in ordine di gravità (crash/sicurezza, regressioni, correttezza, test mancanti) e `file:riga`. Il subagent è read-only: non modifica file, propone correzioni nel testo.

3. **Gate prima del commit**:
   - **Problemi gravi** (crash, sicurezza, regressioni, correttezza): correggi e **ricomincia dal punto 1**. Non committare finché la review non è pulita.
   - **Solo note minori**: decidi se correggere; in caso di correzione, ricomincia dal punto 1.
   - **Nessun problema**: la review è passata.

4. **Riferisci all'utente** il verdetto della review prima di eseguire il commit.

5. **Solo ora** esegui il `git commit` richiesto.

## Note

- In questo ciclo usa `review`, non `review-final`: quest'ultimo è più lento e resta su richiesta esplicita.
- La review viene fatta sul diff *effettivo* del commit, non sull'intero repository.
- Questa è una guardrail a livello di istruzione: l'agente la segue, ma **non è un confine deterministico**. Per un obbligo hardware serve un hook/plugin pre-commit lato OpenCode o un hook `git` vero e proprio.
