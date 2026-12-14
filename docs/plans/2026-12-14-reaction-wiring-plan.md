# Reaction Wiring Implementation Plan

> **For agentic workers:** Implement this plan task by task, committing after each task. Steps use checkbox (`- [ ]`) syntax for tracking. The usual executor is the pickup routine described in `docs/agents/afk-pipeline.md`. Each **Phase** below is one GitHub issue and one PR. Do only the phase your issue names.

**Goal:** Rubbley and planets react to play. Gameplay components signal what happened, and one wiring node per Character type turns those signals into Reactions on its `ReactionLayer`. Rubbley's absorb pop gives way to Grow.

**Architecture:** this follows ADR 0022. Gameplay state stays in its components (`RubbleyMoves`, `RubbleySpin`, `RubbleyMass`, `GravityBody`, `Targetable`, `Stunnable`), and each gains the signals it lacks. Two new pieces report what physics alone can't: a `ContactReporter` component (contacts and their speed) and a plain `CaptureTracker` class that `GravitySystem` feeds (Captured, Released, Orbited). `RubbleyReactionWiring` and `PlanetReactionWiring` connect a type's components to its layer. The layer never reads physics, and gameplay never waits on animation. This plan builds on [the Reaction layer plan](2026-12-14-reaction-layer-plan.md) and [the Floating Faces plan](2026-12-14-floating-faces-plan.md).

**Tech Stack:** Godot 4.7, GDScript, Jolt, gdUnit4 through `scripts/test.sh`.

**Spec:** the map [Character animation: Floating Faces and body animation](https://github.com/snackpackgames/Rubbley/issues/57) and these closed tickets:
- [What Expressions and Reactions does the first set need?](https://github.com/snackpackgames/Rubbley/issues/60): who plays what, when, and where it looks.
- [How are Reactions triggered, layered and interrupted?](https://github.com/snackpackgames/Rubbley/issues/63): wiring nodes, held versus played, and Idle gaze ([ADR 0022](../adr/0022-reactions-generic-layer-fed-by-wiring-nodes.md)).
- [How should each Reaction's body animation and face timing feel?](https://github.com/snackpackgames/Rubbley/issues/220): Hit's 1 m/s floor and 10 m/s full strength, and the 8 m gaze range.
- [How do Grow and Hit sit with Rubbley's existing absorb pop and hit flash?](https://github.com/snackpackgames/Rubbley/issues/223): delete the absorb pop. The hit flash stays, unchanged and outside the layer.
- [What do the gaze range and the Captured trigger measure?](https://github.com/snackpackgames/Rubbley/issues/224): gaze is measured surface to surface. It also defines the Captured, Released and Orbited triggers (ADR 0018, amended).
- [Which Repels play Pushed, and does a Spin deflect play Hit?](https://github.com/snackpackgames/Rubbley/issues/228): Pushed on every Character a Repel reaches, no Hit for Rubbley during Spin, and Deflect.

**GDD:** implements **VISUALS → Characters → Reactions** in `docs/gdd/rubbley-gdd.md`, and gives presentation to **GAMEPLAY → Moveset** (Attract, Repel, Spin) without changing it.

## Global Constraints

- **Gameplay is unchanged.** New signals and notifications are added beside existing behaviour. No force, impulse, Stamina cost, damage or timing changes. Every existing simulation and shipped-values test must pass unmodified, apart from the tests task 3.2 deletes with the absorb pop.
- **Call down, signal up** (ADR 0016). A component calls another body's component only through a group query, as `RubbleyMoves._stun_around` already does with `Stunnable`. Wiring nodes only connect to and call into their own scene.
- **Every number** lives in `game/characters/reactions/reaction_wiring_tuning.tres` (ADR 0017).
- **Names** use glossary terms: Capture, Captured, Released, Orbit, Orbited, Deflect, Repel Pulse, Gravity Ripple, Targeted Repel, Gravity Well, Anchored Body.
- Run `bash scripts/import.sh` after adding scripts or `class_name`s, and commit the `.uid` files.

## Not in this plan

These are parked on the map, each waiting on the issue that makes it buildable:
- **Enemies** don't exist yet, so nothing plays Pulled, and no enemy wiring node is written.
- **Nothing stuns Rubbley or planets** yet. Rubbley's wiring accepts an optional `Stunnable` so Stunned works the day one is added.
- **Nothing in play breaks a Character apart** yet (Rubbley's minimum Mass is undecided).
- **Happy, Sad, Scared and Talking** are script-only.

## Review Focus

1. **A contact during Spin.** Rubbley plays neither Hit nor anything else for it, while the other Character still plays its own Hit. An Anchored contact during Spin isn't a Deflect. Task 3.1's tests pin all three.
2. **A Gravity Ripple or Repel Pulse reaching an Anchored planet** makes it play Pushed even though it doesn't move. A Targeted Repel on it does too. Task 4.1's tests pin it.
3. **Absorbing a stream of Debris during Attract** restarts Grow on every piece, with no stacking. The swell stays near 0.1, and Attracting's Strain face holds. Task 3.2's test pins it.
4. **A Capture that never completes a lap** plays Captured and later Released, but never Orbited. Breaking the radius band alone doesn't fire Released. Task 2.1's tests pin it.
5. **A body freed while it is a Reaction's cause** (absorbed Debris, a level unloading). Nothing errors. The face plan's fallback covers gaze, and the wiring must not hold freed nodes. Task 3.1's test pins it.

## Feel

1. **Reference:** `prototype/reaction-feel` at `bd92c29`, the subtle lane (#220). Triggers come from #60, #224 and #228. There is no `prototype/controller-aim` reference for the presentation. The moves themselves are unchanged.
2. **Numbers:** `ReactionWiringTuning` (`idle_gaze_range_m` 8, `hit_min_speed_m_per_s` 1, `hit_full_speed_m_per_s` 10). Everything else comes from the Reaction layer and face plans' resources.
3. **Guard:** `test/unit/shipped_values/reaction_feel_invariants_test.gd` gains `test_shipped_wiring_values_are_pinned`. #220 offered no list for them, so the test pins all three exactly.
4. **Playtest:** in the Playtest Build, on a phone, play the sandbox and check each of these reads:
   - Bump a planet gently, then hard. Both squash and show Hurt, the hard one more. A graze under 1 m/s shows nothing.
   - Spin into a body. Rubbley shows Happy for half a second and the body bounces, with no Hurt on him.
   - Attract on yourself and on a planet. Rubbley strains, swells slightly and trembles. The planet strains toward him.
   - Absorb Debris during Attract. Each piece gives a small pulse of swell. **Check that a single piece's 0.1 swell still reads on a phone. If it doesn't, retune Grow's swell, and don't bring the pop back** (#223).
   - Fire each Repel. Rubbley pops with Effort. Every planet it reaches, Anchored or not, flinches Surprised away from it.
   - Fall into a planet's Capture. Rubbley stretches Surprised, the planet smiles once he has done a lap, and leaving the Orbit flings him out Excited.
   - Planets look at Rubbley when he is within 8 m of their surface. Rubbley looks at what he's aiming at, otherwise at whatever is closing on him, otherwise ahead.

---

## Phase 1: Gameplay signals and contacts

### Task 1.1: Signals from Rubbley's moves, Spin and Mass

**Files:**
- Modify: `game/bodies/rubbley/rubbley_moves.gd`, `game/bodies/rubbley/rubbley_spin.gd`, `game/bodies/rubbley/rubbley_mass.gd`, `game/gravity/gravity_body.gd`, `game/bodies/targetable.gd`
- Test: add to `test/unit/game/bodies/rubbley/` (the existing moves, Spin and Mass tests, or new `rubbley_move_signals_test.gd`), `test/unit/game/bodies/targetable_test.gd`

**Interfaces:**
- Produces:
  - `RubbleyMoves`:
    - `signal attract_started(target: Targetable)` (null when Attracting on self) and `signal attract_ended`. These cover self and Targeted Attract only. Attract into empty space places a Gravity Well.
    - `signal gravity_well_placed(at: Vector3)`
    - `func aim_target() -> Targetable`: the glowing body under this tick's aim, resolved as `_repel` resolves it, or null
  - `RubbleySpin`:
    - `signal fired`: when `fire()` returns true
    - `signal deflected(other: RigidBody3D)`: once per bounced body per tick, whichever of the two bounces
  - `RubbleyMass`: `signal absorbed(mass_kg: float, at: Vector3)`, where `at` is the piece's position. This replaces the one-argument signal. Update `RubbleyAbsorbPop._on_absorbed` to take both arguments until task 3.2 deletes it.
  - `GravityBody`: `signal repelled(from: Vector3)` and `func note_repelled(from: Vector3) -> void`, which emits it.
  - `Targetable`: `signal attract_held(by: Node3D)` and `signal attract_released`, with `func note_attract_started(by: Node3D)` and `func note_attract_ended()`.

Behaviour, with no change to any existing force:
- **Repel Pulse and Gravity Ripple:** call `note_repelled(centre)` on every `GravityBody` (the `GravityBody.GROUP`) whose body lies within the radius on the Play Plane. Frozen bodies are included. Rubbley is excluded from his own Pulse, as `_push_away` spares him.
- **Targeted Repel:** call `note_repelled(rubbley.global_position)` on the target's `gravity_body`, whether or not it is frozen (#228).
- **Targeted Attract:** call `note_attract_started(rubbley_body)` on start and `note_attract_ended()` on end, including the end when Stamina runs out.

- [ ] **Step 1: Write the failing tests.** Drive the moves with `injected_frame` as the existing moves tests do:
  - `test_attract_on_self_signals_start_and_end`
  - `test_targeted_attract_tells_the_target`: the target's `attract_held` fires with Rubbley's body, and `attract_released` fires when Stamina runs out.
  - `test_gravity_well_placed_signals_its_point`
  - `test_ripple_tells_every_body_it_reaches_including_anchored`: an Anchored planet and a free planet inside the radius both get `repelled`, and a planet outside it doesn't.
  - `test_pulse_does_not_tell_rubbley`
  - `test_targeted_repel_on_an_anchored_planet_tells_it`
  - `test_spin_signals_fired_and_each_deflect_once`: two bodies inside the shield give two `deflected` in the first tick. A frozen body inside gives none.
  - `test_absorbed_carries_the_pieces_position`
  - `test_aim_target_is_the_glowing_body_under_the_aim`
- [ ] **Step 2: Run them.** `bash scripts/test.sh test/unit/game/bodies` fails.
- [ ] **Step 3: Implement the signals and notifications.**
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes, including every shipped-values feel test.
- [ ] **Step 5: Commit.** `feat(bodies): signal moves, deflects, absorbs and repels for Reactions`

### Task 1.2: ContactReporter

**Files:**
- Create: `game/bodies/contact_reporter.gd`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn` (`contact_monitor = true`, `max_contacts_reported = 8` on the planet body)
- Test: `test/unit/game/bodies/contact_reporter_test.gd`

**Interfaces:**
- Produces: `class_name ContactReporter extends Node`
  - `@export var body: RigidBody3D`
  - `signal contacted(other: Node3D, relative_speed_m_per_s: float, direction: Vector3)`. `direction` is the unit vector from `other` toward `body` on the Play Plane.
  - `static func of(physics_body: Node3D) -> ContactReporter`: a registry filled in `_enter_tree` and emptied in `_exit_tree`
  - `func note_contact(other: Node3D, relative_speed_m_per_s: float, direction: Vector3) -> void`, which emits `contacted`

Behaviour:
- Record each tick's pre-contact velocity, as `RubbleyMass` does (`_velocities_before`, `_velocity_before`). On `body_entered`, compute the relative speed of the two bodies from their pre-contact velocities and emit.
- A frozen body (an Anchored planet) may get no `body_entered` from Jolt. So a reporter on a frozen body ignores its own `body_entered`. A reporter whose contact is with a frozen body calls `ContactReporter.of(other).note_contact(body, speed, −direction)` when that reporter exists. Each contact therefore reaches each Character exactly once.

- [ ] **Step 1: Write the failing tests.** These extend `SimulationTestSuite`, with shipped scenes:
  - `test_reports_relative_speed`: Rubbley at 6 m/s into a still free planet gives both reporters a contact at 6 ± 0.5 m/s.
  - `test_anchored_planet_hears_its_contacts_once`: Rubbley into an Anchored planet gives exactly one `contacted` on the planet.
  - `test_direction_points_from_other_to_body`
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and add a `Contacts` node to both scenes.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(bodies): report contacts and their speed`

---

## Phase 2: Capture tracking

### Task 2.1: CaptureTracker and the capture assist's engagement

**Files:**
- Create: `game/gravity/capture_tracker.gd`
- Modify: `game/gravity/capture_assist.gd`, `game/gravity/gravity_system.gd`, `game/gravity/gravity_body.gd`
- Test: `test/unit/game/gravity/capture_tracker_test.gd`, add to `test/unit/game/gravity/capture_assist_test.gd`, and create `test/unit/game/gravity/capture_signals_test.gd`

**Interfaces:**
- Produces:
  - `CaptureAssist.engaged_primaries() -> PackedInt32Array`: for each body in the last `forces()` call, the index of the primary whose assist force it got, or −1. It is filled where `forces()` already decides `primary` and the speed check passes.
  - `class_name CaptureTracker extends RefCounted`:
    - `func _init(tuning: GravityTuning)`
    - `func track(engaged_primary: Variant, primary_capture_radius_m: float, offset_to_current: Vector3) -> CaptureTracker.Event`. `engaged_primary` is any object key (the system passes a `GravityBody`) or null.
    - `enum Event { NONE, CAPTURED, RELEASED, ORBITED }`
    - `func current_primary() -> Variant`
  - `GravityBody`:
    - `signal captured(primary: GravityBody)`, `signal released(primary: GravityBody)`, `signal orbited_by(other: GravityBody)`
    - `note_captured(primary)`, `note_released(primary)`, `note_orbited_by(other)`, which emit them

Rules from #224:
- **Captured:** when nothing is captured and the assist engages a primary, the tracker fires Captured once and adopts that primary. It starts a fresh `Orbit` predicate (`Orbit.new(tuning, capture_radius)`).
- **While captured:** feed `Orbit.track(offset_to_current)` every tick.
  - **Orbited** fires once per Capture, when `is_in_orbit()` first turns true.
  - **Released** fires when the offset's length on the Play Plane exceeds `capture_radius × tuning.orbit_radius_multiple`. Then the tracker forgets the primary.
  - Breaking the radius band (which `Orbit` handles by restarting its count) fires nothing.
- **Another primary** engaging the body while it is still captured is ignored until Released.
- **`GravitySystem`** keeps one `CaptureTracker` per capturable `GravityBody`, in a `Dictionary[GravityBody, CaptureTracker]` with entries for freed bodies dropped. Each tick, after computing forces, it calls `track(...)` and routes the event: `note_captured` or `note_released` on the body, and `note_orbited_by(body)` on the primary.

- [ ] **Step 1: Write the failing tests.**
  - `capture_tracker_test.gd` uses a hand-fed offset path round a primary of Capture Radius 20 with the shipped `GravityTuning`:
    - `test_captured_fires_once_when_the_assist_engages`
    - `test_orbited_fires_after_a_lap_and_only_once`
    - `test_released_fires_on_leaving_the_outer_bound_even_without_a_lap`
    - `test_breaking_the_band_fires_nothing`
    - `test_a_second_primary_is_ignored_until_released`
  - In `capture_assist_test.gd`, add `test_reports_which_primary_engaged`: a slow body inside the radius reports the primary's index, and a fast body reports −1.
  - `capture_signals_test.gd` extends `SimulationTestSuite`, with shipped Rubbley, an Anchored planet and the `capture_feel_test.gd` set-up: `test_rubbley_is_captured_then_the_planet_is_orbited`. Within the scenario, Rubbley's `GravityBody` emits `captured` with the planet, then the planet's emits `orbited_by` with Rubbley.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it.**
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes, and `capture_feel_test.gd` is unchanged and green.
- [ ] **Step 5: Commit.** `feat(gravity): track Captures and signal Captured, Released and Orbited`

---

## Phase 3: Rubbley's wiring

### Task 3.1: RubbleyReactionWiring

**Files:**
- Create: `game/characters/reactions/reaction_wiring_tuning.gd`, `game/characters/reactions/reaction_wiring_tuning.tres`, `game/characters/reactions/character_radius.gd`, `game/bodies/rubbley/rubbley_reaction_wiring.gd`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `test/unit/shipped_values/reaction_feel_invariants_test.gd`
- Test: `test/unit/game/bodies/rubbley/rubbley_reaction_wiring_test.gd`

**Interfaces:**
- Consumes: phase 1 and 2 signals, `ReactionLayer`.
- Produces:
  - `class_name ReactionWiringTuning extends Resource`: `idle_gaze_range_m := 8.0`, `hit_min_speed_m_per_s := 1.0`, `hit_full_speed_m_per_s := 10.0`
  - `class_name CharacterRadius extends RefCounted`: `static func of(body: Node3D) -> float`, the radius of the body's first `CollisionShape3D` child with a `SphereShape3D`, or 0
  - `class_name RubbleyReactionWiring extends Node`, with exports `layer`, `moves`, `spin`, `mass`, `contacts: ContactReporter`, `gravity_body`, `body`, `stunnable: Stunnable` (optional, null today), `tuning: ReactionWiringTuning`

Mapping (#60, ADR 0022, #220, #224, #228):

| Signal | Call |
|---|---|
| `contacts.contacted(other, speed, dir)` | If `spin.is_spinning()`, nothing. If `speed < hit_min_speed_m_per_s`, nothing. Otherwise `play(HIT, of_node(other).with_strength(min(speed / hit_full_speed_m_per_s, 1)))` |
| `spin.deflected(other)` | `play(DEFLECT, of_node(other))` |
| `spin.fired` | `play(SPIN, along_movement())` |
| `moves.gravity_well_placed(at)`, `repel_pulse_fired(at, _)`, `gravity_ripple_fired(at, _)` | `play(CAST, at_point(at))` |
| `moves.targeted_repel_fired(target)` | `play(CAST, of_node(target.body()))` |
| `moves.attract_started(target)` | `hold(ATTRACTING, of_node(target.body()) if target else of_node(body))` |
| `moves.attract_ended` | `release(ATTRACTING)` |
| `mass.absorbed(_, at)` | `play(GROW, at_point(at))` |
| `gravity_body.captured(primary)` | `play(CAPTURED, of_node(primary.body))` |
| `gravity_body.released(_)` | `play(RELEASED, along_movement())` |
| `stunnable.stunned(duration)` | `play(STUNNED, unfocused(), duration)` |

**Idle gaze**, each `_process`, set through `set_idle_cause`, in this order:
1. `moves.aim_target()`, when there is one.
2. Otherwise, the nearest body closing on Rubbley within `idle_gaze_range_m`. This is any `GravityBody` other than Rubbley whose surface gap (centre distance on the Play Plane − both `CharacterRadius` values) is at most the range, and whose relative velocity points toward him (`(v_other − v_rubbley) · (p_rubbley − p_other) > 0`).
3. Otherwise `along_movement()`.

`RubbleyHitFlash` is untouched (#223).

- [ ] **Step 1: Write the failing tests.** These go in `rubbley_reaction_wiring_test.gd`. Use the real `rubbley.tscn`, emit the component signals directly where physics isn't the point, and read `layer.winner()` and `layer.active()`:
  - `test_contact_plays_hit_scaled_by_speed`: 5 m/s gives Hit with strength 0.5. 15 m/s gives strength 1.
  - `test_slow_contact_plays_nothing`: 0.9 m/s.
  - `test_no_hit_while_spinning`: fire Spin, then a 6 m/s contact gives no Hit.
  - `test_deflect_plays_happy_over_spin`: Spin then `deflected` makes Deflect win with Happy, and Spin wins again after 0.5 s.
  - `test_anchored_contact_during_spin_is_not_a_deflect`: a contact without `deflected` leaves Spin winning.
  - `test_attract_holds_until_released`
  - `test_each_cast_plays_cast_at_its_point`
  - `test_captured_and_released`
  - `test_idle_looks_at_the_aim_target_first`, `test_idle_looks_at_a_closing_body_within_8m_of_surface`, `test_idle_ignores_a_receding_body`, `test_idle_falls_back_to_movement`
  - `test_freed_cause_does_not_error`: Grow's cause is a point. Hit's cause node is freed mid-Reaction, and stepping 1 s raises no error.

  Extend `reaction_feel_invariants_test.gd` with `test_shipped_wiring_values_are_pinned`.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and add the node to `rubbley.tscn`.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(rubbley): wire Rubbley's Reactions`

### Task 3.2: Delete the absorb pop

**Files:**
- Delete: `game/bodies/rubbley/absorb_pop.gd`, `game/bodies/rubbley/rubbley_absorb_pop.gd`, `game/bodies/rubbley/absorb_pop_tuning.gd`, `game/bodies/rubbley/absorb_pop_tuning.tres` (and their `.uid`), and their tests under `test/unit/game/bodies/rubbley/`
- Modify: `game/bodies/rubbley/rubbley.tscn` (remove the `AbsorbPop` node and the `Pop` pivot, so the mesh is `Visual/Mesh`, and repath `Mass.mesh` and anything else that pointed into `Pop`), `test/unit/shipped_values/shipped_tuning_invariants_test.gd` (remove the `AbsorbPopTuning` branch and `_check_absorb_pop_tuning`)
- Test: add to `rubbley_reaction_wiring_test.gd`

#223 settled this. Grow replaces the pop, so `Visual` has one writer.

- [ ] **Step 1: Write the tests.**
  - `test_rubbley_has_one_visual_writer`: `rubbley.tscn` has no `RubbleyAbsorbPop` node, and the mesh's parent is `Visual`.
  - `test_absorb_stream_holds_the_swell_without_stacking` extends `SimulationTestSuite`. Hold Attract on self and absorb a piece every 0.1 s for 1 s. `ReactionBody.motion().swell()` never exceeds 1.1 + 0.1 × 0.3 (the spring's overshoot) + the Attracting swell of 0.04, and the winner's Expression stays Strain.
- [ ] **Step 2: Run them.** The first fails while the pop is still in the scene.
- [ ] **Step 3: Delete the files and nodes** listed above. Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/check.sh` and `bash scripts/test.sh unit`. Both pass, and `grep -rn "AbsorbPop" game test` finds nothing.
- [ ] **Step 5: Commit.** `refactor(rubbley): let Grow replace the absorb pop`

---

## Phase 4: The planet's wiring

### Task 4.1: PlanetReactionWiring

**Files:**
- Create: `game/bodies/planet/planet_reaction_wiring.gd`
- Modify: `game/bodies/planet/planet.tscn`, `game/input/move_input_service.gd` (add `func rubbley() -> Node3D` returning the registered body, if no getter exists)
- Test: `test/unit/game/bodies/planet/planet_reaction_wiring_test.gd`

**Interfaces:**
- Consumes: `GravityBody.repelled`, `orbited_by`, `Targetable.attract_held` and `attract_released`, `ContactReporter.contacted`, `ReactionWiringTuning`, `CharacterRadius`.
- Produces: `class_name PlanetReactionWiring extends Node`, with exports `layer`, `gravity_body`, `targetable`, `contacts`, `body`, `tuning`.

| Signal | Call |
|---|---|
| `contacts.contacted(other, speed, dir)` | If `speed < hit_min_speed_m_per_s`, nothing. Otherwise `play(HIT, of_node(other).with_strength(min(speed / hit_full_speed_m_per_s, 1)))`. Planets play Hit whether or not Rubbley is spinning (#228). |
| `gravity_body.repelled(from)` | `play(PUSHED, at_point(from))` |
| `targetable.attract_held(by)` | `hold(PULLING, of_node(by))` |
| `targetable.attract_released` | `release(PULLING)` |
| `gravity_body.orbited_by(other)` | `play(ORBITED, of_node(other.body))` |

**Idle gaze:** use `of_node(rubbley)` when the registered Rubbley's surface is within `idle_gaze_range_m` of the planet's (centre distance on the Play Plane − both `CharacterRadius` values). Otherwise `none()`, which the face turns into its slow look-around.

- [ ] **Step 1: Write the failing tests.** These go in `planet_reaction_wiring_test.gd`, using shipped `planet.tscn` and `anchored_planet.tscn`:
  - `test_contact_plays_hit`
  - `test_planet_plays_hit_when_spinning_rubbley_touches_it`: end to end with shipped Rubbley spinning into an Anchored planet. The planet plays Hit, and Rubbley doesn't.
  - `test_ripple_pushes_an_anchored_planet`: end to end. Fire a Gravity Ripple beside an Anchored planet, and it plays Pushed with its cause at the Ripple's centre.
  - `test_targeted_repel_pushes_an_anchored_planet`
  - `test_attract_holds_pulling_until_released`
  - `test_orbited_plays_on_a_full_lap`
  - `test_idle_looks_at_rubbley_within_8m_of_surface`: with `d = 8 + CharacterRadius.of(planet) + CharacterRadius.of(rubbley)`, the planet looks at Rubbley at `d − 0.5` m centre to centre, and at `d + 0.5` m it doesn't.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and add the node to `planet.tscn`** (`anchored_planet.tscn` inherits it). Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(planets): wire planets' Reactions`
