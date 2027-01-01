# AFK Pipeline Port Implementation Plan

> **For agentic workers:** Implement this plan task by task, committing after each task. Steps use checkbox (`- [ ]`) syntax for tracking. The usual executor is the pickup routine described in `docs/agents/afk-pipeline.md`. Each **Phase** below is one GitHub issue and one PR. Do only the phase your issue names.

**Goal:** Fiber's AFK pipeline runs in Rubbley. Issue pickup, daily wayfinding, PR triage with agent-merge, PR fix-up and factory metrics all run, `@claude` answers on issues and PRs, and agent work is tracked for human fixes.

**Architecture:** a hand port of fiber's files at a pinned commit, adapted to Rubbley. Rubbley has one repo, `docs/` instead of `documentation/`, gdUnit4 instead of GUT, milestones and no project board, and a GDD-plus-feel gate instead of fiber's multiplayer gate. Every ported file opens with a provenance header. Syncing the two repos is out of scope (see [Agent pipeline template: one setup for fiber and Rubbley, kept in sync](https://github.com/snackpackgames/agent-factory/issues/1)).

**Tech Stack:** GitHub Actions, Python 3.12 (`unittest`), bash, Claude Code cloud routines, Godot 4.7 / gdUnit4 through `scripts/`.

**Spec:** the map [Agent workflow: fiber's AFK pipeline, ported to Rubbley](https://github.com/snackpackgames/Rubbley/issues/140) and its closed tickets. Each phase links the ones it implements. Also [ADR 0021](../adr/0021-agents-build-and-merge-feel-stays-human.md), `docs/agents/afk-pipeline.md` and `docs/agents/issue-tracker.md`.

This is not a gameplay plan: it touches no feel path and implements nothing under the GDD's GAMEPLAY heading, so it has no Feel section.

## Global Constraints

- **Source pin.** Port from fiber commit `eebaca52` ([Human-fix and agent-provenance tracking for Rubbley](https://github.com/snackpackgames/Rubbley/issues/186)). Before porting a file, run `git log eebaca52..origin/main -- <fiber path>` in a fiber checkout (`gh repo clone snackpackgames/fiber`, or read with `gh api repos/snackpackgames/fiber/contents/<path>?ref=<sha>`). If anything changed, port from the newer commit and say so in the PR body.
- **Provenance header.** Every ported file opens with one line naming the fiber file and commit, in the form already used by `docs/agents/afk-pipeline.md`: `<!-- Ported from snackpackgames/fiber <path> @ <sha>. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->` in Markdown, or the same text as a `#` comment in Python, YAML and bash.
- **Identities** (provisioned in [Provision the AFK pipeline in Rubbley](https://github.com/snackpackgames/Rubbley/issues/189)):
  - Triage: App `snackpack-triage`, App ID 5776200, bot `snackpack-triage[bot]`, user id 357134216.
  - Merge: App `snackpack-merge`, App ID 5776197, bot `snackpack-merge[bot]`, user id 357134133, git email `357134133+snackpack-merge[bot]@users.noreply.github.com`.
  - Secrets: `TRIAGE_APP_ID`, `TRIAGE_APP_PRIVATE_KEY`, `AGENT_MERGE_APP_ID`, `AGENT_MERGE_APP_PRIVATE_KEY`, `CLAUDE_CODE_OAUTH_TOKEN`.
  - Variables: `AGENT_MERGE_ENABLED`, `AGENT_MERGE_MAX`, `TRIAGE_ACTOR`, `ACTIONS_MINUTE_BUDGET`.
  - Rulesets: `main: required check` (25293060) and `main: history` (29021363).

  Never write fiber's old `snackpack-fiber-*` names.
- **Fiber → Rubbley substitutions** that apply to every file:
  - `snackpackgames/fiber` → `snackpackgames/Rubbley`.
  - `documentation/agents/` → `docs/agents/`, `documentation/plans/` → `docs/plans/`, `documentation/adr/` → `docs/adr/`.
  - GUT → gdUnit4: tests are `*_test.gd` under `test/unit/` or `test/input/`, skips are `do_skip`/`skip_reason`, and assertions are `assert_*`.
  - `scripts/ensure-godot.sh` → `source scripts/env.sh --install`.
  - `CONTEXT.md` → `GLOSSARY.md`.
  - The project board → milestones only.
  - `fiber-ideas` and ADR 0012 → this repo and `docs/research/`.
  - The multiplayer gate (`network_system.md`, ADR 0011, `NetUtils`) → the gameplay gate in `afk-pipeline.md` → *Gameplay plans*.
  - `scheduled` / "the scheduled routine" → `pickup` / "the pickup routine".
- **Tests a routine can run.** Cloud sessions run `scripts/check.sh` and `scripts/test.sh unit`. The input suite runs only on CI ([Can the cloud routines build and test Rubbley?](https://github.com/snackpackgames/Rubbley/issues/177)). Python tests run with `python -m unittest discover -s scripts/tests`.
- **Pointers.** Ported prose names `AGENTS.md` for conventions and `CLAUDE.md` only for plugin and harness setup, once Phase 2 has created `AGENTS.md` ([AGENTS.md split for Rubbley, ready for Antigravity](https://github.com/snackpackgames/Rubbley/issues/187)). Phase 1 still says `CLAUDE.md`, and Phase 2 rewrites it.
- **Research.** No prompt, skill or `AGENTS.md` line tells an agent to browse `docs/research/` ([Where research findings live in Rubbley](https://github.com/snackpackgames/Rubbley/issues/182)).
- **Review.** Every phase's PR is high-risk (`.github/`, `scripts/`, `docs/agents/`, `.claude/`) and the maintainer merges it ([How the AFK pipeline bootstraps itself in Rubbley](https://github.com/snackpackgames/Rubbley/issues/188)).

## File Structure

| File | Phase | Fiber source |
|---|---|---|
| `scripts/check.sh` (skipped-tests gate) | 1 | none |
| `scripts/unblock_rank.py`, `scripts/tests/test_unblock_rank.py` | 1 | same paths |
| `docs/agents/human-fix.md` | 1 | `documentation/agents/human-fix.md` |
| `docs/agents/cloud-routines.md` | 1 | `documentation/agents/cloud-routines.md` |
| `docs/agents/pickup-routine-prompt.md` | 1 | `documentation/agents/scheduled-routine-prompt.md` |
| `AGENTS.md`, `CLAUDE.md`, `scripts/sync-skills.sh`, `.agents/skills/`, `.gitattributes`, `docs/adr/0014-*.md` | 2 | none |
| `.github/actions/gate/action.yml`, `.github/workflows/ci.yml` | 3 | `.github/actions/godot-tests/action.yml` |
| `scripts/pr_triage_rules.py`, `scripts/tests/test_pr_triage_rules.py` | 4 | same paths |
| `.github/workflows/pr-triage.yml`, `docs/agents/pr-triage-routine-prompt.md` | 5 | same names |
| `.github/workflows/agent-merge.yml`, `scripts/agent-merge.sh` | 6 | same paths |
| `docs/agents/fixup-routine-prompt.md` | 7 | same name |
| `docs/agents/wayfinding-routine-prompt.md`, `.claude/skills/wayfinder-chart/SKILL.md`, `docs/agents/issue-tracker.md` | 8 | same names |
| `scripts/human_fix.py`, `scripts/tests/test_human_fix.py`, `.claude/skills/log-fix/SKILL.md`, `docs/agents/triage-labels.md` | 9 | same paths |
| `scripts/factory_metrics.py`, `scripts/tests/test_factory_metrics.py`, `.github/workflows/factory-metrics.yml`, `docs/agents/factory-metrics.md` | 10 | same names |
| `.github/workflows/claude.yml` | 11 | same path |

---

## Phase 1: Issue pickup comes online

**Blocked by:** nothing. The maintainer runs this phase with `/implement` in a local session. Every other phase is blocked by it.

**Implements:** [How the AFK pipeline bootstraps itself in Rubbley](https://github.com/snackpackgames/Rubbley/issues/188), [Can the cloud routines build and test Rubbley?](https://github.com/snackpackgames/Rubbley/issues/177), [Human-fix and agent-provenance tracking for Rubbley](https://github.com/snackpackgames/Rubbley/issues/186), [Routine schedules, models and budget across fiber and Rubbley](https://github.com/snackpackgames/Rubbley/issues/180).

### Task 1.1: `check.sh` works without GraphQL

- [ ] In the skipped-tests gate, replace `gh issue view "$issue" --json state --jq .state` with `gh api "repos/snackpackgames/Rubbley/issues/$issue" --jq .state`. REST returns `open`/`closed` in lowercase, so update the comparison that follows.
- [ ] Verify it by quarantining a test locally with a `skip_reason` naming a real open issue and a real closed issue: the gate passes for the open one and fails for the closed one. Revert the quarantine.

### Task 1.2: `unblock_rank.py`

- [ ] Port `scripts/unblock_rank.py` and `scripts/tests/test_unblock_rank.py`, with `REPO` defaulting to `snackpackgames/Rubbley`.
- [ ] In `ci.yml`'s `check` job, add `actions/setup-python` (3.12) and `python -m unittest discover -s scripts/tests` before `Quality gates`. Phase 3 moves these steps into the gate action.

### Task 1.3: `docs/agents/human-fix.md`

- [ ] Port it. It defines the `human-fix v1`, `agent-provenance v1` and `regression-source v1` markers that the routine prompts write.
- [ ] Rename the routine values to `pickup`, `fixup`, `wayfinding`, `pr-triage` and `interactive`.
- [ ] Replace the kind `multiplayer-gap` with `feel-miss`, using #186's definition: the change plays wrong against the prototype or the GDD section it cites, even though its tests pass.
- [ ] Record that a playtest of a `needs-human-validation` PR that asks for changes is a human fix: one `/log-fix` per distinct request, kind `feel-miss` unless something else was found, severity `would-ship-bug` by default, `nit` for polish, and never `blocked-merge` for feel alone.
- [ ] Keep the severity weights `nit` 1, `would-ship-bug` 3, `blocked-merge` 5.
- [ ] Note that `/log-fix` and `scripts/human_fix.py` arrive in Phase 9.

### Task 1.4: `docs/agents/cloud-routines.md`

- [ ] Port it. The bootstrap reads "You are a scheduled routine for the Rubbley project (snackpackgames/Rubbley)" and `git show origin/main:docs/agents/<prompt-file>`, word for word as configured in the three scheduled tasks.
- [ ] The routines table:

  | Routine | Runs | Where | Prompt file |
  |---|---|---|---|
  | Rubbley: Daily Issue Pickup | 04:12 Eastern | `/schedule` | `pickup-routine-prompt.md` |
  | Rubbley: Daily Wayfinding | 05:08 Eastern | `/schedule` | `wayfinding-routine-prompt.md` |
  | Rubbley: PR Fix-up | 06:42 Eastern | `/schedule` | `fixup-routine-prompt.md` |
  | `pr-triage` | 10:30 and 19:30 UTC | Actions | `pr-triage-routine-prompt.md` |
  | `factory-metrics` | Mondays 07:53 Eastern | Actions | none |

- [ ] Drop the `fiber-ideas` `add_repo` note.
- [ ] Add a line: the wayfinding routine carries the Google-Docs connector, whose reach is unverified (see the map's fog), and the others carry none.
- [ ] Add a line on budget: each run takes one issue (pickup), at most two PRs (fix-up) or one ticket (wayfinding); when the shared Claude subscription is tight, fiber comes first and the maintainer pauses Rubbley's routines by hand.

### Task 1.5: `docs/agents/pickup-routine-prompt.md`

- [ ] Port `scheduled-routine-prompt.md` with the inventory's adaptations ([findings](../research/fiber-agent-setup-inventory.md), row `scheduled-routine-prompt.md`):
  - `snackpackgames/Rubbley` in every `gh api` call. Drop the "80+ issues" sizing note.
  - Drop the step 4 `fiber-ideas` pointer.
  - Step 4's gate becomes the gameplay gate from `afk-pipeline.md`.
  - Step 6: `source scripts/env.sh --install`, then `scripts/import.sh`.
  - Step 7: gdUnit4 `*_test.gd`, `scripts/test.sh unit` and `scripts/check.sh`. The input suite is proven on CI.
  - Step 8: milestone only, no board.
  - Branch naming per `CONTRIBUTING.md` → *Branches*, a topic-prefixed branch.
- [ ] Provenance: the `agent-provenance v1` marker with `routine=pickup`, and the `agent-authored` label on its PRs.
- [ ] Ordering uses `scripts/unblock_rank.py`. If it fails, the oldest issue goes first.
- [ ] Use REST (`gh api`) for every GitHub call, per `issue-tracker.md` → *Cloud sessions*.

### Task 1.6: Verify

- [ ] `bash scripts/check.sh`, `python -m unittest discover -s scripts/tests`, `bash scripts/test.sh unit`.
- [ ] `grep -rn 'snackpack-fiber-\|documentation/\|fiber-ideas\|GUT\b' docs/agents/ scripts/` returns nothing new. Uses inside provenance headers are fine.

---

## Phase 2: `AGENTS.md` and the skills mirror

**Blocked by:** Phase 1.

**Implements:** [AGENTS.md split for Rubbley, ready for Antigravity](https://github.com/snackpackgames/Rubbley/issues/187), and the ranking line from [Where research findings live in Rubbley](https://github.com/snackpackgames/Rubbley/issues/182).

### Task 2.1: Split

- [ ] Create `AGENTS.md` with every section of `CLAUDE.md` except plugin and harness setup:
  - Project Overview, Godot tooling, Game design, Planning workflow, Pull requests, and Agent skills (issue tracker, triage labels, domain docs)
  - the skills section (`skills-lock.json`, `npx skills`)
  - a new *AFK implementation pipeline* section
- [ ] Reword "Claude" to "agent" where it means any agent.
- [ ] `CLAUDE.md` becomes `@AGENTS.md` plus the Claude Code setup only: the two plugins, the `/plugin` install lines and `.claude/settings.json`.
- [ ] Add a one-line override to `AGENTS.md`: skills that edit `CLAUDE.md`'s `## Agent skills` section (such as `setup-matt-pocock-skills`) edit it in `AGENTS.md` instead.
- [ ] The *AFK implementation pipeline* section covers:
  - the flow: maps → `/wayfinder-handoff` → plans in `docs/plans/` → `ready-for-agent` issues → pickup → triage → agent-merge
  - that routines read their prompts from `docs/agents/` on `main` (`cloud-routines.md`)
  - one line: `docs/research/` holds dated evidence, and the GDD, ADRs and plans win whenever they disagree with it

  It doesn't tell agents to read the folder. Phase 9 adds the `/log-fix` offer here.
- [ ] Add an "Amended on <merge date>" note to ADR 0014: the GDScript style link now lives in `AGENTS.md`, which `CLAUDE.md` imports.

### Task 2.2: Mirror skills

- [ ] `scripts/sync-skills.sh` makes `.agents/skills/` an exact mirror of `.claude/skills/`, deleting what the source lacks. `.claude/skills/` stays the only source, and `npx skills update -p` still targets it.
- [ ] `scripts/check.sh` gains a gate that fails on drift. `check.sh --fix` runs the sync.
- [ ] `.gitattributes`: `.agents/skills/** linguist-generated`.
- [ ] Run the sync and commit the mirror.

### Task 2.3: Repoint

- [ ] Every file ported in Phase 1, plus `afk-pipeline.md` and `.claude/skills/wayfinder-handoff/SKILL.md`, names `AGENTS.md` for conventions and `CLAUDE.md` only for plugin and harness setup.
- [ ] `bash scripts/check.sh` passes, and fails after a deliberate edit to one mirrored file.

---

## Phase 3: One gate for CI and agent-merge

**Blocked by:** Phase 1.

**Implements:** [How agent-merge lands commits on Rubbley's main](https://github.com/snackpackgames/Rubbley/issues/181), point 2.

### Task 3.1: Composite action

- [ ] Add `.github/actions/gate/action.yml`, modelled on fiber's `.github/actions/godot-tests/action.yml`. Its steps:
  - read `.godot-version`
  - set up Godot with `chickensoft-games/setup-godot@v2`, templates included
  - set up Python 3.12 and run `python -m unittest discover -s scripts/tests`
  - run `scripts/check.sh` with `GH_TOKEN`
  - run `xvfb-run --auto-servernum scripts/test.sh`
- [ ] It takes a `gh-token` input. It needs no other secrets.
- [ ] `ci.yml`'s `check` job calls it after checkout. The job keeps the name `check`, because the ruleset requires it.
- [ ] The web export, the `web-playtest` upload, the Pages artifact upload (`main` only) and the `deploy` job stay in `ci.yml`, unchanged.
- [ ] The Python steps added in Task 1.2 move into the action.

### Task 3.2: Verify

- [ ] The PR's own CI run passes. Its `check` job's log shows the unit tests, `check.sh`, both suites and the Python tests running.

---

## Phase 4: PR triage rules

**Blocked by:** Phase 1.

**Implements:** [PR triage rules for Rubbley](https://github.com/snackpackgames/Rubbley/issues/178), plus `.agents/skills/` from #187.

### Task 4.1: Port the machinery

- [ ] Port `scripts/pr_triage_rules.py` and its tests unchanged in design: rules first, first match wins, fail closed, `SKIP` for drafts and running CI, verdicts pinned to the head SHA, and the shared `GitHub` client that Phase 10 imports.
- [ ] Set `REPO` and the `CLOSING_LINK` prefix to `snackpackgames/Rubbley`.

### Task 4.2: Rubbley's rule values

Implement #178's table exactly:

> **Changed 2027-01-01:** `GLOSSARY.md` is no longer H1, and H11 no longer requires a closing link on docs-only PRs. The current rules are in [`docs/agents/pr-triage-routine-prompt.md`](../agents/pr-triage-routine-prompt.md#hard-rules).

- [ ] **H1:** anything under `.github/`, `.claude/`, `.agents/`, `scripts/`, `docs/agents/`, `docs/adr/`, `docs/gdd/`, `addons/`, `unity/` or `art/`. Also `CLAUDE.md`, `AGENTS.md`, `CONTRIBUTING.md`, `GLOSSARY.md`, `skills-lock.json`, `export_presets.cfg`, `.godot-version`, `.gdscript-formatter-version`, `.gitignore`, `.gitattributes`, `.env*`, and **any** change to `project.godot`.
- [ ] **H2:** `game/store/`, and `save/` (future).
- [ ] **H3:** autoloads, read from `project.godot`. There is no `signals/` rule.
- [ ] **H4:** an added or modified asset (`.png .jpg .webp .svg .exr .hdr .wav .ogg .mp3 .ttf .otf .glb .gltf .blend .fbx .res`), a `.gdshader` or `*_material.tres`, or a `.tscn` under `game/levels/`, `game/ui/` or `game/main/`.
- [ ] **HF**, new, checked after H4: `*_tuning.tres`, `*_stats.tres`, `test/unit/shipped_values/`, `game/gravity/`, `game/bodies/`, `game/input/`, `game/camera/` or `prototypes/`, or a change to the `[input]` or `[physics]` sections of `project.godot`. No refactor exception.
  - The verdict carries `needs_human_validation=True`, so Phase 5 can add the label.
  - Because H1 catches every `project.godot` change first, HF's `project.godot` clause decides only whether `needs-human-validation` is added. H1 verdicts touching those sections must set it too.
- [ ] **H5:** more than 25 files or more than 500 lines, excluding `*.uid` and `*.import`.
- [ ] **H6:** CI not green. There's no docs-only exception, and it requires a successful `CI` run whose `check` job passed.
- [ ] **E0, H7, H8, H10:** unchanged.
- [ ] **H9:** a `*_test.gd` deleted or renamed out of `test/unit/` or `test/input/`; a test file losing more `assert_` lines than it gains; any added `do_skip` or `skip_reason`; any change under `test/support/`; a modified test diff too large to return.
- [ ] **H11:** fiber's closing-link and `ready-for-agent`/`ready-for-human` checks and its open-decision headings. The PR label that trips it is `needs-human-validation`. `playtest:*` labels are ignored.
- [ ] **H12:** `author_association` not `OWNER`/`MEMBER`/`COLLABORATOR`, or a title or body that addresses the classifier, or a head repo other than `snackpackgames/Rubbley`.

### Task 4.3: Tests

- [ ] One test per rule above, firing on a minimal fixture PR. Add HF tests for each path class and for an `[input]`-only `project.godot` change (H1, with `needs_human_validation`).
- [ ] An H12 test with a fork head from an `OWNER` author.
- [ ] H9 tests for `do_skip` and for `test/support/`.
- [ ] `python -m unittest discover -s scripts/tests` passes.

---

## Phase 5: The triage workflow

**Blocked by:** Phase 2, Phase 3, Phase 4.

**Implements:** [PR triage rules for Rubbley](https://github.com/snackpackgames/Rubbley/issues/178), [Routine schedules, models and budget across fiber and Rubbley](https://github.com/snackpackgames/Rubbley/issues/180).

### Task 5.1: `docs/agents/pr-triage-routine-prompt.md`

- [ ] Port it:
  - Replace the rules table with Phase 4's, and say that the rules live in `scripts/pr_triage_rules.py`.
  - The judgment checks: J1 scope, J2 gdUnit4 tests mirroring the source path, J5 plan fidelity against `docs/plans/`, and the **feel check** in J3's old slot. The feel check escalates a change outside HF that alters how play feels or reads, and adds `needs-human-validation`.
  - J4 is fiber's checks plus "no `PlatformServices` call outside `game/store/`".
  - State that **J3 is dropped on purpose**, so refactors into shared layers (`game/common/`, `game/main/`) merge without review, and it must not be re-added.
- [ ] ROLE AND LIMITS allows writing `needs-human-validation` (add only) besides `merge:*` and the `pr-triage` status.
- [ ] Rewrite the *Identities* section:
  - `snackpack-triage` and `snackpack-merge`, installed on fiber and Rubbley, each repo with its own private key.
  - Remove the "no branch protection" line. Describe the two rulesets and their IDs instead.
  - Remove fiber's Actions-cost notes.

### Task 5.2: `.github/workflows/pr-triage.yml`

- [ ] Port it:
  - cron `30 10,19 * * *`
  - prompt read from `main`'s `docs/agents/pr-triage-routine-prompt.md`
  - `--model claude-sonnet-5-5`
  - the token minted with `actions/create-github-app-token` from `TRIAGE_APP_ID`/`TRIAGE_APP_PRIVATE_KEY`
  - Claude's Bash limited to `gh api`, as in fiber
- [ ] The step that applies labels adds `needs-human-validation` when a verdict carries it.

### Task 5.3: Verify

- [ ] `python -m unittest discover -s scripts/tests` and `bash scripts/check.sh` pass.
- [ ] The PR body gives the maintainer a post-merge check: run `gh workflow run pr-triage.yml` with at least one open PR. Each open non-draft PR then gets a `pr-triage` status, one `merge:*` label and a triage comment from `snackpack-triage[bot]`.

---

## Phase 6: Agent-merge

**Blocked by:** Phase 3, Phase 5.

**Implements:** [How agent-merge lands commits on Rubbley's main](https://github.com/snackpackgames/Rubbley/issues/181).

### Task 6.1: Port

- [ ] Port `scripts/agent-merge.sh`, with `REPO` set to Rubbley and the policy link under `docs/agents/`.
- [ ] Port `.github/workflows/agent-merge.yml`:
  - it triggers on `workflow_run` of `pr-triage`, plus `workflow_dispatch`
  - selection runs no PR code
  - the test job gets no secrets and runs `uses: ./.github/actions/gate`
  - it pushes only the exact tested tip, with a normal push
  - git identity: `snackpack-merge[bot]`, `357134133+snackpack-merge[bot]@users.noreply.github.com`
  - it reads `AGENT_MERGE_ENABLED`, `AGENT_MERGE_MAX` and `TRIAGE_ACTOR`
- [ ] **Drop `[skip ci]`** on the last merge commit. CI runs on `main` after an agent merge and deploys the Playtest Build.
- [ ] Failure classification reads gdUnit4 reports under `reports/<suite>/`, not GUT's `test_results_*.xml`.

### Task 6.2: Verify

- [ ] `bash scripts/check.sh` passes, and `bash -n scripts/agent-merge.sh` is clean.
- [ ] Don't change repo variables. The PR body gives the maintainer a post-merge check. The first `agent-merge` run after a triage run either lists its batch (when nothing is `merge:low-risk`, an empty batch) or merges it. A merge commit is authored by `snackpack-merge[bot]`, `main`'s CI run then passes, and the Playtest Build deploys. `AGENT_MERGE_ENABLED=false` stops it.

---

## Phase 7: PR fix-up routine

**Blocked by:** Phase 2, Phase 5.

**Implements:** [Which triage findings the fix-up routine may fix in Rubbley](https://github.com/snackpackgames/Rubbley/issues/183), and #187 point 4.

### Task 7.1: `docs/agents/fixup-routine-prompt.md`

- [ ] Port it, keeping fiber's limits:
  - it only adds commits, and never force-pushes, rebases or amends
  - at most two pushes per PR and two PRs per run
  - it skips PRs with a commit in the last 24 hours or with `fixup:skip`
  - it leaves marker comments
  - it filters triage comments by `snackpack-triage[bot]`
  - ordering by `scripts/unblock_rank.py`, oldest triage comment first if that fails
- [ ] The fixable set (#183):
  - **H7:** a mechanical conflict resolution, made by merging `main` into the branch.
  - **H10:** `scripts/import.sh`, then commit only the new `.uid`.
  - **H11:** only a missing closing link, when exactly one open `ready-for-agent` issue is named in the title or branch.
  - **J2:** missing unit-suite tests and deliverables, including `GLOSSARY.md` terms and ADRs. A missing input test means giving up.
  - **H6:** only when the formatter or the skills mirror is the sole failing gate (`check.sh --fix`), or the only failure is a proven-flaky test quarantined as below.

  Everything else is not fixable.
- [ ] **`needs-human-validation`:** skip any PR that carries it. The routine may add it and never removes it, and it never touches `merge:*`, the `pr-triage` status or `playtest:*`.
- [ ] **Protected paths:** editing an HF path, `test/unit/shipped_values/`, `test/support/` or `project.godot` requires adding `needs-human-validation`. It never edits `docs/gdd/`. Instead it writes a **GDD update requested** block in its marker comment, with the heading, the reason, and the proposed text or a diff.
- [ ] **Quarantine only (ADR 0018):**
  - The test must be one the PR didn't touch, proven flaky: it fails then passes on the same commit, or it also fails on `main`.
  - File a `flaky-test` issue first, recording the variant, the seed and the run link.
  - Then add `do_skip` with `skip_reason = "quarantined-by: @brebory #<issue>"`.
  - Quarantining a `shipped_values` scenario also adds `needs-human-validation`.
- [ ] **STEP 3 review** looks for:
  - gameplay randomness that doesn't come from an injected `RandomNumberGenerator`
  - a `PlatformServices` call outside `game/store/`
  - an ADR 0016 breach: a `/root/...` path, an upward `get_parent()`/`get_node("..")`, `change_scene_to_file` or a new autoload
  - rule logic in a Node instead of a `RefCounted`
  - a force applied outside `GravitySystem`'s single `apply_central_force` pass

  It fixes a defect only behind a failing test and only when the issue or plan states the intended behaviour. Otherwise the defect goes under "Findings for a human".
- [ ] Provenance marker `routine=fixup`.

---

## Phase 8: Wayfinding routine and `/wayfinder-chart`

**Blocked by:** Phase 2.

**Implements:** [Where research findings live in Rubbley](https://github.com/snackpackgames/Rubbley/issues/182), and the inventory rows for `wayfinding-routine-prompt.md` and `/wayfinder-chart`.

### Task 8.1: `docs/agents/wayfinding-routine-prompt.md`

- [ ] Port it with one repo:
  - Drop the two-repo frontier, `add_repo` and ADR 0012.
  - Keep the loop guard word for word in substance: a `wayfinder:grilling` ticket whose last comment is the routine's own is dropped from the frontier.
  - One ticket per run, and provenance marker `routine=wayfinding`.
- [ ] **Research:** findings go in `docs/research/<slug>.md`, opening "Researched YYYY-MM-DD for [ticket](link)". They're written on a `research/<slug>` branch and merged through a docs-only PR, and the ticket gets one gist-and-link comment. A comment alone is never enough.
- [ ] **Prototypes:** code under `prototypes/<name>/`, tests under `test/unit/prototypes/`, and findings in `prototypes/<name>/README.md`. They go on a `prototype/<name>` branch (the existing `prototype/controller-aim` convention) in a **draft** PR that the routine never marks ready.
- [ ] Godot: `source scripts/env.sh --install`.
- [ ] **GDD:** the routine never edits `docs/gdd/`. It has the Google-Docs connector. If a ticket needs a fresh GDD, it may re-export with the command in the snapshot's header, through the connector or `curl`, and report in its comment whether the connector worked. That answer resolves the `wayfinder:parked` GDD re-export issue linked from the map's *Not yet specified*.

### Task 8.2: `.claude/skills/wayfinder-chart/SKILL.md`

- [ ] Port it:
  - Chart in Rubbley. Step 4's `fiber-ideas` override goes.
  - The parked-fog check covers Rubbley only.
  - Point at `docs/agents/afk-pipeline.md`.
  - Drop ADR 0012 and the research/prototype placement paragraph. Use the rule above instead.
  - Drop the `/wayfinder-scope promote` pointer.
- [ ] Check the vendored `wayfinder` hash in `skills-lock.json` separately. Don't edit the vendored skill.
- [ ] Run `scripts/sync-skills.sh`.

### Task 8.3: `issue-tracker.md`

- [ ] Add a *Research findings* line under *Wayfinding operations*, stating the rule from Task 8.1.

---

## Phase 9: Human-fix tracking

**Blocked by:** Phase 2.

**Implements:** [Human-fix and agent-provenance tracking for Rubbley](https://github.com/snackpackgames/Rubbley/issues/186).

### Task 9.1: Port

- [ ] `scripts/human_fix.py` and `scripts/tests/test_human_fix.py`, with the `feel-miss` kind replacing `multiplayer-gap` and the routine names from Task 1.3.
- [ ] `.claude/skills/log-fix/SKILL.md`, pointing at `AGENTS.md` and `docs/agents/human-fix.md`. Run `scripts/sync-skills.sh`.
- [ ] `docs/agents/triage-labels.md` gets fiber's *Regressions* section (the `regression` label and the `regression-source v1` marker).
- [ ] `AGENTS.md`'s *AFK implementation pipeline* section gains the `/log-fix` offer. Offer it after a fix to an `agent-authored` PR or to merged agent work, and after applying a playtest's change requests.
- [ ] `python -m unittest discover -s scripts/tests` and `bash scripts/check.sh` pass.

---

## Phase 10: Factory metrics

**Blocked by:** Phase 4, Phase 9.

**Implements:** [Routine schedules, models and budget across fiber and Rubbley](https://github.com/snackpackgames/Rubbley/issues/180), [Human-fix and agent-provenance tracking for Rubbley](https://github.com/snackpackgames/Rubbley/issues/186).

### Task 10.1: Port

- [ ] `scripts/factory_metrics.py` and its tests:
  - one map count; `IDEAS_REPO` goes
  - `MERGE_BOT = "snackpack-merge[bot]"`, `TRIAGE_BOT = "snackpack-triage[bot]"`
  - the `process` and `regression` labels
  - the "Agent output quality" section, with no Rubbley-specific metric
- [ ] **Actions cost** is kept and labelled *would be billed if private*:
  - Rubbley's minutes under GitHub's billing rule: this week's total, a month-to-date projection and a rolling 30 days
  - fiber's month-to-date minutes, or `n/a` if the token can't read fiber
  - both compared against the `ACTIONS_MINUTE_BUDGET` variable. Healthy means Rubbley plus fiber stays under it.
- [ ] `.github/workflows/factory-metrics.yml`: cron `53 12 * * 1` (Mondays 07:53 Eastern in winter), with `GITHUB_TOKEN` and `issues: write` only. It files its report with the `process` label.
- [ ] `docs/agents/factory-metrics.md`: Rubbley is public, so the minutes aren't billed today. Update the label names and the schedule.

### Task 10.2: Verify

- [ ] `python -m unittest discover -s scripts/tests` passes, including a test that renders every section from fixture data.
- [ ] The PR body gives the maintainer a post-merge check: run `gh workflow run factory-metrics.yml` once. It files a `process` report issue whose sections all render, with fiber's minutes or `n/a`.

---

## Phase 11: `@claude` on issues and PRs

**Blocked by:** Phase 2.

**Implements:** [PR triage rules for Rubbley](https://github.com/snackpackgames/Rubbley/issues/178) → *`@claude` on a public repo*.

### Task 11.1: Port `.github/workflows/claude.yml`

- [ ] Godot from `.godot-version`, as in `ci.yml`.
- [ ] Drop `pip install gdtoolkit` and the `.env` line.
- [ ] `--allowed-tools`: `scripts/check.sh`, `scripts/test.sh`, `scripts/import.sh`.
- [ ] Authenticate with `CLAUDE_CODE_OAUTH_TOKEN`.
- [ ] Only users with write access can trigger it:
  - Never set `allowed_non_write_users`.
  - Don't run on comments on PRs whose head repo isn't `snackpackgames/Rubbley`.
  - Before enabling, read `anthropics/claude-code-action`'s source at the pinned version and cite in the PR body where it checks the actor's write permission.

---

## Out of scope

- **Plugin skills for Antigravity**, and syncing fiber and Rubbley. Both belong to [Agent pipeline template: one setup for fiber and Rubbley, kept in sync](https://github.com/snackpackgames/agent-factory/issues/1).
- **Fiber's own changes** for the App rename: [Point fiber at the renamed snackpack-triage and snackpack-merge Apps](https://github.com/snackpackgames/fiber/issues/1651).
- **The org's GitHub plan**, an ideas repo, `/wayfinder-scope` and a project board: ruled out on the map.
- **Routine GDD re-export as a standing duty:** parked until a wayfinding run shows whether the connector works.
