class_name OrbitKeeper
extends Node
## PROTOTYPE (ticket 120). Switches how the pieces of its [DebrisField]s keep their
## Orbits, once they have been scattered:
## [br]- [constant Hold.FREE]: nothing holds them, as on main (the db0f0e2 sandbox spike).
## [br]- [constant Hold.RINGS]: the pieces become capturable, so the primary's capture
## assist (ADR 0006) pulls each toward a circle inside its Capture Radius.
## [br]- [constant Hold.KEPT]: an [OrbitHold] holds each piece to the Orbit it was
## launched on, ellipse or circle, while it is inside the max range. Escapers are let go.

## How the pieces keep their Orbits.
enum Hold {
	## Free Orbits: knocks and collisions change them for good.
	FREE,
	## The capture assist rounds every Orbit inside the Capture Radius into a circle.
	RINGS,
	## Each piece is held to its own launched Orbit.
	KEPT,
}

## How the pieces keep their Orbits. Read when the fields have scattered.
@export var hold := Hold.FREE
## The fields whose pieces to hold. Only fields with a primary are held.
@export var fields: Array[DebrisField] = []
## The level's gravity, for the primaries' pull and the max range.
@export var gravity_tuning: GravityTuning
## How fast [constant Hold.KEPT] closes the gap to the launched Orbit, per second.
@export_range(0.0, 10.0, 0.01, "or_greater") var kept_rate_per_second := 0.5

var _started := false
var _kept: Array[KeptOrbit] = []


func _physics_process(_delta: float) -> void:
	if not _started:
		_start()
		return
	if hold != Hold.KEPT:
		return
	for entry in _kept:
		var piece := entry.piece
		var primary := entry.primary
		if not is_instance_valid(piece) or piece.is_queued_for_deletion():
			continue
		var offset := piece.global_position - primary.global_position
		if Vector2(offset.x, offset.z).length() > gravity_tuning.max_range_m:
			continue
		piece.apply_central_force(
			OrbitHold.force(
				offset,
				piece.linear_velocity - primary.linear_velocity,
				piece.mass,
				_pull_strength(primary),
				entry.energy,
				entry.angular_momentum,
				kept_rate_per_second,
			),
		)


## The pieces of the held fields that still exist.
func pieces() -> Array[RigidBody3D]:
	var result: Array[RigidBody3D] = []
	for field in fields:
		for child in field.get_children():
			var piece := child as RigidBody3D
			if piece != null and not piece.is_queued_for_deletion():
				result.append(piece)
	return result


func _start() -> void:
	_started = true
	for field in fields:
		if field.primary == null:
			continue
		for child in field.get_children():
			var piece := child as PlayPlaneBody
			if piece == null:
				continue
			match hold:
				Hold.RINGS:
					piece.tuning = piece.tuning.duplicate() as BodyTuning
					piece.tuning.capturable = true
				Hold.KEPT:
					_keep(piece, field.primary)


func _keep(piece: RigidBody3D, primary: RigidBody3D) -> void:
	var offset := piece.global_position - primary.global_position
	var velocity := piece.linear_velocity - primary.linear_velocity
	var pull_strength := _pull_strength(primary)
	var target_energy := OrbitHold.energy(offset, velocity, pull_strength)
	if target_energy >= 0.0:
		return
	var entry := KeptOrbit.new()
	entry.piece = piece
	entry.primary = primary
	entry.energy = target_energy
	entry.angular_momentum = OrbitHold.angular_momentum(offset, velocity)
	_kept.append(entry)


func _pull_strength(primary: RigidBody3D) -> float:
	return gravity_tuning.gravitational_constant * primary.mass


## A piece [constant Hold.KEPT] holds, and the Orbit it holds it to.
class KeptOrbit:
	## The held piece.
	var piece: RigidBody3D
	## The Anchored Body it orbits.
	var primary: RigidBody3D
	## The launched Orbit's specific energy, J/kg.
	var energy := 0.0
	## The launched Orbit's specific angular momentum round +Y, m²/s.
	var angular_momentum := 0.0
