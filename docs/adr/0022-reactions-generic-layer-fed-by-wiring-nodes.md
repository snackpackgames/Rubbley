# Reactions: a generic layer fed by wiring nodes

A Character's gameplay state stays in its components (`Stunnable`, Rubbley's moves, an Orbit tracker, `RubbleyMass`), each the single source of truth for its own state and free to run its own small state machine. A generic **Reaction layer** on each Character is the only state machine for presentation. It knows nothing about gameplay: a **wiring node** in each Character type's scene connects that Character's components to it, by signal or by polling, following "call down, signal up" (ADR 0016). Components that only answer questions, such as `Orbit`, get a tracker that signals capture and release, so the layer never reads physics. Gameplay never waits on animation, and the physics tests never see it.

We chose this over one actor state machine per Character that drives gameplay and animation together. Gameplay states overlap (Stunned while in Orbit, Hit while Attracting), so one flat machine would need a combined state for every overlap or would drop one of them.

Decided in [How are Reactions triggered, layered and interrupted?](https://github.com/snackpackgames/Rubbley/issues/63). The catalogue of Reactions and Expressions is in [What Expressions and Reactions does the first set need?](https://github.com/snackpackgames/Rubbley/issues/60).

## The layer's rules

- **Three calls**, used alike by gameplay and by scripts: `play(reaction, cause, length?)` runs a Reaction for its default length or the one given; `hold(reaction, cause)` keeps it on until `release(reaction)`. Any Reaction can be played or held. Each has a default length and a default way gameplay uses it; Stunned is played for the stun's own duration.
- **Holding a single beat.** A Reaction whose body motion is one beat (Hit's squash, Cast's pop, Grow's swell) plays it once while its face and gaze hold. Spin, Stunned and Break apart loop while held, and a held Break apart pops only on release.
- **Who wins.** The highest priority wins, and the newest wins a tie. When a played Reaction ends, the held Reaction beneath it resumes. Order, highest first: the script band, then Break apart › Hit › Stunned › Deflect › Spin › Cast › Captured · Released › Pushed › Grow › Attracting · Pulled · Pulling › Orbited › Idle.
- **The script band.** Anything a script plays or holds sits above every gameplay Reaction, and the newest script call wins. Happy, Sad, Scared and Talking are Reactions that only scripts use for now.
- **Which Repels play Pushed.** Pushed plays on every Character a Repel reaches: the target of a Targeted Repel, and every Character inside a Repel Pulse or Gravity Ripple. It plays whether or not the body moves, so an Anchored planet flinches while Rubbley takes the whole push ([#228](https://github.com/snackpackgames/Rubbley/issues/228)).
- **Spin and contacts.** While Spin is active Rubbley plays no Hit for any contact, matching his immunity to contact damage. The other Character in the contact still plays its own Hit. Each Deflect plays Rubbley's Deflect Reaction instead: a 0.5 s face-only beat with the Happy Expression, gaze on the deflected body, restarting on each new Deflect. Perfect-window Deflects look the same. A deflected body gets no Reaction of its own yet; that waits on the deflect design ([#228](https://github.com/snackpackgames/Rubbley/issues/228)).
- **Channels.** The winner owns the Expression and the gaze. The body animation of every active Reaction adds up, so Grow's swell plays under Attracting's Strain face without the face flickering.
- **Gaze** goes to the winner's cause. Rubbley's Idle looks at his aim target, then the nearest body closing on him, then his direction of travel. Other Characters' Idle looks at Rubbley when he is in range, and otherwise slowly around. Gaze ranges are measured between the two bodies' surfaces, not their centres, so a large Character such as a planet still sees Rubbley ([#224](https://github.com/snackpackgames/Rubbley/issues/224)).
- **Off screen**, the layer keeps tracking which Reactions are active but drives neither face nor body. Back on screen, it shows whatever is active then, with no catch-up.

## Considered Options

- **One actor state machine per Character, for gameplay and animation:** rejected. Overlapping gameplay states multiply its states, and animation would be coupled to gameplay code and its tests.
- **The winning Reaction owns face, body and gaze together:** rejected. Grow fires on every absorbed piece of Debris during Attract, so the face would flicker unless Grow got a cooldown.
- **Fixed one-shot and held kinds per Reaction:** rejected. Cutscenes need to hold Reactions that gameplay only plays, such as Hurt.
