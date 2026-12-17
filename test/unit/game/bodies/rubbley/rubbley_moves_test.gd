extends SimulationTestSuite
## Rubbley's Attract and Repel (ADRs 0006, 0012), driven by injected Move Input frames on the
## shipped Rubbley, planet and debris scenes. Each outcome is compared with the same
## world left alone, so the bands follow any retune of the shipped Stats.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const ANCHORED_PLANET_SCENE := preload("res://game/bodies/planet/anchored_planet.tscn")
const DEBRIS_SCENE := preload("res://game/bodies/debris/debris.tscn")
const HOLD_S := 1.0
# Attract must at least add this share to what gravity alone does. Every shipped
# multiplier is well above it, while a move that does nothing fails.
const MIN_GAIN := 1.3
# A Targeted Attract leaves the target's other pulls alone, so debris it pulls speeds up
# by no more than this share, from Rubbley falling into range of it. Raising the target's
# own multiplier instead doubles it.
const UNCHANGED_SHARE := 0.15
# A Repel push must give a body at least this speed. Gravity alone gives debris a few
# metres from Rubbley well under 1 m/s in a tick or two; every shipped push is far above it.
const MIN_PUSH_M_PER_S := 5.0
# A body Repel leaves alone moves no faster than this, from gravity in the same ticks.
const STILL_M_PER_S := 0.5

var _world: Node3D
var _rubbley: PlayPlaneBody
var _moves: RubbleyMoves
var _frame: MoveInputFrame


## Frees the world a test left behind.
func after_test() -> void:
	if is_instance_valid(_world):
		_world.free()


## Attract on self pulls debris toward Rubbley harder than his gravity alone.
func test_attract_on_self_pulls_debris_harder() -> void:
	var alone := await _debris_pulled_in_m(false)
	var attracted := await _debris_pulled_in_m(true)
	assert_float(attracted).is_greater(alone * MIN_GAIN)


## Attract on self raises his pull while held, and releasing it puts it back to normal.
func test_releasing_attract_on_self_restores_his_pull() -> void:
	_build_world()
	var gravity_body := _rubbley.get_node("GravityBody") as GravityBody
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = _rubbley.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.HELD
	await step_seconds(tick_s)
	var held_multiplier := gravity_body.gravega_multiplier
	var held_passive_multiplier := gravity_body.passive_gravega_multiplier
	_frame.attract = MoveInputFrame.Attract.RELEASED
	await step_seconds(tick_s)

	assert_float(held_multiplier).is_greater(1.0)
	assert_float(held_passive_multiplier).is_greater(1.0)
	assert_float(gravity_body.gravega_multiplier).is_equal(1.0)
	assert_float(gravity_body.passive_gravega_multiplier).is_equal(1.0)


## An Attract whose release frame gameplay missed, as while paused, ends on the next frame
## that isn't held.
func test_a_missed_release_still_ends_attract() -> void:
	_build_world()
	var gravity_body := _rubbley.get_node("GravityBody") as GravityBody
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = _rubbley.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.IDLE
	await step_seconds(tick_s)
	assert_float(gravity_body.gravega_multiplier).is_equal(1.0)
	assert_float(gravity_body.passive_gravega_multiplier).is_equal(1.0)


## A Targeted Attract on a glowing planet pulls Rubbley toward it harder than its gravity alone.
func test_targeted_attract_pulls_rubbley_toward_the_body() -> void:
	var alone := await _rubbley_speed_toward_planet(false)
	var attracted := await _rubbley_speed_toward_planet(true)
	assert_float(attracted).is_greater(alone * MIN_GAIN)


## A Targeted Attract strengthens only the Rubbley↔target pair: debris by the planet
## falls toward it no faster.
func test_targeted_attract_leaves_the_targets_other_pulls_alone() -> void:
	var alone := await _debris_speed_toward_planet(false)
	var attracted := await _debris_speed_toward_planet(true)
	assert_float(attracted).is_between(
		alone * (1.0 - UNCHANGED_SHARE),
		alone * (1.0 + UNCHANGED_SHARE),
	)


## The body under the aim when Attract starts stays the target while the aim moves off it,
## and is let go on release.
func test_the_target_stays_locked_until_release() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	var planet_gravity := planet.get_node("GravityBody") as GravityBody
	var rubbley_gravity := _rubbley.get_node("GravityBody") as GravityBody
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = planet.global_position
	_frame.attract = MoveInputFrame.Attract.PRESSED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.HELD
	_frame.aim = Vector3(30, 0, 30)
	await step_seconds(0.5)
	var held_multiplier: float = rubbley_gravity.pair_multipliers.get(planet_gravity, 1.0)
	var wells_while_held := _gravity_wells().size()
	_frame.attract = MoveInputFrame.Attract.RELEASED
	await step_seconds(tick_s)

	assert_float(held_multiplier).is_greater(1.0)
	assert_int(wells_while_held).is_equal(0)
	assert_dict(rubbley_gravity.pair_multipliers).is_empty()


## Attract into empty space places a Gravity Well at the aim, which pulls Rubbley toward it.
func test_attract_into_empty_space_places_a_gravity_well_that_pulls_rubbley() -> void:
	_build_world()
	var aim := Vector3(5, 0, 0)
	await _hold_attract(aim, 0.5)
	var wells := _gravity_wells()
	assert_int(wells.size()).is_equal(1)
	assert_vector(wells[0].global_position).is_equal_approx(aim, Vector3.ONE * 1e-3)
	assert_float(_rubbley.linear_velocity.x).is_greater(0.0)


## An Attract that needs a body does nothing in empty space: no Gravity Well, no Stamina.
func test_an_attract_that_needs_a_body_places_no_well_in_empty_space() -> void:
	_build_world()
	var stamina_before := _moves.live_stats.stamina.current()
	await _hold_attract(Vector3(5, 0, 0), 0.5, true)
	assert_int(_gravity_wells().size()).is_equal(0)
	assert_float(_moves.live_stats.stamina.current()).is_greater_equal(stamina_before)


## A placed Gravity Well goes at the aim whatever is under it, even Rubbley, and
## Attracts nothing.
func test_a_placed_well_goes_at_the_aim_even_on_rubbley() -> void:
	_build_world()
	await _start_of_tick()
	_frame.aim = _rubbley.global_position
	_frame.well_placed = true
	await step_seconds(1.0 / Engine.physics_ticks_per_second)
	_frame.well_placed = false
	var wells := _gravity_wells()
	assert_int(wells.size()).is_equal(1)
	assert_bool(_moves.is_attracting_self()).is_false()


## Only one Gravity Well is active at a time: placing a new one despawns the old one at once.
func test_a_new_gravity_well_replaces_the_old_one() -> void:
	_build_world()
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _hold_attract(Vector3(5, 0, 0), tick_s * 2.0)
	var first := _gravity_wells()[0]
	await _hold_attract(Vector3(-5, 0, 0), tick_s * 2.0)
	var wells := _gravity_wells()

	assert_bool(is_instance_valid(first)).is_false()
	assert_int(wells.size()).is_equal(1)
	assert_vector(wells[0].global_position).is_equal_approx(Vector3(-5, 0, 0), Vector3.ONE * 1e-3)


## A Gravity Well lasts its duration and its fade, then goes.
func test_a_gravity_well_lasts_its_duration_and_fade() -> void:
	_build_world()
	await _hold_attract(Vector3(5, 0, 0), 1.0 / Engine.physics_ticks_per_second * 2.0)
	var stats := _moves.live_stats.effective
	var lifetime_s := stats.gravity_well_duration_s + stats.gravity_well_fade_s
	await step_seconds(lifetime_s * 0.9)
	var wells_before := _gravity_wells().size()
	await step_seconds(lifetime_s * 0.2)
	assert_int(wells_before).is_equal(1)
	assert_int(_gravity_wells().size()).is_equal(0)


## Repel on Rubbley fires a Repel Pulse: nearby debris is flung away from him, and he
## stays where he is.
func test_repel_pulse_pushes_bodies_away_but_not_rubbley() -> void:
	_build_world()
	var debris := _add(DEBRIS_SCENE, Vector3(4, 0, 0))
	await _fire_repel(_rubbley.global_position)
	assert_float(debris.linear_velocity.x).is_greater(MIN_PUSH_M_PER_S)
	assert_float(_rubbley.linear_velocity.length()).is_less(STILL_M_PER_S)


## A Repel Pulse stuns a stunnable body in its reach, and not one beyond it.
func test_repel_pulse_stuns_what_it_reaches() -> void:
	_build_world()
	var reach_m := _moves.live_stats.effective.repel_pulse_radius_m
	var near := _add_stunnable(_add(DEBRIS_SCENE, Vector3(reach_m * 0.5, 0, 0)))
	var far := _add_stunnable(_add(DEBRIS_SCENE, Vector3(0, 0, reach_m * 1.5)))
	await _fire_repel(_rubbley.global_position)
	assert_bool(near.is_stunned()).is_true()
	assert_bool(far.is_stunned()).is_false()


## Repel into empty space sends out a Gravity Ripple: debris and Rubbley are both pushed
## away from the aim, and nothing is stunned.
func test_gravity_ripple_pushes_rubbley_too_and_stuns_nothing() -> void:
	_build_world()
	var debris := _add_stunnable(_add(DEBRIS_SCENE, Vector3(-4, 0, 0)))
	var aim := Vector3(-2, 0, 0)
	await _fire_repel(aim)
	var debris_body := debris.body as RigidBody3D
	assert_float(debris_body.linear_velocity.x).is_less(-MIN_PUSH_M_PER_S)
	assert_float(_rubbley.linear_velocity.x).is_greater(MIN_PUSH_M_PER_S)
	assert_bool(debris.is_stunned()).is_false()


## A Gravity Ripple pushes Rubbley less than a Repel Pulse pushes debris at the same
## distance. At 12 m both pushes stay under the speed caps, which would hide the difference.
func test_gravity_ripple_is_weaker_than_a_repel_pulse() -> void:
	_build_world()
	var debris := _add(DEBRIS_SCENE, Vector3(12, 0, 0))
	await _fire_repel(_rubbley.global_position)
	var pulse_speed := debris.linear_velocity.length()
	_world.free()
	_build_world()
	await _fire_repel(Vector3(-12, 0, 0))
	assert_float(_rubbley.linear_velocity.length()).is_less(pulse_speed)


## A Repel Pulse pushes a free 250 kg planet, five times the reference mass, at
## √(1/5) ≈ 0.45 of the speed it gives debris at the same distance: heavy bodies resist.
func test_repel_pulse_pushes_a_heavy_planet_less_than_debris() -> void:
	_build_world()
	var debris := _add(DEBRIS_SCENE, Vector3(-12, 0, 0))
	var planet := _add(PLANET_SCENE, Vector3(12, 0, 0))
	await _fire_repel(_rubbley.global_position)
	var share := planet.linear_velocity.x / -debris.linear_velocity.x
	assert_float(share).is_between(0.4, 0.5)


## A Targeted Repel on a free planet pushes the two apart with one impulse: the planet,
## 25 times heavier, moves at about a twenty-fifth of Rubbley's uncapped speed, J ÷ M.
func test_targeted_repel_pushes_rubbley_and_the_body_apart_by_mass() -> void:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	await _fire_repel(planet.global_position)
	var away := Vector3.FORWARD
	var planet_speed := planet.linear_velocity.dot(away)
	var expected := _moves.live_stats.effective.targeted_repel_impulse_n_s / planet.mass
	assert_float(planet_speed).is_between(expected * 0.9, expected * 1.1)
	assert_float(_rubbley.linear_velocity.dot(-away)).is_greater(MIN_PUSH_M_PER_S)


## A Targeted Repel on an Anchored planet slingshots Rubbley off it, and the planet stays put.
func test_targeted_repel_off_an_anchored_planet_moves_only_rubbley() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	await _fire_repel(planet.global_position)
	assert_vector(planet.global_position).is_equal(Vector3(0, 0, -20))
	assert_float(_rubbley.linear_velocity.dot(Vector3.BACK)).is_greater(MIN_PUSH_M_PER_S)


## A Repel Pulse signals where it fired and how far it reaches, for its cue.
func test_a_repel_pulse_signals_its_reach() -> void:
	_build_world()
	var heard := _record(_moves.repel_pulse_fired)
	await _fire_repel(_rubbley.global_position)
	var reach_m := _moves.live_stats.effective.repel_pulse_radius_m
	assert_int(heard.size()).is_equal(1)
	assert_vector(heard[0][0]).is_equal_approx(Vector3.ZERO, Vector3.ONE * 0.1)
	assert_float(heard[0][1]).is_equal(reach_m)


## A Gravity Ripple signals the aim and how far it reaches, for its cue.
func test_a_gravity_ripple_signals_its_reach() -> void:
	_build_world()
	var heard := _record(_moves.gravity_ripple_fired)
	await _fire_repel(Vector3(-6, 0, 2))
	var reach_m := _moves.live_stats.effective.gravity_ripple_radius_m
	assert_int(heard.size()).is_equal(1)
	assert_vector(heard[0][0]).is_equal(Vector3(-6, 0, 2))
	assert_float(heard[0][1]).is_equal(reach_m)


## A Targeted Repel signals the body it pushed, for its cue.
func test_a_targeted_repel_signals_its_body() -> void:
	_build_world()
	var planet := _add(ANCHORED_PLANET_SCENE, Vector3(0, 0, -20))
	var heard := _record(_moves.targeted_repel_fired)
	await _fire_repel(planet.global_position)
	assert_int(heard.size()).is_equal(1)
	var target: Targetable = heard[0][0]
	assert_object(target.body()).is_same(planet)


# Rubbley's speed toward a free planet 20 m away after the hold time, with or without
# a Targeted Attract on it.
func _rubbley_speed_toward_planet(attract: bool) -> float:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	if attract:
		await _hold_attract(planet.global_position, HOLD_S)
	else:
		await step_seconds(HOLD_S)
	var toward := _rubbley.global_position.direction_to(planet.global_position)
	var speed := _rubbley.linear_velocity.dot(toward)
	_world.free()
	return speed


# How fast debris falls toward a free planet 20 m from Rubbley after the hold time, with
# or without a Targeted Attract on the planet. The debris sits beyond the planet's Capture
# Radius, so the capture assist leaves it alone, and out of Rubbley's range.
func _debris_speed_toward_planet(attract: bool) -> float:
	_build_world()
	var planet := _add(PLANET_SCENE, Vector3(0, 0, -20))
	var debris := _add(DEBRIS_SCENE, Vector3(0, 0, -44))
	if attract:
		await _hold_attract(planet.global_position, HOLD_S)
	else:
		await step_seconds(HOLD_S)
	var toward := debris.global_position.direction_to(planet.global_position)
	var speed := debris.linear_velocity.dot(toward)
	_world.free()
	return speed


func _gravity_wells() -> Array[GravityWell]:
	var wells: Array[GravityWell] = []
	for child in _moves.get_children():
		var well := child as GravityWell
		if well != null and not well.is_queued_for_deletion():
			wells.append(well)
	return wells


# How far debris 6 m from Rubbley closes on him in the hold time, with or without
# Attract on self.
func _debris_pulled_in_m(attract: bool) -> float:
	_build_world()
	var debris := _add(DEBRIS_SCENE, Vector3(6, 0, 0))
	var before_m := debris.global_position.distance_to(_rubbley.global_position)
	if attract:
		await _hold_attract(_rubbley.global_position, HOLD_S)
	else:
		await step_seconds(HOLD_S)
	var closed_m := (
		before_m
		if not is_instance_valid(debris)
		else before_m - debris.global_position.distance_to(_rubbley.global_position)
	)
	_world.free()
	return closed_m


# A bare world with gravity, no Drift, and Rubbley at the origin reading injected frames.
func _build_world() -> void:
	_world = Node3D.new()
	add_child(_world)
	var gravity_system := GravitySystem.new()
	gravity_system.tuning = GravityTuning.new()
	_world.add_child(gravity_system)
	_rubbley = _add(RUBBLEY_SCENE, Vector3.ZERO)
	_moves = _rubbley.get_node("Moves") as RubbleyMoves
	_frame = MoveInputFrame.new()
	_moves.injected_frame = _frame


func _add(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	body.position = at
	_world.add_child(body)
	return body


# Presses Attract at [param aim] for one tick, holds it for [param seconds], then
# releases it for one tick. With [param needs_body], the press does nothing on empty space.
func _hold_attract(aim: Vector3, seconds: float, needs_body := false) -> void:
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = aim
	_frame.attract = MoveInputFrame.Attract.PRESSED
	_frame.attract_needs_body = needs_body
	await step_seconds(tick_s)
	_frame.attract_needs_body = false
	_frame.attract = MoveInputFrame.Attract.HELD
	await step_seconds(seconds - tick_s)
	_frame.attract = MoveInputFrame.Attract.RELEASED
	await step_seconds(tick_s)
	_frame.attract = MoveInputFrame.Attract.IDLE


# Records every emission of [param event], each as an array of its arguments.
func _record(event: Signal) -> Array[Array]:
	var heard: Array[Array] = []
	event.connect(
		func(...args: Array) -> void:
			heard.append(args),
	)
	return heard


# Makes [param body] stunnable, as an enemy would be.
func _add_stunnable(body: PlayPlaneBody) -> Stunnable:
	var stunnable := Stunnable.new()
	stunnable.body = body
	body.add_child(stunnable)
	return stunnable


# Fires Repel at [param aim] for one tick, then lets the push take effect for another.
func _fire_repel(aim: Vector3) -> void:
	var tick_s := 1.0 / Engine.physics_ticks_per_second
	await _start_of_tick()
	_frame.aim = aim
	_frame.repel_fired = true
	await step_seconds(tick_s)
	_frame.repel_fired = false
	await step_seconds(tick_s)


# Resumes at the start of a physics tick, before any node's _physics_process, so a frame
# set next is read in this tick. Set any earlier, and the first await would resume the
# test and change the frame before gameplay read it.
func _start_of_tick() -> void:
	await get_tree().physics_frame
