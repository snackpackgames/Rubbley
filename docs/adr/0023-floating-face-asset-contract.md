# Floating Face asset contract: layered parts in full-face cells, one atlas per Face Style

A Floating Face is built from **parts** (eyes, pupils, brows, mouths) that one shader composites on the face quad (see [Should Expressions be whole frames or layered parts?](https://github.com/snackpackgames/Rubbley/issues/61)). Every part is drawn **in place on a full-face 256 × 256 cell**, so parts need no anchor data and an artist checks a face by stacking layers. A **Face Style** is the unit of art: its own parts, packed into its own atlas, with its own table of Expressions. Shared styles are tinted and scaled per Character. A bespoke face (Rubbley, a boss) is simply another style. Settled in [What is the Expression asset contract?](https://github.com/snackpackgames/Rubbley/issues/64).

## What an artist delivers

- **One PNG per part**, RGBA, 256 × 256, the part drawn where it sits on the face. Named `<slot>_<name>.png` in snake_case, where the slot is `eye`, `pupil`, `brow` or `mouth` and decides which layer the part fills: `eye_open.png`, `eye_closed.png`, `pupil_dot.png`, `mouth_talk_a.png`.
- **An optional tint mask** per part, `<part>_tint.png`, white on transparent, marking where the Character's tint applies. Ink and eye-whites stay unmasked, so the tint reads as the body's colour without dyeing the whole face. Shading under the mask is kept.
- **Stills only.** Motion is data: a sequence of parts at a fixed **12 fps**. Blinking, the talk mouth cycle and looping Expressions (Doomed) are all sequences.
- Layered source files (Aseprite, PSD) are optional and stay outside `game/`.

## What every style holds

- **Required parts:** `eye_open`, `eye_closed`, `pupil_dot`, `brow_neutral`, `mouth_neutral`. `eye_half` is optional, for a softer blink.
- **Required sequences:** a blink and a talk mouth cycle. Talking swaps only the mouth, so its cycle belongs to the style, not to any Expression.
- **All 11 shared Expressions:** Neutral, Hurt, Stunned, Strain, Surprised, Excited, Happy, Sad, Scared, Talking and Doomed. Planets get Stunned too, though nothing stuns them yet. Rubbley's style adds Effort and Spin. A style may add parts of its own; whole-frame cells are not supported.
- **A pupil travel radius**, in cell pixels, for how far gaze moves the pupils. The eye-white clip hides any overshoot.
- An Expression a style lacks falls back to Neutral at runtime. A test over every shipped style checks the required parts, sequences and Expressions instead of relying on that fallback.

## Files and data

- Shared styles live in `game/characters/faces/<style>/`, bespoke ones beside their body, such as `game/bodies/rubbley/face/`. A style folder holds `parts/*.png`, the packed atlases, a generated `<style>_atlas.tres` and a hand-written `<style>_face.tres`.
- **The packer** is a Python script in `scripts/` (Pillow), run by hand after parts change, with its output committed. It writes the colour atlas, a single-channel tint-mask atlas and `<style>_atlas.tres` (textures, grid, part name → cell). Both atlases are sampled by the same material, so a face stays one draw call.
- **`<style>_face.tres`** is never written by the packer. It holds the Expression table, the sequences and the pupil travel radius, and names parts rather than cells, so a re-pack can't clobber it and a missing or renamed part fails the style test instead of showing the wrong cell.
- **Per Character type**, a `CharacterFace` resource holds the style, one tint colour and `face_scale` (face size as a fraction of body radius, so the face follows Mass). The type's body Tuning references it (ADR 0017). A placed body that needs a different tint gets a variant `.tres`, never a per-instance override.

## Placeholders

Two placeholder styles ship, `common` and `rubbley`, drawn by a committed script descended from the prototype's `make_placeholder_atlases.py` (ADR 0008). Bosses get none until one is designed.

## Considered Options

- **Trimmed parts with anchor offsets:** rejected. It saves atlas space that 25-odd parts don't need, and it adds alignment data an artist can get wrong.
- **One tint colour over the whole face:** rejected. It dyes the eye-whites, so the face reads as stained rather than belonging to the body. A reserved key colour loses shading, and recolouring by luminance can't tell ink and whites from fills.
- **Hand-packed atlas on a fixed grid:** rejected. Every bespoke style's extra parts would shift the grid, and cell indices in hand-written data break silently.
- **Whole-frame cells for bespoke one-off poses:** deferred, not rejected. Reopen it when real bespoke art needs a pose that layers can't make.
