extends GdUnitTestSuite
## How a Floating Face moves (#62, lane D): it drifts toward where the Character looks and
## moves, bobbles when the body tumbles, and rolls through whole turns with Spin.

const TUNING := preload("res://game/characters/faces/floating_face_tuning.tres")
const STEP_S := 1.0 / 240.0


## However far the cause is, the drift never passes its full length.
func test_drift_is_clamped_to_one() -> void:
	var motion := FaceMotion.new(TUNING)
	for _step in 240:
		motion.step(STEP_S, Vector2(1000.0, 1000.0), Vector2(50.0, 0.0), 0.0, 0.0, 0.0, 2.0)
		assert_float(motion.drift().length()).is_less_equal(1.0 + 1e-6)
	assert_float(motion.drift().length()).is_equal_approx(1.0, 1e-3)


## The drift covers half the way to its target in one 0.08 s half-life.
func test_drift_reaches_half_way_in_one_half_life() -> void:
	var motion := FaceMotion.new(TUNING)
	_run(motion, 0.08, Vector2(TUNING.drift_look_m, 0.0), Vector2.ZERO, 0.0)
	assert_float(motion.drift().x).is_equal_approx(0.5, 0.02)
	assert_float(motion.drift().y).is_equal_approx(0.0, 1e-6)


## Moving drifts the face the way the Character moves, with nothing to look at.
func test_drift_follows_movement() -> void:
	var motion := FaceMotion.new(TUNING)
	_run(motion, 1.0, Vector2.ZERO, Vector2(0.0, -TUNING.drift_speed_m_per_s), 0.0)
	assert_vector(motion.drift()).is_equal_approx(Vector2(0.0, -1.0), Vector2(1e-3, 1e-3))


## A tumble of 3 rad/s tilts the face about 0.3 rad, and it settles upright afterwards.
func test_tumble_tilts_the_face_then_it_settles() -> void:
	var motion := FaceMotion.new(TUNING)
	_run(motion, 0.2, Vector2.ZERO, Vector2.ZERO, 3.0)
	assert_float(motion.roll()).is_equal_approx(0.3, 0.06)
	_run(motion, 1.0, Vector2.ZERO, Vector2.ZERO, 0.0)
	assert_float(absf(motion.roll())).is_less(0.01)


## A Spin about the view axis rolls the face its own whole turns, ending upright.
func test_spin_rolls_through_whole_turns() -> void:
	assert_float(_spin_roll(2.0 * TAU, 1.0)).is_equal_approx(2.0 * TAU, 1e-4)
	assert_float(_spin_roll(2.0 * TAU, -1.0)).is_equal_approx(-2.0 * TAU, 1e-4)


## A Spin whose axis lies across the view doesn't roll the face at any angle.
func test_spin_across_the_view_does_not_roll() -> void:
	for along: float in [0.2, -0.2, 0.25, 0.0]:
		for eighth in 17:
			assert_float(_spin_roll(eighth * TAU / 8.0, along)).is_equal(0.0)


## A slanted Spin rolls at least one whole turn, so it still ends upright.
func test_a_slanted_spin_still_rolls_at_least_one_turn() -> void:
	assert_float(_spin_roll(2.0 * TAU, 0.3)).is_equal_approx(TAU, 1e-4)


func _spin_roll(spin_angle: float, along_view: float) -> float:
	var motion := FaceMotion.new(TUNING)
	motion.step(STEP_S, Vector2.ZERO, Vector2.ZERO, 0.0, spin_angle, along_view, 2.0)
	return motion.roll()


func _run(
	motion: FaceMotion,
	duration_s: float,
	look: Vector2,
	velocity: Vector2,
	angular_velocity: float,
) -> void:
	for _step in roundi(duration_s / STEP_S):
		motion.step(STEP_S, look, velocity, angular_velocity, 0.0, 0.0, 2.0)
