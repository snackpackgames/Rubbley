Researched 2026-12-15 for [How do gravity and orbit games teach their mechanics in early levels?](https://github.com/snackpackgames/Rubbley/issues/253)

# How gravity, orbit and growth games teach their mechanics

**Question:** how do Super Mario Galaxy, Angry Birds Space, Osmos, Outer Wilds, Katamari Damacy and similar games teach their core mechanics in their first levels? The ask covers concrete teaching beats, pacing, how slingshots and orbits are introduced, how growth or size is introduced, and failure-safe tutorial patterns. This is evidence for Rubbley's Chapter 1 teaching curve (map #167).

## Answer in brief

- **Primary-source evidence is thin.** Developers rarely publish their tutorial structure. The talks that would hold it (the two Osmos GDC sessions) are only on GDC Vault behind a listing. What is below is what the fetched primary sources (developer interviews, post-mortems, Iwata Asks, official pages) actually say. Claims from reviews or encyclopedias are marked as such. Per-level counts for the first levels of each game could not be verified from a primary source, so none are given.
- **Teach by changing the world, not by adding text.** Osmos opens with one line of text and teaches by play; Katamari uses no words and lets objects of growing scale carry the lesson; Mario Galaxy's designers prefer a layout that is readable "with one glance" over hints.
- **Make the physics visible.** Osmos draws the orbit and turns it red when it will fall into an Attractor; Angry Birds Space draws gravity fields as halos (review-sourced).
- **Failure is cheap or reframed.** Outer Wilds resets to the campfire with knowledge kept; Osmos lets the player slow or speed time; Mario Galaxy 2 adds optional help for weaker players.
- **Gravity is the hardest thing to make a beginner version of.** Osmos's designer says this outright.

## Per-game findings

### Osmos (growth by absorbing, propulsion costs mass, Attractors give orbits)

Closest match to Rubbley: mass is both health and movement fuel, and gravity "Attractor" levels are the late, signature content.

- **Movement is taught with almost no text.** The game opens with Newton's third law ("For every action there is an equal and opposite reaction"), then the player aims the cursor and the mote ejects matter the other way. This is from a review, not the developer ([Game and Player review](https://www.gameandplayer.net/articles/2009/08/osmos.html); the opening quote is also noted by [Hand Eye Society](https://www.handeyesociety.com/spotlight-games/spotlight-game-osmos/)). The designer calls introducing the basic mass-propulsion navigation the trickiest design problem and credits the opening quote with helping (summarised from the 2009 IGF interview, [gamedev.net](https://click.gamedev.net/tutorials/industry/interviews/igf-09-interviews-part-2-r2619), which could not be fetched directly from this environment).
- **Two tutorial levels took 60-70 iterations.** Andy Nealen: "Those two tutorial levels went through about 60-70 iterations, until we liked them." The intro levels were tweaked by the other designers and later became those tutorials ([GamingBolt interview](https://gamingbolt.com/an-interview-with-andy-nealen-game-developer-designer-enthusiast-and-researcher)). Takeaway on pacing: the whole movement-and-absorption lesson fits in two short levels, but the team treated them as the most-iterated content in the game.
- **Size is shown as colour.** Smaller motes are blue, larger are red. A red mote is a threat "until you have absorbed enough smaller ones to outgrow them" ([Wikipedia: Osmos](https://en.wikipedia.org/wiki/Osmos); [Game and Player](https://www.gameandplayer.net/articles/2009/08/osmos.html)). Size comparison is read at a glance, with no numbers.
- **Difficulty zones.** Levels fall into Sentient (active hunters), Ambient (large fields of inactive motes) and Force (Attractors) ([Wikipedia: Osmos](https://en.wikipedia.org/wiki/Osmos)). A feature in Game Developer says the "difficulty curve is intended to give players the opportunity to build an intuition about it", that Ambient levels get bigger while the player starts smaller, and that the third zone of the Force levels cannot be brute-forced: the designer recommends reading about orbital manoeuvres ([Game Developer: Road to the IGF](https://gamedeveloper.com/game-platforms/road-to-the-igf-hemisphere-s-i-osmos-i-)). The Scaredy mote is described there as "wily, but non-threatening -- good for tutorials", so a harmless, evasive actor is used for early lessons.
- **Orbits are the hard part to teach.** Eddy Boxerman: "One interesting problem was the difficulty curve of the gravitational levels." He found it "incredibly difficult... to make a 'beginner' version of those levels": if gravity was too weak the Attractors had little apparent effect, too strong and the level became very hard. The fix that worked was one immobile Attractor in the centre with everything else orbiting it, which gives strong gravity with long-term stability. These became the game's "signature" level type ([CDM interview](https://cdm.link/2009/09/music-physics-space-in-perfect-fusion-interview-creators-of-game-osmos/)).
- **The orbit is drawn.** In Attractor levels a thin grey line shows the mote's current orbit; it turns red when the path projects into the Attractor, and a small adjustment stabilises it ([Game and Player](https://www.gameandplayer.net/articles/2009/08/osmos.html)). An optional trajectory tool plots the path a short time ahead ([Wikipedia: Osmos](https://en.wikipedia.org/wiki/Osmos)).
- **The player controls pace.** The team wanted "the player to be able to control the pace and difficulty to their level of comfort" ([CDM interview](https://cdm.link/2009/09/music-physics-space-in-perfect-fusion-interview-creators-of-game-osmos/)); the time-warp lets players speed up long voyages and slow down for precise collisions ([Game Developer](https://gamedeveloper.com/game-platforms/road-to-the-igf-hemisphere-s-i-osmos-i-)).
- GDC sessions that should hold the tutorial detail but are listings only here: [Minimalist Game Design: Growing OSMOS](https://www.gdcvault.com/play/1012298/Minimalist-Game-Design-Growing) (2010) and [Minimalism and OSMOS: a Post-Mortem](https://gdcvault.com/play/1014042/Minimalism-and-OSMOS-a-Post).

### Katamari Damacy (growth and size management)

- **No words, only rolling.** Controls are the two analog sticks; "All you're doing is rolling; there are no miracle power-up items or friends who help you." The game "uses no words", so it plays without Japanese ([Game Developer postmortem](https://gamedeveloper.com/design/postmortem-the-singular-design-of-namco-s-katamari-damacy-2004-)).
- **Objects teach scale.** Growth is taught through the objects themselves: increasingly large items, including animals and people, "express a great change in scale". Object sizes were tuned by trial and error. One stage starts at 1 m and ends past 500 m ([same postmortem](https://gamedeveloper.com/design/postmortem-the-singular-design-of-namco-s-katamari-damacy-2004-)). The "can only pick up things smaller than you" gate is widely described but was not stated in the sources fetched here.
- **Pacing pressure is a time limit.** "The only other real obstacle is a time limit for most stages"; the designer wanted to remove it but could not make the game fun without one ([same postmortem](https://gamedeveloper.com/design/postmortem-the-singular-design-of-namco-s-katamari-damacy-2004-)). Takahashi later said he disliked the size goal and time limit as a formula ([GDC 2009 lecture](https://www.gamedeveloper.com/game-platforms/gdc-keita-takahashi---the-complete-gdc-lecture)).
- **Shrinking is a failure cost that did not work.** A planned crumbling feature (a 300 m katamari dropping to 2 m on a bad collision) was only minimally implemented and "became vague and wasn't very effective in the end" ([postmortem](https://gamedeveloper.com/design/postmortem-the-singular-design-of-namco-s-katamari-damacy-2004-)). This is relevant because Rubbley's Mass is also health.
- **Feedback is multisensory.** Sound, vibration and combo effects (fireworks, confetti, stars) reinforce rolling ([postmortem](https://gamedeveloper.com/design/postmortem-the-singular-design-of-namco-s-katamari-damacy-2004-)).

### Super Mario Galaxy (spherical gravity)

Primary sources fetched cover design intent but not the first-stage sequence; no per-stage teaching beats could be verified.

- **Gravity is the theme and was kept readable.** The Galaxy 1 Iwata Asks teaser says "the main theme is gravity" and that the game "was made so that it would be easy for beginners". Koizumi notes many players "lose track of where they are" in 3D fields and that a camera chosen before play was a burden ([Iwata Asks, Galaxy vol. 1: Listening to Many Voices](https://www.nintendo.com/en-gb/Iwata-Asks/Iwata-Asks-Super-Mario-Galaxy/Volume-1-The-Producer-and-Director/2-Listening-to-Many-Voices/2-Listening-to-Many-Voices-230081.html)).
- **Small spheres cannot get you lost.** Miyamoto: running around a sphere returns you to where you started. The team "got rid of the places that would be difficult to understand" and consciously structured the game so its appeal is two-dimensional; difficulty could be judged by sight ([Iwata Asks, Galaxy 2 vol. 1](https://www.nintendo.com/en-gb/Iwata-Asks/Iwata-Asks-Super-Mario-Galaxy-2/Volume-1-Miyamoto/1-Playing-a-3D-Game-Like-It-s-2D/1-Playing-a-3D-Game-Like-It-s-2D-230816.html)).
- **Design over hints.** Shirai (Galaxy 2): a Toad hint was "a bad solution"; he prefers "a design in which with one glance you can tell what Mario needs to do". Difficulty was tuned so "you won't think something is impossible", hard EX stages are optional, and Co-Star mode and Bee Mario let weaker players still finish ([Iwata Asks, Galaxy 2 vol. 2](https://3e8.org/writings/iwata-asks/super-mario-galaxy-vol-2.html), a mirror of the Nintendo text). Galaxy 2 also cut tutorials for returning players and supplied a help DVD (search snippet from Nintendo's interview; not read in full).
- **Observation, not verified:** the opening galaxies are commonly said to introduce one gravity idea at a time; no primary source for that was found.

### Angry Birds Space (planetary slingshot)

- **Gravity changes the slingshot.** Objects float in zero gravity and travel in straight lines; most levels have planets with their own fields that bend a bird's flight after launch ([Wikipedia: Angry Birds Space](https://en.wikipedia.org/wiki/Angry_Birds_Space)). Gravity fields are drawn as faint blue halos (review summary, not verified directly).
- **Pacing.** The game launched with 60 levels in episodes of 30, each with its own gimmick; the first launch pack, "Pig Bang", is described by reviewers as more of a tutorial for the new physics ([TouchArcade review](https://toucharcade.com/2012/03/22/angry-birds-space-review-the-final-frontier), as reported by search; page itself returned 403). Some levels have no gravity at all, others mix gravity-free zones with large bodies. Power-ups arrived later.
- **Gap:** no Rovio designer interview on the level-by-level introduction was found; the Engadget hands-on that mentions a "thorough run through" has no designer quotes.

### Outer Wilds (orbital flight, knowledge as progression)

- **Failure is a reset, not a penalty.** The time loop means "you then wake up fireside again, with all the knowledge you acquired" ([Game Developer: Live, die, repeat](https://www.gamedeveloper.com/design/live-die-repeat-how-i-outer-wilds-i-piques-curiosity-in-an-ambivalent-solar-system)). Outer Wilds and Dark Souls "are not really interested in actually punishing the players" ([Game Developer: critical analysis](https://gamedeveloper.com/design/outer-wilds-critical-analysis)).
- **Start from the familiar.** An early build that dropped an object into the village failed; Beachum concluded players cannot be curious about something "unless they're already familiar" with their surroundings. The final onboarding is to gather launch codes first, then fly ([Live, die, repeat](https://www.gamedeveloper.com/design/live-die-repeat-how-i-outer-wilds-i-piques-curiosity-in-an-ambivalent-solar-system)). The same critical analysis notes the opening hour feels "ordinary" because designers think players "need to be eased in".
- **Gap:** neither article says how flight or orbits are taught; the planets run on a physics system but no teaching beats were stated.

### Kerbal Space Program (similar; orbits taught explicitly)

Only community and official wiki guidance surfaced; no developer interview on tutorial design. Maneuver nodes are placed by right-clicking the orbit and are gated behind facility upgrades in career mode, and KSP2 shipped animated tutorial videos for onboarding (search results, [KSP wiki](https://wiki.kerbalspaceprogram.com/wiki/Tutorial), which blocked direct fetch). Treat as a pointer, not evidence.

## Cross-game patterns

| Pattern | Seen in | Source strength |
|---|---|---|
| One verb at a time; tutorials are a handful of short levels, heavily iterated | Osmos (two tutorial levels, 60-70 iterations) | Developer interview |
| Almost no text; the world and a single line carry the lesson | Osmos, Katamari | Developer postmortem / review |
| Compare size by colour or scale, not numbers | Osmos (blue/red), Katamari (scale of objects) | Review, postmortem |
| Draw the physics (orbit line, field halo) and warn before failure | Osmos (orbit turns red), Angry Birds Space (halos) | Review |
| Orbits and gravity are the hardest content to tutorialise; stabilise first with one heavy fixed body | Osmos central Attractor | Developer interview |
| Player controls pace; cheap or reset failure | Osmos time-warp, Outer Wilds loop | Developer / article |
| Read-at-a-glance layout beats hint popups; difficulty visible by sight; optional hard content | Mario Galaxy | Iwata Asks |
| Shrink-on-failure was tried and abandoned | Katamari | Developer postmortem |

## Implications for Rubbley

Suggestions for the Chapter 1 teaching curve, not decisions.

1. **Teach in layers, one verb per stage section.** Osmos spends two heavily iterated levels on its single movement verb. Rubbley could give Attract-on-self and Mass absorption their own opening beat before any enemy or hazard, then Repel, then Spin, then Orbit.
2. **Introduce Orbit with a single heavy Anchored Body.** Osmos found a lone immobile central body the only stable way to build beginner orbital levels. A first Orbit beat could be one big Anchored Body with Debris already orbiting it, so Capture is seen before the player has to cause it.
3. **Draw the Orbit.** Osmos's grey line that turns red on a bad path maps to a predicted-path hint and a Capture Radius glow. Consider showing both only during the first Orbit stages and hiding them later.
4. **Use size comparison that reads without numbers.** Colour-coded bodies by Mass relative to Rubbley (as in Osmos) or visible scale (as in Katamari) could carry the Mass-as-health lesson, including which bodies pull Rubbley rather than the reverse.
5. **Treat Repel-slingshot as a later, optional beat.** None of the games found teach a slingshot exit in the first levels; Angry Birds Space gives gravity its own opening pack and adds power-ups later. Rubbley's slingshot exit could be taught only after Capture is comfortable.
6. **Make early failure cheap and legible.** Outer Wilds (reset keeps knowledge) and Mario Galaxy 2 (optional help, optional hard stages) both avoid punishing the learner. Katamari's abandoned shrink-on-failure is a caution for Mass-as-health: early Chapter 1 hazards might cost little Mass, and Drift already gives recovery.
7. **Let the player slow the moment down.** Osmos's time control is a comfort tool for orbital precision; Rubbley has no equivalent. A related question for the map is whether early orbit stages should be slower or larger rather than adding a control.
8. **Gaps worth a follow-up or a playtest.** Per-level teaching order for Mario Galaxy, Angry Birds Space and Outer Wilds was not found in primary sources. If it matters, watching those openings and logging each new idea per level would give the missing counts.
