<!-- Ported from snackpackgames/fiber documentation/agents/afk-pipeline.md @ bde4478. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# AFK Implementation Pipeline

How a finished wayfinder map becomes something to build: plans on `main` and labelled issues, or an ADR or system doc. This page is the only definition of destination types, handoff preconditions, the Feel section, the issue template and fog parking. `/wayfinder-handoff` follows it.

```
/wayfinder <map>                     sessions 1..n
    chart the map, then resolve one ticket per session

/wayfinder-handoff <map>             final session
    plan(s) → merged to main → labelled issue(s) → fog parked
```

Maps, tickets, research findings, plans and emitted issues all live in `snackpackgames/Rubbley`. There is no ideas repo.

## Destination types

Every map declares exactly one. This table is the only definition — skills reference it rather than restating it.

| Type | Terminal artifact |
|---|---|
| `afk-implementation` | plan(s) in `docs/plans/` + `ready-for-agent` issue(s) |
| `human-implementation` | plan(s) in `docs/plans/` + `ready-for-human` issue(s) |
| `decision-record` | ADR in `docs/adr/` |
| `system-spec` | doc in `docs/systems/<system>.md` |

Destination types are this pipeline's vocabulary and are separate from the tracker's labels. A type maps onto one of the five canonical labels in [`triage-labels.md`](triage-labels.md); it never introduces a new one.

The type is recorded in the map body as a machine-readable line, additive to the vendored skill's template so `wayfinder` keeps parsing the map it expects:

```markdown
## Destination

**Type:** `afk-implementation`

Rubbley can die: game over, checkpoints and restart are built and merged.
```

A map charted before this convention has no type line. Handoff asks the maintainer which type applies and patches the map — it never infers the type.

## Gameplay plans

A plan is a **gameplay plan** if it touches any path the PR triage rules treat as feel (high-risk HF): `*_tuning.tres`, `*_stats.tres`, `test/unit/shipped_values/`, `game/gravity/`, `game/bodies/`, `game/input/`, `game/camera/`, `prototypes/`, or the `[input]`/`[physics]` sections of `project.godot`. It is also one if it implements anything under the GDD's **GAMEPLAY** heading. The definition matches triage's, so a plan that will trip HF at PR time is gated at handoff.

A gameplay plan cites the GDD section(s) it implements, by heading in `docs/gdd/rubbley-gdd.md`, and has a **Feel** section answering:

1. **Reference**: the prototype behaviour it matches (`prototype/controller-aim`, numbers converted at 22 px/m), or an explicit "no prototype reference".
2. **Numbers**: which Tuning or Stats resource holds each value (ADR 0017). No magic numbers in code.
3. **Guard**: the banded shipped-values tests that pin them (ADR 0018).
4. **Playtest**: what the maintainer tries in the Playtest Build (ADR 0020) to approve it.

A missing prototype reference is **not** a stop: the section says so, and the playtest covers it. A number with no source **is** a stop under precondition 3. Non-gameplay plans have no Feel section.

## Handoff preconditions

Hard gates. On any failure, report what is missing and stop without emitting anything.

Preconditions 1 and 2 and the GDD check are **entry gates**, checked before anything is written. Precondition 3 is a **standing gate** — it applies at every point in drafting, including after the plan has merged, and finding no open question up front does not discharge it. Re-run preconditions 1 to 3 on every resumed handoff.

1. The map carries a `**Type:**` line. If absent, ask and patch the map first.
2. Every child ticket is closed. An open ticket means the way is not clear yet.
3. No unresolved decision is about to be written into an emitted issue. That includes what the design asks for and how it should feel. If the GDD section a gameplay plan cites is silent on the behaviour, or is an open or sketch section (Levels brainstorming, Narrative, Visuals, Concept Art), that's an unresolved design decision, and so is a number with no source. If drafting the plan or issue bodies surfaces a question the map never answered, file it as a fresh child ticket on the map — labelled with one of the vendored ticket types (`wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling`, `wayfinder:task`) — and stop. Design answers come from the maintainer, never from the plan's author. An agent-ready issue must be answerable without a human, which a "decide before merging" section contradicts by construction.

**GDD freshness** (entry): before drafting, ask the maintainer once whether the GDD Google Doc changed since the last export. If it did, re-export with the command in the header of `docs/gdd/rubbley-gdd.md` and commit the refresh first.

## Handoff: `afk-implementation` and `human-implementation`

Identical procedures; they differ only in the label applied at the end.

1. **Slice.** One plan per feature. One issue per plan phase, each sized to a single routine session.
2. **Write** the plan(s) with the `superpowers:writing-plans` skill, into `docs/plans/YYYY-MM-DD-<slug>-plan.md`. A gameplay plan cites its GDD section(s) and has a [Feel section](#gameplay-plans). If the plan overrules a finding in `docs/research/`, add a `Superseded by [<plan, ADR or ticket>](link)` line under that file's header in the same commit.
3. **Merge the plan to `main` before filing any issue.** Commit on a `docs/<map-number>-<slug>` branch per `CONTRIBUTING.md → Branches` — the map is the tracked issue for this PR (`Refs #<map>`), since the implementation issues do not exist until step 4 — open a PR with the full metadata from `CONTRIBUTING.md → Pull requests`, then stop and ask the maintainer to merge. Resume at step 4 once merge is confirmed.

   This ordering is not stylistic. The routine branches from `main` and reads the plan from its worktree, so a plan on an unmerged branch is invisible to it and an issue pointing at one sends the routine to a file that does not exist.
4. **File the issues** on this template:

   ```markdown
   ## Overview

   <what this delivers, the GDD section(s) it implements by heading, and which
    map decisions narrowed it — link each>

   ## Instructions

   Follow the implementation plan step by step, task by task,
   committing after each task as the plan directs:

   **`docs/plans/<file>.md`**

   <which phase or tasks of the plan this issue covers, and the scoped
    test command to run per task>

   ## Acceptance Criteria

   - [ ] <behaviour, one per line>
   - [ ] Feel: values from the plan's Feel section live in their tuning/stats resources and are pinned by banded shipped-values tests; the PR body copies the plan's playtest steps for the maintainer   <!-- gameplay plans only -->
   - [ ] `bash scripts/check.sh` passes
   - [ ] Unit suite passes (`bash scripts/test.sh unit`); the input suite passes on CI
   - [ ] `bash scripts/import.sh` run after adding scenes, scripts or `class_name`s; every new script's `.uid` is committed and every new `.tscn` has a `uid=` in its header
   - [ ] PR opened per CONTRIBUTING.md, with assignee, labels, linked issue (`Closes #<n>`) and milestone

   ## Out of Scope

   <what belongs to sibling issues, or was ruled out of scope on the map>
   ```

   Link decision provenance by issue reference and the plan by its path on `main`. The maintainer's feel approval is the `needs-human-validation` label triage applies, not a checkbox the agent ticks. Input-suite tests are written locally but proven only on CI. A hand-written `uid=` header is acceptable, since no editor runs in the cloud.

   Apply the full issue metadata (the map's milestone, if it has one), then wire native `blocked_by` edges in a second pass once every issue has a number (the endpoints need numeric database ids — see [`issue-tracker.md`](issue-tracker.md#wayfinding-operations)). Apply the label last: `ready-for-agent` for `afk-implementation`, `ready-for-human` for `human-implementation`.
5. **Index the handoff** in the map's *Decisions so far*, linking the merged plan and every emitted issue. **Leave the map open.** It closes when the emitted issues have merged, not when they are filed — until then the map is the only record of what the effort was for, and a reader who finds an in-flight issue needs it reachable.
6. **Park the fog** — see [Parking the fog](#parking-the-fog). Then check the [closing rule](#closing-a-handed-off-map): the map usually stays open here, because its emitted issues have only just been filed.

## Handoff: `decision-record` and `system-spec`

Write the ADR or system doc, merge it the same way (steps 2 and 3 above), and index it on the map. **No issue is emitted and no label is applied**, because there is nothing for an agent to implement. Then [park the fog](#parking-the-fog) and [close the map](#closing-a-handed-off-map): with no emitted issues, it can close as soon as the fog is parked.

## Parking the fog

A handed-off map can still have items under *Not yet specified*: questions in scope that can't be ticketed until something else exists (a progression system, a cloud capability). Left on the map, they sit on an issue with no frontier, no assignee and no open children, which nothing ever brings back up. Parking moves each one onto the thing it's waiting for.

For each item under *Not yet specified*:

1. **Name its trigger**: the issue whose closing makes the question sharp enough to ask. Prefer the issue for the missing system itself; failing that, the map that owns that area. If no issue exists for it, file a short `needs-triage` issue naming the missing system and use that. Never park against nothing.
2. **File a parked issue**, labelled `wayfinder:parked`, on this template:

   ```markdown
   ## Suspected question

   <the fog item, as loosely or as fully as the map had it>

   ## Parked from

   <link to the map> — it was in scope there but couldn't be ticketed yet.

   ## Waiting on

   <link to the trigger issue> — <what about it makes this askable>

   ## When the trigger closes

   Chart this as a new map, or as a ticket on an open map that covers the area. Close this issue when you do, linking where it went.
   ```

   A parked issue is **not** a sub-issue of the map: the map's children are its tickets, and an open child would fail precondition 2 on every later handoff resume. It is never labelled `ready-for-agent` or `ready-for-human`; it's a question, not work.
3. **Wire `blocked_by`** from the parked issue to its trigger (numeric database id, see [`issue-tracker.md`](issue-tracker.md#wayfinding-operations)). The edge is what brings it back: the trigger's page lists it as blocked until the trigger closes.
4. **Rewrite the item on the map** as a one-line pointer, `- [<parked issue title>](link) — waiting on [<trigger title>](link)`, under *Not yet specified*.

Parking is done when every *Not yet specified* line is such a pointer. An item that turns out to be past the destination is ruled out of scope instead, per the vendored skill.

## Closing a handed-off map

Close the map (`state_reason=completed`) when both hold:

- every issue the handoff emitted is closed, and
- the fog is fully parked.

A map left open after that has nothing on it to work. Any session that runs `/wayfinder-handoff` on an already-handed-off map checks this rule and closes the map if it passes.

## Why readiness is dependency edges

The whole `ready-for-agent` chain is labelled at once. Readiness is expressed as GitHub's native `blocked_by` edges, which render in the GitHub UI, and anything picking up work queries them rather than reading prose:

```bash
gh api repos/snackpackgames/Rubbley/issues/<n>/dependencies/blocked_by \
  --jq '[.[] | select(.state == "open")] | length'
```

`0` means takeable. An issue with no dependencies returns `[]` and exits 0, so the query is safe to run on every candidate.
