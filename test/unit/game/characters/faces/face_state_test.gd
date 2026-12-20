extends GdUnitTestSuite
## What a Floating Face draws (#61, #220): the Expression's parts, blinks on blinkable eyes
## only, the talk cycle at 12 fps, and gaze toward the cause or the look-around.

const COMMON_STYLE := preload("res://game/characters/faces/common/common_face.tres")
const TUNING := preload("res://game/characters/faces/floating_face_tuning.tres")
const STEP_S := 1.0 / 60.0

const NEUTRAL := CharacterExpression.Id.NEUTRAL


## Hurt shows the squinting eye, no pupils, worried brows and gritted teeth.
func test_shows_the_expressions_parts() -> void:
	var state := _state()
	state.step(STEP_S, CharacterExpression.Id.HURT, ReactionCause.Kind.NONE, Vector2.ZERO)
	var frames := state.frames()
	assert_int(int(frames.x)).is_equal(COMMON_STYLE.cell(&"eye_squint"))
	assert_int(int(frames.y)).is_equal(-1)
	assert_int(int(frames.z)).is_equal(COMMON_STYLE.cell(&"brow_worried"))
	assert_int(int(frames.w)).is_equal(COMMON_STYLE.cell(&"mouth_gritted"))


## Open eyes blink; Happy's closed-up eyes never do.
func test_blinks_only_blinkable_eyes() -> void:
	assert_int(_closed_frames(NEUTRAL, 20.0)).is_greater(0)
	assert_int(_closed_frames(CharacterExpression.Id.HAPPY, 20.0)).is_equal(0)


## Every wait between blinks is half to one and a half times the 2.5 s mean.
func test_blink_interval_stays_in_its_range() -> void:
	var state := _state()
	var closed := COMMON_STYLE.cell(&"eye_closed")
	var time_s := 0.0
	var was_closed := false
	var opened_at := -1.0
	var gaps: Array[float] = []
	while time_s < 60.0:
		state.step(STEP_S, NEUTRAL, ReactionCause.Kind.NONE, Vector2.ZERO)
		time_s += STEP_S
		var is_closed := int(state.frames().x) == closed
		if is_closed and not was_closed and opened_at >= 0.0:
			gaps.append(time_s - opened_at)
		if was_closed and not is_closed:
			opened_at = time_s
		was_closed = is_closed
	assert_int(gaps.size()).is_greater(10)
	for gap in gaps:
		assert_float(gap).is_between(1.25 - STEP_S, 3.75 + STEP_S)


## Talking's mouth moves to the next part of the talk cycle every 1/12 s.
func test_talking_cycles_its_mouth_at_12_fps() -> void:
	var state := _state()
	var cycle := COMMON_STYLE.talk.parts
	var step_s := 1.0 / 120.0
	state.step(step_s, CharacterExpression.Id.TALKING, ReactionCause.Kind.NONE, Vector2.ZERO)
	var time_s := step_s
	for frame in 12:
		var middle_s := (frame + 0.5) / FaceSequence.FPS
		while time_s < middle_s:
			state.step(
				step_s,
				CharacterExpression.Id.TALKING,
				ReactionCause.Kind.NONE,
				Vector2.ZERO,
			)
			time_s += step_s
		assert_int(int(state.frames().w)).is_equal(COMMON_STYLE.cell(cycle[frame % cycle.size()]))


## A cause to the right settles the pupils at the reach of 0.8, looking right.
func test_gaze_looks_at_the_cause() -> void:
	var state := _state()
	for _step in 60:
		state.step(STEP_S, NEUTRAL, ReactionCause.Kind.NODE, Vector2(3.0, 0.0))
	assert_vector(state.gaze()).is_equal_approx(Vector2(0.8, 0.0), Vector2(1e-3, 1e-3))


## A cause at the face's own centre leaves the pupils centred, with no NaN.
func test_gaze_at_the_face_centre_stays_centred() -> void:
	var state := _state()
	for _step in 60:
		state.step(STEP_S, NEUTRAL, ReactionCause.Kind.POINT, Vector2.ZERO)
	var gaze := state.gaze()
	assert_bool(is_nan(gaze.x) or is_nan(gaze.y)).is_false()
	assert_vector(gaze).is_equal_approx(Vector2.ZERO, Vector2(1e-6, 1e-6))


## Unfocused gaze circles near its reach of 0.5, passing every side.
func test_unfocused_circles() -> void:
	var state := _state()
	var least := Vector2.INF
	var most := -Vector2.INF
	for _step in 180:
		state.step(STEP_S, NEUTRAL, ReactionCause.Kind.UNFOCUSED, Vector2(5.0, 0.0))
		least = least.min(state.gaze())
		most = most.max(state.gaze())
		assert_float(state.gaze().length()).is_less_equal(0.5 + 1e-3)
	assert_float(least.x).is_less(-0.3)
	assert_float(least.y).is_less(-0.3)
	assert_float(most.x).is_greater(0.3)
	assert_float(most.y).is_greater(0.3)


## The look-around wanders but never past its reach.
func test_look_around_stays_inside_its_reach() -> void:
	var state := _state()
	var reach := TUNING.look_around_reach
	var moved := 0.0
	for _step in 1200:
		state.step(STEP_S, NEUTRAL, ReactionCause.Kind.NONE, Vector2(5.0, 5.0))
		assert_float(absf(state.gaze().x)).is_less_equal(reach + 1e-4)
		assert_float(absf(state.gaze().y)).is_less_equal(0.5 * reach + 1e-4)
		moved = maxf(moved, state.gaze().length())
	assert_float(moved).is_greater(0.5 * reach)


func _state() -> FaceState:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	return FaceState.new(COMMON_STYLE, TUNING, rng)


func _closed_frames(expression: CharacterExpression.Id, seconds: float) -> int:
	var state := _state()
	var closed := COMMON_STYLE.cell(&"eye_closed")
	var count := 0
	for _step in roundi(seconds / STEP_S):
		state.step(STEP_S, expression, ReactionCause.Kind.NONE, Vector2.ZERO)
		if int(state.frames().x) == closed:
			count += 1
	return count
