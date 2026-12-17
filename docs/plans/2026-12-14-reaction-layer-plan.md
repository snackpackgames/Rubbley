# Reaction Layer and Body Animation Implementation Plan

> **For agentic workers:** Implement this plan task by task, committing after each task. Steps use checkbox (`- [ ]`) syntax for tracking. The usual executor is the pickup routine described in `docs/agents/afk-pipeline.md`. Each **Phase** below is one GitHub issue and one PR. Do only the phase your issue names.

**Goal:** every Character has a Reaction layer, the only presentation state machine, and a `Visual` pivot whose squash, stretch, swell, tremble, sway and Spin are driven by that layer. None of it touches physics.

**Architecture:** a plain `ReactionStack` class decides which Reactions are active and which one wins, from a shipped `ReactionCatalog`. A thin `ReactionLayer` node adapts it to the scene. A plain `BodyMotion` class turns the active Reactions into a world-space deformation using one shared damped spring, and a thin `ReactionBody` node writes it to the Character's `Visual` pivot every rendered frame. Gameplay never calls into body animation. Wiring the layer to gameplay is [the Reaction wiring plan](2026-12-14-reaction-wiring-plan.md), and the face is [the Floating Faces plan](2026-12-14-floating-faces-plan.md).

**Tech Stack:** Godot 4.7, GDScript, gdUnit4 through `scripts/test.sh`.

**Spec:** the map [Character animation: Floating Faces and body animation](https://github.com/snackpackgames/Rubbley/issues/57) and these closed tickets:
- [What Expressions and Reactions does the first set need?](https://github.com/snackpackgames/Rubbley/issues/60): the catalogue, and Spin's windup.
- [How are Reactions triggered, layered and interrupted?](https://github.com/snackpackgames/Rubbley/issues/63): the layer's rules, recorded in [ADR 0022](../adr/0022-reactions-generic-layer-fed-by-wiring-nodes.md).
- [How can Godot 4.7 do procedural squash, stretch, wobble and particle break-apart?](https://github.com/snackpackgames/Rubbley/issues/59): the `Visual` pivot, the spring, physics interpolation ([`docs/research/procedural-body-animation.md`](../research/procedural-body-animation.md)).
- [How should each Reaction's body animation and face timing feel?](https://github.com/snackpackgames/Rubbley/issues/220): every number in this plan, and the motion model of the prototype branch `prototype/reaction-feel` at `bd92c29` (`prototypes/reaction_feel/reaction_feel.gd`, functions `_step` and `_step_spin`). Read that file before writing `BodyMotion`. Port its maths, not its structure.
- [How do Grow and Hit sit with Rubbley's existing absorb pop and hit flash?](https://github.com/snackpackgames/Rubbley/issues/223): Grow restarts rather than stacking.
- [Which Repels play Pushed, and does a Spin deflect play Hit?](https://github.com/snackpackgames/Rubbley/issues/228): the Deflect Reaction and its place in the order.

**GDD:** implements **VISUALS → Characters → Reactions** and **VISUALS → Characters → Body Animation** in `docs/gdd/rubbley-gdd.md`.

## Global Constraints

- **Visual only** (ADR 0003, GDD *Body Animation*). Nothing here writes a `RigidBody3D`'s transform, scale, velocity or mass, or a `CollisionShape3D`. A `CollisionShape3D` is never placed under `Visual`.
- **Frame-driven.** `ReactionBody` steps in `_process`, and the `Visual` node has `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF`. It reads the body's pose with `get_global_transform_interpolated()`.
- **Randomness** (tremble, the Spin axis) comes from a `RandomNumberGenerator` seeded from the Character's `Rng` component through `Rng.seeded` (ADR 0018, style addition 4). Seed it with `source.randi()`.
- **Every number** lives in `ReactionCatalog` or `BodyMotionTuning` `.tres` files (ADR 0017), never in code. A test may build its own tuning with other values.
- **Names** use glossary terms verbatim: Reaction, Expression, Character, Deflect, Capture, Orbit.
- **Feature folder:** new code goes in `game/characters/` (ADR 0016), which ADR 0023 already names for faces. Tests mirror it in `test/unit/game/characters/`.
- Run `bash scripts/import.sh` after adding scripts or `class_name`s. Commit every new `.uid`. Every new `.tscn` gets a `uid=` header.

## Review Focus

1. **A rotated body.** Rubbley tumbles on every axis. A Hit along world +X must squash along world +X whatever the body's rotation is. Task 2.3's test pins this.
2. **Many Reactions at once.** Grow under Attracting while a Hit lands: their swells add up, the squash stays within the largest squash, and nothing goes NaN. Task 2.1's test pins it.
3. **A Character off screen** keeps counting time on its Reactions but leaves `Visual` alone. Back on screen it shows whatever is active, with no catch-up burst. Task 1.3 pins the counting and task 2.3 the pivot.
4. **A frozen body** (Anchored planet) has no velocity, so a Reaction that stretches along velocity must stay still rather than divide by zero. Task 2.1's test pins it.
5. **Replaying a Reaction while it is active**, such as Grow on every absorbed piece, restarts it. It never adds a second entry or a second swell. Tasks 1.2 and 2.1 pin it.

## Feel

1. **Reference:** prototype `prototype/reaction-feel` at `bd92c29`, the **subtle** lane on every page. That is the lane the maintainer chose in [How should each Reaction's body animation and face timing feel?](https://github.com/snackpackgames/Rubbley/issues/220). There is no `prototype/controller-aim` reference for this.
2. **Numbers:** Reaction lengths and order are in `game/characters/reactions/reaction_catalog.tres`. Every motion value is in `game/characters/body_motion/body_motion_tuning.tres`. The tables in tasks 1.1 and 2.1 list them.
3. **Guard:** `test/unit/shipped_values/reaction_feel_invariants_test.gd` keeps each shipped value inside the range the prototype offered for it, which is the list the maintainer picked from. The tables give each band. Where the prototype had no list, the band is stated with its source.
4. **Playtest:** this plan wires no gameplay, so in the Playtest Build the only visible change is Idle. Rubbley and every planet bob 0.015 R at 0.35 Hz and breathe 0.8% at 0.25 Hz. Check it reads as alive but calm on a phone, and that Rubbley's collisions and orbits feel exactly as before.

---

## Phase 1: The Reaction layer

### Task 1.1: Reactions, Expressions, causes and the catalogue

**Files:**
- Create: `game/characters/reactions/reaction.gd`, `game/characters/character_expression.gd`, `game/characters/reactions/reaction_cause.gd`, `game/characters/reactions/reaction_spec.gd`, `game/characters/reactions/reaction_catalog.gd`, `game/characters/reactions/reaction_catalog.tres`
- Test: `test/unit/game/characters/reactions/reaction_catalog_test.gd`, `test/unit/shipped_values/reaction_feel_invariants_test.gd`

**Interfaces:**
- Produces:
  - `class_name Reaction extends RefCounted` with `enum Id { IDLE, HIT, STUNNED, PULLED, PUSHED, CAPTURED, RELEASED, ORBITED, PULLING, ATTRACTING, CAST, SPIN, DEFLECT, GROW, BREAK_APART, HAPPY, SAD, SCARED, TALKING }` and `enum Band { GAMEPLAY, SCRIPT }`.
  - `class_name CharacterExpression extends RefCounted` (Godot already defines `Expression`) with `enum Id { NEUTRAL, HURT, STUNNED, STRAIN, SURPRISED, EFFORT, SPIN, EXCITED, HAPPY, SAD, SCARED, TALKING, DOOMED }`.
  - `class_name ReactionCause extends RefCounted`: `enum Kind { NONE, NODE, POINT, ALONG_MOVEMENT, UNFOCUSED, CAMERA }`. Fields `kind: Kind`, `node: Node3D`, `point: Vector3`, `strength := 1.0`. Static constructors `none()`, `of_node(node: Node3D)`, `at_point(point: Vector3)`, `along_movement()`, `unfocused()`, `camera()`, and `with_strength(strength: float) -> ReactionCause`, which returns self. `strength` scales a Reaction's opening impulse (Hit uses it). `is_live() -> bool` is false for a `NODE` cause whose node has been freed.
  - `class_name ReactionSpec extends Resource`: `@export var reaction: Reaction.Id`, `priority: int`, `default_length_s: float`, `held_by_gameplay: bool`, `expression: CharacterExpression.Id`, `settle_expression: CharacterExpression.Id`, `settle_after_s: float` (negative means it never settles), `default_gaze: ReactionCause.Kind`.
  - `class_name ReactionCatalog extends Resource`: `@export var specs: Array[ReactionSpec]`, `func spec(id: Reaction.Id) -> ReactionSpec`.

The shipped catalogue. Priorities follow ADR 0022's order, highest first: Break apart › Hit › Stunned › Deflect › Spin › Cast › Captured · Released › Pushed › Grow › Attracting · Pulled · Pulling › Orbited › Idle. Ties (·) share a priority. Happy, Sad, Scared and Talking are only ever played in the script band, where priority doesn't count, so give them Idle's priority. Lengths come from #220 and the bands from the prototype's value lists.

| Reaction | Priority | Default length | Held by gameplay | Expression → settles to | Default gaze | Band for the length |
|---|---|---|---|---|---|---|
| Break apart | 13 | 0.9 s (Rubbley's beat; [the break-apart plan](2026-12-14-break-apart-plan.md) overrides it per Character) | no | Doomed | the cause | 0.4–0.9 (the two #142 beats) |
| Hit | 12 | 0.5 | no | Hurt | the cause | 0.3–1.2 |
| Stunned | 11 | 1.5 | no | Stunned | unfocused | 1.0–3.0 |
| Deflect | 10 | 0.5 | no | Happy | the cause | 0.3–1.2 (Hit's list, the other face-only beat; #228 set no list) |
| Spin | 9 | 0.7 | no | Spin → Neutral at 0.55 s | along movement | windup 0.1 s + the release + the ease back |
| Cast | 8 | 0.25 | no | Effort | the cause | 0.25–0.6 |
| Captured | 7 | 0.6 | no | Surprised → Neutral at 0.6 s | the cause | 0.6–1.5 |
| Released | 7 | 0.5 | no | Excited | along movement | 0.5–1.2 |
| Pushed | 6 | 0.5 | no | Surprised | the cause | 0.3–1.2 |
| Grow | 5 | 0.4 | no | Excited | the cause | 0.4–1.0 |
| Attracting | 4 | 1.5 | yes | Strain | the cause | (held) |
| Pulled | 4 | 1.5 | yes | Strain | the cause | (held) |
| Pulling | 4 | 1.5 | yes | Strain | the cause | (held) |
| Orbited | 3 | 0.8 | no | Happy | the cause | 0.8–2.0 |
| Idle | 0 | 0 (never ends) | yes | Neutral | the cause | — |
| Happy, Sad, Scared, Talking | 0 | 1.5 | no | the same-named Expression | the cause | 1.0–2.5 (the prototype's hold list) |

Spin's 0.7 s is the prototype's `_length` for Spin (0.1 s windup + 0.45 s release + 0.15 s ease back), and its face settles to Neutral when the release ends (0.1 + 0.45 = 0.55 s). Its band is the sum of the release and ease-back bands in task 2.1.

- [ ] **Step 1: Write the failing tests.** `reaction_catalog_test.gd`:
  - `test_every_reaction_has_exactly_one_spec`: loads `reaction_catalog.tres`. Each `Reaction.Id` value appears once.
  - `test_priority_order_matches_adr_0022`: the ids sorted by descending priority, with ties grouped, equal `[[BREAK_APART], [HIT], [STUNNED], [DEFLECT], [SPIN], [CAST], [CAPTURED, RELEASED], [PUSHED], [GROW], [ATTRACTING, PULLED, PULLING], [ORBITED]]`, then everything at 0.
  - `test_deflect_shows_happy_and_spin_settles_to_neutral`.

  `reaction_feel_invariants_test.gd` (new, `extends GdUnitTestSuite`): `test_shipped_reaction_lengths_sit_in_their_bands` asserts every band in the table above.
- [ ] **Step 2: Run them.** `bash scripts/test.sh test/unit/game/characters/reactions/reaction_catalog_test.gd` fails because the classes are missing.
- [ ] **Step 3: Implement the five scripts and author `reaction_catalog.tres`** with the table's values.
- [ ] **Step 4: Run both test files.** They pass.
- [ ] **Step 5: Commit.** `feat(characters): add the Reaction catalogue`

### Task 1.2: The Reaction stack

**Files:**
- Create: `game/characters/reactions/reaction_stack.gd`, `game/characters/reactions/active_reaction.gd`
- Test: `test/unit/game/characters/reactions/reaction_stack_test.gd`

**Interfaces:**
- Consumes: task 1.1.
- Produces:
  - `class_name ActiveReaction extends RefCounted`: `id: Reaction.Id`, `band: Reaction.Band`, `cause: ReactionCause`, `elapsed_s: float`, `length_s: float`, `held: bool`, `order: int` (a counter that rises with every play or hold), `func expression(catalog: ReactionCatalog) -> CharacterExpression.Id` (it applies the settle once `elapsed_s >= settle_after_s`).
  - `class_name ReactionStack extends RefCounted`:
    - `func _init(catalog: ReactionCatalog)`
    - `func play(id: Reaction.Id, cause: ReactionCause, length_s := -1.0, band := Reaction.Band.GAMEPLAY) -> ActiveReaction`
    - `func hold(id: Reaction.Id, cause: ReactionCause, band := Reaction.Band.GAMEPLAY) -> ActiveReaction`
    - `func release(id: Reaction.Id, band := Reaction.Band.GAMEPLAY) -> void`
    - `func set_idle_cause(cause: ReactionCause) -> void`
    - `func advance(delta_s: float) -> Array[ActiveReaction]`, which returns the entries that ended this step
    - `func winner() -> ActiveReaction`, which is never null: Idle when nothing else is active
    - `func active() -> Array[ActiveReaction]`, every active entry including Idle, oldest first
    - `func is_active(id: Reaction.Id) -> bool`

Rules from ADR 0022:
- There is one entry per (id, band) pair. Playing or holding a pair that is already active restarts it: `elapsed_s` goes to 0, the cause and length are replaced, and `order` rises. It never adds a second entry.
- `length_s < 0` means the spec's default length.
- A played entry ends when `elapsed_s >= length_s`, unless it is held.
- `hold` keeps the entry until `release`. Its `elapsed_s` keeps counting, so a single-beat body motion plays once.
- `release` of a pair that isn't active does nothing.
- The winner is any `SCRIPT` entry first, the newest by `order`. Otherwise it is the highest-priority `GAMEPLAY` entry, with the newest winning a tie. Otherwise it is Idle.
- Idle is permanent and can't be released. Its cause defaults to `ReactionCause.none()`.

- [ ] **Step 1: Write the failing tests.** These go in `reaction_stack_test.gd`, using the shipped catalogue:
  - `test_idle_wins_when_nothing_is_active`
  - `test_higher_priority_wins`: Pushed then Hit, and Hit then Pushed, are both won by Hit.
  - `test_newest_wins_a_tie`: Captured then Released is won by Released.
  - `test_played_reaction_ends_after_its_default_length`: Hit is still active after 0.49 s and gone after 0.51 s, and `advance` returns it in the step that ends it.
  - `test_length_override`: Stunned played for 3.0 s is still active at 2.9 s.
  - `test_ending_hands_back_to_held`: hold Attracting, play Cast, and after 0.3 s Attracting wins.
  - `test_held_reaction_never_ends_until_released`: hold Pulling, and it's still active after 60 s. Release it, and Idle wins.
  - `test_replay_restarts_rather_than_stacking`: play Grow, advance 0.3 s, play Grow again. There is one Grow entry with `elapsed_s == 0`, active at 0.39 s after the replay and gone at 0.41 s.
  - `test_deflect_beats_spin_and_loses_to_stunned`
  - `test_script_band_beats_gameplay`: script Sad then gameplay Break apart is won by Sad.
  - `test_newest_script_call_wins_regardless_of_priority`: script Break apart then script Happy is won by Happy.
  - `test_script_and_gameplay_entries_are_separate`: gameplay Hit plus script Hit gives two entries, and releasing the script one leaves the gameplay one.
  - `test_expression_settles`: held Captured shows Surprised at 0.59 s and Neutral at 0.61 s.
- [ ] **Step 2: Run them.** `bash scripts/test.sh test/unit/game/characters/reactions/reaction_stack_test.gd` fails.
- [ ] **Step 3: Implement `ActiveReaction` and `ReactionStack`.**
- [ ] **Step 4: Run them.** They pass.
- [ ] **Step 5: Commit.** `feat(characters): add the Reaction stack and its priority rules`

### Task 1.3: The ReactionLayer node

**Files:**
- Create: `game/characters/reactions/reaction_layer.gd`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn` (Anchored planets inherit it)
- Test: `test/unit/game/characters/reactions/reaction_layer_test.gd`

**Interfaces:**
- Consumes: task 1.2.
- Produces: `class_name ReactionLayer extends Node`
  - `@export var catalog: ReactionCatalog`, `@export var body: Node3D` (the Character's body), `@export var on_screen: VisibleOnScreenNotifier3D`
  - `signal started(active: ActiveReaction)`: every play and hold, restarts included. Body motion reads it to fire impulses.
  - `signal ended(active: ActiveReaction)`
  - `signal winner_changed(active: ActiveReaction)`
  - `func play(id: Reaction.Id, cause: ReactionCause = null, length_s := -1.0, band := Reaction.Band.GAMEPLAY) -> void`. A null cause means `ReactionCause.none()`.
  - `func hold(id: Reaction.Id, cause: ReactionCause = null, band := Reaction.Band.GAMEPLAY) -> void`
  - `func release(id: Reaction.Id, band := Reaction.Band.GAMEPLAY) -> void`
  - `func set_idle_cause(cause: ReactionCause) -> void`
  - `func winner() -> ActiveReaction`, `func active() -> Array[ActiveReaction]`, `func expression() -> CharacterExpression.Id` (the winner's)
  - `func is_on_screen() -> bool`: true when `on_screen` is null (tests), otherwise `on_screen.is_on_screen()`

It advances the stack in `_process`, whether or not it's on screen ("tracked but drives nothing", ADR 0022). After each change it emits `winner_changed` if the winner's (id, band, order) differs.

Scenes: add a `ReactionLayer` node and a `VisibleOnScreenNotifier3D` named `OnScreen` to `rubbley.tscn` and `planet.tscn`. Size `OnScreen`'s AABB to the body's radius plus a face: a cube of half-size 2.5 × the collider radius, centred on the body. Wire `catalog` to `reaction_catalog.tres` and `body` to the root.

- [ ] **Step 1: Write the failing tests.** These go in `reaction_layer_test.gd`, using a bare `Node3D` as the body and no `on_screen`:
  - `test_play_emits_started_and_winner_changed`
  - `test_ended_fires_when_a_played_reaction_runs_out`: drive time with `await await_millis(...)`, or call `_process(delta)` directly.
  - `test_reactions_keep_time_while_off_screen`: with a stub notifier reporting off screen, Hit still ends after 0.5 s.
  - `test_rubbley_and_planet_scenes_have_a_wired_layer`: instantiate both scenes and assert `catalog`, `body` and `on_screen` are set.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it, then edit both scenes.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(characters): give Rubbley and planets a Reaction layer`

---

## Phase 2: Body animation

### Task 2.1: BodyMotion and its tuning

**Files:**
- Create: `game/characters/body_motion/body_motion.gd`, `game/characters/body_motion/body_motion_tuning.gd`, `game/characters/body_motion/body_motion_tuning.tres`
- Modify: `test/unit/shipped_values/reaction_feel_invariants_test.gd`
- Test: `test/unit/game/characters/body_motion/body_motion_test.gd`

**Interfaces:**
- Consumes: `ActiveReaction`, `Reaction.Id`.
- Produces: `class_name BodyMotion extends RefCounted`
  - `func _init(tuning: BodyMotionTuning, rng: RandomNumberGenerator, phase: float)`. `phase` offsets Idle's bob and breathe per Character, as the prototype's `c.lane` does. Give it `rng.randf() * TAU`.
  - `func start(active: ActiveReaction, axis: Vector3) -> void`: the opening impulse of a Reaction that just started or restarted. `axis` is a unit vector on the Play Plane, in world space, or `Vector3.ZERO` when there is none.
  - `func step(delta_s: float, time_s: float, active: Array[ActiveReaction], axes: Dictionary[Reaction.Id, Vector3]) -> void`. `axes` holds this frame's axis for the Reactions that stretch along one (see below).
  - `func deform() -> Basis`: world-space sway × the volume-kept stretch along the current axis × the uniform swell and breathe.
  - `func offset() -> Vector3`: world-space Stunned drift, tremble and Idle bob, in units of R. The node multiplies it by the radius.
  - `func swell() -> float`: the uniform size factor (swell × breathe), which the face uses for the visual radius.
  - `func squash() -> float`: the spring's current value, for tests.

Port the model from the prototype's `_step`. One squash spring `s` (>0 stretches along the axis, <0 squashes) and one swell spring `u` share the same stiffness and damping, and use semi-implicit Euler. `s` is clamped to [−largest squash, largest squash × the largest-stretch multiple]. The stretch is `R · diag(1/√st, 1/√st, st) · R⁻¹` with `st = 1 + s + wobble`, where R turns local Z onto the axis. Effects from every active Reaction add up: the `s` targets, the `u` targets above 1, and the tremble amplitudes. Tremble uses the rate of its largest contributor. The axis is the one from the most recently started Reaction that has one.

| Reaction | What it does (t = `elapsed_s`) | Axis |
|---|---|---|
| Idle (always) | bob `idle_bob_r · sin(TAU · idle_bob_hz · time + phase)` on Y; breathe `1 + idle_breathe · sin(TAU · idle_breathe_hz · time + 1.3 · phase)` | — |
| Hit | on start: `s_vel -= hit_squash_impulse_per_s · cause.strength`, wobble restarts. Wobble is `hit_wobble · exp(−hit_wobble_decay_per_s · t) · sin(TAU · hit_wobble_hz · t)`, added to `st` | from the cause toward the body |
| Stunned | sway angle `deg_to_rad(stunned_sway_deg) · sin(TAU · stunned_sway_hz · t) · env`, applied as `Basis(UP, 0.5 · sway) · Basis(camera_back, sway)`; drift `stunned_drift_r · env` on a circle at half the sway rate. `env` fades in over `stunned_fade_in_s` and out over the last `stunned_fade_out_s` of `length_s` | — |
| Pulled / Pulling | `s` target `stretch · smoothstep(0, ease_in_s, t)`, tremble `tremble_r · that same factor` at `tremble_hz` | toward the cause |
| Pushed | on start `s_vel -= pushed_squash_impulse_per_s`; `s` target `−pushed_held_squash` | from the source toward the body |
| Captured | `s` target `captured_stretch · smoothstep(0, captured_ease_in_s, t)` | along the body's velocity |
| Released | `s` target `released_stretch · clamp(1 − t / released_relax_s, 0, 1)`; on start `s = 0.6 · released_stretch` | along the body's velocity |
| Orbited | `u` target `1 + orbited_swell` | — |
| Attracting | `u` target `1 + attracting_swell`, tremble `attracting_tremble_r · clamp(t / attracting_tremble_ramp_s, 0, 1)` at `attracting_tremble_hz` | — |
| Cast | `u` target `1 + cast_pop` while `t < cast_pop_hold_s`, then 1 | — |
| Grow | `u` target `1 + grow_swell · smoothstep(0, grow_rise_s, t)` | — |
| Spin | task 3.1 | — |
| Deflect, Happy, Sad, Scared, Talking | no body motion of their own; Idle runs underneath | — |

Tremble works like the prototype's: every `1 / rate` seconds pick a new target `(randf_range(−1, 1), randf_range(−v, v), randf_range(−1, 1)) · amplitude`, where `v = tremble_vertical_share`, and chase it with `lerp(…, 1 − exp(−delta · tremble_chase_per_s))`. It is zero when the amplitude is zero.

`camera_back` is the camera's +Z axis. `BodyMotion` takes it as `var camera_back := Vector3.BACK`, which `ReactionBody` sets each frame.

`BodyMotionTuning` (`extends Resource`, `class_name BodyMotionTuning`). Each value, its shipped value from #220 and the prototype's subtle lane, and its band (the prototype's list):

| Export | Shipped | Band |
|---|---|---|
| `spring_stiffness` | 140 | 80–450 |
| `spring_damping` | 9 | 6–22 |
| `largest_squash` | 0.2 | 0.12–0.5 |
| `largest_stretch_multiple` | 1.5 | 1.5 (prototype constant) |
| `idle_bob_r` / `idle_bob_hz` | 0.015 / 0.35 | 0–0.08 / 0.2–0.8 |
| `idle_breathe` / `idle_breathe_hz` | 0.008 / 0.25 | 0–0.04 / 0.15–0.6 |
| `hit_squash_impulse_per_s` | 3 | 1.5–12 |
| `hit_wobble` / `hit_wobble_hz` / `hit_wobble_decay_per_s` | 0.03 / 5 / 5 | 0–0.15 / 3–10 / 3–12 |
| `stunned_sway_deg` / `stunned_sway_hz` / `stunned_drift_r` | 6 / 0.7 / 0.03 | 3–22 / 0.4–1.5 / 0–0.1 |
| `stunned_fade_in_s` / `stunned_fade_out_s` | 0.2 / 0.3 | prototype constants, pinned exactly |
| `pulled_stretch` / `pulled_ease_in_s` / `pulled_tremble_r` | 0.1 / 0.1 / 0.01 | 0.05–0.3 / 0.05–0.35 / 0–0.04 |
| `pulling_stretch` / `pulling_ease_in_s` / `pulling_tremble_r` | 0.06 / 0.1 / 0.005 | 0.03–0.22 / 0.05–0.35 / 0–0.02 |
| `pull_tremble_hz` | 30 | prototype default, pinned exactly |
| `pushed_squash_impulse_per_s` / `pushed_held_squash` | 3 / 0.05 | 1.5–8 / 0–0.15 |
| `captured_stretch` / `captured_ease_in_s` | 0.1 / 0.05 | 0.05–0.25 / 0.05–0.2 |
| `released_stretch` / `released_relax_s` | 0.18 / 0.4 | 0.1–0.35 / 0.2–1.0 |
| `orbited_swell` | 0.04 | 0.02–0.1 |
| `attracting_swell` / `attracting_tremble_r` / `attracting_tremble_hz` | 0.04 / 0.01 / 15 | 0.02–0.1 / 0.005–0.035 / 15–45 |
| `attracting_tremble_ramp_s` | 0.15 | prototype constant, pinned exactly |
| `cast_pop` / `cast_pop_hold_s` | 0.1 / 0.07 | 0.06–0.22 / 0.04–0.15 |
| `grow_swell` / `grow_rise_s` | 0.1 / 0.05 | 0.05–0.22 / 0.05–0.2 |
| `tremble_chase_per_s` / `tremble_vertical_share` | 60 / 0.3 | pinned exactly (#142, #220) |
| `spin_twist_deg` / `spin_twist_squash` / `spin_turns` / `spin_release_s` / `spin_ease_back_s` | 25 / 0.06 / 2 / 0.45 / 0.15 | 15–60 / 0.06 / 1–4 / 0.3–0.8 / 0.15–0.5 |
| `spin_brake_frames` / `spin_twist_frames` / `spin_hold_frames` | 2 / 3 / 1 (at 60 fps) | pinned exactly (#60) |

- [ ] **Step 1: Write the failing tests.** These go in `body_motion_test.gd`. Build a tuning in code with Idle's bob and breathe set to 0 unless a test says otherwise, and seed the RNG with 1. Hand-build `ActiveReaction`s.
  - `test_at_rest_the_deform_is_identity`
  - `test_hit_squashes_along_its_axis_and_keeps_volume`: start Hit along +X at strength 1 and step 0.05 s in 1/60 s steps. The X scale is below 1, Y and Z are above 1, and the determinant is 1 ± 1e-4.
  - `test_hit_strength_scales_the_squash`: strength 0.5 gives about half the peak `s` of strength 1 (±10%).
  - `test_squash_never_passes_the_largest_squash`: strength 100 leaves `squash() >= -0.2` on every step.
  - `test_stretch_never_passes_its_cap`: Released and Pulled together leave `squash() <= 0.3` on every step.
  - `test_effects_add_up`: Grow and Attracting active for 2 s settle `swell()` at 1.14 ± 0.005.
  - `test_replayed_grow_does_not_stack`: one Grow's peak `swell()`, compared with a Grow restarted at 0.03 s, differs by at most 0.01.
  - `test_released_stretch_relaxes_by_its_relax_time`: `s` target is 0 at t ≥ 0.4.
  - `test_tremble_keeps_to_its_vertical_share`: over 2 s of Attracting, `abs(offset().y)` never exceeds 0.3 × the largest horizontal offset seen plus 1e-6.
  - `test_stunned_sway_fades_in_and_out`: the sway angle is 0 at t = 0 and at t = `length_s`.
  - `test_a_reaction_with_no_axis_does_not_stretch`: Captured with axis `Vector3.ZERO` gives `squash()` of 0 and no NaN.

  In `reaction_feel_invariants_test.gd`, add `test_shipped_body_motion_values_sit_in_their_bands` with the table's bands.
- [ ] **Step 2: Run them.** `bash scripts/test.sh test/unit/game/characters/body_motion/body_motion_test.gd` fails.
- [ ] **Step 3: Implement `BodyMotionTuning`, author the `.tres`, then implement `BodyMotion`** (everything except Spin, which task 3.1 adds).
- [ ] **Step 4: Run both test files.** They pass.
- [ ] **Step 5: Commit.** `feat(characters): add procedural body motion`

### Task 2.2: The Visual pivot in Rubbley's and the planet's scenes

**Files:**
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn`, `game/bodies/planet/anchored_planet.tscn` (only if its inherited paths break)
- Test: `test/unit/game/characters/body_motion/visual_pivot_scene_test.gd`

Insert a `Visual` `Node3D` directly under each body, with `physics_interpolation_mode = 2` (Off):
- **Rubbley:** `Rubbley/Visual/Pop/Mesh`. `Pop` stays, because the absorb pop still scales it until [the Reaction wiring plan](2026-12-14-reaction-wiring-plan.md) deletes it. Repath every `NodePath` that pointed into `Pop` (`Mass.mesh`, `AbsorbPop.pivot`, any `RubbleyHitFlash` mesh).
- **Planet:** `Planet/Visual/Mesh`. `PlayPlaneBody.spin_visual` stays `Mesh`, so an Anchored planet's starting spin still turns the mesh under `Visual`. Repath `Targetable.glow_mesh`.

- [ ] **Step 1: Write the failing test.** `test_visual_sits_between_body_and_mesh`: for both scenes, `Visual` is a direct child of the root, the mesh is a descendant of `Visual`, and no `CollisionShape3D` is under `Visual`.
- [ ] **Step 2: Run it.** It fails.
- [ ] **Step 3: Edit the scenes.**
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. Every existing body, Mass, Targetable and shipped-values test still passes.
- [ ] **Step 5: Commit.** `refactor(bodies): put each Character's mesh under a Visual pivot`

### Task 2.3: ReactionBody drives the pivot

**Files:**
- Create: `game/characters/body_motion/reaction_body.gd`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn`
- Test: `test/unit/game/characters/body_motion/reaction_body_test.gd`

**Interfaces:**
- Consumes: `ReactionLayer` (task 1.3), `BodyMotion` (task 2.1).
- Produces: `class_name ReactionBody extends Node`
  - `@export var layer: ReactionLayer`, `@export var body: RigidBody3D`, `@export var visual: Node3D`, `@export var collider: CollisionShape3D`, `@export var tuning: BodyMotionTuning`, `@export var rng: Rng`
  - `func motion() -> BodyMotion`, which the face reads
  - `func visual_radius_m() -> float`: the collider's sphere radius × `motion().swell()`

Behaviour:
- On `layer.started`, call `motion.start(active, axis)` with the axis worked out from the table in task 2.1. "Toward the cause" uses the cause's position minus the body's, projected onto the Play Plane. "Along velocity" uses `body.linear_velocity`. A zero-length vector gives `Vector3.ZERO`.
- In `_process`, skip everything while `layer.is_on_screen()` is false, so `Visual` keeps its last pose. Otherwise step the motion with the layer's active list. Let `B` be `body.get_global_transform_interpolated().basis.orthonormalized()`. Write `visual.basis = B.inverse() * motion.deform() * B` and `visual.position = B.inverse() * (motion.offset() * radius)`. The deform is therefore applied in world space, after the body's own rotation.
- `camera_back` comes from `get_viewport().get_camera_3d()`, and stays `Vector3.BACK` when there is no camera.

Add a `ReactionBody` node to both scenes, wired to the layer, the root, `Visual`, `Collider`, the shipped tuning and `Rng`.

- [ ] **Step 1: Write the failing tests.** These go in `reaction_body_test.gd` and extend `SimulationTestSuite`, using the real `rubbley.tscn`:
  - `test_hit_squashes_along_world_x_on_a_rotated_body`: set Rubbley's basis to a 90° turn about Y and a 40° turn about X, freeze him, and play Hit with a cause at +X. After 0.05 s, `visual.global_basis` scales a world +X unit vector to less than 1 and a world +Z unit vector to more than 1.
  - `test_body_motion_never_touches_physics`: after Hit, Grow and Attracting over 1 s, the body's `scale`, the collider's `transform` and the sphere radius are unchanged.
  - `test_off_screen_leaves_the_pivot_alone`: with the layer reporting off screen, `visual.transform` doesn't change while Hit plays.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and wire both scenes.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(characters): drive the Visual pivot from the Reaction layer`

---

## Phase 3: Spin's body animation

### Task 3.1: The Spin windup, release and ease back

**Files:**
- Modify: `game/characters/body_motion/body_motion.gd`, `game/characters/body_motion/reaction_body.gd`
- Test: `test/unit/game/characters/body_motion/body_motion_spin_test.gd`, and add to `reaction_body_test.gd`

**Interfaces:**
- Produces, on `BodyMotion`:
  - `func spin_angle() -> float`: the current twist-plus-release angle in radians, 0 when not spinning
  - `func spin_axis() -> Vector3`: a unit vector picked at Spin start
  - `func spin_turns() -> float`: `spin_turns` from the tuning
  - `func orientation(body_basis: Basis) -> Basis`: the world orientation the mesh should show

The Floating Face's roll ([the Floating Faces plan](2026-12-14-floating-faces-plan.md), task 3.1) reads these.

From #60 and the prototype's `_step_spin`, with t = Spin's `elapsed_s` and frames at 60 fps:
- **On start:** pick `spin_axis` uniformly on the sphere from the RNG. Record `O0`, the body's world orientation now. The visual stops following the tumble, which is the brake.
- **Brake**, t < 2/60: angle 0.
- **Twist**, t < 5/60: angle `−twist · (t − 2/60) / (3/60)`. The `s` target is `−spin_twist_squash`.
- **Hold**, t < 6/60: angle `−twist`.
- **Release**, from t = 6/60: `k = clamp((t − 0.1) / spin_release_s, 0, 1)`, angle `−twist + (spin_turns · TAU + twist) · (1 − (1 − k)³)`. The `s` target goes back to 0.
- While those run, `orientation()` returns `Basis(spin_axis, angle) * O0`.
- **Ease back** over `spin_ease_back_s` after the release ends: slerp from the final spun orientation to the live `body_basis`.
- After that, and whenever Spin isn't active, `orientation()` returns `body_basis`.

`ReactionBody` then writes `visual.basis = B.inverse() * motion.deform() * motion.orientation(B)`. Task 2.3's formula is the case where `orientation(B) = B`. The Spin shield turns on at input in `RubbleySpin`. None of this delays it.

- [ ] **Step 1: Write the failing tests.** These go in `body_motion_spin_test.gd`, with the shipped tuning:
  - `test_brake_holds_still`: angle 0 at t = 1/60.
  - `test_twist_winds_against_the_spin`: angle `−deg_to_rad(25) · 2/3` ± 1e-4 at t = 4/60.
  - `test_hold_at_the_peak`: angle `−deg_to_rad(25)` at t = 5.5/60.
  - `test_release_ends_on_whole_turns`: angle `2 · TAU` ± 1e-4 at t = 0.55.
  - `test_ease_back_returns_to_the_body`: at t = 0.7, `orientation(B)` equals `B` ± 1e-4 for an arbitrary `B`.
  - `test_spin_axis_is_seeded`: two motions with RNGs seeded the same pick the same axis.

  In `reaction_body_test.gd`, add `test_spin_never_touches_the_body`: Rubbley's `angular_velocity` and basis follow the physics alone while Spin plays.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(characters): add Spin's windup and release to body motion`
