extends SimulationTestSuite
## Rubbley's Reaction wiring (ADR 0022, #60, #220, #224, #228): which Reaction each of his
## components' signals plays, and where Idle looks. It uses the shipped Rubbley and planet
## scenes and emits the component signals directly where physics isn't the point.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const ANCHORED_PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const WIRING_TUNING := preload("res://game/characters/reactions/reaction_wiring_tuning.tres")

var _world: Node3D
var _rubbley: PlayPlaneBody
var _layer: ReactionLayer
var _wiring: RubbleyReactionWiring
var _moves: RubbleyMoves
var _spin: RubbleySpin
var _mass: RubbleyMass
var _contacts: ContactReporter
var _gravity_body: GravityBody
var _frame: MoveInputFrame


## Frees the world a test left behind.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Contacts play Hit with strength speed over 10 m/s, capped at 1.
func test_contact_plays_hit_scaled_by_speed() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	_contacts.contacted.emit(planet, 5.0, Vector3.BACK)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.HIT)
	assert_object(_layer.winner().cause.node).is_same(planet)
	assert_float(_layer.winner().cause.strength).is_equal_approx(0.5, 1e-6)
	_contacts.contacted.emit(planet, 15.0, Vector3.BACK)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.HIT)
	assert_float(_layer.winner().cause.strength).is_equal_approx(1.0, 1e-6)


## A contact under 1 m/s plays nothing.
func test_slow_contact_plays_nothing() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	_contacts.contacted.emit(planet, 0.9, Vector3.BACK)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.IDLE)
	assert_int(_layer.active().size()).is_equal(1)


## While Spinning, Rubbley plays no Hit for a contact (#228).
func test_no_hit_while_spinning() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	assert_bool(_spin.fire()).is_true()
	_contacts.contacted.emit(planet, 6.0, Vector3.BACK)
	assert_bool(_has_active(Reaction.Id.HIT)).is_false()
	assert_int(_layer.winner().id).is_equal(Reaction.Id.SPIN)


## A Deflect plays Deflect with Happy over Spin, and Spin wins again once it ends.
func test_deflect_plays_happy_over_spin() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	assert_bool(_spin.fire()).is_true()
	assert_int(_layer.winner().id).is_equal(Reaction.Id.SPIN)
	_spin.deflected.emit(planet)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.DEFLECT)
	assert_object(_layer.winner().cause.node).is_same(planet)
	assert_int(_layer.expression()).is_equal(CharacterExpression.Id.HAPPY)
	_layer.advance(0.51)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.SPIN)


## A contact with an Anchored planet during Spin, with no Deflect, leaves Spin winning.
func test_anchored_contact_during_spin_is_not_a_deflect() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	assert_bool(_spin.fire()).is_true()
	_contacts.contacted.emit(planet, 6.0, Vector3.BACK)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.SPIN)
	assert_bool(_has_active(Reaction.Id.DEFLECT)).is_false()


## Attract holds Attracting, at Rubbley himself or at the target, until it ends.
func test_attract_holds_until_released() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	var targetable := planet.get_node("Targetable") as Targetable
	_moves.attract_started.emit(null)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.ATTRACTING)
	assert_object(_layer.winner().cause.node).is_same(_rubbley)
	_layer.advance(5.0)
	assert_bool(_has_active(Reaction.Id.ATTRACTING)).is_true()
	_moves.attract_ended.emit()
	assert_bool(_has_active(Reaction.Id.ATTRACTING)).is_false()

	_moves.attract_started.emit(targetable)
	assert_object(_layer.winner().cause.node).is_same(planet)
	_moves.attract_ended.emit()
	assert_bool(_has_active(Reaction.Id.ATTRACTING)).is_false()


## Every Cast plays Cast at its point, a Targeted Repel at its target, and each absorb
## plays Grow at the piece.
func test_each_cast_plays_cast_at_its_point() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	var targetable := planet.get_node("Targetable") as Targetable
	var points: Dictionary[Signal, Vector3] = {
		_moves.repel_pulse_fired: Vector3(1, 0, 2),
		_moves.gravity_ripple_fired: Vector3(-3, 0, 4),
	}
	for event: Signal in points:
		event.emit(points[event], 5.0)
		_expect_winner_at(Reaction.Id.CAST, points[event])
	_moves.gravity_well_placed.emit(Vector3(6, 0, -2))
	_expect_winner_at(Reaction.Id.CAST, Vector3(6, 0, -2))
	_moves.targeted_repel_fired.emit(targetable)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.CAST)
	assert_object(_layer.winner().cause.node).is_same(planet)
	# Cast outranks Grow, so let the last Cast end first.
	_layer.advance(1.0)
	_mass.absorbed.emit(0.5, Vector3(0.5, 0, 1))
	_expect_winner_at(Reaction.Id.GROW, Vector3(0.5, 0, 1))


## A Capture plays Captured at its primary, and its end plays Released along movement.
func test_captured_and_released() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	var primary := planet.get_node("GravityBody") as GravityBody
	_gravity_body.captured.emit(primary)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.CAPTURED)
	assert_object(_layer.winner().cause.node).is_same(planet)
	_gravity_body.released.emit(primary)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.RELEASED)
	assert_int(_layer.winner().cause.kind).is_equal(ReactionCause.Kind.ALONG_MOVEMENT)


## Idle looks at the glowing body under the aim before anything closing on him.
func test_idle_looks_at_the_aim_target_first() -> void:
	_build_world()
	var aimed := _add(PLANET_SCENE, Vector3(0, 0, -40))
	var closing := _add(PLANET_SCENE, Vector3(_closing_gap_centre_m(-1.0), 0, 0))
	closing.linear_velocity = Vector3(-2, 0, 0)
	await _start_of_tick()
	_frame.aim = aimed.global_position
	await get_tree().physics_frame
	await get_tree().process_frame
	var cause := _wiring.idle_cause()
	assert_int(cause.kind).is_equal(ReactionCause.Kind.NODE)
	assert_object(cause.node).is_same(aimed)
	assert_object(_idle_entry().cause.node).is_same(aimed)


## With nothing aimed at, Idle looks at a body closing on him within 8 m of his surface.
func test_idle_looks_at_a_closing_body_within_8m_of_surface() -> void:
	_build_world()
	var inside := _add(ANCHORED_PLANET_SCENE, Vector3(_closing_gap_centre_m(-0.5), 0, 0))
	var outside := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -_closing_gap_centre_m(0.5)))
	# Anchored planets are frozen; Rubbley closes on them, so each closes on him.
	_rubbley.linear_velocity = Vector3(1, 0, -1)
	var cause := _wiring.idle_cause()
	assert_int(cause.kind).is_equal(ReactionCause.Kind.NODE)
	assert_object(cause.node).is_same(inside)
	assert_object(cause.node).is_not_same(outside)


## A body inside the range that is moving away from him is ignored.
func test_idle_ignores_a_receding_body() -> void:
	_build_world()
	var receding := _add(PLANET_SCENE, Vector3(_closing_gap_centre_m(-1.0), 0, 0))
	receding.linear_velocity = Vector3(2, 0, 0)
	var cause := _wiring.idle_cause()
	assert_int(cause.kind).is_equal(ReactionCause.Kind.ALONG_MOVEMENT)


## With nothing aimed at and nothing closing, Idle looks along his movement.
func test_idle_falls_back_to_movement() -> void:
	_build_world()
	_add(PLANET_SCENE, Vector3(0, 0, -60))
	await get_tree().process_frame
	assert_int(_wiring.idle_cause().kind).is_equal(ReactionCause.Kind.ALONG_MOVEMENT)
	assert_int(_idle_entry().cause.kind).is_equal(ReactionCause.Kind.ALONG_MOVEMENT)


## A Hit whose cause is freed mid-Reaction, beside a Grow caused at a point, raises no
## error as play goes on.
func test_freed_cause_does_not_error() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	_mass.absorbed.emit(0.5, Vector3(0.5, 0, 1))
	_contacts.contacted.emit(planet, 6.0, Vector3.BACK)
	await get_tree().process_frame
	planet.free()
	await step_seconds(1.0)
	await get_tree().process_frame
	assert_bool(_has_active(Reaction.Id.HIT)).is_false()
	assert_int(_layer.winner().id).is_equal(Reaction.Id.IDLE)


# A bare world with Rubbley at the origin reading injected frames: no gravity, so the
# bodies stay where a test puts them.
func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	_rubbley = _add(RUBBLEY_SCENE, Vector3.ZERO)
	_layer = _rubbley.get_node("ReactionLayer") as ReactionLayer
	_wiring = _rubbley.get_node("ReactionWiring") as RubbleyReactionWiring
	_moves = _rubbley.get_node("Moves") as RubbleyMoves
	_spin = _rubbley.get_node("Spin") as RubbleySpin
	_mass = _rubbley.get_node("Mass") as RubbleyMass
	_contacts = _rubbley.get_node("Contacts") as ContactReporter
	_gravity_body = _rubbley.get_node("GravityBody") as GravityBody
	_frame = MoveInputFrame.new()
	_moves.injected_frame = _frame


func _add(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	body.position = at
	_world.add_child(body)
	return body


# The centre distance at which a planet's surface sits [param beyond_m] metres past the
# gaze range from Rubbley's surface.
func _closing_gap_centre_m(beyond_m: float) -> float:
	var planet: Node3D = auto_free(PLANET_SCENE.instantiate())
	return (
		WIRING_TUNING.idle_gaze_range_m + CharacterRadius.of(planet)
		+ CharacterRadius.of(_rubbley) + beyond_m
	)


func _has_active(id: Reaction.Id) -> bool:
	for entry in _layer.active():
		if entry.id == id:
			return true
	return false


func _idle_entry() -> ActiveReaction:
	for entry in _layer.active():
		if entry.id == Reaction.Id.IDLE:
			return entry
	return null


func _expect_winner_at(id: Reaction.Id, point: Vector3) -> void:
	assert_int(_layer.winner().id).is_equal(id)
	assert_int(_layer.winner().cause.kind).is_equal(ReactionCause.Kind.POINT)
	assert_vector(_layer.winner().cause.point).is_equal_approx(point, Vector3.ONE * 1e-6)


# Resumes at the start of a physics tick, before any node's _physics_process, so a frame
# set next is read in this tick.
func _start_of_tick() -> void:
	await get_tree().physics_frame
