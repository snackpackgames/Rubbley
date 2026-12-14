extends GdUnitTestSuite
## PROTOTYPE (ticket 120): the Kept hold's Orbit maths.

## G × M = 100 m³/s², so circular speed 4 m out is √(100 / 4) = 5 m/s.
const PULL := 100.0
const AT := Vector3(4, 0, 0)
## Anticlockwise seen from above, at circular speed: +Y × +X is −Z.
const CIRCULAR := Vector3(0, 0, -5)


## A circle's energy is −½ × v² = −12.5 J/kg; its angular momentum is r × v = 20 m²/s.
func test_a_circle_has_minus_half_v_squared_energy_and_r_v_angular_momentum() -> void:
	assert_float(OrbitHold.energy(AT, CIRCULAR, PULL)).is_equal_approx(-12.5, 1e-5)
	assert_float(OrbitHold.angular_momentum(AT, CIRCULAR)).is_equal_approx(20.0, 1e-5)


## Going round clockwise gives negative angular momentum.
func test_clockwise_angular_momentum_is_negative() -> void:
	assert_float(OrbitHold.angular_momentum(AT, -CIRCULAR)).is_equal_approx(-20.0, 1e-5)


## A body already on its target Orbit feels no hold.
func test_on_its_orbit_a_body_feels_no_force() -> void:
	var swinging := Vector3(1.5, 0, -4.5)
	var energy := OrbitHold.energy(AT, swinging, PULL)
	var angular_momentum := OrbitHold.angular_momentum(AT, swinging)
	var force := OrbitHold.force(AT, swinging, 2.0, PULL, energy, angular_momentum, 1.0)
	assert_vector(force).is_equal_approx(Vector3.ZERO, Vector3.ONE * 1e-4)


## The target keeps the way the body swings: one falling inward is steered along the
## same ellipse falling inward, not flipped outward.
func test_the_target_keeps_the_radial_way() -> void:
	var outward := Vector3(1.5, 0, -4.5)
	var energy := OrbitHold.energy(AT, outward, PULL)
	var angular_momentum := OrbitHold.angular_momentum(AT, outward)
	var inward := Vector3(-1.5, 0, -4.5)
	var target := OrbitHold.target_velocity(AT, inward, PULL, energy, angular_momentum)
	assert_vector(target).is_equal_approx(inward, Vector3.ONE * 1e-4)


## A knocked body is steered back toward its old Orbit's velocity: slowed to 4 m/s on
## a circle, it is pushed along at rate × mass × 1 m/s.
func test_a_slowed_body_is_pushed_back_along_its_orbit() -> void:
	var energy := OrbitHold.energy(AT, CIRCULAR, PULL)
	var angular_momentum := OrbitHold.angular_momentum(AT, CIRCULAR)
	var force := OrbitHold.force(AT, Vector3(0, 0, -4), 2.0, PULL, energy, angular_momentum, 0.5)
	assert_vector(force).is_equal_approx(Vector3(0, 0, -1), Vector3.ONE * 1e-4)


## Outside the distances its Orbit reaches, the target has no radial part.
func test_beyond_its_orbit_the_target_has_no_radial_part() -> void:
	var energy := OrbitHold.energy(AT, CIRCULAR, PULL)
	var angular_momentum := OrbitHold.angular_momentum(AT, CIRCULAR)
	var far := Vector3(8, 0, 0)
	var target := OrbitHold.target_velocity(far, Vector3(3, 0, -2), PULL, energy, angular_momentum)
	assert_vector(target).is_equal_approx(Vector3(0, 0, -2.5), Vector3.ONE * 1e-4)
