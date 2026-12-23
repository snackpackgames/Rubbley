extends GdUnitTestSuite
## Spin's body motion (#60, #220): a 6-frame windup that brakes, twists against the spin and
## holds, a release of whole turns about a seeded axis, then an ease back to the body's own
## orientation. All of it on the shipped tuning.

const TUNING := preload("res://game/characters/body_motion/body_motion_tuning.tres")
const DELTA_S := 1.0 / 60.0

var _motion: BodyMotion
var _spin: ActiveReaction


## A motion seeded with 1, with Spin just started.
func before_test() -> void:
	_motion = _new_motion(1)
	_spin = ActiveReaction.new()
	_spin.id = Reaction.Id.SPIN
	_spin.length_s = 0.7
	_motion.start(_spin, Vector3.ZERO)


## The brake frames hold the angle at 0.
func test_brake_holds_still() -> void:
	_step_at(1.0 / 60.0)
	assert_float(_motion.spin_angle()).is_equal_approx(0.0, 1e-6)


## Two thirds of the way through the twist frames, the angle is two thirds of the twist,
## against the spin, and the body squashes.
func test_twist_winds_against_the_spin() -> void:
	_step_at(4.0 / 60.0)
	assert_float(_motion.spin_angle()).is_equal_approx(-deg_to_rad(25.0) * 2.0 / 3.0, 1e-4)
	assert_float(_motion.squash_target()).is_equal_approx(-0.06, 1e-6)


## The hold frame keeps the full twist.
func test_hold_at_the_peak() -> void:
	_step_at(5.5 / 60.0)
	assert_float(_motion.spin_angle()).is_equal_approx(-deg_to_rad(25.0), 1e-4)


## The release ends on exactly the shipped number of whole turns, with the squash let go.
func test_release_ends_on_whole_turns() -> void:
	_step_at(0.55)
	assert_float(_motion.spin_angle()).is_equal_approx(2.0 * TAU, 1e-4)
	assert_float(_motion.spin_turns()).is_equal(2.0)
	assert_float(_motion.squash_target()).is_equal_approx(0.0, 1e-6)


## While the windup and release run, the mesh shows the spin about the axis from where it
## started, whatever the body does underneath.
func test_spin_turns_away_from_the_tumble() -> void:
	var start := Basis(Vector3(1.0, 2.0, 0.5).normalized(), 0.8)
	_step_at(DELTA_S)
	_motion.orientation(start)
	_step_at(0.3)
	var tumbled := Basis(Vector3.UP, 1.9)
	var expected := Basis(_motion.spin_axis(), _motion.spin_angle()) * start
	assert_bool(_motion.orientation(tumbled).is_equal_approx(expected)).is_true()


## By the end of the ease back, the orientation is the body's own again.
func test_ease_back_returns_to_the_body() -> void:
	_step_at(DELTA_S)
	_motion.orientation(Basis(Vector3(1.0, 2.0, 0.5).normalized(), 0.8))
	var body_basis := Basis(Vector3(-0.3, 1.0, 0.7).normalized(), 2.4)
	_step_at(0.7)
	_assert_basis_near(_motion.orientation(body_basis), body_basis, 1e-4)


## Halfway through the ease back, the orientation sits between the spun one and the body's.
func test_ease_back_is_partway_halfway() -> void:
	_step_at(DELTA_S)
	_motion.orientation(Basis.IDENTITY)
	var body_basis := Basis(Vector3.UP, 1.0)
	_step_at(0.625)
	var halfway := _motion.orientation(body_basis)
	var turned := halfway.get_rotation_quaternion().angle_to(Quaternion.IDENTITY)
	assert_float(turned).is_between(0.4, 0.6)


## With no Spin active, the orientation is the body's own and the angle is 0.
func test_no_spin_follows_the_body() -> void:
	var motion := _new_motion(1)
	var body_basis := Basis(Vector3.RIGHT, 0.6)
	motion.step(DELTA_S, DELTA_S, [] as Array[ActiveReaction], { })
	assert_bool(motion.orientation(body_basis).is_equal_approx(body_basis)).is_true()
	assert_float(motion.spin_angle()).is_equal(0.0)


## Two motions with RNGs seeded the same pick the same unit axis.
func test_spin_axis_is_seeded() -> void:
	var other := _new_motion(1)
	other.start(_spin, Vector3.ZERO)
	assert_vector(other.spin_axis()).is_equal_approx(_motion.spin_axis(), Vector3.ONE * 1e-6)
	assert_float(_motion.spin_axis().length()).is_equal_approx(1.0, 1e-6)
	var different := _new_motion(2)
	different.start(_spin, Vector3.ZERO)
	assert_bool(different.spin_axis().is_equal_approx(_motion.spin_axis())).is_false()


func _new_motion(seed_value: int) -> BodyMotion:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return BodyMotion.new(TUNING, rng, 0.0)


# Puts Spin at [param elapsed_s] and steps the motion one frame there.
func _step_at(elapsed_s: float) -> void:
	_spin.elapsed_s = elapsed_s
	var active: Array[ActiveReaction] = [_spin]
	_motion.step(DELTA_S, elapsed_s, active, { })


func _assert_basis_near(actual: Basis, expected: Basis, tolerance: float) -> void:
	for column in 3:
		assert_vector(actual[column]).is_equal_approx(expected[column], Vector3.ONE * tolerance)
