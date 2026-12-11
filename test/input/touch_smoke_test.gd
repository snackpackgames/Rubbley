extends SimulationTestSuite
## Touch end to end (ADRs 0012, 0013): real InputEvents through [method Input.parse_input_event]
## reach Move Input's frame. A pinch-in places a Gravity Well at the pinch centre, even on
## Rubbley, a long press on Rubbley Attracts on self, a pinch-out fires Repel, a swipe
## fires Spin and a two-finger drag Nudges.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const RIG_SCENE := preload("res://game/camera/camera_rig.tscn")
## How far from the pinched point the aim may land, in metres, for the camera's follow.
const AIM_TOLERANCE_M := 0.5
## Long enough for Move Input to read a batch of events and latch it.
const SETTLE_S := 0.1
## How far a finger moves each frame of a gesture, in pixels.
const STEP_PX := 4.0
## How many frames a pinch or drag lasts.
const GESTURE_FRAMES := 10
## Every touch index a test may use, all lifted after each test.
const FINGERS := [0, 1, 2]

var _world: Node3D
var _rubbley: PlayPlaneBody
var _rig: CameraRig


## Builds a world with Rubbley at rest at the origin and the CameraRig on him, and lets
## any interruption from the window opening wear off.
func before_test() -> void:
	_world = auto_free(Node3D.new())
	add_child(_world)
	_rubbley = RUBBLEY_SCENE.instantiate()
	_world.add_child(_rubbley)
	_rig = RIG_SCENE.instantiate()
	_rig.target = _rubbley
	_rig.target_mass = _rubbley.get_node("Mass") as RubbleyMass
	_world.add_child(_rig)
	await step_seconds(SETTLE_S)


## Lifts every finger a test left down, so Move Input starts the next test clean.
func after_test() -> void:
	for index: int in FINGERS:
		_touch(index, false, Vector2.ZERO)
	await step_seconds(SETTLE_S)


## A pinch-in on Rubbley places one Gravity Well at the pinch centre, and never Attracts
## or shows the reticle.
func test_a_pinch_in_places_a_well_even_on_rubbley() -> void:
	var pinched := _rubbley.global_position
	var centre := _rig.camera.unproject_position(pinched)
	var a := centre + Vector2(-60, 0)
	var b := centre + Vector2(60, 0)
	_touch(0, true, a)
	_touch(1, true, b)
	await get_tree().process_frame
	var states := await _pinch(a, b, STEP_PX)
	var reticle_shown := MoveInputService.instance.reticle.visible
	_touch(0, false, a)
	_touch(1, false, b)
	states.append_array(await _attract_states_over(SETTLE_S))

	assert_array(states).not_contains([MoveInputFrame.Attract.PRESSED])
	assert_bool(reticle_shown).is_false()
	var wells := _wells()
	assert_int(wells.size()).is_equal(1)
	var at := (wells[0] as GravityWell).global_position
	assert_float(Vector2(at.x - pinched.x, at.z - pinched.z).length()).is_less(AIM_TOLERANCE_M)


## A finger resting on Rubbley Attracts on self once it has rested the long-press time,
## shows the reticle, and lifting it releases Attract.
func test_a_long_press_on_rubbley_attracts_on_self() -> void:
	var moves := _rubbley.get_node("Moves") as RubbleyMoves
	var at := _rig.camera.unproject_position(_rubbley.global_position)
	_touch(0, true, at)
	var states := await _attract_states_for_wall_s(_long_press_s() + SETTLE_S)
	var attracting := moves.is_attracting_self()
	var reticle_shown := MoveInputService.instance.reticle.visible
	_touch(0, false, at)
	states.append_array(await _attract_states_over(SETTLE_S))

	assert_array(states).contains([MoveInputFrame.Attract.PRESSED, MoveInputFrame.Attract.HELD])
	assert_array(states).contains([MoveInputFrame.Attract.RELEASED])
	assert_bool(attracting).is_true()
	assert_bool(reticle_shown).is_true()
	assert_bool(moves.is_attracting_self()).is_false()


## A long press in empty space places no Gravity Well.
func test_a_long_press_in_empty_space_places_no_well() -> void:
	var at := _rig.camera.unproject_position(Vector3(6, 0, 3))
	_touch(0, true, at)
	await _attract_states_for_wall_s(_long_press_s() + SETTLE_S)
	_touch(0, false, at)
	await step_seconds(SETTLE_S)
	assert_int(_wells().size()).is_equal(0)


## A pinch-out fires one Repel, and never Attracts or shows the reticle.
func test_a_pinch_out_fires_repel() -> void:
	var centre := _rig.camera.unproject_position(Vector3(6, 0, 3))
	var a := centre + Vector2(-40, 0)
	var b := centre + Vector2(40, 0)
	_touch(0, true, a)
	_touch(1, true, b)
	await get_tree().process_frame
	var repels := [0]
	var attracted := [false]
	var reticle_shown := [false]
	var count := func() -> void:
		repels[0] += int(_frame().repel_fired)
		attracted[0] = attracted[0] or _frame().attract != MoveInputFrame.Attract.IDLE
		reticle_shown[0] = reticle_shown[0] or MoveInputService.instance.reticle.visible
	get_tree().physics_frame.connect(count)
	await _pinch(a, b, -STEP_PX)
	await step_seconds(SETTLE_S)
	get_tree().physics_frame.disconnect(count)

	assert_int(repels[0]).is_equal(1)
	assert_bool(attracted[0]).is_false()
	assert_bool(reticle_shown[0]).is_false()


## A touch cancel mid long press releases Attract and hides the reticle. A finger that
## was already down is ignored until it lifts, but a new finger works at once, so a
## finger whose lift is lost can't swallow input for good.
func test_a_touch_cancel_interrupts_a_long_press() -> void:
	var resting_at := Vector2(100, 100)
	_touch(0, true, resting_at)
	# Past the second-finger window in wall time, which touch is timed on, so the fingers
	# don't pair.
	await _attract_states_for_wall_s(_second_finger_window_s() * 2.0)
	var at := _rig.camera.unproject_position(_rubbley.global_position)
	_touch(1, true, at)
	var states := await _attract_states_for_wall_s(_long_press_s() + SETTLE_S)
	_cancel(1, at)
	states.append_array(await _attract_states_over(SETTLE_S))
	var reticle_shown := MoveInputService.instance.reticle.visible
	var old_spins := await _swipe_spins(0, resting_at, false)
	var new_spins := await _swipe_spins(2, Vector2(200, 300), true)

	assert_array(states).contains([MoveInputFrame.Attract.PRESSED])
	assert_array(states).contains([MoveInputFrame.Attract.RELEASED])
	assert_that(states.back()).is_equal(MoveInputFrame.Attract.IDLE)
	assert_bool(reticle_shown).is_false()
	assert_int(old_spins).is_equal(0)
	assert_int(new_spins).is_equal(1)


## A one-finger swipe fires one Spin.
func test_a_swipe_fires_spin() -> void:
	var at := Vector2(200, 200)
	_touch(0, true, at)
	var fired := 0
	for step in range(1, GESTURE_FRAMES + 1):
		_drag(0, at + Vector2(30 * step, 0))
		await get_tree().physics_frame
		fired += int(_frame().spin_fired)
	_touch(0, false, at)
	await step_seconds(SETTLE_S)
	assert_int(fired).is_equal(1)


## Two fingers dragged up together Nudge up, and Nudge springs back when they lift.
func test_a_two_finger_drag_nudges() -> void:
	var a := Vector2(300, 300)
	var b := Vector2(400, 300)
	_touch(0, true, a)
	_touch(1, true, b)
	await get_tree().process_frame
	for step in range(1, GESTURE_FRAMES + 1):
		var by := Vector2(0, -STEP_PX * 2.0 * step)
		_drag(0, a + by)
		_drag(1, b + by)
		await get_tree().physics_frame
	await get_tree().physics_frame
	var nudge := _frame().nudge
	_touch(0, false, a)
	_touch(1, false, b)
	await step_seconds(SETTLE_S)

	assert_float(nudge.y).is_greater(0.0)
	assert_float(absf(nudge.x)).is_less(1e-3)
	assert_vector(_frame().nudge).is_equal(Vector2.ZERO)


# Swipes finger [param index] from [param from], putting it down there first with
# [param press_first], and returns how many Spins fired.
func _swipe_spins(index: int, from: Vector2, press_first: bool) -> int:
	if press_first:
		_touch(index, true, from)
	var fired := 0
	for step in range(1, GESTURE_FRAMES + 1):
		_drag(index, from + Vector2(30 * step, 0))
		await get_tree().physics_frame
		fired += int(_frame().spin_fired)
	return fired


func _wells() -> Array[Node]:
	var moves := _rubbley.get_node("Moves") as RubbleyMoves
	return moves.get_children().filter(
		func(node: Node) -> bool:
			return node is GravityWell,
	)


func _frame() -> MoveInputFrame:
	return MoveInputService.instance.frame


# Moves fingers 0 and 1, from [param a] and [param b], [param step_px] toward each other
# each frame (apart when negative), and returns every distinct Attract state on the way.
func _pinch(a: Vector2, b: Vector2, step_px: float) -> Array[MoveInputFrame.Attract]:
	var states: Array[MoveInputFrame.Attract] = []
	for step in range(1, GESTURE_FRAMES + 1):
		_drag(0, a.move_toward(b, step_px * step))
		_drag(1, b.move_toward(a, step_px * step))
		await get_tree().physics_frame
		var state := _frame().attract
		if states.is_empty() or states.back() != state:
			states.append(state)
	return states


# Every distinct Attract state Move Input's frame showed over [param seconds], in order.
func _attract_states_over(seconds: float) -> Array[MoveInputFrame.Attract]:
	var states: Array[MoveInputFrame.Attract] = []
	for _tick in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		var state := _frame().attract
		if states.is_empty() or states.back() != state:
			states.append(state)
	return states


# Every distinct Attract state Move Input's frame showed over [param seconds] of wall
# time, which a long press is timed on, in order.
func _attract_states_for_wall_s(seconds: float) -> Array[MoveInputFrame.Attract]:
	var states: Array[MoveInputFrame.Attract] = []
	var until_us := Time.get_ticks_usec() + int(seconds * 1_000_000.0)
	while Time.get_ticks_usec() < until_us:
		await get_tree().physics_frame
		var state := _frame().attract
		if states.is_empty() or states.back() != state:
			states.append(state)
	return states


func _second_finger_window_s() -> float:
	return MoveInputService.instance.tuning.second_finger_window_s


func _long_press_s() -> float:
	return MoveInputService.instance.tuning.long_press_s


func _touch(index: int, pressed: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	Input.parse_input_event(event)


func _cancel(index: int, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.canceled = true
	event.position = at
	Input.parse_input_event(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	Input.parse_input_event(event)
