# Collision damage prototype (ticket 136)

Throwaway prototype for [#136](https://github.com/snackpackgames/Rubbley/issues/136): what collision damage rule and values feel right? It doesn't answer that. Feel is the maintainer's call (ADR 0021). It builds main's rule and four variants so they can be compared in play, and measures them on a table of typical hits and in the hands-off sandbox.

## The five rules

All five use main's impulse (`CollisionDamage.hit_impulse_n_s`): the reduced mass times the closing speed, or Rubbley's whole momentum into a frozen body. They differ only in how the impulse turns into lost Mass. `DamageRule` holds the knobs. With its defaults it is main's rule, and a test checks that.

| Key | Rule | What changes from main |
| --- | --- | --- |
| 1 | **Main** | Nothing: 5 N·s safe, 0.03 kg per N·s past it. |
| 2 | **Sized** | The safe impulse grows with Rubbley's Mass: 0.5 N·s per kg, so 5 N·s at 10 kg, 25 N·s at 50 kg and 1.5 N·s at 3 kg. |
| 3 | **Soft debris** | Debris gets twice the safe impulse (10 N·s), and takes half as much past it. Planets as on main. |
| 4 | **Hard anchors** | Anchored bodies take 1.5 × main's Mass. |
| 5 | **Mix** | Sized, Soft debris and Hard anchors together. |

Free Celestial Bodies that aren't debris (a loose planet, later enemies) keep main's rule in every variant. The sandbox has none.

## Playing it

Open `prototypes/collision_damage/collision_damage.tscn` in the editor and run the current scene (F6). It is the gravity sandbox with Rubbley's Mass node swapped for `DamageRuleMass`. Press **1** to **5** to restart from the same seed with that rule. The corner shows the rule, his Mass, hits and losses by kind, and the last hit's impulse, closing speed and share of his Mass. Absorbing during Attract on self and Spin's shield work as on main.

## What the hit table shows

`test/unit/prototypes/collision_damage/damage_rule_test.gd` prints the share of Rubbley's Mass each rule takes. Debris rows have Rubbley at rest and the piece flying straight at him. Since PR #134 pieces weigh about 0.1 to 2 kg, and orbiting pieces meet a flying Rubbley head-on at 20 to 30 m/s.

| Hit | Impulse | Main | Sized | Soft debris | Hard anchors | Mix |
|---|---|---|---|---|---|---|
| 0.1 kg debris at 25 m/s into 10 kg | 2.5 N·s | 0.0 % | 0.0 % | 0.0 % | 0.0 % | 0.0 % |
| 0.5 kg debris at 10 m/s into 10 kg | 4.8 N·s | 0.0 % | 0.0 % | 0.0 % | 0.0 % | 0.0 % |
| 0.5 kg debris at 25 m/s into 10 kg | 11.9 N·s | 2.1 % | 2.1 % | 0.3 % | 2.1 % | 0.3 % |
| 1.0 kg debris at 10 m/s into 10 kg | 9.1 N·s | 1.2 % | 1.2 % | 0.0 % | 1.2 % | 0.0 % |
| 1.0 kg debris at 25 m/s into 10 kg | 22.7 N·s | 5.3 % | 5.3 % | 1.9 % | 5.3 % | 1.9 % |
| 2.0 kg debris at 10 m/s into 10 kg | 16.7 N·s | 3.5 % | 3.5 % | 1.0 % | 3.5 % | 1.0 % |
| 2.0 kg debris at 25 m/s into 10 kg | 41.7 N·s | 11.0 % | 11.0 % | 4.8 % | 11.0 % | 4.8 % |
| 1.0 kg debris at 25 m/s into 3 kg | 18.8 N·s | 13.7 % | 17.2 % | 4.4 % | 13.7 % | 7.9 % |
| 1.0 kg debris at 25 m/s into 25 kg | 24.0 N·s | 2.3 % | 1.4 % | 0.8 % | 2.3 % | 0.0 % |
| 2.0 kg debris at 25 m/s into 50 kg | 48.1 N·s | 2.6 % | 1.4 % | 1.1 % | 2.6 % | 0.0 % |
| 10 kg into a planet at 1 m/s | 10.0 N·s | 1.5 % | 1.5 % | 1.5 % | 2.2 % | 2.2 % |
| 10 kg into a planet at 6 m/s | 60.0 N·s | 16.5 % | 16.5 % | 16.5 % | 24.7 % | 24.7 % |
| 10 kg into a planet at 12 m/s | 120.0 N·s | 34.5 % | 34.5 % | 34.5 % | 51.7 % | 51.7 % |
| 10 kg into a planet at 20 m/s | 200.0 N·s | 58.5 % | 58.5 % | 58.5 % | 87.7 % | 87.7 % |
| 3 kg into a planet at 12 m/s | 36.0 N·s | 31.0 % | 34.5 % | 31.0 % | 46.5 % | 51.7 % |
| 50 kg into a planet at 6 m/s | 300.0 N·s | 17.7 % | 16.5 % | 17.7 % | 26.5 % | 24.8 % |

12 m/s is the sandbox's launch speed and 20 m/s Rubbley's speed cap.

## What the sandbox trial shows

`test/unit/prototypes/collision_damage/sandbox_damage_trial_test.gd` runs the shipped sandbox for 60 s with nobody playing, over stage seeds 1 to 3. Every hit is one the field deals a Rubbley carried by his launch, Drift and capture. Runs diverge after the first hit that differs, so the numbers are one sample, not a measurement of the rule alone (ADR 0018). One run:

| Rule | Seed 1 | Seed 2 | Seed 3 | Debris Mass lost, 3 seeds |
|---|---|---|---|---|
| Main | 35 debris hits, 4 hurt; ends 9.21 kg | 51 hits, 14 hurt; 7.90 kg | 36 hits, 6 hurt; 8.30 kg | 4.27 kg |
| Sized | 17, 2; 9.42 kg | 47, 12; 7.46 kg | 31, 5; 8.22 kg | 4.39 kg |
| Soft debris | 34, 1; 9.94 kg | 43, 4; 9.52 kg | 24, 1; 9.89 kg | 0.54 kg |
| Hard anchors | 35, 3; **4.11 kg** | 47, 13; 7.03 kg | 35, 10; 6.97 kg | 6.05 kg |
| Mix | 33, 1; 9.65 kg | 41, 5; 9.42 kg | 13, 3; 9.64 kg | 0.73 kg |

Under the main rule, every hit took exactly what main's `CollisionDamage` gives (the test checks this), so the swapped Mass node behaves like main's.

### Findings

1. **A hands-off Rubbley loses 6 to 20 % of his Mass a minute to debris on main.** The hurting hits are mostly 1 to 1.8 kg pieces. The worst are head-on meetings with orbiting pieces at 20 to 30 m/s: one 1.77 kg piece at 26.6 m/s took 1.04 kg (11 %) in one hit. Slow knocks from heavy pieces at 6 to 10 m/s add up too: seed 2 had 14 hurting hits, most taking 0.01 to 0.2 kg. This is the "too punishing" the ticket suspected.
2. **Planet hits are severe at any real speed.** Rubbley takes his whole momentum into an Anchored planet, so 0.03 kg per N·s takes 16 % of his Mass at 6 m/s, 35 % at the sandbox's 12 m/s launch speed and 58 % at his 20 m/s cap. In the Hard anchors seed 1 run, Rubbley met Planet1 at 13 m/s and dropped from 9.5 to 4.2 kg in one hit.
3. **A captured Rubbley grazes his planet for small, repeated losses.** Re-contacts at 0.5 to 1.5 m/s land 4 to 13 N·s, past the 5 N·s safe impulse, and take up to 0.26 kg each. A safe impulse that is a fixed number of N·s means any planet contact above 0.5 m/s hurts a 10 kg Rubbley.
4. **Scaling with size matters only for debris.** A planet hit already costs the same share of Mass at any size, because the impulse grows with his Mass. Sized changes only the safe floor. It halves what a 50 kg Rubbley takes from debris, but a shrinking Rubbley's floor falls with him: at 3 kg a 1 kg piece takes 17 % under Sized against 14 % on main. Hands-off, Sized lost about as much as main.
5. **Treating debris differently is the biggest lever on the field's cost.** Soft debris cut debris losses by about 8 × (4.27 → 0.54 kg over three seeds) and left planet hits alone. Head-on hits with heavy pieces still cost up to 5 %, so the field stays something to steer through.
6. **Hard anchors makes planets far more lethal than they are now.** Main's planet hits are already the harshest damage in the game. At 1.5 × a full-speed hit takes 88 %, which may be right for a "don't fly into planets" lesson, but it is far from "slightly worse than debris".

### Open questions for the maintainer

- **How much should a minute in a debris field cost if you don't steer?** In the trial, main took 6 to 20 % and Soft debris 0.2 to 4 %.
- **Should hitting a planet at speed be near-fatal?** On main a 12 m/s hit takes a third of his Mass. If not, the Anchored loss multiple needs to go *down*, not up, or the safe floor for planets needs to be a speed rather than an impulse.
- **Should gentle planet contact hurt at all?** A captured Rubbley scraping his planet at about 1 m/s takes small, repeated losses. A safe closing speed (say 2 m/s) for Anchored bodies would stop that. That knob isn't built here.
- **Should a bigger Rubbley shrug off debris?** Sized does that, but it also makes a small, hurt Rubbley more fragile, which compounds damage as he shrinks.
- **Enemies.** Free bodies kept main's rule throughout, since the sandbox has none. Enemy hits and projectiles may want their own kind.

## What a human still needs to check

- **Feel.** None of the above says which rule plays best. Run the scene and compare 1 to 5 while actually steering, Attracting, Repelling and Spinning.
- **Played numbers.** The trial has nobody playing. A player dodges some hits and causes others, such as Attract dragging Rubbley into a planet or Repel flinging debris back.
- **The hit flash and screen shake.** They scale with `hurt`, and the variants change how often and how hard it fires. Nothing here looks at that.
- **Rendering.** No screenshots: the sandbox can't render in this headless session.
- **Unity reference.** The Unity prototype has no collision damage (only `ChangeColorOnCollision` and `DrawDebugDataOnCollision`), so there is nothing to compare values against there.

## Files

- `damage_rule.gd`: a candidate rule and the five candidates.
- `damage_rule_mass.gd`: `RubbleyMass` with damage taken by a `DamageRule`, logging every hit. `swap_into` puts it on a Rubbley's Mass node before it enters the tree.
- `sandbox_damage_trial.gd`: builds the sandbox with a rule, and the one-line hit summary.
- `collision_damage.gd` / `.tscn`: the playable sandbox with rule switching.
- Tests: `test/unit/prototypes/collision_damage/`.

Nothing outside `prototypes/collision_damage/` and `test/unit/prototypes/collision_damage/` changes. `CollisionDamage`, `RubbleyMass`, the sandbox and the shipped tuning are used as they are on main.
