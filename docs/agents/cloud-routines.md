<!-- Ported from snackpackgames/fiber documentation/agents/cloud-routines.md @ 8b02a6b5. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# Cloud routines

Every unattended agent run in this project reads its prompt from a file on `main`, so prompts are version-controlled, reviewed, and never copied by hand. Changing a routine's behaviour means merging a change to its prompt file. Prompt files live under `docs/agents/`, which is a `merge:high-risk` path (PR triage rule H1). A human therefore reviews every change, and no routine can loosen its own instructions.

| Routine | Runs | Where it's configured | Prompt file |
|---|---|---|---|
| Rubbley: Daily Issue Pickup | 04:12 Eastern | Claude Code `/schedule` | [`pickup-routine-prompt.md`](pickup-routine-prompt.md) |
| Rubbley: Daily Wayfinding | 05:08 Eastern | Claude Code `/schedule` | [`wayfinding-routine-prompt.md`](wayfinding-routine-prompt.md) |
| Rubbley: PR Fix-up | 06:42 Eastern | Claude Code `/schedule` | [`fixup-routine-prompt.md`](fixup-routine-prompt.md) |
| `pr-triage` | 10:30 and 19:30 UTC | GitHub Actions ([`pr-triage.yml`](../../.github/workflows/pr-triage.yml)) | [`pr-triage-routine-prompt.md`](pr-triage-routine-prompt.md) |
| `factory-metrics` (no model) | Mondays 07:53 Eastern | GitHub Actions (`factory-metrics.yml`) | none; see `factory-metrics.md` |

The files without links arrive in later phases of [`2026-12-08-afk-pipeline-port-plan.md`](../plans/2026-12-08-afk-pipeline-port-plan.md). Until its prompt file is on `main`, a `/schedule` routine stops at step 3 of the bootstrap and changes nothing.

The schedules sit in the gaps between fiber's routines, which share the same Claude subscription ([Routine schedules, models and budget across fiber and Rubbley](https://github.com/snackpackgames/Rubbley/issues/180)). The three `/schedule` routines run on Opus 5.5, and `pr-triage` on Sonnet 5.5.

Each prompt file holds its prompt in a single fenced `text` block under a `## The prompt` heading. Everything else in the file is notes for humans, and the routine ignores it.

## The bootstrap

A `/schedule` routine is configured with this bootstrap and nothing else. Replace `<prompt-file>` with the routine's file from the table:

```text
You are a scheduled routine for the Rubbley project (snackpackgames/Rubbley). Your instructions are version-controlled in that repo, not written here.

1. Fetch the latest main and print your prompt file from it:
     git fetch origin main
     git show origin/main:docs/agents/<prompt-file>
   Always read main's copy, whatever branch the working tree is on.

2. In that file, find the section headed "## The prompt". The fenced text block in that section is your complete instructions for this run. Follow it exactly, as if it had been written here. Ignore the rest of the file: it is notes for humans.

3. If the fetch fails, the file is missing, or it has no "## The prompt" section with a fenced text block, do nothing else. Make no comments, commits, PRs or label changes. End the run with one line saying what was missing.
```

`pr-triage` doesn't use the bootstrap: its workflow extracts the same text block from `main` itself.

## Connectors

The Daily Wayfinding routine carries the Google-Docs connector, so it can try re-exporting the GDD when a ticket needs a fresh copy. Whether a cloud routine can reach the doc is unverified: see [Can cloud routines re-export the GDD?](https://github.com/snackpackgames/Rubbley/issues/204). The other routines carry no connectors.

## Budget

Each run does a bounded amount of work: the pickup routine takes one issue, the fix-up routine at most two PRs, and the wayfinding routine one ticket. Fiber and Rubbley share one Claude subscription. When usage is tight, fiber comes first, and the maintainer pauses Rubbley's routines by hand at <https://claude.ai/code/routines>.

## Adding or changing a routine

- **Change behaviour**: edit the prompt file's text block and merge it. The next run picks it up, and nothing needs pasting.
- **Add a routine**: write its prompt file in the same shape, add a row to the table above, then create the `/schedule` routine with the bootstrap and its file name.
- **Change a schedule, model or connectors**: edit the routine in `/schedule` and update its row above. Only the prompt lives in the repo.
