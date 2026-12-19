# Move effects: one Gravega Violet, direction tells Attract from Repel

Every move has a world-space effect that shows **where** it acts and **whether it is still on**, never how strong it is: strength already shows in how bodies move and in their motion trails. Attract and Repel share one colour, **Gravega Violet**, and the player tells them apart by **direction**: motion inward means Attract, outward means Repel. Held moves loop for as long as they last; bursts play once and fade. The placeholders merged in b3d4495 and 4e57efd already use this grammar, and art direction may redraw them but not change what they mean. Settled in [What does each move look like on screen?](https://github.com/snackpackgames/Rubbley/issues/128).

## Rules for every effect

- **Colour is reserved.** Gravega Violet marks Attract and Repel and nothing else. **Orange** is Rubbley's: his motion trail and his Spin, because he starts it. **Red** is damage only (the hit flash). **Pale yellow** is a stun.
- **Real reach.** Where a move has an edge (the Repel Pulse's radius, a Gravity Ripple's, a Gravity Well's pull radius), its effect is drawn at that edge, read live from the same Stats the physics reads, so Stat Modifiers change it. Attract on self has no edge, so its rings are a stylised hint sized to Rubbley.
- **Flat on the Play Plane, in world space.** No screen-space overlays and no off-screen indicators.
- **At the source.** A move draws its effect where it acts. On a target body it draws only where the move singles that body out: the Gravega Beam's ends and a Stunned body. Any other pushed or pulled body reads through its motion trail and its Reaction (ADR 0022).
- **Ending a held move** looks the same whether the player let go or Stamina ran out: nothing new starts, and what is showing finishes its motion. The Stamina HUD says why.
- **Compatibility-safe and cheap.** It reads right without HDR glow (RGBA8, ADR 0010) and costs about one draw call per effect type. The frame rate is checked on the Minimum-Spec Device with the N-body benchmark (#36). There is no particle budget until that measures one.

## Each move

| Use | Effect |
|---|---|
| Attract on self | Violet rings contract onto Rubbley, looping while held. Absorbing debris shows only as the existing absorb pop; there is no absorb zone to draw. |
| Targeted Attract | A **Gravega Beam**: a violet cone rooted at the heavier of the two bodies, widening toward the lighter, with bands flowing into the heavier one like a vacuum, looping while held. If Rubbley outweighs the target, the beam flips. It replaces the placeholder tether. |
| Gravity Well | Violet rings contract to its centre from its real pull radius. It **flashes through its last 1 s at full strength**, then fades as its pull fades. No countdown; every well looks the same. |
| Repel Pulse | One violet wave out from Rubbley to the real Pulse radius, the same whether or not it hits anything. |
| Targeted Repel | One burst of violet bands down the Gravega Beam's line, outward from the heavier body. The equal-and-opposite push and the slingshot off an Anchored Body get no extra effect: the kink in the motion trail shows them. |
| Gravity Ripple | The Pulse's wave, thinner and fainter because it is weaker, starting from the aim point. |
| Spin | An orange bubble round Rubbley for **exactly** the shield's active window. It also stands for invulnerability: one visual, one state. A Deflect makes a small orange burst where it hits; a perfect Deflect makes a bigger, brighter one. Touching an Anchored Body shows nothing beyond the bounce. |
| Stunned | A burst of pale-yellow lightning around the body for the stun's length, flickering through its last 1 s. The same whatever caused the stun. It sits alongside the Stunned Expression and wobble (#57). |

## Never hidden

The reduced-effects setting is still to be designed (the Visual effects map's accessibility fog, shared with #57's reduced motion). Whatever it does, these stay visible, because play depends on them: real-reach waves and rings, the Spin bubble, the stun lightning and the Gravega Beam.

## Considered Options

- **A hue per move (violet Attract, amber Repel):** rejected. Direction already tells them apart, and one colour keeps Gravega a single readable power.
- **Stylised effects that don't match the physics:** rejected. Players plan around where a Pulse or Ripple reaches, so the drawn edge has to be the real one.
- **Showing strength (Mass, upgrades, falloff):** rejected. It doubles what the trails show and adds clutter. The well's flash and fade stay because they say when it ends, not how hard it pulls.
- **Spin in pale cyan:** rejected for orange, Rubbley's colour, since Spin is something he does with his own body rather than with Gravega.

## Consequences

- The placeholder Repel cue (red-orange) and Spin shield (light blue) are recoloured, and the tether becomes a Gravega Beam.
- The controller aim cursor's cyan has to be settled against this colour language by the aim ticket on the Visual effects map.
