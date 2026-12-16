extends GdUnitTestSuite
## PROTOTYPE (ticket 129): how a trail's history splits, ages and drains.

## 1 m steps stay joined; anything over 3 m is a jump.
const STEP_LIMIT_M := 3.0


## Steady movement makes one run, newest point first, ages rising towards 1.
func test_steady_movement_makes_one_run_newest_first() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	_walk(history, 0, 5)
	var runs := history.runs()
	assert_int(runs.size()).is_equal(1)
	assert_vector(runs[0].points[0]).is_equal(Vector3(4, 0, 0))
	assert_vector(runs[0].points[-1]).is_equal(Vector3(0, 0, 0))
	assert_float(runs[0].ages[0]).is_less(runs[0].ages[-1])


## Once the ring wraps, the trail holds exactly its capacity, ending one lifetime back.
func test_a_wrapped_ring_keeps_one_lifetime() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	_walk(history, 0, 25)
	var runs := history.runs()
	assert_int(runs.size()).is_equal(1)
	assert_int(runs[0].points.size()).is_equal(10)
	assert_vector(runs[0].points[-1]).is_equal(Vector3(15, 0, 0))
	assert_float(runs[0].ages[-1]).is_equal_approx(1.0, 1e-6)


## A teleport (a step past the limit) splits the trail: no segment joins the two places.
func test_a_jump_past_the_step_limit_splits_the_trail() -> void:
	var history := TrailHistory.new(20, STEP_LIMIT_M)
	_walk(history, 0, 4)
	_walk(history, 50, 54)
	var runs := history.runs()
	assert_int(runs.size()).is_equal(2)
	assert_vector(runs[0].points[-1]).is_equal(Vector3(50, 0, 0))
	assert_vector(runs[1].points[0]).is_equal(Vector3(3, 0, 0))


## A step just under the limit stays joined.
func test_a_step_under_the_limit_stays_joined() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	history.push(Vector3.ZERO)
	history.push(Vector3(2.9, 0, 0))
	assert_int(history.runs().size()).is_equal(1)


## cut() splits the trail at the next sample, however short the step.
func test_cut_splits_at_the_next_sample() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	_walk(history, 0, 3)
	history.cut()
	_walk(history, 3, 6)
	assert_int(history.runs().size()).is_equal(2)


## A gone body's gaps drain the trail away over one lifetime, and no sooner.
func test_gaps_drain_the_trail_over_one_lifetime() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	_walk(history, 0, 10)
	for _tick in 9:
		history.push_gap()
	assert_bool(history.is_drained()).is_false()
	history.push_gap()
	assert_bool(history.is_drained()).is_true()
	assert_array(history.runs()).is_empty()


## A live head goes in front of the newest run at age 0, so the trail meets the body.
func test_a_live_head_leads_the_newest_run() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	_walk(history, 0, 3)
	var runs := history.runs(Vector3(2.5, 0, 0))
	assert_vector(runs[0].points[0]).is_equal(Vector3(2.5, 0, 0))
	assert_float(runs[0].ages[0]).is_equal(0.0)


## A single point after a split has no segment, so it is left out.
func test_a_lone_point_draws_nothing() -> void:
	var history := TrailHistory.new(10, STEP_LIMIT_M)
	history.push(Vector3.ZERO)
	assert_array(history.runs()).is_empty()


func _walk(history: TrailHistory, from: int, to: int) -> void:
	for x in range(from, to):
		history.push(Vector3(x, 0, 0))
