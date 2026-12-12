# Issue tracker: GitHub

Issues and specs for this repo live as GitHub issues in `snackpackgames/Rubbley`. Use the `gh` CLI for all operations.

## Conventions

- **Create an issue**: `gh issue create --title "..." --body "..."`. Use a heredoc for multi-line bodies.
- **Read an issue**: `gh issue view <number> --json number,title,body,labels,comments`.
- **List issues**: `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'` with appropriate `--label` and `--state` filters.
- **Make an issue a sub-issue of a parent**: `gh issue create --parent <parent> ...`, or `gh issue edit <parent> --add-sub-issue <child>` afterwards (`gh` 2.94+). Older `gh`: `gh api --method POST repos/<owner>/<repo>/issues/<parent>/sub_issues -F sub_issue_id=<child-db-id>` (database id, as in **Blocking** below). Without sub-issues, put `Part of #<parent>` at the top of the child body.
- **Comment on an issue**: `gh issue comment <number> --body "..."`
- **Apply / remove labels**: `gh issue edit <number> --add-label "..."` / `--remove-label "..."`
- **Close**: `gh issue close <number> --comment "..."`

Infer the repo from `git remote -v`; `gh` does this automatically when run inside a clone.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external PRs as feature requests; `/triage` reads this flag.)_

When set to `yes`, PRs run through the same labels and states as issues, using the `gh pr` equivalents:

- **Read a PR**: `gh pr view <number> --comments` and `gh pr diff <number>` for the diff.
- **List external PRs for triage**: `gh api --paginate 'repos/{owner}/{repo}/pulls?state=open' --jq '.[] | select(.author_association | IN("OWNER","MEMBER","COLLABORATOR") | not) | {number, title, author: .user.login, author_association, labels: [.labels[].name]}'`.
- **Comment / label / close**: `gh pr comment`, `gh pr edit --add-label`/`--remove-label`, `gh pr close`.

GitHub shares one number space across issues and PRs, so a bare `#42` may be either: resolve with `gh pr view 42` and fall back to `gh issue view 42`.

## When a skill says "publish to the issue tracker"

Create a GitHub issue.

## When a skill says "fetch the relevant ticket"

Read it as in **Read an issue** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: a single issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body. `gh issue create --label wayfinder:map`.
- **Child ticket**: an issue linked to the map as a GitHub sub-issue (see **Make an issue a sub-issue of a parent**). Where sub-issues aren't enabled, add the child to a task list in the map body and put `Part of #<map>` at the top of the child body. Labels: `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Blocking**: GitHub's **native issue dependencies**, the canonical, UI-visible representation. Add an edge with `gh api --method POST repos/<owner>/<repo>/issues/<child>/dependencies/blocked_by -F issue_id=<blocker-db-id>`, where `<blocker-db-id>` is the blocker's numeric **database id** (`gh api repos/<owner>/<repo>/issues/<n> --jq .id`, _not_ the `#number` or `node_id`). GitHub reports `issue_dependencies_summary.blocked_by` (open blockers only, the live gate). Where dependencies aren't available, fall back to a `Blocked by: #<n>, #<n>` line at the top of the child body. A ticket is unblocked when every blocker is closed.
- **Frontier query**: list the map's open children (`gh issue list --state open`, scoped to the map's sub-issues / task list), drop any with an open blocker (`issue_dependencies_summary.blocked_by > 0`, or an open issue in the `Blocked by` line) or an assignee; first in map order wins.
- **Claim**: `gh issue edit <n> --add-assignee @me`, the session's first write.
- **Resolve**: `gh issue comment <n> --body "<answer>"`, then `gh issue close <n>`, then append a context pointer (gist + link) to the map's Decisions-so-far.
- **Research findings**: always a file, `docs/research/<slug>.md`, opening with `Researched YYYY-MM-DD for [ticket](link)`. It's written on a `research/<slug>` branch and merged through a docs-only PR, and the ticket gets one comment with the gist and a link to the file. A comment alone is never enough, even for a short answer. This overrides the vendored `/wayfinder` skill's throwaway, never-merged research branch ([Where research findings live in Rubbley](https://github.com/snackpackgames/Rubbley/issues/182)).

### Destination types and handoff

Every map declares one destination type as a `**Type:**` line under `## Destination`. The four types and their terminal artifacts are defined in [`afk-pipeline.md`](afk-pipeline.md); that table is the only definition.

- **Read a map's type**: `gh api repos/snackpackgames/Rubbley/issues/<map_number> --jq '.body' | grep '^\*\*Type:\*\*'`
- **Hand a finished map off**: `/wayfinder-handoff <map_number>`. It's gated on a declared type, all tickets closed, and no open decisions. It writes the plan, merges it to `main` **before** filing issues, wires `blocked_by` edges, applies the label, and leaves the map open.
- **Park fog**: a `wayfinder:parked` issue, `blocked_by` its trigger and **not** a sub-issue of the map. See [`afk-pipeline.md`](afk-pipeline.md#parking-the-fog).
- **Check an issue is genuinely takeable**: `gh api repos/snackpackgames/Rubbley/issues/<n>/dependencies/blocked_by --jq '[.[] | select(.state == "open")] | length'`. `0` means takeable. An issue with no dependencies returns `[]` and exits 0.

## Cloud sessions (Claude Code on the web)

<!-- Ported from snackpackgames/fiber documentation/agents/issue-tracker.md @ 2c0ed5b. Adapted for Rubbley; not kept in sync (see snackpackgames/agent-factory#1). -->

Claude Code cloud sessions reach GitHub through a proxy that allows the REST API but refuses GraphQL (`api.github.com/graphql` returns `403: GitHub GraphQL is not available from Claude Code sessions`). This is a platform restriction, not a repo or token permission, and no session setting lifts it. Local sessions use the developer's own `gh` login and aren't affected.

Most `gh` porcelain commands are built on GraphQL (`gh issue create/view/list/edit/close/comment`, `gh pr edit`), so in a cloud session use the GitHub MCP tools or `gh api` REST calls instead:

| Operation | REST equivalent |
|---|---|
| Create an issue | MCP `issue_write` (`method: create`), or `gh api repos/snackpackgames/Rubbley/issues -f title=... -f body=... -f 'labels[]=...'` |
| Read an issue | `gh api repos/snackpackgames/Rubbley/issues/<n>`; comments at `.../issues/<n>/comments` |
| Make it a sub-issue | `gh api --method POST repos/snackpackgames/Rubbley/issues/<parent>/sub_issues -F sub_issue_id=<child-db-id>` |
| Set the milestone | `gh api -X PATCH repos/snackpackgames/Rubbley/issues/<n> -F milestone=<milestone_number>` (list numbers with `gh api repos/snackpackgames/Rubbley/milestones`) |
| Add labels | `gh api -X POST repos/snackpackgames/Rubbley/issues/<n>/labels -f 'labels[]=...'` |
| Assign | `gh api -X POST repos/snackpackgames/Rubbley/issues/<n>/assignees -f 'assignees[]=<login>'` |
| Comment | MCP `add_issue_comment`, or `gh api repos/snackpackgames/Rubbley/issues/<n>/comments -f body=...` |
| Close | `gh api -X PATCH repos/snackpackgames/Rubbley/issues/<n> -f state=closed -f state_reason=completed` |
| Edit an issue or map body | `gh api -X PATCH repos/snackpackgames/Rubbley/issues/<n> -f body="$(cat <file>)"`, which replaces the whole body |
| Create a PR (only if `gh pr create` fails) | `gh api -X POST repos/snackpackgames/Rubbley/pulls -f title=... -f head=<branch> -f base=main -f body=...` |
| PR labels / assignee / milestone | Use the **issues** endpoints with the PR's number: `.../issues/<pr_number>/labels`, `/assignees`, and `-X PATCH .../issues/<pr_number> -F milestone=<n>`. `gh pr edit` is GraphQL-backed and fails |
| `blocked_by` links | The `gh api` calls under [Wayfinding operations](#wayfinding-operations) already use REST and work as written |
