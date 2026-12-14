extends SimulationTestSuite
## PROTOTYPE (ticket 120): Free, Rings and Kept side by side on the sandbox's
## Planet2Ellipses field: left alone, with an intruder of Rubbley's Mass flying through,
## and with every piece knocked. Each trial prints its report, so a run doubles as the
## evidence log. The bands assert directions between holds, not exact counts (ADR 0018).

const FREE := OrbitKeeper.Hold.FREE
const RINGS := OrbitKeeper.Hold.RINGS
const KEPT := OrbitKeeper.Hold.KEPT
const HOLD_NAMES := ["Free", "Rings", "Kept"]
const SEEDS := [1, 2, 3, 4, 5]
## The intruder's lane crosses the field 16 m from the planet's centre.
const LANE_Z := -16.0
## Settle, then measure: the intruder is through the field by the end of the settle.
const SETTLE_S := 30.0
const WINDOW_S := 30.0
## The knock slows every piece to this share of its speed, 2 s in.
const KNOCK_AT_S := 2.0
const KNOCK_SPEED_MULTIPLE := 0.85
## How long after the knock to look, and how near the launched Orbit counts as back on it.
const RECOVER_S := 20.0
const BACK_TOLERANCE := 0.05
# gdUnit4's test timeout counts game time, which --fixed-fps makes simulated time. Three
# holds × five seeds × 60 s is 900 s; wall time stays well under a minute.
const TIMEOUT_MS := 1_200_000


## Left alone, Free and Kept lose only the pieces launched past the planet's reach, and
## keep identical ellipses: Kept does nothing to an undisturbed Orbit. Rings rounds the
## Orbits and catches some would-be escapers.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_alone_kept_matches_free_and_rings_rounds(timeout := TIMEOUT_MS) -> void:
	var free := await _trials(FREE, NAN)
	var rings := await _trials(RINGS, NAN)
	var kept := await _trials(KEPT, NAN)
	assert_int(free.lost).is_equal(free.launched_out)
	assert_int(kept.lost).is_equal(kept.launched_out)
	assert_int(kept.lost).is_equal(free.lost)
	assert_float(kept.mean_band()).is_equal_approx(free.mean_band(), 0.05)
	assert_int(rings.lost).is_less(free.lost)
	assert_float(rings.mean_band()).is_less(free.mean_band() - 0.1)


## With an intruder flying through, Kept loses fewer pieces to knocks than Free and pulls
## its widest swings back in; Rings ends roundest.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_intruder_kept_loses_fewer_and_rings_is_roundest(timeout := TIMEOUT_MS) -> void:
	var free := await _trials(FREE, LANE_Z)
	var rings := await _trials(RINGS, LANE_Z)
	var kept := await _trials(KEPT, LANE_Z)
	assert_int(kept.lost - kept.launched_out).is_less_equal(free.lost - free.launched_out)
	assert_float(kept.widest_band).is_less(free.widest_band)
	assert_float(rings.mean_band()).is_less(kept.mean_band())


## Knocked, Kept's pieces go back to their launched Orbits; Free's and Rings' don't.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_knocked_only_kept_returns_to_launched_orbits(timeout := TIMEOUT_MS) -> void:
	var back := { }
	for hold: OrbitKeeper.Hold in [FREE, RINGS, KEPT]:
		var closed := 0
		var returned := 0
		for stage_seed: int in SEEDS:
			var trial := _start_trial(hold, NAN, stage_seed)
			await _run(trial, KNOCK_AT_S)
			trial.knock(KNOCK_SPEED_MULTIPLE)
			await _run(trial, RECOVER_S)
			closed += trial.closed_and_kept()
			returned += trial.back_on_launched_orbit(BACK_TOLERANCE)
			_end_trial(trial)
		prints(
			"[ticket-120]",
			"%-5s" % HOLD_NAMES[hold],
			"knocked ",
			"back on launched Orbit %d of %d closed Orbits" % [returned, closed],
		)
		back[hold] = float(returned) / closed
	var kept_share: float = back[KEPT]
	var free_share: float = back[FREE]
	var rings_share: float = back[RINGS]
	assert_float(kept_share).is_greater_equal(0.8)
	assert_float(free_share).is_less_equal(0.2)
	assert_float(rings_share).is_less_equal(0.2)


# Runs the hold on every seed and sums the reports.
func _trials(hold: OrbitKeeper.Hold, lane_z: float) -> OrbitFieldTrial.Report:
	var total := OrbitFieldTrial.Report.new()
	for stage_seed: int in SEEDS:
		var trial := _start_trial(hold, lane_z, stage_seed)
		await _run(trial, SETTLE_S)
		trial.reset_window()
		await _run(trial, WINDOW_S)
		var report := trial.report()
		_end_trial(trial)
		prints(
			"[ticket-120]   seed",
			stage_seed,
			(
				"lost=%d (launched out %d) held=%d ellipses=%d intruder closest=%.1f end=%.1f"
				% [
					report.lost,
					report.launched_out,
					report.held,
					report.ellipses,
					report.intruder_closest_m,
					report.intruder_end_m,
				]
			),
		)
		total.add(report)
	prints(
		"[ticket-120]",
		"%-5s" % HOLD_NAMES[hold],
		"intruder" if not is_nan(lane_z) else "alone   ",
		"seeds=%d left=%d lost=%d launched_out=%d"
		% [SEEDS.size(), total.pieces, total.lost, total.launched_out],
		"held=%d ellipses=%d mean_band=%.2f widest_band=%.2f"
		% [total.held, total.ellipses, total.mean_band(), total.widest_band],
	)
	return total


func _start_trial(hold: OrbitKeeper.Hold, lane_z: float, stage_seed: int) -> OrbitFieldTrial:
	var trial := OrbitFieldTrial.new()
	trial.build(hold, lane_z)
	add_child(trial)
	trial.seed_world(stage_seed)
	return trial


# Steps [param seconds] of physics, sampling the trial every tick.
func _run(trial: OrbitFieldTrial, seconds: float) -> void:
	for _tick in ceili(seconds * Engine.physics_ticks_per_second - _TICK_EPSILON):
		await get_tree().physics_frame
		trial.sample()


func _end_trial(trial: OrbitFieldTrial) -> void:
	remove_child(trial)
	trial.free()
