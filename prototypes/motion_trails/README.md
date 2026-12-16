# Motion trails prototype (ticket 129)

Throwaway prototype for [#129](https://github.com/snackpackgames/Rubbley/issues/129), on the [Visual effects](https://github.com/snackpackgames/Rubbley/issues/127) map: how should motion trails be drawn in Godot 4.7? It builds the four options the ticket names, plus the batched variant that emerged, so they can be compared on screen and on a device. It doesn't pick the look. That is the maintainer's call (ADR 0021).

## The five techniques

All five share one history: `TrailHistory`, a ring buffer of one sample per physics tick (60 samples = 1 s), which handles teleports and freed bodies the same way for every technique.

| Technique | What it does | Width | CPU work | Draw calls, 60 bodies |
| --- | --- | --- | --- | --- |
| `LINES` | The Repel demo: one `ImmediateMesh` line strip per body, rebuilt every frame | 1 px, always | Walk every history and emit every vertex in GDScript, every frame | 60 |
| `RIBBONS` | One `ImmediateMesh` flat ribbon per body, rebuilt every frame | metres, tapering | Same, twice the vertices | 60 |
| `BATCHED` | Every ribbon in one `ArrayMesh`, rebuilt every frame from packed arrays | metres, tapering | Same, plus index arrays | **1** |
| `SHADER_RING` | A fixed mesh of quads in a `MultiMesh`, one instance per body. Positions live in a float texture (a row per body, a column per tick) and `trail_ring.gdshader` places every vertex | metres, tapering | Write one texel per body per tick, upload one 60 × 128 texture | **1** |
| `PARTICLES` | One `GPUParticles3D` per body, leaving a flat dot each tick that shrinks and fades | metres (dot size) | Move each emitter each frame | 60, and each emitter is also updated on the GPU separately (inference) |

Ribbons lie flat on the Play Plane, face the camera above, and narrow and fade to nothing at their oldest end. Rubbley's is 1.5 × wider and orange, debris is white (the map's colours).

## Playing it

Open `prototypes/motion_trails/motion_trails_demo.tscn` and run the current scene (F6). It is the gravity sandbox (48 debris and Rubbley) with `MotionTrails` on every non-Anchored `GravityBody`.

- **1–5**: lines, ribbons, batched, shader ring, particles
- **T**: teleport Rubbley 20 m with `cut()`
- **Y**: teleport him without telling the trails (the jump check has to catch it)
- **F**: free a random piece of debris

The label shows trails, CPU vertices, draw calls and fps. Run it with `-- --capture=<dir>` to cycle every technique by itself and save the screenshots below.

## What the headless runs show

### CPU cost (`test/unit/prototypes/motion_trails/motion_trails_test.gd`, benchmark)

60 bodies on circles, 1 s trails, 300 ticks, headless Godot 4.7.2 on a 2.1 GHz Xeon container core. Headless means no GPU: this is GDScript and engine-side mesh building only.

```
[ticket-129] bench lines       bodies=60 sample=  92 us/tick redraw= 5298 us/frame vertices=3660
[ticket-129] bench ribbons     bodies=60 sample=  99 us/tick redraw= 8002 us/frame vertices=7320
[ticket-129] bench batched     bodies=60 sample= 109 us/tick redraw= 9497 us/frame vertices=7320
[ticket-129] bench shader_ring bodies=60 sample= 207 us/tick redraw=    2 us/frame vertices=0
[ticket-129] bench particles   bodies=60 sample=  97 us/tick redraw=   77 us/frame vertices=0
```

One run; a second gave lines 5.3 ms, ribbons 8.7 ms, batched 8.3 ms, shader ring 0.14 ms. A one-off split of the ribbon redraw: walking 60 histories into runs takes about 3.4 ms, and emitting the ribbon vertices about 4.4 ms. Both are GDScript loops over 3,600 points, so neither goes away with tidier code, and ADR 0002 rules out moving them to C++.

### Draw calls (xvfb, llvmpipe, Compatibility renderer)

The same 60 bodies, camera above, `RenderingServer` frame info:

```
none: 0 | LINES: 60 | RIBBONS: 60 | BATCHED: 1 | SHADER_RING: 1 | PARTICLES: 60
```

### Screenshots (`shots/`)

Rendered on llvmpipe (Mesa's software rasteriser) under xvfb, Compatibility renderer, 1280 × 720. Each technique ran 2 s; the `_teleport_and_freed` shots are 0.3 s after Rubbley was moved 20 m without a cut and 6 debris were freed.

| | |
| --- | --- |
| ![lines](shots/lines.png) `lines` | ![ribbons](shots/ribbons.png) `ribbons` |
| ![batched](shots/batched.png) `batched` | ![shader ring](shots/shader_ring.png) `shader_ring` |
| ![particles](shots/particles.png) `particles` | ![shader ring after a teleport](shots/shader_ring_teleport_and_freed.png) `shader_ring` after a teleport |

## Answers to the ticket's questions, as far as this sandbox can go

### Which approach looks like the reference and holds frame rate with ~60 bodies on the minimum device?

Not measured on the device: there is no Galaxy A16 here. What the sandbox shows:

- **Every CPU-rebuilt option costs 5–9.5 ms of GDScript a frame** for 60 bodies on a desktop-class core, before any GPU work. The A16's Cortex-A78 cores are unlikely to be faster than this container's Xeon (an inference, not measured). That is a third to a half of the 16.7 ms frame the 60 fps floor (ADR 0010) allows, spent on trails alone, next to the gravity solver that already runs in GDScript (ADR 0005). Line strips, the demo's approach, are the cheapest of the three and still 5.3 ms.
- **The shader ring costs about 0.2 ms of CPU a tick and one draw call**, whatever the body count up to its row limit. Its GPU cost is 7,080 triangles and a texture fetch per vertex, which a Mali-G68 should handle easily (inference). Its CPU cost is the `set_pixel` loop and a 120 KB texture upload each tick.
- **Particles are cheap on the CPU but cost 60 draw calls**, plus a GPU update per emitter (inference), and look different from the reference: a string of dots rather than a line, gappy at speed and square at the default quad.
- **Batching fixes draw calls but not CPU.** `BATCHED` costs about what per-body `RIBBONS` do (8–9.5 ms over two runs; which is slower changes run to run), since it walks the same points and builds index arrays too.

Looks: `RIBBONS`, `BATCHED` and `SHADER_RING` draw the same ribbon and look the same in the shots. `LINES` is the reference look at 1 px. `PARTICLES` is the odd one out.

The shader ring looks the best fit for both, but it is the only option whose cost stays flat as bodies are added. That conclusion rests on CPU numbers from a desktop core and draw-call counts. It needs a device run to confirm (see below).

### Do trails need width?

Lines are 1 px on every device. Godot has no line-width setting, and OpenGL ES 3.0 only guarantees 1 px aliased lines (its minimum `ALIASED_LINE_WIDTH_RANGE` is 1 to 1). On the A16's 1080 × 2340 screen, 1 px is about 0.07 mm (about 385 ppi, worked out from a 6.7-inch 1080 × 2340 panel; not measured). In the llvmpipe shots at 720p the lines already read as faint hairlines next to the 0.3 m ribbons.

Width is cheap in every option except lines: a ribbon is twice a line's vertices on the CPU, and free in the shader ring, where the quad's width is a uniform. Whether trails *need* width is a feel and readability call. The shots are there to compare.

One thing width brings: **ribbon width is in metres, so it shrinks on screen as the camera zooms out** with Rubbley's growth (the camera's visible extent runs from 20 m to 300 m). A trail that reads at the start of a stage could become sub-pixel late in it. Lines don't have this problem; they're always 1 px. Not built here: scaling width with the camera's extent, which is a uniform change in the shader ring.

### How are teleports and freed bodies handled without stray segments?

Both are handled in `TrailHistory` for every technique, and both are unit-tested (`trail_history_test.gd`):

- **Teleports.** A sample further than `max_step_m` (3 m a tick, 180 m/s) from the one before starts a new run, so no segment joins the two places. `MotionTrails.cut(body)` does the same on purpose, for code that knows it moved a body, such as a checkpoint restart (#143). The auto-check is a safety net and the explicit cut the main path: a slow teleport under 3 m would slip past the check. The `_teleport_and_freed` shots show the old trail ending where Rubbley was and a new one starting where he landed, with nothing across the gap.
- **Freed bodies.** A gone body pushes empty samples, so its trail drains away over one lifetime and is then dropped (`linger_when_gone`, on by default). Off, the trail vanishes on the next tick. Particles needed one change to linger: the emitter is a child of `MotionTrails`, not of the body, so freeing the body doesn't free its dots. The emitter is moved onto the body every frame instead.
- **In the shader ring,** a segment is drawn only when its newer sample is `JOINED` and its older one isn't empty, so teleports and gaps collapse their quads in the vertex shader. Freed rows return to a free list.
- **Particles** have no segments to go stray. In the teleport shot no dots were emitted across the jump. `cut()` restarts the emitter, which also clears the trail it had.

### Other findings

- **GLSL `%` with a negative operand is undefined.** The first shader ring computed `(head - k) % capacity` and drew long chords between samples on llvmpipe. It now adds `capacity` first. Any ring-buffer shader in the game needs the same care, and a different GPU could fail differently.
- **Trails should meet the body between physics ticks.** Physics interpolation is on (ADR 0010), so on a display faster than 60 Hz the body is drawn between ticks. The CPU techniques add the body's interpolated position as the newest point. The shader ring ends at the last tick's sample, up to one tick (about 0.2 m at Rubbley's speed) behind the body. Not visible in a still; it could show as a gap at 120 Hz.
- **The shader ring needs float textures in vertex shaders.** OpenGL ES 3.0 and WebGL 2 support sampling RGBA32F textures with nearest filtering, and Godot kept the texture as `FORMAT_RGBAF` on llvmpipe. Not tried on the web build or a Mali GPU.
- **Which bodies get trails** is open on the map. This tracks every non-Anchored `GravityBody`. The ring holds 128 rows; a 129th body gets a warning and no trail.

## What a human still needs to check

- **Frame rate on the Minimum-Spec Device.** Export the demo to the Galaxy A16, switch between 1–5 with 48 debris in view, and watch the fps. That is the ticket's main question, and nothing here measures it. The web Playtest Build is the other check: float vertex textures on WebGL 2.
- **Look and feel.** Lines versus ribbons versus dots, ribbon width (0.3 m picked, not tuned), lifetime (1 s, from the demo), and the fade curve (linear).
- **Zoom.** Whether metre-wide ribbons still read when the camera is zoomed out on a grown Rubbley.
- **High refresh rate.** Whether the shader ring's one-tick gap behind the body shows at 120 Hz.
- **Rendering on a real GPU.** Every screenshot here is llvmpipe. Blending, the vertex texture fetch and `INSTANCE_CUSTOM` should behave the same on Mali and Apple GPUs, but that hasn't been seen.

## Files

- `trail_history.gd`: the shared ring buffer of samples, with teleport splits, cuts and draining.
- `trail_strips.gd`: CPU line, ribbon and batched-ribbon geometry.
- `trail_ring.gd`, `trail_ring.gdshader`: the shader ring.
- `motion_trails.gd`: the node that tracks bodies and draws them with the chosen technique.
- `motion_trails_demo.gd` / `.tscn`: the playable sandbox and the screenshot capture.
- `shots/`: the llvmpipe screenshots (a `.gdignore` keeps Godot from importing them).
- Tests: `test/unit/prototypes/motion_trails/`.

Nothing outside `prototypes/motion_trails/` and `test/unit/prototypes/motion_trails/` changes.
