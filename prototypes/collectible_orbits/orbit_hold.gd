class_name OrbitHold
extends RefCounted
## PROTOTYPE (ticket 120). The "Kept" hold: a force that nudges a piece back onto the
## Orbit it was launched on, not onto a circle as [CaptureAssist] does. It remembers the
## Orbit's specific energy and angular momentum round an unmoving inverse-square
## primary (an Anchored Body), and steers the piece's velocity toward the velocity a
## body with that energy and angular momentum has at its current distance. Ellipses
## stay ellipses; a knock that changes the Orbit is slowly paid back.


## The specific orbital energy (per kg) of a body at [param offset] from its primary,
## moving at [param velocity] relative to it, for a pull of [param pull_strength]
## (G × mass, m³/s²). Below 0 the Orbit is closed; from 0 the body escapes.
static func energy(offset: Vector3, velocity: Vector3, pull_strength: float) -> float:
	var flat_velocity := _on_plane(velocity)
	return flat_velocity.length_squared() / 2.0 - pull_strength / _on_plane(offset).length()


## The specific angular momentum (per kg) round +Y of a body at [param offset] moving
## at [param velocity]. Positive goes anticlockwise seen from above.
static func angular_momentum(offset: Vector3, velocity: Vector3) -> float:
	return _on_plane(offset).cross(_on_plane(velocity)).y


## The velocity, relative to the primary, that a body at [param offset] would have on
## the Orbit with [param target_energy] and [param target_angular_momentum]. The radial
## part keeps the sign of [param velocity]'s, so the body carries on the way it was
## swinging. Where that Orbit can't reach this distance, the radial part is 0 and the
## tangential part is the target's, so the body is steered back toward it.
static func target_velocity(
	offset: Vector3,
	velocity: Vector3,
	pull_strength: float,
	target_energy: float,
	target_angular_momentum: float,
) -> Vector3:
	var flat := _on_plane(offset)
	var radius := flat.length()
	var outward := flat / radius
	var across := Vector3.UP.cross(outward)
	var tangential := target_angular_momentum / radius
	var speed_squared := 2.0 * (target_energy + pull_strength / radius)
	var radial_squared := speed_squared - tangential * tangential
	var radial := 0.0
	if radial_squared > 0.0:
		var way := -1.0 if _on_plane(velocity).dot(outward) < 0.0 else 1.0
		radial = way * sqrt(radial_squared)
	return across * tangential + outward * radial


## The hold's force on a body of [param mass] kg: [param rate_per_second] × the gap
## between its velocity and [method target_velocity], like [CaptureAssist].
static func force(
	offset: Vector3,
	velocity: Vector3,
	mass: float,
	pull_strength: float,
	target_energy: float,
	target_angular_momentum: float,
	rate_per_second: float,
) -> Vector3:
	var target := target_velocity(
		offset,
		velocity,
		pull_strength,
		target_energy,
		target_angular_momentum,
	)
	return (target - _on_plane(velocity)) * rate_per_second * mass


static func _on_plane(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
