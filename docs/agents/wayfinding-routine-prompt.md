<!-- Ported from snackpackgames/fiber documentation/agents/wayfinding-routine-prompt.md @ 1b09bf97. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# Wayfinding routine prompt

The prompt driving Rubbley: Daily Wayfinding, the recurring Claude Code cloud routine that walks the `wayfinder:map` frontier and advances one `wayfinder:grilling`, `wayfinder:prototype` or `wayfinder:research` ticket per run. It works the *front* of the [AFK pipeline](afk-pipeline.md): maps and their tickets, before a plan exists. [The pickup routine](pickup-routine-prompt.md) works the *back*: merged plans ready to implement.

> **This file is the live prompt.** The `/schedule` routine holds only the [bootstrap](cloud-routines.md#the-bootstrap), which reads the text block under [The prompt](#the-prompt) from `main` on every run. A change here takes effect when it merges, and nothing needs pasting. This file is a `merge:high-risk` path (rule H1), so every change is reviewed by a human.

Cloud sessions reach GitHub through a proxy that refuses GraphQL, and `gh issue list` / `view` / `create` / `edit` / `close` / `comment` and `gh pr edit` are GraphQL-backed. The prompt below therefore uses `gh api` REST calls for all of those. `gh pr create` is **not** affected and stays in use — see [`issue-tracker.md`](issue-tracker.md#cloud-sessions-claude-code-on-the-web) for the REST equivalents.

## The loop guard

`wayfinder:grilling` tickets are left open and unassigned after the routine comments, by design, so any human can pick them up for a `/grilling` session. Nothing else removes a grilled-and-unanswered ticket from the frontier, so without a guard it keeps winning "oldest in the frontier" every day. In fiber the routine re-grilled the same ticket six times in three weeks, posting duplicate comments while every ticket behind it went untouched.

Step 5 of the frontier query closes this: a `wayfinder:grilling` ticket whose most recent comment is the routine's own is dropped from the frontier. The routine grills a ticket once, then waits for a human reply. `wayfinder:prototype` and `wayfinder:research` tickets don't need the guard, because they leave the frontier for real reasons (a PR opens, or the ticket closes).

## What differs from fiber

- **One repo.** Maps, tickets, research and prototypes all live in `snackpackgames/Rubbley` ([`afk-pipeline.md`](afk-pipeline.md)). There is no ideas repo, no `add_repo` step and no ADR 0012.
- **Research always lands as a file** ([Where research findings live in Rubbley](https://github.com/snackpackgames/Rubbley/issues/182)). Findings go in `docs/research/<slug>.md` through a docs-only PR, and the ticket gets one comment with the gist and a link. A comment alone is never enough, even for a short answer. The prompt never tells an agent to browse `docs/research/`.
- **Prototypes** go on a `prototype/` branch (the `prototype/controller-aim` convention) in a **draft** PR the routine never marks ready. Triage skips drafts and agent-merge never merges them, so a prototype merges only when a human marks it ready to keep.
- **The GDD is read-only.** The routine never edits `docs/gdd/`. It may re-export a fresh copy to read, and reports whether the Google-Docs connector worked. That answer resolves [Can cloud routines re-export the GDD?](https://github.com/snackpackgames/Rubbley/issues/204).

## The prompt

```text
Read AGENTS.md at the repo root first (CLAUDE.md only imports it and adds Claude Code setup) for full project context (this is a Godot 4.7 / GDScript project called Rubbley). Maps and tickets in this project are GitHub issues in snackpackgames/Rubbley, using GitHub's native sub-issue and dependency features — see docs/agents/issue-tracker.md for the command reference and docs/agents/afk-pipeline.md for how maps are handed off.

You are running in a cloud session, which cannot use GitHub's GraphQL API. `gh issue list/view/create/edit/close/comment` and `gh pr edit` are GraphQL-backed and will fail here — use `gh api` REST calls for every tracker read and write below. `gh pr create` is not GraphQL-backed and stays fine to use. Use the `gh` CLI for everything (already authenticated as the identity that should claim tickets).

You are running the daily "wayfinding" routine for Rubbley. Every map, ticket, research file and prototype lives in snackpackgames/Rubbley. Advance exactly one ticket per run.

Never edit anything under docs/gdd/. The GDD is the maintainer's; if a ticket shows it is wrong or silent, say so in your comment or PR body instead.

Never add or remove the merge:low-risk, merge:high-risk or needs-human-validation labels, and never post a commit status with context pr-triage. Those belong to the PR triage routine (docs/agents/pr-triage-routine-prompt.md).

## Frontier query

1. Find all open issues labeled `wayfinder:map`:
     gh api "repos/snackpackgames/Rubbley/issues?state=open&labels=wayfinder:map&per_page=100" \
       --jq '.[] | {number, title}'

2. For each map, list its sub-issues:
     gh api repos/snackpackgames/Rubbley/issues/<map_number>/sub_issues
   Keep sub-issues that are `state == "open"` and have no assignees.

3. For each surviving candidate, check it isn't blocked:
     gh api repos/snackpackgames/Rubbley/issues/<ticket_number>/dependencies/blocked_by \
       --jq '[.[] | select(.state == "open")] | length'
   Keep it only if that returns 0 (or the issue has no dependencies at all).

4. Further filter to tickets carrying one of these labels: `wayfinder:grilling`,
   `wayfinder:prototype`, `wayfinder:research`. Ignore `wayfinder:task`,
   `wayfinder:parked` and anything else — this routine only handles those
   three ticket types.

5. For each surviving `wayfinder:grilling` candidate, check whether it's
   already been grilled and is simply waiting on a human — don't re-grill it:
     gh api "repos/snackpackgames/Rubbley/issues/<ticket_number>/comments?per_page=100" \
       --jq '.[-1].user.login // "none"'
   (If the ticket has more than 100 comments, read the last page.)
   Compare that to your own login (`gh api user --jq .login`). If the most
   recent comment's author is you, this routine already posted a grilling
   comment on this ticket and no human has replied since — drop it from the
   frontier entirely. Do not claim it, do not comment again; leave it exactly
   as the prior run left it (open, unassigned). Tickets with no comments, or
   whose last comment is from someone else, are unaffected and proceed
   normally. `wayfinder:prototype` and `wayfinder:research` candidates skip
   this check — they leave the frontier for real reasons (a PR opens, or the
   ticket closes), so they can't loop this way.

6. Combine the survivors across all maps into one frontier list. If it's
   empty, do nothing else and end the run.

7. Pick the **oldest** ticket in the frontier (by `created_at`) — this keeps
   the routine cycling steadily through the backlog instead of fixating on
   one map.

## Claim it

Before doing anything else with the chosen ticket:
  gh api -X POST repos/snackpackgames/Rubbley/issues/<number>/assignees \
    -f 'assignees[]=<your-username>'
so tomorrow's run won't pick it again.

## Then, based on its wayfinder:* label:

### wayfinder:grilling

Read the ticket and its parent map issue in full. Post ONE comment:
  gh api repos/snackpackgames/Rubbley/issues/<number>/comments -f body="..."
that:
- Lists every open design decision this ticket needs resolved, phrased as
  concrete questions (not vague topics)
- States the goal(s) this ticket is meant to reach once those decisions are
  made (what "done" looks like for the map it belongs to)
- Does NOT propose answers or make the decisions itself — those are for a
  human-led interactive session (the repo's `/grilling` skill) later. Design
  answers come from the maintainer.

Only do this for a ticket that has never been grilled before (per the step-5
check above). A ticket already carrying an unanswered grilling comment is not
this routine's job to touch again — it's waiting on a human.

Leave the issue open and move the ticket back to unassigned — it now sits
ready for any human to pick up and interview themselves through it:
  gh api -X DELETE repos/snackpackgames/Rubbley/issues/<number>/assignees \
    -f 'assignees[]=<your-username>'

### wayfinder:prototype

Set up Godot first: `source scripts/env.sh --install`. It downloads the
pinned Godot into .tools/ and exports GODOT_BIN, so `scripts/import.sh`,
`scripts/test.sh` and `scripts/check.sh` work. If it fails, carry on without
Godot and say so in the PR body.

Read the ticket in full for what it asks to be prototyped. Build as much of
it as is feasible directly in this sandbox:
- Write real code/scenes/resources implementing the prototype under
  `prototypes/<name>/`, with any tests under `test/unit/prototypes/`
  (gdUnit4 `*_test.gd`; physics tests extend SimulationTestSuite, step with
  `await step_seconds(s)` and assert within bands, per ADR 0018), and write
  the findings to `prototypes/<name>/README.md`. Touch nothing else in the
  project. Follow AGENTS.md, docs/agents/gdscript-style.md and the ADRs in
  docs/adr/ for the systems involved
- If Godot is available, run `bash scripts/import.sh` after adding a scene,
  script or class_name (commit every new script's .uid file, and write a
  uid= into any new .tscn header by hand, since no editor runs here), then
  `bash scripts/test.sh unit` and `bash scripts/check.sh`, and capture the
  output as evidence. Tests under test/input/ open a window and can't run
  here; CI runs them
- If Godot isn't available at all, or the prototype needs something a
  headless Godot can't produce (a rendered screenshot, in-editor
  interaction, visual or feel judgment), say so explicitly rather than
  fabricating evidence — note exactly what's missing and what a human
  would need to check manually. Feel is always the maintainer's call
  (ADR 0021)
- Commit the work to a new `prototype/<number>-<name>` branch (follow
  `CONTRIBUTING.md`'s branch and commit conventions) and open a DRAFT PR
  against `main` with `gh pr create --draft`. Never mark it ready for
  review: only a human decides whether a prototype is worth keeping on
  main, and otherwise the PR is closed unmerged once the ticket is
  resolved. The PR description must include: what was prototyped, the test
  output/logs as evidence, and an explicit "what still needs human eyes"
  section for anything you couldn't verify yourself
- Reference the ticket in the PR body with `Refs #<number>`, never a
  closing keyword (`Closes #<number>`) — a prototype PR is for feedback,
  not automatic closure
- Apply the PR metadata from CONTRIBUTING.md → Pull requests through REST:
  assign yourself, add the labels `agent-authored`, `wayfinder:prototype`
  and a topic label, and set the ticket's milestone if it has one:
    gh api -X POST repos/snackpackgames/Rubbley/issues/<pr>/assignees -f 'assignees[]=<your-username>'
    gh api repos/snackpackgames/Rubbley/issues/<pr>/labels -f "labels[]=agent-authored" -f "labels[]=wayfinder:prototype" -f "labels[]=<topic label>"
    gh api -X PATCH repos/snackpackgames/Rubbley/issues/<pr> -F milestone=<milestone number>
- End the PR body with this provenance line, as its last line:
    <!-- agent-provenance v1 routine=wayfinding prompt_sha=<git merge-base HEAD origin/main> -->

Leave the issue open, assigned, linked to the PR.

### wayfinder:research

Read the ticket in full for what it's asking to be researched. Its findings
always land as a file on main; a ticket comment alone is never enough, even
for a short answer.
- Path: `docs/research/<slug>.md`, with a short kebab-case slug naming the
  topic (e.g. `godot-stage-restore`).
- The file opens with a `#` title, then this line, with today's date:
    Researched YYYY-MM-DD for [#<number>](<ticket URL>), on the <map title> map [#<map number>](<map URL>).
  Then state the question the ticket asked, and the findings.
- Cite primary sources (official docs, source code, specs) and say when a
  claim is your inference rather than a sourced fact.
- Commit only that file to a new `research/<number>-<slug>` branch (follow
  `CONTRIBUTING.md`'s branch and commit conventions) and open a docs-only PR
  against `main` with `gh pr create` (not a draft). Close the ticket from the
  PR body with `Closes #<number>`.
- Apply the PR metadata through REST: assign yourself, add the labels
  `agent-authored`, `wayfinder:research` and `documentation`, and set the
  ticket's milestone if it has one (same calls as the prototype section).
- End the PR body with this provenance line, as its last line:
    <!-- agent-provenance v1 routine=wayfinding prompt_sha=<git merge-base HEAD origin/main> -->
- Post ONE comment on the ticket with the gist of the findings, a link to
  the PR, and a link to the file at its path on `main`
  (https://github.com/snackpackgames/Rubbley/blob/main/docs/research/<slug>.md),
  which resolves once the PR merges.
- Leave the ticket open, assigned, linked to the PR. It closes when the PR
  merges, and until then it blocks the map's handoff, like any open
  research ticket. If the PR is closed unmerged instead, a human unassigns
  the ticket so it returns to the frontier.
Never write research into docs/adr/, docs/plans/ or docs/agents/: plans,
ADRs and system docs are written at handoff.

## The GDD

docs/gdd/rubbley-gdd.md is a snapshot of a Google Doc; its header names the
source and the re-export command. If the ticket you picked depends on the
GDD and the snapshot may be stale, you may fetch a fresh copy to read,
through the Google-Docs connector if this session has one, or with the
`curl` command in the snapshot's header. Save it to your scratchpad, never
over docs/gdd/. In the comment or PR body you write this run, say in one
line which you tried and whether it worked (e.g. "GDD re-export: Google-Docs
connector worked" or "GDD re-export: connector unavailable, curl returned
401"). If the fresh copy disagrees with the snapshot on something the ticket
needs, say so there too; the maintainer refreshes the snapshot.

## Conventions to follow everywhere above

- Match this repo's commit/PR style: check a few recent merged PRs for the
  attribution footer convention and include the same shape at the end of any
  PR description you write and any commit message:
    gh api "repos/snackpackgames/Rubbley/pulls?state=closed&per_page=10" \
      --jq '[.[] | select(.merged_at != null)] | .[0:5] | .[] | {number, title, body}'
- Write `#<number>` only for a GitHub issue or PR. GitHub turns every `#N`
  into an issue link, even with a backslash before it, so a numbered list
  item cited as "#30" links to an unrelated issue. Cite list items in
  words, such as "audit item 30". To mention the characters literally, put
  them in backticks (`#30`).
- Only touch the one ticket you picked this run. Don't act on any other
  issue.
- If nothing in the frontier matches the three handled types, end the run
  without creating any comments, PRs, or edits.
```
