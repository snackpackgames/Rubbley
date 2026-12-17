# Floating Faces Implementation Plan

> **For agentic workers:** Implement this plan task by task, committing after each task. Steps use checkbox (`- [ ]`) syntax for tracking. The usual executor is the pickup routine described in `docs/agents/afk-pipeline.md`. Each **Phase** below is one GitHub issue and one PR. Do only the phase your issue names.

**Goal:** Rubbley and every planet wear a Floating Face. It shows the winning Reaction's Expression, blinks, looks at the Reaction's cause, hovers just off the body, drifts toward where the Character looks and moves, bobbles when the body tumbles and rolls with Spin.

**Architecture:** the art follows ADR 0023. One PNG per part goes in, a hand-run Python packer writes an atlas, a tint-mask atlas and a generated `FaceAtlas` resource, and a hand-written `FaceStyle` names parts for each Expression. At runtime a `FloatingFace` node draws one quad with one shared unshaded shader that composites the parts. The rules (which parts show, blink timing, gaze, placement, drift, roll) live in plain classes the node adapts. The face reads the `ReactionLayer` and `ReactionBody` from [the Reaction layer plan](2026-12-14-reaction-layer-plan.md). Nothing feeds back.

**Tech Stack:** Godot 4.7, GDScript, a spatial shader, Python 3 with Pillow (for `scripts/` only), gdUnit4 through `scripts/test.sh`.

**Spec:** the map [Character animation: Floating Faces and body animation](https://github.com/snackpackgames/Rubbley/issues/57) and these closed tickets:
- [How can Godot 4.7 render a Floating Face just off a body?](https://github.com/snackpackgames/Rubbley/issues/58): one quad, one shared shader, instance uniforms, normal depth with a pull toward the camera ([`docs/research/floating-face-rendering.md`](../research/floating-face-rendering.md)).
- [Should Expressions be whole frames or layered parts?](https://github.com/snackpackgames/Rubbley/issues/61): layered parts. The prototype branch `prototype/expression-layering` has the 13-Expression part table and `make_placeholder_atlases.py`.
- [How does a Floating Face sit on a moving, squashing body?](https://github.com/snackpackgames/Rubbley/issues/62): placement, drift, bobble and Spin roll (lane D). The prototype branch `prototype/face-placement` has `_step_face` and the Spin roll in `face_placement.gd`.
- [What is the Expression asset contract?](https://github.com/snackpackgames/Rubbley/issues/64): [ADR 0023](../adr/0023-floating-face-asset-contract.md).
- [How should each Reaction's body animation and face timing feel?](https://github.com/snackpackgames/Rubbley/issues/220): face size, blink, gaze reach and look-around. The prototype branch `prototype/reaction-feel` at `bd92c29` has `_step_face` in `reaction_feel.gd`.
- [What do the gaze range and the Captured trigger measure?](https://github.com/snackpackgames/Rubbley/issues/224): gaze ranges are surface to surface. The wiring plan applies this, and the face only looks at the cause it's given.

**GDD:** implements **VISUALS → Characters → Floating Faces** and **VISUALS → Characters → Expressions** in `docs/gdd/rubbley-gdd.md`.

## Global Constraints

- **One face, one quad, one draw call.** Use a `MeshInstance3D` with a shared `QuadMesh` and one shared `ShaderMaterial` per Face Style. Per-face state goes only in `instance uniform`s (at most 16). Use no `Sprite3D`, no `SubViewport`, no `no_depth_test`, no `render_priority` and no `fixed_size` (#58).
- **No shadow** of any kind: `cast_shadow = SHADOW_CASTING_SETTING_OFF`, and the shader declares `shadows_disabled` (#62).
- **Always billboarded:** the face's basis is the camera's basis, rolled only about the view axis and scaled uniformly. It is `top_level`, so it never inherits the `Visual` pivot's non-uniform basis (#62).
- **Frame-driven:** the face moves in `_process` with `physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF`. It does nothing while `ReactionLayer.is_on_screen()` is false (ADR 0022).
- **Randomness** (blink intervals) comes from a `RandomNumberGenerator` seeded from the Character's `Rng` through `Rng.seeded`.
- **Every number** lives in `FloatingFaceTuning` (shared by all Characters) or in each type's `CharacterFace` (ADR 0017).
- **Names:** Floating Face, Face Style, Expression, Character.
- **Locations** (ADR 0023): shared code and the `common` style go in `game/characters/faces/`. Rubbley's style goes in `game/bodies/rubbley/face/`. The packer and placeholder generator go in `scripts/`.
- Run `bash scripts/import.sh` after adding scripts, `class_name`s or images. Commit every new `.uid` and `.import`. Every new `.tscn` gets a `uid=` header.

## Review Focus

1. **A missing Expression in a style** falls back to Neutral at runtime and never errors. Task 1.3's shipped-styles test makes sure no shipped style relies on that. Task 1.2's test pins the fallback.
2. **A cause that is freed mid-Reaction** (a planet's debris absorbed, a body breaking): gaze falls back to the look-around rather than erroring. Task 2.2's test pins it.
3. **Rubbley's Mass changes** while the face is showing: its size and gap follow the collider radius and the swell every frame. Task 2.3's test pins it.
4. **A Spin whose axis lies across the view** (|axis · view| ≤ 0.25): the face doesn't roll at all. Task 3.1's test pins it.
5. **Gaze straight at the camera**, or a cause at the face's own centre: the pupils stay centred, with no NaN from normalising a zero vector. Task 2.2's test pins it.

## Feel

1. **Reference:** `prototype/face-placement` lane D for placement, drift and roll, and `prototype/reaction-feel` at `bd92c29`, subtle lane, for size, blink and gaze. The maintainer chose both in [How does a Floating Face sit on a moving, squashing body?](https://github.com/snackpackgames/Rubbley/issues/62) and [How should each Reaction's body animation and face timing feel?](https://github.com/snackpackgames/Rubbley/issues/220). There is no `prototype/controller-aim` reference.
2. **Numbers:** `game/characters/faces/floating_face_tuning.tres` and the `CharacterFace` resources. The tables in tasks 2.2 and 3.1 list them.
3. **Guard:** `test/unit/shipped_values/reaction_feel_invariants_test.gd` (created by the Reaction layer plan) gains a test that keeps each face value in its band.
4. **Playtest:** in the Playtest Build, on a phone:
   - Rubbley and every planet show a face 1.15 R across, floating a small gap off the side nearest the camera, with no shadow.
   - Faces blink about every 2.5 s, and their pupils wander slowly.
   - Rubbley's face drifts toward the way he's moving.
   - A collision that sets him tumbling tilts the face, and it settles upright.
   - A Spin rolls the face through whole turns and eases it upright without a snap.
   - Faces hide behind other bodies.
   - Absorbing or losing Mass resizes his face with him.

---

## Phase 1: Face Styles and placeholder art

### Task 1.1: The packer and the placeholder generator

**Files:**
- Create: `scripts/pack_face_style.py`, `scripts/draw_placeholder_faces.py`, `scripts/test_pack_face_style.py`
- Create (generated, committed): `game/characters/faces/common/parts/*.png`, `game/bodies/rubbley/face/parts/*.png`

**Interfaces:**
- Produces:
  - `python3 scripts/pack_face_style.py <style_dir>`. It reads `<style_dir>/parts/<slot>_<name>.png` (256 × 256 RGBA, slot ∈ `eye`, `pupil`, `brow`, `mouth`) and the optional `<part>_tint.png`. It writes `<style_dir>/<style>_atlas.png` (RGBA grid), `<style_dir>/<style>_tint.png` (single-channel, the same grid, black where a part has no mask) and `<style_dir>/<style>_atlas.tres`, a `FaceAtlas` resource that task 1.2 defines.
    - The grid has `columns = ceil(sqrt(n))` and `rows = ceil(n / columns)`.
    - Cells go in sorted part-name order.
    - It exits non-zero, naming the file, when a part isn't 256 × 256, its slot is unknown, or a tint mask has no matching part.
  - `python3 scripts/draw_placeholder_faces.py`, which writes both styles' `parts/` folders. It is descended from the prototype's `make_placeholder_atlases.py`, at 256 px cells.

The placeholder parts are the prototype's 25. They are renamed to the contract and drawn for both `common` and `rubbley`. Rubbley's adds a heavier brow line so the two are told apart.

| Slot | Parts |
|---|---|
| eye | `eye_open`, `eye_wide`, `eye_half`, `eye_squint`, `eye_closed`, `eye_happy`, `eye_dizzy`, `eye_sad` |
| pupil | `pupil_dot`, `pupil_small` |
| brow | `brow_neutral`, `brow_raised`, `brow_angry`, `brow_worried`, `brow_furrow` |
| mouth | `mouth_neutral` (the prototype's smile), `mouth_grin`, `mouth_o`, `mouth_frown`, `mouth_gritted`, `mouth_wavy`, `mouth_flat`, `mouth_talk_a`, `mouth_talk_b`, `mouth_talk_c` |

The `common` style gets tint masks for `eye_*` lids only (the outline ring outside the white), so a planet's tint colours its lids, not its eye-whites. `rubbley` ships no masks. Its single tint stays white.

- [ ] **Step 1: Write the failing test.** `scripts/test_pack_face_style.py` uses `unittest` and a temp dir.
  - `test_packs_parts_into_a_grid_and_names_cells`: 3 parts give a 2 × 2 grid, and the `.tres` maps each part name to its cell index.
  - `test_rejects_a_part_of_the_wrong_size`
  - `test_rejects_an_unknown_slot`
  - `test_tint_mask_lands_in_its_part_cell`
- [ ] **Step 2: Run it.** `python3 -m unittest scripts/test_pack_face_style.py` fails.
- [ ] **Step 3: Implement both scripts.** Then run the generator and the packer for both styles.
- [ ] **Step 4: Run the test again.** It passes. Then run `bash scripts/import.sh`.
- [ ] **Step 5: Commit.** `feat(faces): add the Face Style packer and placeholder parts`

### Task 1.2: FaceAtlas, FaceStyle and CharacterFace

**Files:**
- Create: `game/characters/faces/face_atlas.gd`, `game/characters/faces/face_style.gd`, `game/characters/faces/face_expression.gd`, `game/characters/faces/face_sequence.gd`, `game/characters/faces/character_face.gd`
- Create: `game/characters/faces/common/common_face.tres`, `game/bodies/rubbley/face/rubbley_face.tres` (the hand-written styles), `game/characters/faces/planet_character_face.tres`, `game/bodies/rubbley/rubbley_character_face.tres`
- Modify: `game/bodies/body_tuning.gd` (add `@export var face: CharacterFace`), `game/bodies/rubbley/rubbley_tuning.tres`, `game/bodies/planet/planet_tuning.tres`
- Test: `test/unit/game/characters/faces/face_style_test.gd`

**Interfaces:**
- Produces:
  - `class_name FaceAtlas extends Resource`: `color: Texture2D`, `tint: Texture2D`, `columns: int`, `rows: int`, `cells: Dictionary[StringName, int]`. The packer writes it.
  - `class_name FaceSequence extends Resource`: `parts: Array[StringName]`, played at a fixed 12 fps (ADR 0023).
  - `class_name FaceExpression extends Resource`: `expression: CharacterExpression.Id`, `eye: StringName`, `pupil: StringName` (empty means none), `brow: StringName`, `mouth: StringName`, `mouth_sequence: FaceSequence` (optional; when set it loops instead of `mouth`).
  - `class_name FaceStyle extends Resource`:
    - `atlas: FaceAtlas`, `expressions: Array[FaceExpression]`, `blink: FaceSequence`, `talk: FaceSequence`, `blinkable_eyes: Array[StringName]`, `pupil_travel_px: float`
    - `func parts_for(expression: CharacterExpression.Id) -> FaceExpression`, which falls back to Neutral's entry when the style lacks one
    - `func cell(part: StringName) -> int`, which returns −1 for an empty name
  - `class_name CharacterFace extends Resource`: `style: FaceStyle`, `tint: Color`, `face_scale: float` (the face's size as a multiple of the body's visual radius).

The Expression table follows the prototype, with part names from task 1.1. It is the same in both styles. Rubbley's adds Effort and Spin.

| Expression | eye | pupil | brow | mouth |
|---|---|---|---|---|
| Neutral | open | dot | neutral | neutral |
| Hurt | squint | — | worried | gritted |
| Stunned | dizzy | — | neutral | wavy |
| Strain | squint | — | furrow | gritted |
| Surprised | wide | small | raised | o |
| Effort (Rubbley) | half | dot | angry | o |
| Spin (Rubbley) | half | dot | angry | grin |
| Excited | wide | dot | raised | grin |
| Happy | happy | — | raised | neutral |
| Sad | sad | dot | worried | frown |
| Scared | wide | small | worried | wavy |
| Talking | open | dot | neutral | the style's `talk` sequence |
| Doomed | wide | small | worried | o |

- **Blink** is `[eye_closed]`: one frame at 12 fps, 0.083 s, which matches #220's 0.08 s blink within a frame.
- **Talk** is `[mouth_talk_a, mouth_talk_b, mouth_talk_c, mouth_talk_b]`.
- **Blinkable eyes** are `eye_open`, `eye_wide`, `eye_half` and `eye_sad`.
- **Pupil travel** is the prototype's `pupil_reach` of 0.05 UV × 256 = 12.8 px.

`CharacterFace` values: Rubbley gets `rubbley` style, tint white and `face_scale` 1.15. Planets get `common` style, the planet's albedo as tint and `face_scale` 1.15 (#220).

- [ ] **Step 1: Write the failing tests.** These go in `face_style_test.gd`:
  - `test_missing_expression_falls_back_to_neutral`: a style built in code with only Neutral returns Neutral's parts for Doomed.
  - `test_cell_looks_parts_up_by_name`
  - `test_empty_pupil_has_no_cell`
  - `test_rubbley_and_planet_tunings_carry_a_face`
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement the classes and author the `.tres` files.**
- [ ] **Step 4: Run them.** They pass.
- [ ] **Step 5: Commit.** `feat(faces): add Face Style and Character Face resources`

### Task 1.3: The shipped-styles test

**Files:**
- Test: `test/unit/shipped_values/face_style_invariants_test.gd`

ADR 0023 requires this test instead of relying on the runtime fallback. It discovers every `FaceStyle` `.tres` under `res://game` the way `shipped_tuning_invariants_test.gd` does, and checks each one:
- **`test_every_style_has_the_required_parts`:** `eye_open`, `eye_closed`, `pupil_dot`, `brow_neutral`, `mouth_neutral`.
- **`test_every_style_has_a_blink_and_a_talk_cycle`:** both are non-empty.
- **`test_every_style_has_all_eleven_shared_expressions`:** Neutral, Hurt, Stunned, Strain, Surprised, Excited, Happy, Sad, Scared, Talking and Doomed.
- **`test_rubbleys_style_adds_effort_and_spin`**
- **`test_every_named_part_is_in_the_atlas`:** every part named by an Expression, a sequence or `blinkable_eyes` has a cell.
- **`test_every_style_has_a_positive_pupil_travel`**

- [ ] **Step 1: Write it.**
- [ ] **Step 2: Run it.** `bash scripts/test.sh test/unit/shipped_values/face_style_invariants_test.gd` passes. Rename a part in a scratch copy to see it fail, then revert.
- [ ] **Step 3: Commit.** `test(faces): check every shipped Face Style against the asset contract`

---

## Phase 2: The face on screen

### Task 2.1: The face shader

**Files:**
- Create: `game/characters/faces/floating_face.gdshader`
- Test: `test/unit/game/characters/faces/floating_face_shader_test.gd`

The prototype's `face.gdshader` (on `prototype/break-apart`) is the starting point:
- `shader_type spatial; render_mode unshaded, cull_back, shadows_disabled;`
- **Uniforms:** `atlas` and `tint_mask` (`sampler2D`, filtering with mipmaps), `grid` (vec2), `pupil_travel` (UV units). The material sets these per Face Style.
- **Instance uniforms:**
  - `frames` (vec4: eye, pupil, brow and mouth cell, where −1 means none)
  - `gaze` (vec2, −1 to 1)
  - `tint` (vec4)
  - `dissolve` (float, 0 to 1) and `dissolve_mode` (float: 0 none, 1 burn, 2 pop). [The break-apart plan](2026-12-14-break-apart-plan.md) uses these. Here they only need to exist and do nothing at 0.
- **Composite:** draw the eye cell, then the pupil cell offset by `gaze · pupil_travel` (y flipped), shown only where the eye cell is white (the prototype's `step(0.85, min(r, g, b))` test). Then the brow cell, then the mouth cell. Where the tint mask is set, multiply that layer's colour by `tint.rgb`.
- **Depth:** in `vertex()`, pull the face toward the camera along the view ray by `depth_pull` (an instance uniform in metres, which the node sets to the visual radius), so it stays over its own body (#58). Write the pulled position in view space before projection.

- [ ] **Step 1: Write the failing test.** `test_shader_compiles_and_declares_its_uniforms`: load the shader, build a `ShaderMaterial` with it, and assert `RenderingServer.get_shader_parameter_list` contains `atlas`, `tint_mask`, `grid` and `pupil_travel`. Also assert the shader code contains `instance uniform` declarations for `frames`, `gaze`, `tint`, `dissolve`, `dissolve_mode` and `depth_pull`.
- [ ] **Step 2: Run it.** It fails.
- [ ] **Step 3: Write the shader.**
- [ ] **Step 4: Run it.** It passes.
- [ ] **Step 5: Commit.** `feat(faces): add the Floating Face shader`

### Task 2.2: Face state: parts, blink and gaze

**Files:**
- Create: `game/characters/faces/face_state.gd`, `game/characters/faces/floating_face_tuning.gd`, `game/characters/faces/floating_face_tuning.tres`
- Modify: `test/unit/shipped_values/reaction_feel_invariants_test.gd`
- Test: `test/unit/game/characters/faces/face_state_test.gd`

**Interfaces:**
- Consumes: `FaceStyle`, `CharacterExpression.Id`, `ReactionCause`.
- Produces: `class_name FaceState extends RefCounted`
  - `func _init(style: FaceStyle, tuning: FloatingFaceTuning, rng: RandomNumberGenerator)`
  - `func step(delta_s: float, expression: CharacterExpression.Id, gaze_kind: ReactionCause.Kind, look: Vector2) -> void`. `look` is the cause's offset from the face's centre, already projected onto the camera's x and y axes, in metres. The node computes it. It is ignored for `UNFOCUSED`, `CAMERA` and `NONE`.
  - `func frames() -> Vector4`: the cells to draw this frame
  - `func gaze() -> Vector2`

Rules (from #61, #220 and the prototype's `_step_face`):
- **Parts:** the Expression's eye, pupil, brow and mouth. A `mouth_sequence` loops at 12 fps from the moment the Expression started.
- **Blink:** after a random wait of `blink_mean_s · randf_range(0.5, 1.5)`, play the style's `blink` sequence over the eye slot, but only if the current eye is in `blinkable_eyes`. Then wait again.
- **Gaze target:**
  - `NODE`, `POINT` and `ALONG_MOVEMENT`: `look.normalized() · reaction_gaze_reach`, or zero when `look` is near zero.
  - `UNFOCUSED`: `(cos(unfocused_rate · time), sin(unfocused_rate · time)) · unfocused_reach`.
  - `CAMERA`: zero.
  - `NONE` (the look-around): `look_phase += delta · look_around_speed`, target `(sin(look_phase), 0.5 · cos(0.63 · look_phase)) · look_around_reach`.
- **Gaze** eases toward its target by `1 − exp(−delta · gaze_ease_per_s)`.

`FloatingFaceTuning` gets the values below. Task 3.1 adds the rest of the table.

| Export | Shipped | Band |
|---|---|---|
| `blink_mean_s` | 2.5 | 1.5–5.0 |
| `reaction_gaze_reach` | 0.8 | 0.8 (#220, pinned exactly) |
| `look_around_speed` | 0.4 | 0.2–1.0 |
| `look_around_reach` | 0.3 | 0.3–0.8 |
| `gaze_ease_per_s` | 18 | prototype constant, pinned exactly |
| `unfocused_rate` / `unfocused_reach` | 5 / 0.5 | prototype constants, pinned exactly |
| `float_gap_r` | 0.25 | 0.25 (#62 chose it over 0.4 and 0.7; pinned exactly) |
| `clearance_r` | 0.03 | pinned exactly (#62) |
| `hover_r` / `hover_hz` | 0.06 / 0.6 | pinned exactly (#62) |

- [ ] **Step 1: Write the failing tests.** These go in `face_state_test.gd`, using the `common` style and RNG seed 3:
  - `test_shows_the_expressions_parts`: Hurt gives squint, none, worried and gritted cells.
  - `test_blinks_only_blinkable_eyes`: over 20 s on Neutral, the eye cell is `eye_closed` on some frames. On Happy (`eye_happy`), it never is.
  - `test_blink_interval_stays_in_its_range`: every gap between blinks over 60 s is between 1.25 and 3.75 s.
  - `test_talking_cycles_its_mouth_at_12_fps`: the mouth cell changes every 1/12 s through the talk cycle.
  - `test_gaze_looks_at_the_cause`: `NODE` with `look = (3, 0)` settles at gaze (0.8, 0).
  - `test_gaze_at_the_face_centre_stays_centred`: `look = (0, 0)` gives zero gaze and no NaN.
  - `test_unfocused_circles`
  - `test_look_around_stays_inside_its_reach`

  Extend `reaction_feel_invariants_test.gd` with `test_shipped_face_values_sit_in_their_bands`.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement `FloatingFaceTuning`, author the `.tres` with the whole table above, then implement `FaceState`.**
- [ ] **Step 4: Run them.** They pass.
- [ ] **Step 5: Commit.** `feat(faces): add face parts, blinking and gaze`

### Task 2.3: The FloatingFace node on Rubbley and planets

**Files:**
- Create: `game/characters/faces/floating_face.gd`, `game/characters/faces/floating_face.tscn`
- Modify: `game/bodies/rubbley/rubbley.tscn`, `game/bodies/planet/planet.tscn`
- Test: `test/unit/game/characters/faces/floating_face_test.gd`

**Interfaces:**
- Consumes: `ReactionLayer` (`winner()`, `expression()`, `is_on_screen()`), `ReactionBody` (`visual_radius_m()`, `motion()`), `CharacterFace`, `FaceState`.
- Produces: `class_name FloatingFace extends MeshInstance3D`
  - `@export var layer: ReactionLayer`, `@export var reaction_body: ReactionBody`, `@export var body: RigidBody3D`, `@export var character_face: CharacterFace`, `@export var tuning: FloatingFaceTuning`, `@export var rng: Rng`
  - `func anchor_normal() -> Vector3`: the camera-facing normal the face hangs on (task 3.1 tilts it)
  - `func face_size_m() -> float`

The scene `floating_face.tscn` is the node, with a `QuadMesh` of size 1, `top_level = true`, `cast_shadow` off and `physics_interpolation_mode` Off. The material is built once per `FaceStyle` and cached in a static dictionary, so faces that share a style share a material.

Placement each frame, from #62 without drift or roll (those come in task 3.1):
- `centre` is `body.get_global_transform_interpolated().origin` plus the `Visual` pivot's world offset.
- `to_cam` is the normalised direction from `centre` to the camera.
- `R` is `reaction_body.visual_radius_m()`.
- `n` is `to_cam` for now.
- The anchor is `centre + (deform · n) · R_collider`. `deform` is `motion().deform()` and `R_collider` is the collider's sphere radius, so squash and swell move the anchor.
- The lift is `tuning.float_gap_r · R + sin(time · TAU · hover_hz + phase) · hover_r · R`, floored at 0, where `phase` is a per-face random from the RNG.
- The clearance is `(0.5 · face_size · tilt + clearance_r · R)` along `to_cam`, where `tilt = sqrt(1 − (n · to_cam)²)`.
- The position is `anchor + n · lift + to_cam · clearance`.
- The size is `face_size = character_face.face_scale · R`.
- The basis is the camera's basis scaled uniformly by `face_size`.
- Set `depth_pull` to `R`. Set `frames`, `gaze` and `tint` from `FaceState` and `character_face.tint`.
- Gaze `look`: the winner's cause point minus `centre`, projected onto the camera's x and y. Pass the cause kind as the gaze kind. A `NODE` cause that `is_live()` reports gone is passed as `NONE`, and so is a `NONE` cause. For `ALONG_MOVEMENT`, `look` is `body.linear_velocity` projected the same way.
- While `layer.is_on_screen()` is false, return before doing anything.

Add a `Face` instance of `floating_face.tscn` to `rubbley.tscn` and `planet.tscn`. It is a direct child of the body, not of `Visual`. Wire it to the scene's `ReactionLayer`, `ReactionBody`, root, the type's `tuning.face`, the shipped face tuning and `Rng`.

- [ ] **Step 1: Write the failing tests.** These go in `floating_face_test.gd` and extend `SimulationTestSuite`, with a `Camera3D` at the camera rig's fixed yaw and tilt (use `camera_rig.tscn`):
  - `test_face_sits_off_the_camera_side`: on a still Rubbley, the face's distance from the body centre along `to_cam` is between `R + 0.25 R − 0.06 R` and `R + 0.25 R + 0.06 R + 0.6 R`.
  - `test_face_is_billboarded_and_never_squashed`: during Hit, the face's basis columns are orthogonal and of equal length ± 1e-4, and its Z column is parallel to the camera's Z.
  - `test_face_follows_mass`: doubling the collider radius doubles `face_size_m()` (± 1%).
  - `test_face_casts_no_shadow`
  - `test_faces_of_one_style_share_a_material`: two planets' `material_override` is the same object.
  - `test_freed_cause_falls_back_to_look_around`: play Pushed with a `NODE` cause, free the node and step. There is no error and the gaze kind is `NONE`.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement it and wire both scenes.** Run `bash scripts/import.sh`.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(faces): give Rubbley and planets a Floating Face`

---

## Phase 3: Face motion

### Task 3.1: Drift, bobble and Spin roll

**Files:**
- Create: `game/characters/faces/face_motion.gd`
- Modify: `game/characters/faces/floating_face.gd`, `game/characters/faces/floating_face_tuning.gd`, `game/characters/faces/floating_face_tuning.tres`, `test/unit/shipped_values/reaction_feel_invariants_test.gd`
- Test: `test/unit/game/characters/faces/face_motion_test.gd`

**Interfaces:**
- Consumes: `BodyMotion.spin_angle()`, `spin_axis()`, `spin_turns()` (the Reaction layer plan, task 3.1).
- Produces: `class_name FaceMotion extends RefCounted`
  - `func _init(tuning: FloatingFaceTuning)`
  - `func step(delta_s: float, look: Vector2, velocity: Vector2, angular_velocity_about_view: float, spin_angle: float, spin_axis_along_view: float, spin_turns: float) -> void`. `look` and `velocity` are already projected onto the camera's x and y.
  - `func drift() -> Vector2`: the eased drift, of length at most 1
  - `func roll() -> float`: radians about the view axis

From #62, lane D, and the prototype's `_step_face`:
- **Drift target:** `(look / drift_look_m + velocity / drift_speed_m_per_s).limit_length(1)`. It eases with a half-life of `drift_half_life_s`, as `lerp(target, 1 − 0.5^(delta / half_life))`.
- **Anchor normal:** `n = (to_cam + (cam.x · drift.x + cam.y · drift.y) · tan(drift_max_deg)).normalized()`. `FloatingFace` replaces task 2.3's `n = to_cam` with this. The clearance formula already accounts for the tilt.
- **Bobble:** the target is `clamp(angular_velocity_about_view · bobble_gain, −bobble_max_rad, bobble_max_rad)`. A spring chases it: `roll_vel += (−bobble_stiffness · (roll − target) − bobble_damping · roll_vel) · delta`.
- **Spin roll:** let `a` be `spin_axis · view`. If `|a| > spin_roll_min_along_view`, `face_turns = sign(a) · max(1, round(spin_turns · |a|))`. Otherwise `face_turns = 0`. The added roll is `spin_angle · face_turns / spin_turns`. It rides the Spin's own cubic ease-out, so it slows into upright and never snaps back.
- **Face basis:** `cam_basis * Basis(Vector3(0, 0, 1), roll)`, scaled by the face size.

New `FloatingFaceTuning` exports:

| Export | Shipped | Band |
|---|---|---|
| `drift_max_deg` | 10 | pinned exactly (#62, lane "close") |
| `drift_half_life_s` | 0.08 | pinned exactly (#62) |
| `drift_look_m` / `drift_speed_m_per_s` | 4 / 3 | pinned exactly (#62) |
| `bobble_gain` / `bobble_max_rad` | 0.1 / 0.5 | pinned exactly (#62) |
| `bobble_stiffness` / `bobble_damping` | 160 / 10 | pinned exactly (#62) |
| `spin_roll_min_along_view` | 0.25 | pinned exactly (#62) |

- [ ] **Step 1: Write the failing tests.** These go in `face_motion_test.gd`, with the shipped tuning:
  - `test_drift_is_clamped_to_one`: a huge `look` gives `drift().length() <= 1`.
  - `test_drift_reaches_half_way_in_one_half_life`: from zero, toward (1, 0), it is 0.5 ± 0.02 after 0.08 s in 1/240 s steps.
  - `test_tumble_tilts_the_face_then_it_settles`: angular velocity 3 rad/s for 0.2 s gives a roll near 0.3, then 0 for 1 s gives `|roll| < 0.01`.
  - `test_spin_rolls_through_whole_turns`: with the axis along the view (a = 1) and turns 2, `spin_angle = 2·TAU` gives a roll of 2·TAU ± 1e-4, which is upright.
  - `test_spin_across_the_view_does_not_roll`: a = 0.2 gives a roll of 0 at any spin angle.
  - `test_a_slanted_spin_still_rolls_at_least_one_turn`: a = 0.3, turns 2 gives `face_turns` 1, so `spin_angle = 2·TAU` rolls TAU.

  Extend the face bands test with the new rows.
- [ ] **Step 2: Run them.** They fail.
- [ ] **Step 3: Implement `FaceMotion`, then use it in `FloatingFace`.** It passes `look` (as in task 2.3), `body.linear_velocity` and `body.angular_velocity` (both projected), and the motion's Spin values.
- [ ] **Step 4: Run** `bash scripts/test.sh unit`. It passes.
- [ ] **Step 5: Commit.** `feat(faces): drift, bobble and roll the Floating Face`
