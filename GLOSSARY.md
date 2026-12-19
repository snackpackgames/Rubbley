# Rubbley

A 2.5D top-down physics action-puzzle game where the player fights by manipulating gravity.

## Language

**Play Plane**:
The single flat surface where all gameplay happens: movement, collision, gravity, aiming and pickups. Anything off it (backgrounds, camera height, cosmetic tumble) is presentation only.
_Avoid_: ground, field, arena, plane (unqualified)

### Gravity

**Celestial Body**:
A body that both pulls and is pulled by gravity. Only a few exist at once: Rubbley, planets, asteroids, large enemies.
_Avoid_: attractor, planet (as a general term)

**Passive Body**:
A body that is pulled by gravity but pulls nothing itself: debris, materials, small enemies.
_Avoid_: test particle, non-attractor

**Anchored Body**:
A Celestial Body that level design holds in place. It pulls but is never moved.

**Gravity Well**:
A temporary point of pull that Rubbley places in empty space with an untargeted Attract. It pulls hardest at its centre and is never pulled.
_Avoid_: well (unqualified), black hole

**Gravity Ripple**:
A one-off push outward from a point in space, made with an untargeted Repel. It shoves everything nearby away, Rubbley included, but stuns nothing.
_Avoid_: ripple (unqualified), shockwave, anti-well

**Gravega**:
Rubbley's power to change the gravity between himself and other bodies. Attract and Repel are uses of Gravega.
_Avoid_: Graviga (the old name, dropped because it evokes the Final Fantasy spell)

**Gravega Violet**:
The one colour that marks Gravega on screen, shared by every use of Attract and Repel and used for nothing else. Which of the two a player sees is told by direction: inward is Attract, outward is Repel.
_Avoid_: purple (unqualified), attract colour

**Gravega Beam**:
The violet beam a Targeted Attract or Targeted Repel draws between Rubbley and the glowing body, rooted at the heavier of the two.
_Avoid_: tether, tractor beam, line

**Orbit**:
The state of a lighter body circling a heavier one under gravity. Orbit is a state, not a move: a body enters it by being captured and leaves it by being pushed out.
_Avoid_: using "Orbit" as the name of a move (the moves are Attract, Repel, Spin)

**Capture Radius**:
The distance around a Celestial Body inside which a slower, lighter body is helped into Orbit.

**Capture**:
The span from the moment a heavier body's Capture Radius takes hold of a slower, lighter body until that body escapes. A Capture becomes an Orbit once the body completes a full lap; a captured body is not yet in Orbit.
_Avoid_: using "captured" and "in Orbit" interchangeably

**Drift**:
The gentle homing push that carries Rubbley toward a Stage's main exit, re-aimed every frame from where he is, so it hints the way and helps him recover without stopping him exploring. Rubbley has no other movement of his own; he steers only with Gravega.
_Avoid_: auto-scroll, thrust

### Stages and Chapters

**Stage**:
One large, explorable sector of space that Rubbley drifts through to its main exit, picked from the Chapter map. It may hide secret exits and challenges, and any unlocked Stage can be replayed.
_Avoid_: level (for what the player plays; a `Level` scene is how a Stage is built)

**Chapter**:
A group of Stages with its own look and palette, joined by branching paths on the Chapter map. It tracks a completion percentage, but advancing to the next Chapter only takes beating its final Stage, usually a boss.
_Avoid_: World, Area

**Scale Class**:
The band of Mass a Chapter's content is built around. Each Chapter climbs to a heavier Scale Class, so what threatened Rubbley in one becomes his Debris in the next, and its enemies shift from critters toward bodies with a will of their own.
_Avoid_: weight class, tier, size class, scale (unqualified)

**Scale Ladder**:
The ordered sequence of Scale Classes that a run of Chapters climbs, from dust and pebbles up to star systems. Each rung is a setting where bodies of that size live, and each Chapter's backdrop shows the next rung up. A side Chapter shares a rung with another Chapter instead of climbing.
_Avoid_: progression (unqualified), tier list

**Chapter map**:
The Candy Crush–style map the player picks Stages from, Chapter by Chapter, with locked Stages, branches and shortcuts.
_Avoid_: world map, level select

### Stage Features

**Stage Feature**:
Anything placed in a Stage: Set-pieces, Hazards, Obstacles, Enemies, Bystanders, Debris and Materials. Whether a Stage Feature is a Hazard, an Obstacle or an Enemy is its kind; it has at most one, never changes it during a Stage, and an Enemy outranks a Hazard, which outranks an Obstacle.
_Avoid_: element, entity, prop, object

**Hazard**:
A Stage Feature that costs Rubbley Mass and keeps to its own fixed pattern whatever he does.
_Avoid_: trap, damage zone

**Obstacle**:
A Stage Feature that shapes Rubbley's movement (blocks, bounces, slows, pushes or pulls him) without ever costing him Mass.
_Avoid_: wall, terrain (as a general term)

**Enemy**:
A Stage Feature that senses Rubbley and acts against him. Every Enemy can be beaten, and a beaten one is replaced by the Debris and Materials it spills.
_Avoid_: foe, mob, monster

**Ring Lane**:
An Obstacle band that carries every body inside it along its length at its own speed and direction. Lanes side by side can run at different speeds or opposite ways.
_Avoid_: current, conveyor, stream (unqualified)

**Set-piece**:
A reusable arrangement of Stage Features, which may include other Set-pieces, built around one gravity idea such as an orbit chain or a slingshot gate.
_Avoid_: encounter, room, chunk

### Collecting

**Debris**:
Loose Passive Bodies floating or orbiting in a stage that Rubbley absorbs into his Mass.
_Avoid_: resources, junk, pickups (as a general term)

**Material**:
A collectible Rubbley carries out of a stage to fuel progression. Materials lie in trails or are dropped by enemies.
_Avoid_: resources, currency, loot

### Moves

**Repel Pulse**:
A one-off burst of Repel from Rubbley in all directions, triggered on Rubbley himself. It shoves nearby bodies away and stuns enemies.
_Avoid_: shockwave, flick

**Stunned**:
A body that can't act for a short time. A Repel Pulse is one cause of it, not the only one.
_Avoid_: dazed, frozen, disabled

**Spin**:
A brief shield all the way around Rubbley that deflects whatever hits it. Spin is about timing, not aiming.
_Avoid_: deflector (as the move's name), parry

**Deflect**:
One bounce from Spin's shield: the lighter of Rubbley and the other body is turned away from the heavier. An Anchored Body is never deflected, so touching one during Spin is a contact, not a Deflect.
_Avoid_: parry, block, reflect

### Camera

**Nudge**:
A temporary shift of the view away from Rubbley that the player holds to peek ahead. It springs back to centre when released and never pushes Rubbley off screen.
_Avoid_: pan, camera drag, look

**Camera Zone**:
A region of a level that widens the view while Rubbley is inside it, such as a boss arena. It can show more of the level but never less than Rubbley's size calls for.
_Avoid_: camera trigger, framing volume

### Stats and Tuning

**Mass**:
How heavy Rubbley or any other body is. For Rubbley it is also his health and his size: damage takes Mass away, absorbed debris adds it, and he grows and shrinks with it.
_Avoid_: health, HP, weight, size (as a separate stat)

**Stamina**:
The single pool that all three moves draw on. It drains while a move is used and refills while none is.
_Avoid_: energy, mana, spin stamina (as a separate pool)

**Stats**:
A character's numbers that advancement can change, such as Mass limits, Stamina and Gravega strength.
_Avoid_: attributes, tuning (for upgradeable values)

**Stat Modifier**:
One change to a single Stat, either added or multiplied, that lasts for good or for a set time. Upgrades, power-ups and consumables are all Stat Modifiers.
_Avoid_: buff, perk, bonus

**Tuning**:
The fixed numbers that set how the game feels and how the simulation behaves, such as Capture Radius, speed caps, Drift strength and input thresholds. Advancement never changes them.
_Avoid_: config, constants, settings (which are the player's options)

### Platforms

**Minimum-Spec Device**:
The weakest device Rubbley promises to run well on, which defines the support floor for its platform. Weaker devices may install the game but are unsupported.
_Avoid_: low-end device, min spec (unqualified), test phone

**Playtest Build**:
The Full Game build that every merge to `main` publishes for playtesters on web. It is never sold, and it is always the latest `main`.
_Avoid_: dev build, nightly, demo

### Monetisation

**Full Game**:
Every level and feature Rubbley offers. It is what Steam and Epic sell and what the Unlock grants.
_Avoid_: paid version, pro, premium (as a noun)

**Free Tier**:
The set of always-free levels anyone can play without paying. It is all itch.io offers and where mobile players start.
_Avoid_: demo, lite, trial

**Unlock**:
The single one-time purchase on mobile that turns the Free Tier into the Full Game.
_Avoid_: IAP (unqualified), upgrade, premium unlock

### Characters

**Character**:
Any body that has a Floating Face and animates its body. It is an animation-side idea that cuts across the gravity classes: a Character can be a Celestial Body or a Passive Body.
_Avoid_: NPC, actor, creature

**Bystander**:
A Character that isn't an Enemy, such as an onlooker, a sleepy planet or a friendly critter. It can still be an Obstacle, like a sleepy planet whose pull bends Rubbley's path. A Floating Face marks a Character, not hostility: whether a body is hostile is read from its behaviour and Expression.
_Avoid_: NPC, neutral, friendly (as nouns)

**Floating Face**:
A flat 2D face that hovers just off one side of a body, showing its current Expression. It is a separate layer, not painted onto the body's surface. Any body can have one; Rubbley, planets and large enemies are the usual cases.
_Avoid_: decal, face texture, portrait, face (unqualified)

**Face Style**:
A set of face parts (eyes, pupils, brows, mouths) and the Expressions built from them. A shared style is worn by many Characters, each tinting and scaling it; a bespoke style belongs to one Character, such as Rubbley or a boss.
_Avoid_: face skin, face theme, face set

**Expression**:
One named state a Floating Face can show, such as neutral, hurt or talking. It may be a single still or a short loop.
_Avoid_: emotion, mood, emote

**Reaction**:
A Character's named response to something that happens to it or something it does, such as being hit, captured into Orbit, using Spin or breaking apart. It pairs an Expression and a gaze with a body animation: only one Reaction at a time shows its Expression and gaze, but the body animations of all active Reactions layer together.
_Avoid_: emote, animation event
