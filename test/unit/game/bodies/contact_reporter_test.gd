extends SimulationTestSuite
## A [ContactReporter] reports each contact and how fast the bodies met, once per
## Character, Anchored planets included (ADR 0022), on the shipped Rubbley and planet
## scenes stepped in real physics. The world has no gravity, so Rubbley keeps his speed
## until he lands.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const ANCHORED_PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const IMPACT_M_PER_S := 6.0
# Damping over the metre Rubbley flies before he lands takes a little off his speed.
const SPEED_BAND_M_PER_S := 0.5

var _world: Node3D
var _rubbley: PlayPlaneBody


## Frees the world a test left behind.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Rubbley flying at 6 m/s into a still free planet gives both reporters one contact at
## about 6 m/s, each naming the other body.
func test_reports_relative_speed() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, _planet_at())
	var rubbley_heard := _record(ContactReporter.of(_rubbley).contacted)
	var planet_heard := _record(ContactReporter.of(planet).contacted)
	await _fly_rubbley()

	assert_int(rubbley_heard.size()).is_equal(1)
	assert_object(rubbley_heard[0][0]).is_same(planet)
	assert_float(rubbley_heard[0][1]).is_between(
		IMPACT_M_PER_S - SPEED_BAND_M_PER_S,
		IMPACT_M_PER_S + SPEED_BAND_M_PER_S,
	)
	assert_int(planet_heard.size()).is_equal(1)
	assert_object(planet_heard[0][0]).is_same(_rubbley)
	var rubbley_speed: float = rubbley_heard[0][1]
	assert_float(planet_heard[0][1]).is_equal_approx(rubbley_speed, 1e-4)


## An Anchored planet, which the physics engine may not tell of its contacts, hears
## Rubbley landing on it exactly once.
func test_anchored_planet_hears_its_contacts_once() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, _planet_at())
	var planet_heard := _record(ContactReporter.of(planet).contacted)
	var rubbley_heard := _record(ContactReporter.of(_rubbley).contacted)
	await _fly_rubbley()

	assert_int(planet_heard.size()).is_equal(1)
	assert_object(planet_heard[0][0]).is_same(_rubbley)
	assert_float(planet_heard[0][1]).is_between(
		IMPACT_M_PER_S - SPEED_BAND_M_PER_S,
		IMPACT_M_PER_S + SPEED_BAND_M_PER_S,
	)
	assert_int(rubbley_heard.size()).is_equal(1)


## Each contact's direction points from the other body toward the reporter's own, flat
## on the Play Plane.
func test_direction_points_from_other_to_body() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, _planet_at())
	var rubbley_heard := _record(ContactReporter.of(_rubbley).contacted)
	var planet_heard := _record(ContactReporter.of(planet).contacted)
	await _fly_rubbley()

	assert_vector(rubbley_heard[0][2]).is_equal_approx(Vector3.LEFT, Vector3.ONE * 0.05)
	assert_vector(planet_heard[0][2]).is_equal_approx(Vector3.RIGHT, Vector3.ONE * 0.05)


## A reporter is found by its body only while it is in the tree.
func test_of_finds_a_reporter_only_while_in_the_tree() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, _planet_at())
	var reporter := planet.get_node("Contacts") as ContactReporter
	var found_in_tree := ContactReporter.of(planet)
	_world.remove_child(planet)
	var found_out_of_tree := ContactReporter.of(planet)
	planet.free()

	assert_object(found_in_tree).is_same(reporter)
	assert_object(found_out_of_tree).is_null()
	assert_object(ContactReporter.of(_world)).is_null()


# A world with no gravity and Rubbley at the origin, reading an idle frame.
func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	_rubbley = _add(RUBBLEY_SCENE, Vector3.ZERO)
	(_rubbley.get_node("Moves") as RubbleyMoves).injected_frame = MoveInputFrame.new()


# Where a planet sits so that its surface starts 1 m from Rubbley's, along +x.
func _planet_at() -> Vector3:
	var mass := _rubbley.get_node("Mass") as RubbleyMass
	return Vector3(mass.radius_m() + 8.0 + 1.0, 0, 0)


# Flies Rubbley along +x at the impact speed and lets him land.
func _fly_rubbley() -> void:
	await get_tree().physics_frame
	_rubbley.linear_velocity = Vector3(IMPACT_M_PER_S, 0, 0)
	await step_seconds(0.4)


func _add(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	body.position = at
	_world.add_child(body)
	return body


# Records every emission of [param event], each as an array of its arguments.
func _record(event: Signal) -> Array[Array]:
	var heard: Array[Array] = []
	event.connect(
		func(...args: Array) -> void:
			heard.append(args),
	)
	return heard
