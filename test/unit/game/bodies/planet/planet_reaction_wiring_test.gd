extends SimulationTestSuite
## Planets' Reaction wiring (ADR 0022, #60, #224, #228): which Reaction each of a planet's
## components' signals plays, and when Idle looks at Rubbley. It uses the shipped scenes,
## with real moves, contacts and a real Capture where the plan asks for end to end.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const ANCHORED_PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const WIRING_TUNING := preload("res://game/characters/reactions/reaction_wiring_tuning.tres")
const GRAVITY_TUNING := preload("res://game/gravity/gravity_tuning.tres")
# gdUnit4's test timeout counts game time, which --fixed-fps makes simulated time.
const TIMEOUT_MS := 300_000

var _world: Node3D
var _rubbley: PlayPlaneBody
var _frame: MoveInputFrame


## Builds a bare world with no gravity, so bodies stay where a test puts them.
func before_test() -> void:
	_world = Node3D.new()
	add_child(_world)


## Frees the world.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Contacts play Hit with strength speed over 10 m/s, capped at 1. Slow ones play nothing.
func test_contact_plays_hit() -> void:
	var planet := _add(PLANET_SCENE, Vector3.ZERO)
	var other := _add(PLANET_SCENE, Vector3(40, 0, 0))
	var layer := _layer_of(planet)
	var contacts := planet.get_node("Contacts") as ContactReporter
	contacts.contacted.emit(other, 0.9, Vector3.LEFT)
	assert_int(layer.winner().id).is_equal(Reaction.Id.IDLE)
	contacts.contacted.emit(other, 5.0, Vector3.LEFT)
	assert_int(layer.winner().id).is_equal(Reaction.Id.HIT)
	assert_object(layer.winner().cause.node).is_same(other)
	assert_float(layer.winner().cause.strength).is_equal_approx(0.5, 1e-6)
	contacts.contacted.emit(other, 15.0, Vector3.LEFT)
	assert_float(layer.winner().cause.strength).is_equal_approx(1.0, 1e-6)


## A Spinning Rubbley flying into an Anchored planet makes it play Hit, and plays none
## himself (#228).
func test_planet_plays_hit_when_spinning_rubbley_touches_it() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	_add_rubbley(Vector3(_surface_centre_m(planet, 0.5), 0, 0))
	var planet_started := _started(planet)
	var rubbley_started := _started(_rubbley)
	assert_bool((_rubbley.get_node("Spin") as RubbleySpin).fire()).is_true()
	_rubbley.linear_velocity = Vector3(-8, 0, 0)
	await step_seconds(0.25)
	assert_array(planet_started).contains([Reaction.Id.HIT])
	assert_array(rubbley_started).contains([Reaction.Id.SPIN])
	assert_array(rubbley_started).not_contains([Reaction.Id.HIT])


## A Gravity Ripple beside an Anchored planet makes it play Pushed from the Ripple's centre.
func test_ripple_pushes_an_anchored_planet() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	_add_rubbley(Vector3(0, 0, 40))
	var at := Vector3(CharacterRadius.of(planet) + 1.0, 0, 0)
	var layer := _layer_of(planet)
	await _repel_at(at)
	assert_int(layer.winner().id).is_equal(Reaction.Id.PUSHED)
	assert_int(layer.winner().cause.kind).is_equal(ReactionCause.Kind.POINT)
	assert_vector(layer.winner().cause.point).is_equal_approx(at, Vector3.ONE * 1e-4)


## A Repel Pulse reaching an Anchored planet makes it play Pushed from Rubbley.
func test_pulse_pushes_an_anchored_planet() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	_add_rubbley(Vector3(40, 0, 0))
	var pulse_radius_m := (
		(_rubbley.get_node("LiveStats") as RubbleyLiveStats).effective.repel_pulse_radius_m
	)
	# The Pulse reaches a body when its centre is in range.
	_rubbley.freeze = true
	_rubbley.global_position = Vector3(pulse_radius_m - 0.5, 0, 0)
	await _repel_at(_rubbley.global_position)
	assert_int(_layer_of(planet).winner().id).is_equal(Reaction.Id.PUSHED)


## A Targeted Repel on an Anchored planet makes it play Pushed from Rubbley.
func test_targeted_repel_pushes_an_anchored_planet() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	var from := Vector3(30, 0, 0)
	_add_rubbley(from)
	await _repel_at(planet.global_position)
	var winner := _layer_of(planet).winner()
	assert_int(winner.id).is_equal(Reaction.Id.PUSHED)
	assert_vector(winner.cause.point).is_equal_approx(from, Vector3.ONE * 0.05)


## A Targeted Attract holds Pulling toward Rubbley until it is let go.
func test_attract_holds_pulling_until_released() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	_add_rubbley(Vector3(30, 0, 0))
	var layer := _layer_of(planet)
	await get_tree().physics_frame
	_frame.aim = planet.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await get_tree().physics_frame
	_frame.attract = MoveInputFrame.Attract.HELD
	await step_seconds(0.5)
	assert_int(layer.winner().id).is_equal(Reaction.Id.PULLING)
	assert_object(layer.winner().cause.node).is_same(_rubbley)
	_frame.attract = MoveInputFrame.Attract.RELEASED
	await step_seconds(0.05)
	assert_int(layer.winner().id).is_equal(Reaction.Id.IDLE)


## A captured Rubbley completing his first lap makes the planet play Orbited at him, once.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_orbited_plays_on_a_full_lap(timeout := TIMEOUT_MS) -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	# The capture feel scenario's start: 0.8 × the Capture Radius, at circular speed.
	var distance_m := planet.tuning.capture_radius_m * 0.8
	var speed := sqrt(GRAVITY_TUNING.gravitational_constant * planet.mass / distance_m)
	_add_rubbley(Vector3.RIGHT * distance_m)
	_rubbley.linear_velocity = Vector3.FORWARD * speed
	var gravity_system := GravitySystem.new()
	gravity_system.tuning = GRAVITY_TUNING
	gravity_system.drift_body = _rubbley.get_node("GravityBody") as GravityBody
	_world.add_child(gravity_system)
	var started := _started(planet)
	var period_s := TAU * distance_m / speed
	await step_seconds(period_s * 0.5)
	assert_array(started).not_contains([Reaction.Id.ORBITED])
	await step_seconds(period_s * 2.5)
	assert_int(started.count(Reaction.Id.ORBITED)).is_equal(1)


## Idle looks at Rubbley up to 8 m surface to surface, and around on its own past that.
func test_idle_looks_at_rubbley_within_8m_of_surface() -> void:
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3.ZERO)
	_add_rubbley(Vector3(60, 0, 0))
	var wiring := planet.get_node("ReactionWiring") as PlanetReactionWiring
	var reach_m := _surface_centre_m(planet, WIRING_TUNING.idle_gaze_range_m)
	_rubbley.global_position = Vector3(reach_m - 0.5, 0, 0)
	assert_int(wiring.idle_cause().kind).is_equal(ReactionCause.Kind.NODE)
	assert_object(wiring.idle_cause().node).is_same(_rubbley)
	# process_frame fires before nodes process, so the wiring has run by the second one.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_object(_layer_of(planet).winner().cause.node).is_same(_rubbley)
	_rubbley.global_position = Vector3(reach_m + 0.5, 0, 0)
	assert_int(wiring.idle_cause().kind).is_equal(ReactionCause.Kind.NONE)


## With no Rubbley in the level, or one just freed, Idle looks around without error.
func test_idle_looks_around_with_no_rubbley() -> void:
	var planet := _add(PLANET_SCENE, Vector3.ZERO)
	var wiring := planet.get_node("ReactionWiring") as PlanetReactionWiring
	assert_int(wiring.idle_cause().kind).is_equal(ReactionCause.Kind.NONE)
	_add_rubbley(Vector3(_surface_centre_m(planet, 2.0), 0, 0))
	assert_int(wiring.idle_cause().kind).is_equal(ReactionCause.Kind.NODE)
	_rubbley.free()
	assert_int(wiring.idle_cause().kind).is_equal(ReactionCause.Kind.NONE)
	await get_tree().process_frame
	await get_tree().process_frame


func _add(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	body.position = at
	_world.add_child(body)
	return body


# Adds a Rubbley reading injected frames.
func _add_rubbley(at: Vector3) -> void:
	_rubbley = _add(RUBBLEY_SCENE, at)
	_frame = MoveInputFrame.new()
	(_rubbley.get_node("Moves") as RubbleyMoves).injected_frame = _frame


func _layer_of(body: Node3D) -> ReactionLayer:
	return body.get_node("ReactionLayer") as ReactionLayer


# Every Reaction [param body] starts from now on, in order.
func _started(body: Node3D) -> Array[Reaction.Id]:
	var ids: Array[Reaction.Id] = []
	_layer_of(body).started.connect(
		func(active: ActiveReaction) -> void:
			ids.append(active.id),
	)
	return ids


# The distance from [param planet]'s centre that leaves [param gap_m] between its surface
# and Rubbley's.
func _surface_centre_m(planet: Node3D, gap_m: float) -> float:
	var rubbley: Node3D = auto_free(RUBBLEY_SCENE.instantiate())
	return CharacterRadius.of(planet) + CharacterRadius.of(rubbley) + gap_m


# Fires one Repel aimed at [param at] and lets it land.
func _repel_at(at: Vector3) -> void:
	await get_tree().physics_frame
	_frame.aim = at
	_frame.repel_fired = true
	await get_tree().physics_frame
	_frame.repel_fired = false
	await get_tree().physics_frame
