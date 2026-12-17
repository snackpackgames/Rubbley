class_name AimTarget
extends RefCounted
## What is under the aim when a move starts (ADR 0012), which decides the use of the move
## that fires. Rubbley wins ties, so a self-move never misfires onto a body next to him.

## What the aim is on.
enum Kind {
	## Rubbley himself: Attract on self, or a Repel Pulse.
	RUBBLEY,
	## A glowing Celestial Body: Targeted Attract, or Targeted Repel.
	CELESTIAL_BODY,
	## Anything else: a Gravity Well, or a Gravity Ripple.
	EMPTY_SPACE,
}

# How close two forgiven edges' distances must be to count as a tie, in metres.
const _TIE_M := 0.001

## What the aim is on.
var kind := Kind.EMPTY_SPACE
## For [constant Kind.CELESTIAL_BODY], the body's index in the arrays given to
## [method resolve]; -1 otherwise.
var body_index := -1


## Returns what is under [param aim]: Rubbley at [param rubbley_at] with radius
## [param rubbley_radius_m], else the glowing body at [param body_positions] with
## [param body_radii] whose edge the aim is deepest behind, else empty space.
## [param hit_radius_m] forgives an imprecise aim, such as a finger's: anything whose edge
## is within it of the aim counts as under it. [param rubbley_hit_radius_m] forgives more
## around Rubbley alone, so he is easy to aim at with a finger; it never shrinks below
## [param hit_radius_m]. An aim inside an edge beats one that is only forgiven. Among
## forgiven edges the nearest wins, Rubbley's counted as nearer by his extra forgiveness,
## and he wins a tie. Distances are measured on the Play Plane.
static func resolve(
	aim: Vector3,
	rubbley_at: Vector3,
	rubbley_radius_m: float,
	body_positions: PackedVector3Array,
	body_radii: PackedFloat64Array,
	hit_radius_m := 0.0,
	rubbley_hit_radius_m := 0.0,
) -> AimTarget:
	var target := AimTarget.new()
	var on_plane := _flat(aim)
	var past_rubbley := on_plane.distance_to(_flat(rubbley_at)) - rubbley_radius_m
	if past_rubbley <= 0.0:
		target.kind = Kind.RUBBLEY
		return target
	var deepest := hit_radius_m
	for i in body_positions.size():
		var past_edge := on_plane.distance_to(_flat(body_positions[i])) - body_radii[i]
		if past_edge <= deepest:
			deepest = past_edge
			target.kind = Kind.CELESTIAL_BODY
			target.body_index = i
	var inside_body := target.kind == Kind.CELESTIAL_BODY and deepest <= 0.0
	var rubbley_radius := maxf(rubbley_hit_radius_m, hit_radius_m)
	var extra_m := maxf(rubbley_hit_radius_m - hit_radius_m, 0.0)
	if not inside_body and rubbley_radius > 0.0 and past_rubbley - extra_m <= deepest + _TIE_M:
		target.kind = Kind.RUBBLEY
		target.body_index = -1
	return target


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
