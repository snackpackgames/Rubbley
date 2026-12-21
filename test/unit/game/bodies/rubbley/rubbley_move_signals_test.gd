extends SimulationTestSuite
## The signals Rubbley's moves, Spin and Mass give for Reactions, and the Repel and
## Attract notifications they send to the bodies they reach (ADR 0022), driven by
## injected Move Input frames on the shipped Rubbley, planet and debris scenes. None of
## them changes what a move does: the moves tests pin that.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const ANCHORED_PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const DEBRIS_SCENE := preload("res://game/bodies/debris/debris.tscn")
# How fast debris is thrown at Rubbley, in m/s: under the debris speed cap.
const THROW_M_PER_S := 15.0
# A thrown piece's mass, in kg: lighter than Rubbley, so it bounces off his shield.
const THROWN_KG := 0.5

var _world: Node3D
var _rubbley: PlayPlaneBody
var _moves: RubbleyMoves
var _spin: RubbleySpin
var _mass: RubbleyMass
var _frame: MoveInputFrame


## Frees the world a test left behind.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Attract on self signals its start, with no target, and its end on release.
func test_attract_on_self_signals_start_and_end() -> void:
	_build_world()
	var started := _record(_moves.attract_started)
	var ended := _record(_moves.attract_ended)
	await _hold_attract(_rubbley.global_position, 0.2)
	assert_int(started.size()).is_equal(1)
	assert_object(started[0][0]).is_null()
	assert_int(ended.size()).is_equal(1)


## A Targeted Attract tells its target Rubbley holds it, and tells it again when the
## Attract ends because Stamina ran out.
func test_targeted_attract_tells_the_target() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	var targetable := planet.get_node("Targetable") as Targetable
	var started := _record(_moves.attract_started)
	var held := _record(targetable.attract_held)
	var released := _record(targetable.attract_released)
	# Leave Stamina for a quarter second of Attract on a body.
	var stamina := _moves.live_stats.stamina
	var drain_s := 0.25
	stamina.spend(
		stamina.current() - _moves.live_stats.effective.attract_celestial_drain_per_second * drain_s
	)
	await _start_of_tick()
	_frame.aim = planet.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(1.0 / Engine.physics_ticks_per_second)
	_frame.attract = MoveInputFrame.Attract.HELD
	var released_while_held := released.size()
	await step_seconds(drain_s + 0.25)

	assert_int(started.size()).is_equal(1)
	assert_object(started[0][0]).is_same(targetable)
	assert_int(held.size()).is_equal(1)
	assert_object(held[0][0]).is_same(_rubbley)
	assert_int(released_while_held).is_equal(0)
	assert_int(released.size()).is_equal(1)
	assert_object(_moves.attract_target()).is_null()


## Placing a Gravity Well signals where it went.
func test_gravity_well_placed_signals_its_point() -> void:
	_build_world()
	var placed := _record(_moves.gravity_well_placed)
	var started := _record(_moves.attract_started)
	await _hold_attract(Vector3(5, 0, 3), 0.1)
	assert_int(placed.size()).is_equal(1)
	assert_vector(placed[0][0]).is_equal_approx(Vector3(5, 0, 3), Vector3.ONE * 1e-3)
	assert_int(started.size()).is_equal(0)


## A Gravity Ripple tells every body in its reach it was repelled, from its centre,
## an Anchored planet included, and doesn't tell a planet beyond it.
func test_ripple_tells_every_body_it_reaches_including_anchored() -> void:
	_build_world()
	var reach_m := _moves.live_stats.effective.gravity_ripple_radius_m
	var aim := Vector3(-30, 0, 0)
	var anchored := _gravity_of(_add(ANCHORED_PLANET_SCENE, aim + Vector3(0, 0, reach_m * 0.5)))
	var free := _gravity_of(_add(PLANET_SCENE, aim + Vector3(0, 0, -reach_m * 0.5)))
	var far := _gravity_of(_add(PLANET_SCENE, aim + Vector3(-reach_m * 1.5, 0, 0)))
	var heard_anchored := _record(anchored.repelled)
	var heard_free := _record(free.repelled)
	var heard_far := _record(far.repelled)
	await _fire_repel(aim)
	assert_int(heard_anchored.size()).is_equal(1)
	assert_vector(heard_anchored[0][0]).is_equal(aim)
	assert_int(heard_free.size()).is_equal(1)
	assert_int(heard_far.size()).is_equal(0)


## A Repel Pulse tells the bodies it reaches, but never Rubbley himself.
func test_pulse_does_not_tell_rubbley() -> void:
	_build_world()
	var reach_m := _moves.live_stats.effective.repel_pulse_radius_m
	var debris := _gravity_of(_add(DEBRIS_SCENE, Vector3(reach_m * 0.5, 0, 0)))
	var heard_rubbley := _record(_gravity_of(_rubbley).repelled)
	var heard_debris := _record(debris.repelled)
	await _fire_repel(_rubbley.global_position)
	assert_int(heard_rubbley.size()).is_equal(0)
	assert_int(heard_debris.size()).is_equal(1)


## A Targeted Repel on an Anchored planet, which it can't move, still tells the planet,
## from where Rubbley was.
func test_targeted_repel_on_an_anchored_planet_tells_it() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	var heard := _record(_gravity_of(planet).repelled)
	await _fire_repel(planet.global_position)
	assert_int(heard.size()).is_equal(1)
	assert_vector(heard[0][0]).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.1)


## Spin signals that it fired, and each body it bounces once in a tick. A frozen body
## inside the shield isn't deflected.
func test_spin_signals_fired_and_each_deflect_once() -> void:
	_build_world()
	var reach_m := _spin.shield_radius_m()
	var near := reach_m * 0.8
	var left := _throw(Vector3(-near, 0, 0))
	var right := _throw(Vector3(near, 0, 0))
	# The planet's 8 m surface reaches 0.5 m into the shield.
	_add(ANCHORED_PLANET_SCENE, Vector3(0, 0, reach_m + 7.5))
	var fired := _record(_spin.fired)
	var deflected := _record(_spin.deflected)
	await _start_of_tick()
	_frame.spin_fired = true
	await step_seconds(1.0 / Engine.physics_ticks_per_second)
	_frame.spin_fired = false

	assert_int(fired.size()).is_equal(1)
	var bounced: Array[Object] = []
	for args in deflected:
		bounced.append(args[0])
	assert_int(bounced.size()).is_equal(2)
	assert_bool(bounced.has(left)).is_true()
	assert_bool(bounced.has(right)).is_true()


## Absorbing debris signals its mass and where the piece was.
func test_absorbed_carries_the_pieces_position() -> void:
	_build_world()
	var absorbed := _record(_mass.absorbed)
	await _start_of_tick()
	_frame.aim = _rubbley.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(1.0 / Engine.physics_ticks_per_second)
	_frame.attract = MoveInputFrame.Attract.HELD
	var debris := _throw(Vector3(4, 0, 0))
	var debris_kg := debris.mass
	await step_seconds(0.5)

	assert_int(absorbed.size()).is_equal(1)
	assert_float(absorbed[0][0]).is_equal_approx(debris_kg, 1e-4)
	var at: Vector3 = absorbed[0][1]
	# The piece was touching Rubbley when it was absorbed, on the side it came from, not
	# at his centre or where it was thrown from.
	assert_float(at.x - _rubbley.global_position.x).is_between(0.25, _mass.radius_m() + 1.0)
	assert_float(absf(at.z)).is_less(0.5)


## The aim target is the glowing body under this tick's aim, and null on Rubbley or in
## empty space.
func test_aim_target_is_the_glowing_body_under_the_aim() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	var targetable := planet.get_node("Targetable") as Targetable
	var before_any_tick := _moves.aim_target()
	await _start_of_tick()
	_frame.aim = planet.global_position
	await get_tree().physics_frame
	var on_planet := _moves.aim_target()
	_frame.aim = _rubbley.global_position
	await get_tree().physics_frame
	var on_rubbley := _moves.aim_target()
	_frame.aim = Vector3(30, 0, 30)
	await get_tree().physics_frame
	var on_empty := _moves.aim_target()

	assert_object(before_any_tick).is_null()
	assert_object(on_planet).is_same(targetable)
	assert_object(on_rubbley).is_null()
	assert_object(on_empty).is_null()


# A bare world with gravity, no Drift, and Rubbley at the origin reading injected frames.
func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	var gravity_system := GravitySystem.new()
	gravity_system.tuning = GravityTuning.new()
	_world.add_child(gravity_system)
	_rubbley = _add(RUBBLEY_SCENE, Vector3.ZERO)
	_moves = _rubbley.get_node("Moves") as RubbleyMoves
	_spin = _rubbley.get_node("Spin") as RubbleySpin
	_mass = _rubbley.get_node("Mass") as RubbleyMass
	_frame = MoveInputFrame.new()
	_moves.injected_frame = _frame


func _add(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	body.position = at
	_world.add_child(body)
	return body


func _gravity_of(body: Node) -> GravityBody:
	return body.get_node("GravityBody") as GravityBody


# Adds debris at [param at], flying straight at Rubbley.
func _throw(at: Vector3) -> PlayPlaneBody:
	var debris := _add(DEBRIS_SCENE, at)
	# Debris comes in random sizes and weights; a thrown piece always weighs the same.
	debris.mass = THROWN_KG
	debris.linear_velocity = -at.normalized() * THROW_M_PER_S
	return debris


# Presses Attract at [param aim] for one tick, holds it for [param seconds], then
# releases it for one tick.
func _hold_attract(aim: Vector3, seconds: float) -> void:
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = aim
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.HELD
	await step_seconds(seconds - tick_s)
	_frame.attract = MoveInputFrame.Attract.RELEASED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.IDLE


# Fires Repel at [param aim] for one tick, then lets another tick pass.
func _fire_repel(aim: Vector3) -> void:
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = aim
	_frame.repel_fired = true
	await step_seconds(tick_s)
	_frame.repel_fired = false
	await step_seconds(tick_s)


# Records every emission of [param event], each as an array of its arguments.
func _record(event: Signal) -> Array[Array]:
	var heard: Array[Array] = []
	event.connect(
		func(...args: Array) -> void:
			heard.append(args),
	)
	return heard


# Resumes at the start of a physics tick, before any node's _physics_process, so a frame
# set next is read in this tick.
func _start_of_tick() -> void:
	await get_tree().physics_frame
