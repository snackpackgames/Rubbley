extends GdUnitTestSuite
## The Captured, Released and Orbited triggers (ADR 0018, #224) on a hand-fed path
## round a primary with a 20 m Capture Radius, under the shipped Gravity Tuning: the
## Orbit bound is 1.25 × 20 = 25 m, the radius band 1.3 and a lap 360°.

const GRAVITY_TUNING := preload("res://game/gravity/gravity_tuning.tres")
const CAPTURE_RADIUS_M := 20.0
## Inside the Capture Radius, so a circle here stays well within the radius band.
const CIRCLE_M := 16.0
## How far round the path goes each tick, in degrees.
const STEP_DEG := 10.0

var _tracker: CaptureTracker
var _primary: RefCounted
var _other_primary: RefCounted


## Starts each test with a fresh tracker and two primaries to key it by.
func before_test() -> void:
	_tracker = CaptureTracker.new(GRAVITY_TUNING)
	_primary = RefCounted.new()
	_other_primary = RefCounted.new()


## Captured fires on the first tick the assist engages, and not again while it holds.
func test_captured_fires_once_when_the_assist_engages() -> void:
	assert_int(_track(null, _on_circle(0.0))).is_equal(CaptureTracker.Event.NONE)
	assert_object(_tracker.current_primary()).is_null()
	assert_int(_track(_primary, _on_circle(0.0))).is_equal(CaptureTracker.Event.CAPTURED)
	assert_object(_tracker.current_primary()).is_same(_primary)
	var events := _circle(_primary, STEP_DEG, 90.0)
	assert_array(events).not_contains([CaptureTracker.Event.CAPTURED])


## Orbited fires on the tick the body has gone a full lap, and never again that Capture.
func test_orbited_fires_after_a_lap_and_only_once() -> void:
	_track(_primary, _on_circle(0.0))
	var events := _circle(_primary, STEP_DEG, 720.0)
	assert_int(events.count(CaptureTracker.Event.ORBITED)).is_equal(1)
	# 360° at 10° a tick is the 36th tick after the Capture, give or take float error.
	assert_int(events.find(CaptureTracker.Event.ORBITED)).is_between(35, 36)


## Leaving the Orbit bound releases the body, though it never went round.
func test_released_fires_on_leaving_the_outer_bound_even_without_a_lap() -> void:
	_track(_primary, _on_circle(0.0))
	var events := _circle(_primary, STEP_DEG, 90.0)
	assert_int(_track(_primary, Vector3(24.9, 0, 0))).is_equal(CaptureTracker.Event.NONE)
	assert_int(_track(null, Vector3(25.1, 0, 0))).is_equal(CaptureTracker.Event.RELEASED)
	assert_array(events).not_contains([CaptureTracker.Event.ORBITED])
	assert_object(_tracker.current_primary()).is_null()
	assert_int(_track(null, Vector3(30, 0, 0))).is_equal(CaptureTracker.Event.NONE)


## Breaking the radius band restarts the lap count but neither releases nor recaptures.
func test_breaking_the_band_fires_nothing() -> void:
	_track(_primary, Vector3(10, 0, 0))
	# 10 m to 22 m breaks the 1.3 band but stays inside the 25 m bound.
	assert_int(_track(_primary, Vector3(0, 0, -22))).is_equal(CaptureTracker.Event.NONE)
	assert_object(_tracker.current_primary()).is_same(_primary)
	# The lap restarted at the break, so 350° more is still short of Orbit.
	var events := _circle_at(_primary, 22.0, 90.0, STEP_DEG, 350.0)
	assert_array(events).not_contains([CaptureTracker.Event.ORBITED])
	assert_array(events).not_contains([CaptureTracker.Event.RELEASED])


## A second primary taking over the assist is ignored until the first releases the body.
func test_a_second_primary_is_ignored_until_released() -> void:
	_track(_primary, _on_circle(0.0))
	assert_int(_track(_other_primary, _on_circle(10.0))).is_equal(CaptureTracker.Event.NONE)
	assert_object(_tracker.current_primary()).is_same(_primary)
	assert_int(_track(_other_primary, Vector3(26, 0, 0))).is_equal(CaptureTracker.Event.RELEASED)
	assert_int(_track(_other_primary, Vector3(5, 0, 0))).is_equal(CaptureTracker.Event.CAPTURED)
	assert_object(_tracker.current_primary()).is_same(_other_primary)


# Feeds one tick, with the offset from whichever primary the tracker follows.
func _track(engaged: Variant, offset: Vector3) -> CaptureTracker.Event:
	return _tracker.track(engaged, CAPTURE_RADIUS_M, offset)


func _on_circle(angle_deg: float) -> Vector3:
	return _on_circle_at(CIRCLE_M, angle_deg)


func _on_circle_at(radius_m: float, angle_deg: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(angle_deg)) * radius_m


# Goes round the circle from one step past 0° to the given angle, returning each tick's event.
func _circle(engaged: Variant, step_deg: float, to_deg: float) -> Array[int]:
	return _circle_at(engaged, CIRCLE_M, 0.0, step_deg, to_deg)


func _circle_at(
	engaged: Variant,
	radius_m: float,
	from_deg: float,
	step_deg: float,
	sweep_deg: float,
) -> Array[int]:
	var events: Array[int] = []
	var steps := roundi(sweep_deg / step_deg)
	for step in steps:
		var angle_deg := from_deg + step_deg * (step + 1)
		events.append(_track(engaged, _on_circle_at(radius_m, angle_deg)))
	return events
