# Gameplay reads one device-agnostic Move Input frame per tick

All three control schemes feed one autoload, Move Input, which once per physics tick produces a frame with the following fields. Gameplay and the CameraRig read only that frame and never see a device.

- **Attract**: pressed, held or released
- **Repel fired** and **Spin fired**
- **Aim**: a world point on the Play Plane
- **Nudge**: a vector of length ≤ 1
- **Aim hit radius**: how far from the aim an edge may be and still count as under it. It is 0 for a precise aim, and the touch scheme's forgiving radius for a long press. It was added with the touch scheme.

Bindings for controller and keyboard are named actions in Godot's native `InputMap`. The touch recognisers are hand-rolled. A polled frame keeps every scheme on the same path through gameplay, and tests can inject frames without faking devices.

## Considered Options

- **G.U.I.D.E for every scheme**: rejected. It's pre-1.0, and it can't classify a two-finger gesture early and lock it until lift, or recognise a one-finger swipe. We'd write the hard touch recognisers anyway, so it would only cover the easy parts. Same reasoning as Phantom Camera in [ADR 0007](0007-player-centred-camera-rig.md).
- **Signals per move instead of a polled frame**: rejected. One-shots could fall between render frames and physics ticks, and gameplay would have to rebuild held state from events.
- **A Move Input node in each level scene**: rejected in favour of an autoload, because input and interruptions such as focus loss are app-wide. A singleton rule from the architecture-conventions decision takes precedence over this.

## Consequences

- **Edges are latched between ticks.** A press and release inside one tick shows up as pressed on that tick and released on the next. An untargeted Attract still places its Gravity Well, and a held Attract lasts at least one tick. Several Repel or Spin presses within one tick fire once.
- **Move Input computes the aim; gameplay resolves the target.** Touch and mouse cast a ray from the screen through the camera onto y = 0, so the CameraRig registers itself with Move Input. A controller stick at rest aims at Rubbley. A tilted stick places an absolute cursor and runs the snap, full-tilt reach and R1/RB cycling against a targetable-bodies query that gameplay registers ([ADR 0012](0012-aim-decides-the-move.md)). Gameplay then decides what is under the point, the same way for every scheme.
- **Every scheme is live at once.** Button inputs are OR'd. The scheme that last moved the aim owns the aim, the button prompts and whether a reticle or cursor is shown. Mouse-from-touch and touch-from-mouse emulation are both off in project settings. Godot's web build sends mouse motion for a moving finger anyway, so mouse motion never takes the aim while a finger is down.
- **Touch fingers are allocated as follows:**
  - The first finger down is a swipe candidate. Spin is a rub on Rubbley: the finger fires Spin once it passes the swipe thresholds only if it went down on him, within his radius plus a generous Rubbley touch radius. A finger down anywhere else never Spins, so a pinch whose first finger moves fast is never read as a swipe.
  - A second finger inside a short window cancels the swipe candidate and starts two-finger classification.
  - A pinch-out fires Repel, and a pinch-in places a Gravity Well at the pinch centre whatever is under it, both at the moment of classification, not at lift. The aim (pinch centre) and the target are taken at that moment.
  - When either pinch finger lifts, the pair ends. The remaining finger is ignored until it lifts too.
  - A lone swipe candidate that rests within a small slop for the long-press time (at most half a second) on Rubbley or a glowing body is a long press. It starts Attract aimed where the finger went down, and lifting the finger ends it. Only one long press holds at a time. A finger resting on empty space is refused, so it never holds the long press from a finger that lands later.
  - Touch Attract is the long press alone. *Changed 2026-12-10: a pinch was too hard to land quickly on a small or moving target, so pinch-in only places Gravity Wells.*
  - A press on a touch index that is still down means the platform lost its lift. The old finger is released first, so nothing it held stays held.
  - Other resting fingers that haven't crossed any threshold stay unclassified, with no timeout.
  - Any further finger is a swipe candidate only, so a third finger on Rubbley can Spin.
- **Interruptions release everything.** A touch cancel, focus loss, controller disconnect, pause or open menu releases a held Attract, zeroes Nudge and drops recogniser state. Fingers down at that moment are ignored until they lift. Other input is then swallowed until every button, key and trigger has been released. Fingers don't hold the swallowing: a finger whose lift the platform lost would otherwise swallow all input for good, and the recogniser already ignores the fingers that were down.
- **Thresholds are tuning data.** These live in one input tuning resource, whose format follows the tuning-data decision:
  - Trigger press points, with hysteresis
  - Swipe distance and speed
  - The second-finger window
  - The pinch-vs-Nudge thresholds
  - The long-press time and slop
  - The touch hit radius, and Rubbley's larger touch radius, which also decides whether a long press or a pinch-out is on him
  - The stick deadzones
  - Controller aim: range, snap radius, full-tilt threshold, cone and reach, hysteresis, distance bias and release grace

  The Spin lockout was first listed here too. It moved to Spin Tuning ([ADR 0017](0017-stats-and-tuning-as-typed-resources.md)) when Spin was built: it's a game rule, not a threshold for recognising input. Every press reaches gameplay as Spin fired, and gameplay refuses one during the lockout. That puts the refusal where Stamina is spent, and lets simulation tests drive it with injected frames.
- **Recognisers are plain GDScript classes.** They take timestamped touch events and use no Node and no `Input` singleton, so their tests run headless in `test/unit/`. Each scheme gets one end-to-end smoke test through `Input.parse_input_event` in `test/input/`, run under xvfb ([ADR 0011](0011-gdunit4-split-suites-linux-ci.md)).
- **No rebind UI yet.** Bindings are named `InputMap` actions, so a rebind screen can be added later. Touch gestures are fixed. Steam Input already lets Deck and Steam players remap.
