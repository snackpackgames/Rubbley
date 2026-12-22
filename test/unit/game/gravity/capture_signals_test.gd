extends SimulationTestSuite
## The Captured and Orbited signals end to end (ADR 0018, #224), in the capture feel
## scenario's canonical start: shipped Rubbley released at 0.8 × an Anchored planet's
## Capture Radius at circular speed, with Drift pushing him.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const GRAVITY_TUNING := preload("res://game/gravity/gravity_tuning.tres")
const RADIUS_SHARE := 0.8
## The capture feel scenario's band for settling into Orbit, in orbital periods.
const CAPTURE_PERIODS := 3.0
# gdUnit4's test timeout counts game time, which --fixed-fps makes simulated time.
const TIMEOUT_MS := 300_000

var _world: Node3D


## Frees the world a test left behind.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Rubbley's GravityBody signals Captured with the planet as soon as the assist takes
## hold, and the planet's signals Orbited by Rubbley once he has gone a lap, once each.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_rubbley_is_captured_then_the_planet_is_orbited(timeout := TIMEOUT_MS) -> void:
	_world = Node3D.new()
	add_child(_world)
	var planet := PLANET_SCENE.instantiate() as PlayPlaneBody
	_world.add_child(planet)
	var rubbley := RUBBLEY_SCENE.instantiate() as PlayPlaneBody
	var distance_m := planet.tuning.capture_radius_m * RADIUS_SHARE
	var speed := sqrt(GRAVITY_TUNING.gravitational_constant * planet.mass / distance_m)
	rubbley.position = Vector3.RIGHT * distance_m
	# Anticlockwise from above: at +X, the way round is −Z.
	rubbley.linear_velocity = Vector3.FORWARD * speed
	_world.add_child(rubbley)
	var rubbley_gravity := rubbley.get_node("GravityBody") as GravityBody
	var planet_gravity := planet.get_node("GravityBody") as GravityBody
	var gravity_system := GravitySystem.new()
	gravity_system.tuning = GRAVITY_TUNING
	gravity_system.drift_body = rubbley_gravity
	_world.add_child(gravity_system)

	var heard: Array[String] = []
	var captured := _record(rubbley_gravity.captured, heard, "captured")
	var released := _record(rubbley_gravity.released, heard, "released")
	var orbited_by := _record(planet_gravity.orbited_by, heard, "orbited_by")
	var period_s := TAU * distance_m / speed
	await step_seconds(period_s * CAPTURE_PERIODS)

	assert_array(heard).is_equal(["captured", "orbited_by"])
	assert_object(captured[0][0]).is_same(planet_gravity)
	assert_object(orbited_by[0][0]).is_same(rubbley_gravity)
	assert_int(released.size()).is_equal(0)


# Records each emission's arguments, and its name in the shared order.
func _record(event: Signal, order: Array[String], label: String) -> Array[Array]:
	var heard: Array[Array] = []
	event.connect(
		func(...args: Array) -> void:
			heard.append(args)
			order.append(label),
	)
	return heard
