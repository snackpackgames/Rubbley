# AGENTS.md

Guidance for coding agents working in this repository.

## Project Overview

Rubbley is a 2.5D top-down physics action-puzzle game: the player stays centered while the level scrolls, and fights by manipulating gravity with three moves (Attract, Repel, Spin). Touch-first, with controller and mouse + keyboard schemes.

Rubbley is built in **Godot 4.7, GDScript only**. The project lives at the repo root (`project.godot`, game code under `game/`), pinned to the version in `.godot-version`; all new work goes there. The Unity 2019.4 prototype (orbit/attractor physics in `unity/Assets/Scripts/`, a toon shader, debug scenes) sits in `unity/` as frozen reference until it's retired. Treat the Unity code as reference for behaviour to port, not as architecture to preserve. Godot project decisions are recorded as ADRs in `docs/adr/`; new ones get settled through `/wayfinder` maps.

## Godot tooling

`source scripts/env.sh` finds the pinned Godot and exports `GODOT_BIN` (`--install` downloads it into `.tools/`). Run `scripts/import.sh` after adding a scene, script or `class_name`, so the `.godot/` cache and `.uid` files are up to date. New `.tscn` files need a `uid=` in their header; the editor writes one on save, and a headless import does not.

Run `scripts/check.sh` before every commit: it runs the compiler, formatter and lint gates that CI requires on every PR, and `--fix` applies the formatter. A Stop hook already runs the formatter and lint on the scripts you changed whenever you finish a turn; `check.sh` adds the compile and whole-project gates. Run tests only through `scripts/test.sh`: with no argument it runs both gdUnit4 suites, or pass `unit` (headless, for the red-green loop), `input` (opens a window) or a path under `test/`. Physics tests extend `SimulationTestSuite` and step with `await step_seconds(s)`. GDScript follows the official style guide plus the additions in [`docs/agents/gdscript-style.md`](docs/agents/gdscript-style.md); read it before writing GDScript.

## Game design

The GDD is the source of truth for design intent. Read [`docs/gdd/rubbley-gdd.md`](docs/gdd/rubbley-gdd.md) before planning or building any gameplay feature. It is a snapshot of the Google Doc linked in its header; when the user says the GDD changed, re-export it with the command in that header and commit the refresh.

The GDD has open sections (Concept Art, level structure brainstorming), and its Narrative and Visuals sections are early sketches. Surface those gaps as questions for the user; design answers come from them.

## Planning workflow

Big features and the Godot migration are planned with `/wayfinder`: a map issue labelled `wayfinder:map` on GitHub, with decision tickets as sub-issues. One ticket per session. Tracker mechanics live in `docs/agents/issue-tracker.md`. A finished map is handed off with `/wayfinder-handoff`, which follows `docs/agents/afk-pipeline.md` and writes implementation plans into `docs/plans/`.

## AFK implementation pipeline

Finished maps become merged code without a human at the keyboard: map → `/wayfinder-handoff` → plans in `docs/plans/` → `ready-for-agent` issues → the pickup routine implements one per run → PR triage → agent-merge. [`docs/agents/afk-pipeline.md`](docs/agents/afk-pipeline.md) defines the handoff; the routines read their prompts from `docs/agents/` on `main`, listed in [`docs/agents/cloud-routines.md`](docs/agents/cloud-routines.md).

Human fixes to agent work are tracked ([`docs/agents/human-fix.md`](docs/agents/human-fix.md)). After you push a fix to an `agent-authored` PR, open a follow-up that fixes merged agent work, or apply a playtest's change requests, offer to run `/log-fix`.

`docs/research/` holds dated evidence. Whenever it disagrees with the GDD, an ADR or a plan, those win.

## Pull requests

Before opening or updating a PR, follow the metadata checklist in [`CONTRIBUTING.md`](CONTRIBUTING.md): assignee, labels, linked issues, milestone.

## Skills

Skills from `mattpocock/skills` and `theclaymethod/unslop` are vendored in `.claude/skills/` and pinned in `skills-lock.json`. Update them with `npx skills update -p`; add more with `npx skills add <repo> -a claude-code --copy -s <skill>`. `.claude/skills/` is the only source: `.agents/skills/` is a generated mirror for other agents. After changing a skill, run `scripts/check.sh --fix` to refresh the mirror.

## Agent skills

A skill that edits `CLAUDE.md`'s `## Agent skills` section (such as `setup-matt-pocock-skills`) edits this section instead.

### Issue tracker

Issues, specs, and wayfinder maps live in GitHub Issues for `snackpackgames/Rubbley`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default canonical labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `GLOSSARY.md` at the repo root plus `docs/adr/`, both created lazily by `/domain-modeling`. See `docs/agents/domain.md`.
