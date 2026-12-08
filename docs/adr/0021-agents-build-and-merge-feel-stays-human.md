# Agents build and merge Rubbley; design intent and feel stay with the human

Rubbley has one maintainer, and agents do most of the building. If every agent PR waited for a human merge, the maintainer would become the bottleneck. So agent PRs that pass triage as low-risk merge themselves onto `main` through the `snackpack-merge` App, with no shadow period, and each merge deploys the public Playtest Build (ADR 0020). Two things are never delegated: the GDD, which agents never author, and gameplay feel. Any PR that touches feel is high-risk, has no refactor exception, and carries `needs-human-validation` until the maintainer playtests it and removes the label. Everything (maps, tickets, research, plans) lives in this one repo.

"Feel" means anything that changes how the game feels or reads in play. The current list of feel paths is triage's rule HF, decided in [PR triage rules for Rubbley](https://github.com/snackpackgames/Rubbley/issues/178) and kept in `scripts/pr_triage_rules.py`, so a new feel path needs no amendment here.

Agents never *author* the GDD. A mechanical re-export of `docs/gdd/rubbley-gdd.md` from the Google Doc, with the command in its header, is not authoring and is allowed.

## Consequences

- **Off switch:** the `AGENT_MERGE_ENABLED` repo variable. Unset or not `true`, agent-merge only reports what it would merge.
- **`main`'s rulesets:** `main: required check` requires `check`, and only the merge App bypasses it, so agent-merge can push the exact commit it tested. `main: history` blocks deletion and force-push, and nothing bypasses it. A leaked merge key could push untested code but couldn't rewrite history.
- **Every agent merge deploys** the public Playtest Build. A red `main` deploys nothing until the next green merge.
- **Research** is merged into `docs/research/` as dated evidence, not kept in an ideas repo. The GDD, ADRs and plans win when they disagree with it.
- **The fix-up routine** may edit feel paths, but must then add `needs-human-validation`. It never removes that label, and it skips PRs that carry it.
- **Agents never edit `docs/gdd/`.** A routine that finds the GDD needs changing asks for it in a comment.

## Considered Options

- **A human merges every agent PR:** rejected. The maintainer becomes the bottleneck.
- **Fiber's separate ideas repo:** rejected. With one maintainer there's no need to keep ideation apart from current work.
- **Feel changes auto-merge, guarded by banded tests:** rejected. The bands (ADR 0018) catch breakage, not feel.
