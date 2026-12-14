class_name OrbitFieldTrial
extends Node3D
## PROTOTYPE (ticket 120). A headless trial world: one Anchored planet with the
## sandbox's Planet2Ellipses field round it (12 Debris, 12 to 22 m out, launched at
## 0.8 to 1.25 × circular speed), held by an [OrbitKeeper], and optionally an intruder
## of Rubbley's Mass that Drift carries straight through the field. Call [method build]
## before adding it to the tree, then [method seed_world] once it is in.

const ANCHORED_PLANET := preload("res://game/bodies/planet/anchored_planet.tscn")
const DEBRIS := preload("res://game/bodies/debris/debris.tscn")
const GRAVITY_TUNING := preload("res://game/gravity/gravity_tuning.tres")
const RUBBLEY_TUNING := preload("res://game/bodies/rubbley/rubbley_tuning.tres")
## Rubbley's starting Mass in rubbley.tscn.
const INTRUDER_MASS_KG := 10.0
## Rubbley's collider radius at that Mass, roughly.
const INTRUDER_RADIUS_M := 1.0
## The sandbox Rubbley's starting velocity, so the intruder flies through rather than
## falling onto the planet at Drift speed alone.
const INTRUDER_LAUNCH := Vector3(12, 0, 0)

## The planet the field orbits.
var planet: RigidBody3D
## The field round [member planet].
var field: DebrisField
## The hold under trial.
var keeper: OrbitKeeper
## The body Drift carries through the field, or null.
var intruder: RigidBody3D

# Per piece (by instance id): closest and furthest distance from the planet since the
# last reset, and whether it has ever left the max range.
var _closest: Dictionary[int, float] = { }
var _furthest: Dictionary[int, float] = { }
var _lost: Dictionary[int, bool] = { }
# Pieces whose launched Orbit already reached past the max range: escapers by design.
var _launched_out: Dictionary[int, bool] = { }
# Each piece's launched Orbit: specific energy and angular momentum round the planet.
var _launch_energy: Dictionary[int, float] = { }
var _launch_angular_momentum: Dictionary[int, float] = { }
var _intruder_closest_m := INF


## Sets the trial up: [param hold] is an [enum OrbitKeeper.Hold]. With
## [param intruder_lane_z] set (not NAN), an intruder starts 45 m to the planet's left
## at that Z, launched and drifting right along +X.
func build(hold: OrbitKeeper.Hold, intruder_lane_z := NAN) -> void:
	var gravity := GravitySystem.new()
	gravity.name = "GravitySystem"
	gravity.tuning = GRAVITY_TUNING
	add_child(gravity)

	planet = ANCHORED_PLANET.instantiate() as RigidBody3D
	planet.name = "Planet"
	add_child(planet)

	field = DebrisField.new()
	field.name = "Field"
	field.debris_scene = DEBRIS
	field.gravity_tuning = GRAVITY_TUNING
	field.scatter_seed = 2
	field.count = 12
	field.min_distance_m = 12.0
	field.max_distance_m = 22.0
	field.primary = planet
	field.min_speed_multiple = 0.8
	field.max_speed_multiple = 1.25
	var field_rng := Rng.new()
	field_rng.name = "Rng"
	field.add_child(field_rng)
	field.rng = field_rng
	add_child(field)

	if not is_nan(intruder_lane_z):
		intruder = _make_intruder(Vector3(-45.0, 0.0, intruder_lane_z))
		add_child(intruder)
		gravity.drift_body = intruder.get_node("GravityBody") as GravityBody
		gravity.drift_direction = Vector3.RIGHT

	keeper = OrbitKeeper.new()
	keeper.name = "Keeper"
	keeper.hold = hold
	keeper.fields = [field]
	keeper.gravity_tuning = GRAVITY_TUNING
	add_child(keeper)


## Seeds every [Rng] in the trial from [param stage_seed], which scatters the field.
func seed_world(stage_seed: int) -> void:
	var stage_rng := RandomNumberGenerator.new()
	stage_rng.seed = stage_seed
	Rng.seed_subtree(self, stage_rng)


## Forgets the closest and furthest distances, so the next window starts afresh.
func reset_window() -> void:
	_closest.clear()
	_furthest.clear()


## Records every piece's distance from the planet. Call once a tick.
func sample() -> void:
	if intruder != null:
		var intruder_offset := intruder.global_position - planet.global_position
		_intruder_closest_m = minf(
			_intruder_closest_m,
			Vector2(intruder_offset.x, intruder_offset.z).length(),
		)
	for piece in keeper.pieces():
		var id := piece.get_instance_id()
		var offset := piece.global_position - planet.global_position
		var distance := Vector2(offset.x, offset.z).length()
		if not _launched_out.has(id):
			_launched_out[id] = _reaches_past_range(offset, piece.linear_velocity)
			_launch_energy[id] = OrbitHold.energy(offset, piece.linear_velocity, _pull_strength())
			_launch_angular_momentum[id] = OrbitHold.angular_momentum(
				offset,
				piece.linear_velocity,
			)
		var closest: float = _closest.get(id, INF)
		var furthest: float = _furthest.get(id, 0.0)
		_closest[id] = minf(closest, distance)
		_furthest[id] = maxf(furthest, distance)
		if distance > GRAVITY_TUNING.max_range_m:
			_lost[id] = true


## What the window shows, as a [OrbitFieldTrial.Report].
func report() -> Report:
	var result := Report.new()
	var pieces := keeper.pieces()
	result.pieces = pieces.size()
	result.lost = _lost.size()
	for id in _lost:
		if _launched_out.get(id, false):
			result.launched_out += 1
	if intruder != null:
		result.intruder_closest_m = _intruder_closest_m
		var end := intruder.global_position - planet.global_position
		result.intruder_end_m = Vector2(end.x, end.z).length()
	for piece in pieces:
		var id := piece.get_instance_id()
		if _lost.get(id, false) or not _closest.has(id):
			continue
		result.add_band(_furthest[id] / _closest[id])
	return result


## Scales every piece's velocity by [param speed_multiple], as if each took the same
## knock: below 1 slows them, so their Orbits drop inward.
func knock(speed_multiple: float) -> void:
	for piece in keeper.pieces():
		piece.linear_velocity *= speed_multiple


## How many pieces were launched on a closed Orbit inside the max range and never lost.
func closed_and_kept() -> int:
	var count := 0
	for piece in keeper.pieces():
		var id := piece.get_instance_id()
		if not _launched_out.get(id, true) and not _lost.get(id, false):
			count += 1
	return count


## Of [method closed_and_kept]'s pieces, how many are back on their launched Orbit: specific
## energy and angular momentum both within [param tolerance] × their launched values.
func back_on_launched_orbit(tolerance: float) -> int:
	var count := 0
	for piece in keeper.pieces():
		var id := piece.get_instance_id()
		if _launched_out.get(id, true) or _lost.get(id, false):
			continue
		var offset := piece.global_position - planet.global_position
		var energy := OrbitHold.energy(offset, piece.linear_velocity, _pull_strength())
		var angular_momentum := OrbitHold.angular_momentum(offset, piece.linear_velocity)
		var launch_energy: float = _launch_energy[id]
		var launch_angular_momentum: float = _launch_angular_momentum[id]
		if (
			absf(energy - launch_energy) <= absf(launch_energy) * tolerance
			and absf(angular_momentum - launch_angular_momentum)
			<= absf(launch_angular_momentum) * tolerance
		):
			count += 1
	return count


func _pull_strength() -> float:
	return GRAVITY_TUNING.gravitational_constant * planet.mass


# Whether an Orbit launched from [param offset] at [param velocity] reaches past the max
# range: it escapes, or its furthest point (from vis-viva) lies outside.
func _reaches_past_range(offset: Vector3, velocity: Vector3) -> bool:
	var pull_strength := _pull_strength()
	var energy := OrbitHold.energy(offset, velocity, pull_strength)
	if energy >= 0.0:
		return true
	var angular_momentum := OrbitHold.angular_momentum(offset, velocity)
	var furthest := (
		(-pull_strength - sqrt(
			pull_strength * pull_strength + 2.0 * energy * angular_momentum * angular_momentum
		))
		/ (2.0 * energy)
	)
	return furthest > GRAVITY_TUNING.max_range_m


func _make_intruder(at: Vector3) -> RigidBody3D:
	var body := PlayPlaneBody.new()
	body.name = "Intruder"
	body.tuning = RUBBLEY_TUNING.duplicate() as BodyTuning
	body.tuning.capturable = false
	body.mass = INTRUDER_MASS_KG
	body.position = at
	body.linear_velocity = INTRUDER_LAUNCH
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = INTRUDER_RADIUS_M
	collider.shape = sphere
	body.add_child(collider)
	var gravity_body := GravityBody.new()
	gravity_body.name = "GravityBody"
	gravity_body.role = GravityBody.Role.CELESTIAL
	gravity_body.body = body
	body.add_child(gravity_body)
	return body


## A trial's results, or several trials' summed with [method add].
class Report:
	## Pieces still in the field.
	var pieces := 0
	## Pieces that ever went beyond the max range.
	var lost := 0
	## Of [member lost], those whose launched Orbit already reached past the max range.
	var launched_out := 0
	## The intruder's closest pass to the planet's centre, in metres, or INF.
	var intruder_closest_m := INF
	## The intruder's distance from the planet's centre at the end, in metres, or INF.
	var intruder_end_m := INF
	## Pieces never lost, measured over the window.
	var held := 0
	## Held pieces whose furthest distance passed orbit_radius_band × their closest.
	var ellipses := 0
	## The widest furthest ÷ closest of any held piece.
	var widest_band := 1.0
	var _band_sum := 0.0

	## Counts one held piece whose furthest ÷ closest distance was [param band].
	func add_band(band: float) -> void:
		held += 1
		_band_sum += band
		widest_band = maxf(widest_band, band)
		if band > GRAVITY_TUNING.orbit_radius_band:
			ellipses += 1

	## Adds [param other]'s counts to this one's.
	func add(other: Report) -> void:
		pieces += other.pieces
		lost += other.lost
		launched_out += other.launched_out
		held += other.held
		ellipses += other.ellipses
		widest_band = maxf(widest_band, other.widest_band)
		_band_sum += other._band_sum

	## The mean furthest ÷ closest distance of the held pieces.
	func mean_band() -> float:
		return _band_sum / held if held > 0 else 0.0
