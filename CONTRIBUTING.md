# Contributing

## Branches

Branch from `main`, one branch per issue or closely related set of changes. **AI agents always use a topic-prefixed branch**, never a personal branch and never an auto-generated codename like `claude/charming-faraday-37tkyg`. Humans may also use `<username>/<short-description>`.

Topic prefixes:

- `feat/`: new features, systems and tooling: `feat/platform-services-seam`
- `fix/`: bug fixes: `fix/seeded-gameplay-rng`
- `docs/`: documentation-only changes, including handoff plans: `docs/chapter-terms`
- `research/`: research findings and spikes: `research/godot-stage-restore`
- `prototype/`: throwaway feel prototypes: `prototype/controller-aim`
- `chore/`: maintenance with no behaviour change

If the work is tied to a GitHub issue, put the issue number at the start of the slug: `feat/140-wayfinder-handoff`. Slugs are kebab-case, five words at most, and never a single generic word like `misc` or `updates`.

## Pull requests

Open every PR with its metadata set, either in the `gh pr create` call or immediately after with `gh pr edit`:

- **Assignee**: the dev driving the work (`--assignee @me`).
- **Labels**: one or more topic labels that describe the change (`documentation`, `game mechanic`, `visuals`, `workflow`, `bug`). A PR that came out of a wayfinder ticket also gets that ticket's type label (`wayfinder:research`, `wayfinder:grilling`, `wayfinder:prototype`, `wayfinder:task`). Run `gh label list` to see the full set.
- **Linked issues**: name each issue the PR came from and link it. Use `Closes #<n>` for an open issue the PR completes; GitHub then lists it under Development and closes it on merge. Use `Refs #<n>` for an issue that is already closed or stays open, such as a wayfinder ticket that was resolved before its ADR PR.
- **Milestone**: the same milestone as the linked issue, if it has one.

Before you finish, check the metadata with `gh pr view <n> --json assignees,labels,milestone,closingIssuesReferences`.
