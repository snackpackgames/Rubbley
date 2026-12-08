@AGENTS.md

## Claude Code setup

Two plugins are enabled in `.claude/settings.json`: `superpowers` and `snackpackgames-claude-plugins` (Godot 4 skills such as `godot-2d-physics`, `godot-input-handling`, `godot-camera-systems`). If they are missing from the session's skill list, have the user run:

```
/plugin marketplace add snackpackgames/snackpackgames-claude-plugins
/plugin install superpowers@claude-plugins-official
/plugin install snackpackgames-claude-plugins@snackpackgames
```
