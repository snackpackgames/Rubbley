<!-- Ported from snackpackgames/fiber documentation/agents/human-fix.md @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# Human fixes and agent provenance

These markers record what people fix in agent-produced work and which routine and prompt version produced it. The weekly factory metrics report reads them and scores agent output quality. When a kind of fix keeps recurring, it becomes a prompt, skill or lint change, and later reports show whether that change helped. The decisions are in [Human-fix and agent-provenance tracking for Rubbley](https://github.com/snackpackgames/Rubbley/issues/186), and the port is planned in [`2026-12-08-afk-pipeline-port-plan.md`](../plans/2026-12-08-afk-pipeline-port-plan.md).

The routine prompts write these markers from the start. The tools that read and post them arrive in later phases of that plan: `scripts/human_fix.py` and the `/log-fix` skill in phase 9, and the factory metrics report in phase 10. Until then, the markers are written by hand in exactly the forms below.

Once it lands, `scripts/human_fix.py` defines the allowed values and reads and writes all three markers. All three are versioned: a change of meaning bumps `v1`, and the report keeps reading old versions.

## `human-fix v1`: one comment per fix

Posted by the `/log-fix` skill on the agent PR whose work was corrected:

```
<!-- human-fix v1 kind=test-smell severity=nit -->
**Human fix** (`test-smell`, `nit`): the test asserted an exact orbit radius where ADR 0018 asks for a band.
```

- **Fixes after merge:** for a fix made in a follow-up PR, the comment goes on the **original** agent PR, with `via=#<follow-up>`.
- **Fix commit:** `sha=<commit>` optionally names it.
- **One fix per comment:** two unrelated fixes in one push are two comments.

**When to log:** the agent offers `/log-fix` after a session pushes a fix to an `agent-authored` PR, opens a follow-up that fixes merged agent work, or applies the change requests from a playtest (see [Playtests](#playtests)). Phase 9 puts that offer in the AFK pipeline section of `AGENTS.md`. People can run it any time.

### Kinds

| Kind | Meaning |
|---|---|
| `spec-miss` | Didn't do what the issue or plan asked, or did something it didn't ask. Ignoring the GDD section an issue cites is a `spec-miss` |
| `logic-bug` | Wrong behaviour in the code |
| `feel-miss` | Plays wrong against the prototype or the GDD section it cites (tuning, timing, responsiveness, camera), even though its tests pass. A fix a test could have caught is a `logic-bug` or a `test-smell` instead |
| `test-smell` | Tests that are missing, weak, cargo-culted or testing the wrong thing |
| `standards` | Breaks a documented convention (naming, structure, `AGENTS.md`, `CONTRIBUTING.md`, [`gdscript-style.md`](gdscript-style.md)) that lint didn't catch |
| `docs-drift` | GDD snapshot, ADRs, plans or comments left out of date |
| `rebase-drift` | Rework caused by `main` moving while the PR waited. It measures the queue, not the agent, so first-pass yield ignores it |

`needs-human-validation` marks the *risk* of a feel change before a playtest; `feel-miss` records an actual *correction* after one.

### Severities

| Severity | Weight | Meaning |
|---|---|---|
| `nit` | 1 | Fine to merge as it was; the fix improves clarity or hygiene |
| `would-ship-bug` | 3 | A real defect that would have reached `main` |
| `blocked-merge` | 5 | The PR couldn't merge, or would have broken the build or other work, without it |

The weights match fiber's, so the two repos' numbers compare.

### Playtests

A playtest of a `needs-human-validation` PR that asks for changes is a human fix. Log one `/log-fix` per distinct request:

- **Kind:** `feel-miss`, unless the playtest found something else (a crash is a `logic-bug`).
- **Severity** measures the defect, not the gate that caught it: `would-ship-bug` by default (feel you wouldn't ship), `nit` for polish, and never `blocked-merge` for feel alone.

The session that applies the change offers `/log-fix`. The fix-up routine skips `needs-human-validation` PRs, so that session is always interactive. When the maintainer edits in the editor instead, they run `/log-fix` by hand. A playtest that passes needs no marker; the PR counts toward first-pass yield.

## `agent-provenance v1`: who produced the PR

The last line of an agent-authored PR body, and the PR also gets the `agent-authored` label:

```
<!-- agent-provenance v1 routine=pickup prompt_sha=d9b316d6 -->
```

- **Why it's needed:** routines run as a person's account, so the PR author can't tell agent work from human work.
- **`routine`:** one of `pickup`, `fixup`, `wayfinding`, `pr-triage`, `interactive`.
- **`prompt_sha`:** the `main` commit the run read its prompt from. Interactive sessions use the `main` commit their branch was cut from.

## `regression-source v1`: where an escaped defect came from

When an issue is labelled `regression`, its body names the PR whose merge caused it:

```
<!-- regression-source v1 pr=#154 -->
Introduced by #154
```

When that PR is agent-authored, the report counts the regression as an escaped defect.
