class_name MoveInputFrame
extends RefCounted
## One physics tick of input, the same for every control scheme (ADR 0013). Gameplay
## and the CameraRig read only this, never a device.

## Where the held Attract is this tick.
enum Attract {
	## Not held.
	IDLE,
	## Started this tick: gameplay resolves the target under [member MoveInputFrame.aim].
	PRESSED,
	## Still held after the tick it was pressed.
	HELD,
	## Let go this tick, or released by an interruption.
	RELEASED,
}

## Where the held Attract is this tick.
var attract := Attract.IDLE
## Whether the Attract pressed this tick must land on Rubbley or a glowing body: on
## empty space it does nothing, so a touch long press never places a Gravity Well.
var attract_needs_body := false
## Whether a Gravity Well was placed at [member aim] since the last tick, whatever is
## under it: a touch pinch-in. Several placements fire once.
var well_placed := false
## Whether Repel was pressed since the last tick. Several presses fire once.
var repel_fired := false
## Whether Spin was pressed since the last tick. Several presses fire once.
var spin_fired := false
## The aim, a world point on the Play Plane.
var aim := Vector3.ZERO
## How far from [member aim], in metres on the Play Plane, Rubbley's or a body's edge
## may be and still count as under it: forgiveness for an imprecise aim such as a
## finger's, and 0 for a precise one.
var aim_hit_radius_m := 0.0
## Like [member aim_hit_radius_m], but for Rubbley's edge alone: forgiving a finger or
## mouse click, so he is easy to hit even when his Mass is small.
var aim_rubbley_hit_radius_m := 0.0
## The Nudge in screen terms, x right and y up, length up to 1.
var nudge := Vector2.ZERO
