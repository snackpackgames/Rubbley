# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Label in mattpocock/skills | Label in our tracker | Meaning                                  |
| -------------------------- | -------------------- | ---------------------------------------- |
| `needs-triage`             | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`               | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent`          | `ready-for-agent`    | Fully specified, ready for an AFK agent  |
| `ready-for-human`          | `ready-for-human`    | Requires human implementation            |
| `wontfix`                  | `wontfix`            | Will not be actioned                     |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

This repo uses the canonical names as-is. If you introduce a differently-named label in GitHub later, update the right-hand column to match.

## Regressions

`regression` isn't a triage role: it marks a bug that a recent merge caused. Whoever applies it, whether a person, a triage session or a routine, also adds the PR whose merge caused the bug to the issue body, so the weekly factory metrics report can count escaped defects against agent-authored work:

```
<!-- regression-source v1 pr=#N -->
Introduced by #N
```

If the source PR isn't known yet, apply the label anyway and add the line once it's found. The format is defined in [`human-fix.md`](human-fix.md#regression-source-v1-where-an-escaped-defect-came-from), and `scripts/human_fix.py` reads it back.
