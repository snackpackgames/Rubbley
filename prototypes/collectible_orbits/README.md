# Collectible orbits prototype (ticket 120)

Throwaway prototype for [#120](https://github.com/snackpackgames/Rubbley/issues/120): should collectibles keep their Orbits freely, be held in Rings by the capture assist, or a mix of the two? It doesn't decide that. Feel is the maintainer's call (ADR 0021). It builds all three options so they can be compared in play, and measures them headlessly.

## The three holds

| Hold | What it does | Where |
| --- | --- | --- |
| **Free** | Nothing holds the pieces. This is main today (the db0f0e2 sandbox spike). | `OrbitKeeper.Hold.FREE` |
| **Rings** | Each piece's `BodyTuning.capturable` is turned on, so the planet's existing capture assist (ADR 0006) nudges it toward a circle at its current distance while it is inside the 20 m Capture Radius and slower than 1.3 × circular speed. | `OrbitKeeper.Hold.RINGS` |
| **Kept** (the mix) | A new force, `OrbitHold`, records each piece's launched Orbit as specific energy and angular momentum. Every tick it steers the piece's velocity toward the velocity that Orbit has at the piece's current distance, at 0.5 /s. Ellipses stay ellipses, and a knock is slowly paid back. Escapers (energy ≥ 0) are never held, and nothing is held beyond the 35 m max range. | `OrbitKeeper.Hold.KEPT`, `orbit_hold.gd` |

Kept is one way to get "both". The other is a per-field or per-type mix: Rings for one field or collectible type (say, Materials) and Free for the rest. That needs no new code, only a capturable variant of the Debris tuning, so it isn't built separately here.

## Playing it

Open `prototypes/collectible_orbits/collectible_orbits.tscn` in the editor and run the current scene (F6). It is the gravity sandbox with its three planet fields under an `OrbitKeeper`. Press **1** (Free), **2** (Rings) or **3** (Kept) to restart from the same seed with that hold. Rubbley plays as usual. Planet2's field (the ellipses) is where the holds differ most.

## What the headless trials show

`test/unit/prototypes/collectible_orbits/orbit_field_trial_test.gd` runs the sandbox's Planet2Ellipses field (12 Debris, 12–22 m out, launched at 0.8–1.25 × circular speed) round one Anchored planet over 5 seeds, so 60 pieces per hold. *Band* is a piece's furthest ÷ closest distance over a 30 s window: 1.0 is a circle, and above 1.3 counts as an ellipse. One run (counts move a little run to run, as ADR 0018 expects):

| Scenario | Hold | Lost (of which launched past reach) | Ellipses | Mean band | Widest band |
| --- | --- | --- | --- | --- | --- |
| Left alone, 60 s | Free | 13 (13) | 24 | 1.38 | 2.01 |
| | Rings | 6 (6) | 16 | 1.21 | 1.63 |
| | Kept | 13 (13) | 21 | 1.38 | 2.01 |
| Intruder flies through | Free | 18–21 (13) | 24 | 1.43–1.47 | 2.34–2.38 |
| | Rings | 11 (7) | 8 | 1.17–1.18 | 1.39 |
| | Kept | 15 (13) | 19 | 1.31 | 1.82–1.83 |
| Every piece slowed to 0.85 × speed, looked at 20 s later | Free | back on launched Orbit: 0 of 47 | | | |
| | Rings | 7 of 47 | | | |
| | Kept | 46–47 of 47 | | | |

The intruder is a 10 kg Celestial Body (Rubbley's starting Mass) launched at the sandbox Rubbley's 12 m/s plus Drift, in a lane 16 m from the planet. It isn't capturable, so it passes through instead of settling into Orbit. In 1–2 of 5 seeds it hits the planet and rests on it.

### Findings

1. **Left alone, Kept is Free.** Kept only acts when a piece leaves its launched Orbit, so an undisturbed field looks the same as on main, with circles, ellipses and escapers.
2. **Every loss in an undisturbed field is an escaper by design.** The 13 lost pieces were all launched on Orbits that reach past the 35 m pull range (speed multiples up to 1.25 from up to 22 m out). None were lost to collisions between pieces.
3. **Rings changes the field's character, not just its stability.** It rounds Orbits inside the Capture Radius (mean band 1.38 → 1.21), and it also catches about half the designed escapers (13 → 6 lost), because they are slower than 1.3 × circular while still inside 20 m. If escapers are wanted as a visual, Rings works against them unless they are launched faster or outside the Capture Radius. Pieces whose Orbits swing beyond 20 m keep their ellipse out there, so the field isn't fully round.
4. **Against a flyby, both holds beat Free.** Lost to knocks beyond the designed escapers: Free 5–8, Rings 4, Kept 2. Kept pulls the worst swings back in (widest band 2.34 → 1.83). Rings ends roundest.
5. **Only Kept puts a knocked piece back where level design put it.** After a uniform knock, Kept returns 46–47 of 47 pieces to within 5 % of their launched energy and angular momentum in 20 s. Free never does. Rings moves pieces to a circle at whatever distance they were knocked to, which isn't the original Orbit.

### Open questions for the maintainer

- **Should a knocked field heal?** Kept and Rings make the field resilient: Rubbley can plough through it and it reforms. Free makes his wake permanent, which may read as more physical, or as messier.
- **Should the field read as rings or as a mix of shapes?** Rings gives tidy, readable bands, which may suit "tell Debris from Material at a glance" in the map's readability note. Free and Kept keep the spike's variety.
- **Are escapers wanted?** Under Rings, most of the designed escapers stay.
- **Should Materials and Debris differ?** The GDD puts Materials in "trails" around the map, not in Orbits, so a per-type mix may matter more than a per-field one.
- **Kept rate.** 0.5 /s was picked, not tuned. Higher heals faster but fights Attract and Repel harder.

## What a human still needs to check

- **Feel.** None of the above says which looks or plays better. Run the scene and compare 1, 2 and 3 with Rubbley flying through, Attracting and Repelling.
- **Kept vs Attract and Repel.** The trials only knock pieces with an intruder's pull, collisions and a uniform slow-down. A Repel Pulse or a Targeted Attract on a held piece wasn't tried. Kept will pull the piece back toward its Orbit while it is inside 35 m.
- **Capturable Rubbley.** The real Rubbley is capturable, so in the sandbox he may be captured by a planet rather than flying through as the intruder does.
- **Rendering.** No screenshots: the sandbox can't render in this headless session.

## Files

- `orbit_hold.gd`: the Kept force: Orbit energy, angular momentum and target velocity.
- `orbit_keeper.gd`: applies a hold to some `DebrisField`s once they have scattered.
- `orbit_field_trial.gd`: the headless trial world and its report.
- `collectible_orbits.gd` / `.tscn`: the playable sandbox with hold switching.
- Tests: `test/unit/prototypes/collectible_orbits/`.

Nothing outside `prototypes/collectible_orbits/` and `test/unit/prototypes/collectible_orbits/` changes. The game's `CaptureAssist`, `DebrisField` and tuning are used as they are on main.
