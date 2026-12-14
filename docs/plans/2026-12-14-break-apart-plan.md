# Break Apart Implementation Plan

> **For agentic workers:** Implement this plan task by task, committing after each task. Steps use checkbox (`- [ ]`) syntax for tracking. The usual executor is the pickup routine described in `docs/agents/afk-pipeline.md`. Each **Phase** below is one GitHub issue and one PR. Do only the phase your issue names.

**Goal:** the Break apart Reaction looks the way it was approved. Rubbley rumbles through a desperate Doomed beat, then bursts while his face burns away. Planets (and, later, enemies) give a snappy pop. Both end in chunks, dust and a flash, and a held break pulses at full shake until it is released.

**Architecture:** two `BreakApartTuning` resources hold the two looks, and each body type's `BodyTuning` names its own. During the beat, `BodyMotion` adds the shake and the swell, and `FaceState` darts the pupils on Doomed. When the beat ends, or a held break is released, a `BreakApart` node hides the `Visual` pivot, dissolves the face in place and fires a one-shot burst scene. The burst scene is reparented to the level so it outlives the body. Nothing here frees the body, touches its collider or spawns physics bodies. When a Character is destroyed in play is gameplay, and is parked on the map. This plan builds on [the Reaction layer plan](2026-12-14-reaction-layer-plan.md) and [the Floating Faces plan](2026-12-14-floating-faces-plan.md).

**Tech Stack:** Godot 4.7, GDScript, `GPUParticles3D` with a `CPUParticles3D` fallback, gdUnit4 through `scripts/test.sh`.

**Spec:** the map [Character animation: Floating Faces and body animation](https://github.com/snackpackgames/Rubbley/issues/57) and these closed tickets:
- [Build the break-apart effect](https://github.com/snackpackgames/Rubbley/issues/142): every value below, from the prototype branch `prototype/break-apart` at `e28c3e2` (`prototypes/break_apart/break_apart.gd`, `face.gdshader`).
- [How can Godot 4.7 do procedural squash, stretch, wobble and particle break-apart?](https://github.com/snackpackgames/Rubbley/issues/59): one-shot GPU particles, the Compatibility limits and the Adreno 3xx fallback ([`docs/research/procedural-body-animation.md`](../research/procedural-body-animation.md), section 5).
- [How are Reactions triggered, layered and interrupted?](https://github.com/snackpackgames/Rubbley/issues/63): a held Break apart pops only on release ([ADR 0022](../adr/0022-reactions-generic-layer-fed-by-wiring-nodes.md)).

**GDD:** implements **VISUALS → Characters → Body Animation** ("Breaking apart is the biggest moment…") in `docs/gdd/rubbley-gdd.md`.

## Global Constraints

- **Particles only, visual only** (map standing decision). The burst spawns no physics bodies. Nothing here frees the body or changes its collider.
- **The emitter outlives the body.** At burst time it is reparented to the body's parent with `local_coords = false`, and it frees itself on `finished`.
- **Phone renderers:** `GPUParticles3D` on Mobile and Compatibility, with the `CPUParticles3D` twin used when `RenderingServer.get_video_adapter_name()` matches `Adreno` followed by a 3xx model number. No trails, sub-emitters, `emit_particle()`, attractors or particle collision. Emission placement comes from the process material's sphere shape only.
- **Randomness** comes from the Character's `Rng` component.
- **Every number** lives in a `BreakApartTuning` `.tres` (ADR 0017).
- Run `bash scripts/import.sh` after adding scripts, scenes or `class_name`s. Commit every new `.uid`. Every new `.tscn` gets a `uid=` header.

## Not in this plan

- **No gameplay trigger.** Nothing in play destroys a Character yet. Rubbley's minimum Mass is undecided, and planets and enemies can't be destroyed. Until one does, Break apart is played only by scripts and tests. The maintainer chose not to add a debug trigger, so the feel stays approved by the #142 prototype.
- **Compatibility pipeline warm-up** and the phone cost of several bursts at once stay with the map's parked off-screen culling and draw-call budget question.

## Review Focus

1. **Released mid-beat.** A held break released before its beat has run still bursts once, at once, with no second burst when the beat time passes. Task 2.2 pins it.
2. **The body is freed during the dissolve**, for example by a future gameplay owner. The face and burst have already been moved out and finish on their own, with no error. Task 2.2 pins it.
3. **Scaling with radius.** A planet of radius 8 bursts with chunk size, emission radius and dust size × 8 and speed × √8. Task 2.1 pins it.
4. **Break apart restarted while it is already bursting** does nothing more. Task 2.2 pins it.
5. **A Character with no face.** Every shipped Character has one, so a missing face skips the dissolve without error. Task 1.2 pins it.

## Feel

1. **Reference:** prototype `prototype/break-apart` at `e28c3e2`, approved over two rounds in [Build the break-apart effect](https://github.com/snackpackgames/Rubbley/issues/142). There is no `prototype/controller-aim` reference.
2. **Numbers:** `game/bodies/rubbley/rubbley_break_apart_tuning.tres` (rumble then burst) and `game/characters/break_apart/character_break_apart_tuning.tres` (snappy pop, used by planets). The table in task 1.1 lists them.
3. **Guard:** `test/unit/shipped_values/reaction_feel_invariants_test.gd` gains `test_shipped_break_apart_values_sit_in_their_bands`. The bands are the prototype's value lists where it had them, and exact pins for the shared constants.
4. **Playtest:** nothing in the Playtest Build triggers Break apart yet, so there is nothing to check in play. The PR body says so, and links #142's prototype for the approved look.

---

## Phase 1: The Doomed beat and the face dissolve

### Task 1.1: BreakApartTuning and the per-type default length

**Files:**
- Create: `game/characters/break_apart/break_apart_tuning.gd`, `game/characters/break_apart/character_break_apart_tuning.tres`, `game/bodies/rubbley/rubbley_break_apart_tuning.tres`
- Modify: `game/bodies/body_tuning.gd` (add `@export var break_apart: BreakApartTuning`), `game/bodies/rubbley/rubbley_tuning.tres`, `game/bodies/planet/planet_tuning.tres`, `game/characters/reactions/reaction_layer.gd` (add `func set_default_length(id: Reaction.Id, length_s: float) -> void`, used when `play` is given no length), `test/unit/shipped_values/reaction_feel_invariants_test.gd`
- Test: `test/unit/game/characters/break_apart/break_apart_tuning_test.gd`

**Interfaces:**
- Produces: `class_name BreakApartTuning extends Resource` with `enum FaceDissolve { BURN, POP }` and the exports below.

| Export | Rubbley | Planets | Band |
|---|---|---|---|
| `beat_s` | 0.9 | 0.4 | 0.4–0.9 (#142's two) |
| `shake_r` | 0.14 | 0.09 | 0.09–0.14 |
| `swell` | 0.15 | 0.08 | 0.08–0.15 |
| `face_dissolve` | BURN | POP | — |
| `dissolve_s` | 0.3 | 0.3 | pinned exactly |
| `pop_face_grow` | 1.6 | 1.6 | pinned exactly |
| `chunk_count` | 28 | 20 | 20–28 |
| `chunk_size_r` | 0.18 | 0.18 | pinned exactly |
| `scatter_speed_m_per_s` (at radius 1) | 8 | 12 | 8–12 |
| `chunk_lifetime_s` | 1.0 | 0.7 | 0.4–2.2 (the prototype's list) |
| `shake_rate_hz` / `shake_chase_per_s` / `shake_vertical_share` | 30 / 60 / 0.3 | same | pinned exactly |
| `shake_ramp_from` | 0.35 | 0.35 | pinned exactly |
| `held_pulse_low` / `held_pulse_rad_per_s` | 0.8 / 7 | same | pinned exactly |
| `pupil_dart_reach` / `pupil_dart_ease_per_s` | 0.35 / 20 | same | pinned exactly |
| `emission_radius_r` | 0.6 | 0.6 | pinned exactly |
| `spread_deg` / `flatness` | 180 / 0.6 | same | pinned exactly |
| `start_speed_min` | 0.5 | 0.5 | pinned exactly |
| `chunk_scale_min` / `chunk_scale_max` / `shrink_from` | 0.6 / 1.4 / 0.6 | same | pinned exactly |
| `dust_count` / `dust_grey_blend` / `dust_speed_share` / `dust_scale_from` / `dust_alpha` / `dust_lifetime_share` | 10 / 0.55 / 0.3 / 0.4 / 0.7 / 0.8 | same | pinned exactly |
| `flash_scale` / `flash_s` | 1.6 / 0.12 | same | pinned exactly |

`dust_grey` is the prototype's `Color(0.85, 0.82, 0.78)`, held as a pinned export. Each break-apart node calls `layer.set_default_length(BREAK_APART, tuning.beat_s)` in `_ready`.

- [ ] **Step 1: Write the failing tests.**
  - `test_rubbley_and_planets_name_their_break_apart`: Rubbley's `BodyTuning.break_apart.face_dissolve == BURN`, and the planet's is `POP`.
  - `test_set_default_length_changes_an_unspecified_play`: after `set_default_length(BREAK_APART, 0.4)`, `play(BREAK_APART)` ends at 0.4 s.
  - The bands test.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and author both `.tres` files.**
- [ ] **Step 4: Run them.** They pass.
- [ ] **Step 5: Commit.** `feat(characters): add the two break-apart tunings`

### Task 1.2: Shake, swell, darting pupils and the dissolve

**Files:**
- Modify: `game/characters/body_motion/body_motion.gd` (add `func set_break_apart(tuning: BreakApartTuning)`), `game/characters/faces/face_state.gd`, `game/characters/faces/floating_face.gd`, `game/characters/faces/floating_face.gdshader`
- Test: `test/unit/game/characters/break_apart/break_apart_beat_test.gd`

From #142, with t the Break apart entry's `elapsed_s`, `p = clamp(t / beat_s, 0, 1)` and `R` the visual radius:
- **Shake** (added to `BodyMotion.offset()`): like tremble, a new random target every `1 / shake_rate_hz` s, `(randf_range(−1, 1), randf_range(−v, v), randf_range(−1, 1)) · amp`, chased at `shake_chase_per_s`. The amplitude is `shake_r · lerp(shake_ramp_from, 1, p)`. While held past the beat, it is `shake_r · lerp(held_pulse_low, 1, 0.5 + 0.5 · sin(held_pulse_rad_per_s · t))`. The Floating Face rides it, because the face's centre includes the pivot's offset.
- **Swell:** the `u` target gains `swell · p`, held at `swell` when held past the beat.
- **Pupils:** while the winner is Break apart, `FaceState` picks a new gaze target every 1/60 s, uniform in [−1, 1]² × `pupil_dart_reach`, and eases toward it at `pupil_dart_ease_per_s`.
- **Dissolve:** `FloatingFace` gains `func dissolve(mode: BreakApartTuning.FaceDissolve, duration_s: float, grow: float) -> void`. It freezes the face's position and basis where they are. From then on the face reads nothing from its layer, body or reaction body, which may already be freed. Over `duration_s` it drives the shader's `dissolve` from 0 to 1.
  - **BURN:** shader mode 1. Noise holes eat the face, with a hot orange rim. The noise and rim come from the prototype's `face.gdshader` (`value_noise` at 14 and 37, weights 0.7 and 0.3, edge `n − dissolve · 1.1`, rim `smoothstep(0, 0.08, edge)` toward `burn_color` (1.0, 0.55, 0.15)). Hold `burn_color` as a shader uniform at that value.
  - **POP:** shader mode 2. Alpha fades by `1 − dissolve` while the quad scales from 1 to `grow`.
  - At the end the face hides.

- [ ] **Step 1: Write the failing tests.**
  - `test_shake_ramps_over_the_beat`: with Rubbley's tuning, the mean |offset| over the first 0.1 s is below the mean over the last 0.1 s of the beat.
  - `test_held_break_pulses_between_80_and_100_percent`: over 3 s held, the amplitude stays within [0.8, 1.0] × `shake_r`.
  - `test_swell_reaches_its_maximum_at_the_end_of_the_beat`
  - `test_doomed_pupils_dart`: the gaze changes on most frames and stays within the reach.
  - `test_burn_dissolve_hides_the_face_after_0_3_s`
  - `test_pop_dissolve_grows_the_face_to_1_6`
  - `test_a_character_with_no_face_skips_the_dissolve`
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(characters): add the Doomed beat and the face dissolve`

---

## Phase 2: The burst

### Task 2.1: The burst scene

**Files:**
- Create: `game/characters/break_apart/break_apart_burst.gd`, `game/characters/break_apart/break_apart_burst.tscn`
- Test: `test/unit/game/characters/break_apart/break_apart_burst_test.gd`

**Interfaces:**
- Produces: `class_name BreakApartBurst extends Node3D`
  - `func fire(tuning: BreakApartTuning, radius_m: float, color: Color, use_cpu: bool) -> void`
  - `signal finished`. Once it has fired, it frees itself after `finished`.
  - `static func needs_cpu_particles(adapter_name: String) -> bool`: true for `Adreno` followed by a model number from 300 to 399.

The scene holds a chunk emitter, a dust emitter and a flash, each with a GPU and a CPU twin built from the same settings (`CPUParticles3D.convert_from_particles()` is acceptable). `fire()` sets everything from the tuning. `R` is `radius_m`, and `s = sqrt(radius_m)`.
- **Chunks:** `one_shot`, `explosiveness = 1`, `local_coords = false`, `amount = chunk_count`, `lifetime = chunk_lifetime_s`. Emission is a sphere of `emission_radius_r · R`. Spread is `spread_deg`, flatness `flatness`, no gravity. Initial velocity runs from `start_speed_min · scatter_speed · s` to `scatter_speed · s`, and is damped to rest by the end of the lifetime. Each chunk gets a random angle about Y, a scale from `chunk_scale_min` to `chunk_scale_max`, and a scale curve that shrinks to 0 over the last `1 − shrink_from` of life. The draw pass is a `SphereMesh` of radius `chunk_size_r · R`, height 1.6 × that, 5 radial segments and 2 rings, with a `StandardMaterial3D` in `color` at roughness 0.9.
- **Dust:** `dust_count` soft billboard quads in `color.lerp(dust_grey, dust_grey_blend)`. Speed is `dust_speed_share ×` the chunk speed. Scale goes from `dust_scale_from` to 1, alpha fades from `dust_alpha` to 0, and the lifetime is `dust_lifetime_share × chunk_lifetime_s`.
- **Flash:** an unshaded sphere of radius `R` that scales to `flash_scale` and fades out over `flash_s`.
- **Shadows:** every piece has `cast_shadow` off.

- [ ] **Step 1: Write the failing tests.**
  - `test_needs_cpu_particles_only_on_adreno_3xx`: "Adreno (TM) 306" and "Adreno 330" are true. "Adreno 610", "Mali-G52" and "" are false.
  - `test_burst_scales_with_radius`: `fire` at radius 8 sets the chunk mesh radius to 0.18 × 8, the emission sphere to 0.6 × 8 and the top speed to 12 × √8, using the planet tuning.
  - `test_burst_frees_itself_after_finishing`: run it headless with the CPU twin and `await` `finished`, then the node is freed.
  - `test_counts_and_lifetimes_come_from_the_tuning`
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Build the scene and script.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run them.** They pass.
- [ ] **Step 5: Commit.** `feat(characters): add the break-apart burst`

### Task 2.2: The BreakApart node on Rubbley and planets

**Files:**
- Create: `game/characters/break_apart/break_apart.gd`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn`
- Test: `test/unit/game/characters/break_apart/break_apart_test.gd`

**Interfaces:**
- Consumes: `ReactionLayer` (`started`, `ended`, `set_default_length`), `ReactionBody` (`motion()`, `visual_radius_m()`), `FloatingFace.dissolve`, `BreakApartBurst`.
- Produces: `class_name BreakApart extends Node`
  - `@export var layer: ReactionLayer`, `@export var reaction_body: ReactionBody`, `@export var visual: Node3D`, `@export var face: FloatingFace` (may be null), `@export var tuning: BreakApartTuning`, `@export var color: Color`
  - `signal burst_finished`, for the future gameplay owner that frees the body. It is emitted when the burst's `finished` fires, if this node still exists.
  - `func has_burst() -> bool`

Behaviour:
- In `_ready`, pass `tuning` to `reaction_body.motion().set_break_apart(...)` and call `layer.set_default_length(BREAK_APART, tuning.beat_s)`.
- When a Break apart entry ends (`layer.ended`, whether played out or released while held), burst once:
  - hide `visual`
  - reparent the face to the body's parent, keeping its global transform, so it outlives the body. Then call `face.dissolve(tuning.face_dissolve, tuning.dissolve_s, tuning.pop_face_grow)`. The face frees itself when the dissolve ends.
  - instance `break_apart_burst.tscn`, reparent it to the body's parent at the body's global position, and `fire(tuning, reaction_body.visual_radius_m(), color, BreakApartBurst.needs_cpu_particles(RenderingServer.get_video_adapter_name()))`
- Later Break apart plays or ends do nothing.
- `color` is set in each scene to the body material's albedo: `rubbley_material.tres` for Rubbley, `planet_material.tres` for planets.

- [ ] **Step 1: Write the failing tests.** These go in `break_apart_test.gd`, using shipped scenes in a level-like parent:
  - `test_played_break_bursts_after_its_beat`: a planet bursts at 0.4 s, and Rubbley at 0.9 s.
  - `test_held_break_bursts_only_on_release`: hold for 3 s with no burst, release, and it bursts once.
  - `test_release_mid_beat_bursts_once`: hold, release at 0.2 s, and it bursts once with no second burst at 0.9 s.
  - `test_burst_hides_the_visual_and_keeps_the_collider`
  - `test_burst_survives_the_body_being_freed`: free the body right after the burst. The `BreakApartBurst` still emits `finished` and frees itself, and the face finishes its dissolve, with no error.
  - `test_replaying_after_the_burst_does_nothing`
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and wire both scenes.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/check.sh` and `bash scripts/test.sh unit`. Both pass.
- [ ] **Step 5: Commit.** `feat(characters): break Characters apart`
