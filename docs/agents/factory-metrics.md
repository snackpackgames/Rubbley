<!-- Ported from snackpackgames/fiber documentation/agents/factory-metrics.md @ eebaca52. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

# Factory metrics

A weekly report on how work moves through the agent pipeline. The [`factory-metrics`](../../.github/workflows/factory-metrics.yml) workflow runs every Monday at 07:53 Eastern, in a gap between fiber's routines ([Routine schedules, models and budget across fiber and Rubbley](https://github.com/snackpackgames/Rubbley/issues/180)). It runs [`scripts/factory_metrics.py`](../../scripts/factory_metrics.py) and files the result as a closed issue titled `Factory metrics — YYYY-MM-DD`, labelled `process`. It uses no model, and a run takes about 3 Actions minutes.

The report exists so that process changes can be judged by what they do. When we change a triage rule, a routine prompt or a skill, the next few reports should show whether it helped. It is also what the weekly retrospective will read, once there is one.

- **Run it by hand:** `python3 scripts/factory_metrics.py` prints the report without filing anything. `--days 14` widens the window, and `--file-issue` files it. You can also run the workflow from the Actions tab and untick "file the report" to see it only in the run summary.
- **Week-on-week changes:** each report embeds its numbers as JSON in an HTML comment at the end. The next report reads the most recent one and shows the change in brackets. Deleting or editing old report issues breaks that comparison, so leave them alone.

## What each number means

### Merge gate

How many finished PRs are waiting, and why. This is where the factory has been stuck.

| Metric | Meaning | Healthy looks like |
|---|---|---|
| Open PRs (not draft) | Every open, non-draft PR against `main` | Roughly flat, not climbing |
| `merge:high-risk` / `merge:low-risk` | Current triage labels | High-risk is mostly PRs that genuinely need a person: H2, H8, H9, HF |
| Not yet triaged | Open PRs with neither label | Near zero. Triage runs daily |
| High-risk age, median and oldest (days) | How long high-risk PRs have been open | Falling. The oldest is the one to look at |
| Open high-risk PRs by deciding rule | The deciding rule from each PR's latest triage comment | Mechanical rules (H7, H10, H11, J2) shrinking as the fix-up routine works |

### Flow this week

What moved during the window.

| Metric | Meaning | Healthy looks like |
|---|---|---|
| PRs merged, and by `agent-merge` | Merged in the window; how many the merge bot did | The bot's share growing |
| Auto-merge rate | Share of merged PRs that `agent-merge` merged | Rising as rules loosen |
| Lead time, median and 90th percentile | From PR opened to merged, in days | Median is low because people merge their own PRs the same day. Watch the 90th percentile, which is the queue |
| Rework rate | Share of merged PRs that had a "changes requested" review or a fix-up push | Low. A rising rate means work is reaching review unfinished |
| PRs closed unmerged | Abandoned or replaced | Low |
| Triage verdicts | Low-risk and high-risk verdicts posted in the window, with high-risk by rule | |
| Fix-up pushes, gave up, handed to a human | Outcomes from the [fix-up routine](fixup-routine-prompt.md) | Mostly pushes. "Gave up" reasons are worth reading |

### Backlog

What's waiting to be worked.

| Metric | Meaning |
|---|---|
| Issue queues and oldest age | Open issues carrying each triage label. "Blocked" counts `ready-for-agent` issues with an open "blocked by" dependency |
| Open issues with no labels | Missed by triage. These should be zero |
| Issues opened and closed | Inflow against outflow |
| Regressions opened | Issues labelled `regression`, meaning a bug introduced by a recent merge. This is the main quality signal for auto-merged work |
| Open wayfinder maps | Open issues labelled `wayfinder:map` in this repo. Rubbley has no separate ideas repo; dated evidence lives in `docs/research/` |

### Agent output quality

What people had to fix in agent-produced work. It's read from the `human-fix`, `agent-provenance` and `regression-source` markers described in [`human-fix.md`](human-fix.md). A PR counts as agent work if it has the `agent-authored` label or a provenance line. `rebase-drift` fixes are the cost of PRs waiting while `main` moves, not agent mistakes, so they're left out of first-pass yield and correction load and reported on their own.

| Metric | Meaning | Healthy looks like |
|---|---|---|
| Agent PRs merged | Agent-authored PRs merged in the window | |
| First-pass yield | Share of those with no human fix other than `rebase-drift`, counting every marker on the PR whenever it was logged | Rising |
| Correction load | Severity-weighted fixes per merged agent PR (`nit` 1, `would-ship-bug` 3, `blocked-merge` 5) | Falling |
| Human fixes logged this week | `human-fix` comments posted in the window, by kind and by severity | The kind that dominates is the next prompt or skill to change |
| Escaped defects | `regression` issues opened in the window whose `regression-source` is an agent PR | Zero |
| Regressions with no source PR recorded | `regression` issues opened in the window that are missing the source line | Zero. Otherwise escapes are undercounted |
| Rebase drift fixes, and median PR age when fixed | `rebase-drift` markers in the window, and how old those PRs were | Falling as the merge queue shrinks |
| By routine | Merged, first-pass and fix counts per `routine=`, with the prompt SHAs of PRs that needed fixes | Compare a routine's numbers before and after a prompt change |

### Cost: GitHub Actions minutes (would be billed if private)

What the pipeline would cost to run on GitHub's side. Rubbley is public, so its Actions minutes aren't billed today, and the section is labelled *would be billed if private*. fiber is private and draws on the org's monthly allowance. The org is on GitHub Free: 2,000 standard Linux minutes a month, set as the `ACTIONS_MINUTE_BUDGET` repo variable (the script falls back to 2,000 when it's unset). The numbers matter if Rubbley ever goes private: healthy means Rubbley plus fiber stays under the budget.

| Metric | Meaning |
|---|---|
| Rubbley this week, by workflow | Minutes, under GitHub's billing rule, for runs created in the window |
| Rubbley month to date and projected | Minutes since the 1st, and that pace carried to the end of the month |
| Rubbley last 30 days | A rolling total, unaffected by where the month boundary falls |
| fiber month to date | fiber's minutes since the 1st under the same rule, or `n/a` when the token can't read fiber |
| Rubbley + fiber month projected, and within budget | Both repos' month-to-date pace carried to the end of the month, against `ACTIONS_MINUTE_BUDGET`. Above it means fiber's CI would stop for the rest of the month if Rubbley were private, unless the org has a spending limit above $0. `n/a` when fiber is unreadable |

GitHub's own billable-timing API now reports zero, so the script applies GitHub's billing rule itself. Each job is rounded up to a whole minute, then multiplied by 2 for Windows runners and 10 for macOS. Skipped jobs are free. It queries runs one day at a time, because a filtered query returns at most 1,000 runs, and skipped `@claude` and playtest runs would crowd the rest out.

Claude usage (the `/schedule` routines and the triage model) runs on the Claude subscription and isn't visible here.

## Limits

- **Routine runs aren't counted.** `/schedule` routines run as a person's account, and Actions can't see their run history. Their effect shows up indirectly, as PRs opened, triage verdicts and fix-up comments.
- **fiber's minutes show `n/a` in the workflow.** Its `GITHUB_TOKEN` can only read Rubbley. Run the script locally, as someone who can read fiber, to get fiber's minutes and the combined total.
- **Rework is approximate.** It counts reviews and fix-up pushes. It doesn't count follow-up PRs that fix the same thing.
- **Regressions depend on labelling.** The count is only as good as the `regression` label being applied when a bug is filed.
- **Quality numbers depend on logging.** A fix that nobody logs with `/log-fix` is invisible, and a fix logged after a PR's merge week raises later weeks' counts but not that week's first-pass yield.
- **Parsing depends on marker lines.** The triage and fix-up counts are read from the marker comment lines (`<!-- pr-triage v1 ... -->` and `<!-- pr-fixup v1 ... -->`). Changing either format means updating the script.
