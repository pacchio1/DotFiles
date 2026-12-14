# Global knowledge base

Cross-project knowledge for harness evolution. This is where a lesson learned
once is kept so it does not have to be rediscovered in every repository.

## Rules

- One lesson per file: `knowledge/<id>.md`.
- Every lesson needs evidence: a run id, a report path, a command output, or a
  documented manual observation. No unsupported opinions.
- Declare the scope explicitly:
  - `model-independent`: about mechanics, tools, verification, decomposition.
  - `model-specific`: tied to a provider/model/variant and must be re-evaluated
    before reuse.
  - `project-specific`: belongs in that project's lab instead.
- Never store secrets, tokens, credentials, machine-specific paths, or `.env`
  contents. Knowledge must stay transferable across machines.
- A lesson can be superseded: keep the old file, mark `superseded_by`.

## Index

| id | claim | scope | evidence | status |
| --- | --- | --- | --- | --- |
| _(empty)_ | | | | |
