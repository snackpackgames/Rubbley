---
name: wayfinder-handoff
description: Turn a finished wayfinder map into its terminal artifact — committed implementation plans plus labelled issues, or an ADR or system doc — once every ticket is closed and no decision is left open.
argument-hint: "<map issue number or URL>"
disable-model-invocation: true
---

<!-- Ported from snackpackgames/fiber .claude/skills/wayfinder-handoff/SKILL.md @ 85aeabc. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

Hand a finished map off to whoever implements it: the scheduled routine, a human, or nobody if the destination was a decision.

Read `docs/agents/afk-pipeline.md` first. It holds the destination menu, the preconditions, the per-type procedures, the Feel section and the issue body template, and it is the only definition of each — follow it rather than the summary here, which exists to tell you the order of operations.

## Preconditions

Each is a hard gate: on failure, report precisely what is missing and **stop**. Never emit a partial handoff — the output of a bad guess here is an issue an unattended agent will act on.

**Preconditions 1, 2 and the GDD check are entry gates**, checked before anything is written. **Precondition 3 is a standing gate** that applies at every point in drafting, including after the plan has already merged — it cannot be discharged up front, and finding no open question at the start does not satisfy it.

1. **The map has a `**Type:**` line.** Accept a number or a URL; maps live in `snackpackgames/Rubbley`. Fetch the map body and look for the line under `## Destination`. If it is absent — any map charted before this convention — **ask the maintainer which of the four types applies and patch the map** before continuing. Do not infer it from the map's title, prose, or ticket mix.

2. **Every child ticket is closed.** List the map's sub-issues and check each one's state. An open ticket means the way is not clear yet; name the open ones and stop.

   **GDD freshness.** Then ask the maintainer once whether the GDD Google Doc changed since the last export. If it did, re-export it with the command in the header of `docs/gdd/rubbley-gdd.md` and commit the refresh before drafting.

3. **No unresolved decision is about to be written into an issue** — standing, not entry. At any point in drafting, if a question surfaces that the map never answered, **file it as a fresh child ticket on the map and stop**, labelled with one of the vendored types (`wayfinder:research`, `wayfinder:prototype`, `wayfinder:grilling`, `wayfinder:task` — see the vendored `wayfinder` skill's *Ticket Types*; never create a literal `wayfinder:<type>` label). Do not write the question into the issue as a "decide before merging" note: an agent-ready issue must be answerable without a human, and such a section contradicts that by construction.

   This includes what the design asks for and how it should feel. A gameplay plan (defined in `afk-pipeline.md`) whose GDD section is silent on the behaviour, or is an open or sketch section, or that needs a number with no source, is a precondition-3 stop: file a `wayfinder:grilling` ticket. Design answers come from the maintainer, never from the plan's author.

## Dispatch on the declared type

Read the type, then follow that type's procedure in `afk-pipeline.md`.

**`afk-implementation` and `human-implementation`** — identical but for the label applied at the end (`ready-for-agent` and `ready-for-human` respectively):

1. Slice: one plan per feature, one issue per plan phase, each sized to a single routine session.
2. Write the plan(s) with the `superpowers:writing-plans` skill into `docs/plans/YYYY-MM-DD-<slug>-plan.md`. Not `docs/superpowers/plans/` — this repo uses `docs/plans/`. A gameplay plan cites the GDD section(s) it implements by heading and has a **Feel** section, per `afk-pipeline.md`. If the plan overrules a finding in `docs/research/`, add a "Superseded by" line under that file's header in the same commit.
3. Commit on a `docs/<map-number>-<slug>` branch — the map is the tracked issue for this PR, since the implementation issues do not exist until step 4 — then open a PR with full metadata per `CONTRIBUTING.md` and **stop and ask the maintainer to merge it.** Do not merge your own PR unawaited. Resume at step 4 once merge is confirmed.
4. File the issues on the template in `afk-pipeline.md`, wire `blocked_by` edges in a second pass once every issue has a number, then apply the label last.
5. Index the handoff in the map's *Decisions so far* and **leave the map open.**
6. **Park the fog** per *Parking the fog* in `afk-pipeline.md`: every *Not yet specified* item becomes a `wayfinder:parked` issue, `blocked_by` its trigger, and the map's line becomes a pointer to it. Parked issues are not sub-issues of the map. Then check *Closing a handed-off map*.

**`decision-record` and `system-spec`**: write the ADR or system doc, merge it the same way, index it on the map. **Emit no issue and apply no label** — there is nothing for an agent to implement. Then park the fog and close the map.

Never finish a handoff with a *Not yet specified* line that isn't a pointer to a parked issue. Fog left as prose on a handed-off map is fog nobody will see again.

## Resuming after the merge pause

Step 3 ends the session if the maintainer merges later. A fresh `/wayfinder-handoff <map>` run must therefore **detect work already done and continue, not repeat it**.

**Re-run preconditions 1 to 3 on every resume, before matching any bullet below.** (The GDD question is not asked again once the plan has merged.) Precondition 2 especially: a precondition-3 stop deliberately leaves a fresh **open** ticket on the map, so a resume that skips the gates will walk straight past it and carry the unresolved decision into an issue.

- Plan file already on `main` and the map's *Decisions so far* does not yet link emitted issues → resume at step 4.
- Issues already filed for this plan (check the map's sub-issues and search for issues referencing the plan path) → do not file duplicates. Verify the `blocked_by` edges and labels are in place, finish step 5, and report what was already done.
- Handoff already indexed on the map → this is a **post-handoff pass**. Park any *Not yet specified* item that isn't a pointer yet (step 6), then apply *Closing a handed-off map*: close the map if every emitted issue is closed, otherwise report which are still open and leave it.
- Nothing merged yet → re-check the PR's state before assuming anything, and say so rather than writing a second plan.

## Tracker mechanics

Use `docs/agents/issue-tracker.md` for the exact `gh` calls — sub-issue linking, `blocked_by` edges, and the frontier query. Both the sub-issue and dependency endpoints take an issue's **numeric database id**, not its number, and need `-F` so `gh` sends an integer.

**In a cloud session**, `gh issue` porcelain is refused by the GraphQL proxy; use the REST equivalents in that doc's *Cloud sessions* table.
