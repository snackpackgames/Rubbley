@AGENTS.md

## Claude Code

`.claude/settings.json` enables the `snackpackgames-claude-plugins` Godot skills and turns off `superpowers`, whose planning, TDD and worktree skills overlap the vendored skills in `.claude/skills/`. Cloud sessions don't add a repository's marketplace; if the Godot skills are missing, run `/plugin marketplace add snackpackgames/snackpackgames-claude-plugins` and `/plugin install snackpackgames-claude-plugins@snackpackgames`.

Hooks in `.claude/hooks/` enforce what used to be instructions: the Stop hook runs the formatter, lint and skills-mirror gates on files this branch changed and sends failures back before you finish; a PreToolUse hook blocks worktrees inside the repo (use a sibling, `../Rubbley-<suffix>`); in cloud sessions, SessionStart installs the pinned Godot and formatter. Deny rules block force-pushes, pushes to `main`, merging PRs and edits to the generated `.agents/skills/` mirror.
