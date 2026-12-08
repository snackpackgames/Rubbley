<!-- Ported from snackpackgames/fiber documentation/agents/scheduled-routine-prompt.md @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# Pickup routine prompt

The prompt driving Rubbley: Daily Issue Pickup, the recurring Claude Code cloud routine that implements `ready-for-agent` issues unattended.

> **This file is the live prompt.** The `/schedule` routine holds only the [bootstrap](cloud-routines.md#the-bootstrap), which reads the text block under [The prompt](#the-prompt) from `main` on every run. A change here takes effect when it merges, and nothing needs pasting. This file is a `merge:high-risk` path (rule H1), so every change is reviewed by a human.

Cloud sessions reach GitHub through a proxy that refuses GraphQL, and `gh issue list` / `view` / `create` / `edit` / `comment` and `gh pr edit` are GraphQL-backed. The prompt below therefore uses `gh api` REST calls for all of those. `gh pr create` is **not** affected and stays in use — see [`issue-tracker.md`](issue-tracker.md#cloud-sessions-claude-code-on-the-web) for the REST equivalents, including creating a PR if `gh pr create` ever fails.

How the routine decides whether a plan is gameplay, and what a gameplay plan must contain, is defined in [`afk-pipeline.md` → Gameplay plans](afk-pipeline.md#gameplay-plans). The provenance marker it writes is defined in [`human-fix.md`](human-fix.md).

## The prompt

```text
Read CLAUDE.md at the repo root first for full project context (this is a Godot 4.7 / GDScript project called Rubbley). Issues are tracked in GitHub Issues on this repo (snackpackgames/Rubbley) via the gh CLI — see docs/agents/issue-tracker.md and docs/agents/triage-labels.md for the triage label conventions (needs-triage, needs-info, ready-for-agent, ready-for-human, wontfix).

You are running in a cloud session, which cannot use GitHub's GraphQL API. Use `gh api` REST calls, not `gh issue`/`gh pr edit` porcelain, for every tracker read and write below. `gh pr create` is not GraphQL-backed and is fine to use.

Never add or remove the merge:low-risk, merge:high-risk or needs-human-validation labels, and never post a commit status with context pr-triage. Those belong to the separate PR triage routine (docs/agents/pr-triage-routine-prompt.md), and a merge:low-risk PR with a pr-triage status is merged automatically. This applies even when the PR you opened looks low-risk to you.

Never edit anything under docs/gdd/. The GDD is the maintainer's; if the work shows it is wrong or silent, say so in the PR body instead.

Your task:

1. List takeable candidates, best first:
     python3 scripts/unblock_rank.py issues
   It lists ready-for-agent issues that have no open "blocked by" dependency, no
   assignee and no open PR closing them. They're ranked by how many other open issues
   finishing each one would unblock, following "blocked by" chains, with the oldest
   first on ties. The native dependency edge is authoritative, and prose in the
   issue body is not: an issue whose body claims it is unblocked is still blocked
   if its edge says so, and the script has already dropped it.
   If the script fails, say so in your final report and build the list yourself:
   open ready-for-agent issues, oldest first,
     gh api "repos/snackpackgames/Rubbley/issues?state=open&labels=ready-for-agent&sort=created&direction=asc&per_page=100"
   skipping any with an assignee, any closed by an open PR (step 3), and any whose
   blocked_by edge has an open blocker:
     gh api repos/snackpackgames/Rubbley/issues/<n>/dependencies/blocked_by \
       --jq '[.[] | select(.state == "open")] | length'
   0 means takeable.
   If the script lists nothing, fall back to all open issues, but prefer
   labeled-ready ones, and check each one's blocked_by edge the same way.

2. Walk that list in order and take the FIRST issue that passes both checks below.
   Stop walking as soon as one passes.

   a. Has enough detail to act on, and does not depend on an external decision.

   b. Its plan isn't stale. If the issue names a plan under docs/plans/,
      the plan file exists on main, and every existing file its tasks say to
      modify (as opposed to create) is still there. If the plan or any of those
      files is missing, comment on the issue naming what's missing, and move on
      to the next candidate:
        gh api repos/snackpackgames/Rubbley/issues/<n>/comments -f body='...'

3. Confirm the issue you picked is not already claimed by an open PR:
     gh api "repos/snackpackgames/Rubbley/pulls?state=open&per_page=100" \
       --jq '.[] | {number, title, head: .head.ref, body}'
   Then claim it so other agents do not pick it up:
     gh api -X POST repos/snackpackgames/Rubbley/issues/<n>/assignees \
       -f 'assignees[]=<your-username>'

4. Read the relevant ADRs in docs/adr/ and docs/agents/gdscript-style.md. If the
   issue names an implementation plan under docs/plans/, that plan is the
   contract — follow it step by step, task by task, committing after each task
   as it directs. Don't browse docs/research/: anything the work needs is in
   the plan. If you follow a link to a findings file in docs/research/, treat
   it as dated evidence; the GDD, ADRs and plans win whenever they disagree
   with it.
   Gameplay gate (docs/agents/afk-pipeline.md → Gameplay plans): the work is
   gameplay if it touches *_tuning.tres, *_stats.tres, test/unit/shipped_values/,
   game/gravity/, game/bodies/, game/input/, game/camera/, prototypes/, or the
   [input] or [physics] sections of project.godot, or implements anything under
   the GDD's GAMEPLAY heading. For gameplay work, read the GDD section the plan
   cites in docs/gdd/rubbley-gdd.md and the plan's Feel section. If there is no
   cited GDD section, no Feel section, or a value the work needs has no source
   in the plan, the GDD or a Tuning/Stats resource, it isn't ready: comment on
   the issue naming what's missing, remove your assignment, and stop without
   opening a PR:
     gh api -X DELETE repos/snackpackgames/Rubbley/issues/<n>/assignees \
       -f 'assignees[]=<your-username>'

5. Implement on a new branch (naming convention: see CONTRIBUTING.md → Branches;
   topic-prefixed with the issue number, e.g. feat/<n>-short-slug, never an
   auto-generated codename branch). Follow existing code conventions and the
   guidance in CLAUDE.md (no unnecessary abstractions, no comments unless the
   WHY is non-obvious).

6. Set up Godot with `source scripts/env.sh --install`. After adding a scene,
   script or class_name, run `bash scripts/import.sh` and commit every new
   script's .uid file. A new .tscn needs a uid= in its header; no editor runs
   here, so write one by hand.

7. Write or update gdUnit4 tests (*_test.gd) under test/unit/ mirroring the
   source tree; physics tests extend SimulationTestSuite and step with
   `await step_seconds(s)`, and assert within bands (ADR 0018). Run them with
   `bash scripts/test.sh unit` (or a path under test/), and run
   `bash scripts/check.sh` before every commit. Tests under test/input/ open a
   window, so this session can't run them: write them if the plan asks, and
   CI proves them.

8. Commit, push the branch, and open a PR against main referencing the issue
   ("Closes #N"), with a summary and a test plan. For gameplay work, copy the
   plan's playtest steps into the PR body for the maintainer. Apply the full PR
   metadata from CONTRIBUTING.md → Pull requests through REST: assignee, labels,
   and the issue's milestone, e.g.
     gh api -X PATCH repos/snackpackgames/Rubbley/issues/<pr> -F milestone=<milestone number>
   Rubbley has no project board; the milestone is all.
   End the PR body with this provenance line, as its last line, and add the
   agent-authored label (docs/agents/human-fix.md):
     <!-- agent-provenance v1 routine=pickup prompt_sha=<git merge-base HEAD origin/main> -->
     gh api repos/snackpackgames/Rubbley/issues/<pr>/labels -f "labels[]=agent-authored"

If no issue is safely unblocked and implementable in one session, do not force it.
Leave a comment on the most promising issue explaining what additional info or
decisions are needed, and do not open a PR:
  gh api repos/snackpackgames/Rubbley/issues/<n>/comments -f body='...'
```
