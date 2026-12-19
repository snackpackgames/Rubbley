extends GdUnitTestSuite
## BodyMotion (GDD Body Animation, #220): one shared spring squashes and stretches along an
## axis with volume kept, a second swells, and every active Reaction's effect adds up.

const DELTA_S := 1.0 / 60.0

var _tuning: BodyMotionTuning
var _motion: BodyMotion
var _time_s := 0.0


## A shipped-valued tuning with Idle's bob and breathe off, and a motion seeded with 1.
func before_test() -> void:
	_tuning = BodyMotionTuning.new()
	_tuning.idle_bob_r = 0.0
	_tuning.idle_breathe = 0.0
	_time_s = 0.0
	_motion = _new_motion()


## With nothing playing, the deform is the identity and there is no offset.
func test_at_rest_the_deform_is_identity() -> void:
	_run([], 0.5)
	assert_bool(_motion.deform().is_equal_approx(Basis.IDENTITY)).is_true()
	assert_vector(_motion.offset()).is_equal_approx(Vector3.ZERO, Vector3.ONE * 1e-6)
	assert_float(_motion.swell()).is_equal_approx(1.0, 1e-6)


## A Hit along +X squashes along X, bulges across it, and keeps the volume.
func test_hit_squashes_along_its_axis_and_keeps_volume() -> void:
	var hit := _reaction(Reaction.Id.HIT, 0.5)
	_motion.start(hit, Vector3.RIGHT)
	_run([hit], 0.05)
	var deform := _motion.deform()
	assert_float((deform * Vector3.RIGHT).length()).is_less(1.0)
	assert_float((deform * Vector3.UP).length()).is_greater(1.0)
	assert_float((deform * Vector3.BACK).length()).is_greater(1.0)
	assert_float(deform.determinant()).is_equal_approx(1.0, 1e-4)


## Half a Hit's strength gives about half its deepest squash.
func test_hit_strength_scales_the_squash() -> void:
	var full := _deepest_hit_squash(1.0)
	_motion = _new_motion()
	var half := _deepest_hit_squash(0.5)
	assert_float(full).is_less(0.0)
	assert_float(half / full).is_between(0.45, 0.55)


## However hard the Hit, the squash stops at the largest squash.
func test_squash_never_passes_the_largest_squash() -> void:
	var hit := _reaction(Reaction.Id.HIT, 0.5, 100.0)
	_motion.start(hit, Vector3.RIGHT)
	for _frame in 60:
		_step([hit])
		assert_float(_motion.squash()).is_greater_equal(-0.2 - 1e-6)


## Released and Pulled together stretch no further than 1.5 × the largest squash.
func test_stretch_never_passes_its_cap() -> void:
	var released := _reaction(Reaction.Id.RELEASED, 0.8)
	var pulled := _reaction(Reaction.Id.PULLED, 2.0, 1.0, true)
	_tuning.released_stretch = 0.35
	_tuning.pulled_stretch = 0.3
	_motion.start(released, Vector3.RIGHT)
	_motion.start(pulled, Vector3.RIGHT)
	var axes: Dictionary[Reaction.Id, Vector3] = {
		Reaction.Id.RELEASED: Vector3.RIGHT,
		Reaction.Id.PULLED: Vector3.RIGHT,
	}
	for _frame in 120:
		_step([released, pulled], axes)
		assert_float(_motion.squash()).is_less_equal(0.3 + 1e-6)


## Grow under Attracting settles at both swells added together.
func test_effects_add_up() -> void:
	var grow := _reaction(Reaction.Id.GROW, 0.6, 1.0, true)
	var attracting := _reaction(Reaction.Id.ATTRACTING, 0.0, 1.0, true)
	_motion.start(grow, Vector3.ZERO)
	_motion.start(attracting, Vector3.ZERO)
	_run([grow, attracting], 2.0)
	assert_float(_motion.swell()).is_equal_approx(1.14, 0.005)
	assert_float(_motion.squash()).is_equal(0.0)
	assert_bool(_motion.deform().is_finite()).is_true()


## Restarting Grow while it plays gives one swell, not two on top of each other.
func test_replayed_grow_does_not_stack() -> void:
	var once := _reaction(Reaction.Id.GROW, 0.6)
	_motion.start(once, Vector3.ZERO)
	var peak_once := _peak_swell([once], 0.6, -1.0)
	_motion = _new_motion()
	var twice := _reaction(Reaction.Id.GROW, 0.6)
	_motion.start(twice, Vector3.ZERO)
	var peak_twice := _peak_swell([twice], 0.6, 0.03)
	assert_float(peak_once).is_greater(1.05)
	assert_float(absf(peak_twice - peak_once)).is_less_equal(0.01)


## Released's stretch target relaxes to nothing by its relax time.
func test_released_stretch_relaxes_by_its_relax_time() -> void:
	var released := _reaction(Reaction.Id.RELEASED, 0.8)
	_motion.start(released, Vector3.RIGHT)
	assert_float(_motion.squash()).is_equal_approx(0.6 * 0.18, 1e-6)
	var axes: Dictionary[Reaction.Id, Vector3] = { Reaction.Id.RELEASED: Vector3.RIGHT }
	_step([released], axes)
	assert_float(_motion.squash_target()).is_greater(0.0)
	while released.elapsed_s < 0.4:
		_step([released], axes)
	for _frame in 10:
		_step([released], axes)
		assert_float(_motion.squash_target()).is_equal(0.0)


## Tremble moves across far more than it moves up and down.
func test_tremble_keeps_to_its_vertical_share() -> void:
	var attracting := _reaction(Reaction.Id.ATTRACTING, 0.0, 1.0, true)
	_motion.start(attracting, Vector3.ZERO)
	var largest_across := 0.0
	var largest_up := 0.0
	for _frame in 120:
		_step([attracting])
		var offset := _motion.offset()
		largest_across = maxf(largest_across, maxf(absf(offset.x), absf(offset.z)))
		largest_up = maxf(largest_up, absf(offset.y))
	assert_float(largest_across).is_greater(0.0)
	assert_float(largest_up).is_less_equal(0.3 * largest_across + 1e-6)


## Stunned's sway is nothing as it starts and as it ends, and sways in between.
func test_stunned_sway_fades_in_and_out() -> void:
	var stunned := _reaction(Reaction.Id.STUNNED, 1.5)
	_motion.start(stunned, Vector3.ZERO)
	_motion.step(0.0, _time_s, _list([stunned]), { })
	assert_bool(_motion.deform().is_equal_approx(Basis.IDENTITY)).is_true()
	assert_vector(_motion.offset()).is_equal_approx(Vector3.ZERO, Vector3.ONE * 1e-6)
	stunned.elapsed_s = 0.35
	_motion.step(DELTA_S, _time_s, _list([stunned]), { })
	assert_bool(_motion.deform().is_equal_approx(Basis.IDENTITY)).is_false()
	stunned.elapsed_s = stunned.length_s
	_motion.step(DELTA_S, _time_s, _list([stunned]), { })
	assert_bool(_motion.deform().is_equal_approx(Basis.IDENTITY)).is_true()
	assert_vector(_motion.offset()).is_equal_approx(Vector3.ZERO, Vector3.ONE * 1e-6)


## Captured with no axis, as on a frozen body with no velocity, stays still and finite.
func test_a_reaction_with_no_axis_does_not_stretch() -> void:
	var captured := _reaction(Reaction.Id.CAPTURED, 1.0)
	_motion.start(captured, Vector3.ZERO)
	var axes: Dictionary[Reaction.Id, Vector3] = { Reaction.Id.CAPTURED: Vector3.ZERO }
	for _frame in 30:
		_step([captured], axes)
		assert_float(_motion.squash()).is_equal(0.0)
		assert_bool(_motion.deform().is_finite()).is_true()
		assert_bool(_motion.offset().is_finite()).is_true()


func _new_motion() -> BodyMotion:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return BodyMotion.new(_tuning, rng, 0.0)


func _reaction(id: Reaction.Id, length_s: float, strength := 1.0, held := false) -> ActiveReaction:
	var active := ActiveReaction.new()
	active.id = id
	active.length_s = length_s
	active.held = held
	active.cause = ReactionCause.at_point(Vector3.LEFT * 3.0).with_strength(strength)
	return active


func _list(reactions: Array) -> Array[ActiveReaction]:
	var out: Array[ActiveReaction] = []
	for active: ActiveReaction in reactions:
		out.append(active)
	return out


# Advances every Reaction and the clock one frame, then steps the motion.
func _step(reactions: Array, axes: Dictionary[Reaction.Id, Vector3] = { }) -> void:
	_time_s += DELTA_S
	for active: ActiveReaction in reactions:
		active.elapsed_s += DELTA_S
	_motion.step(DELTA_S, _time_s, _list(reactions), axes)


func _run(reactions: Array, seconds: float) -> void:
	for _frame in roundi(seconds / DELTA_S):
		_step(reactions)


func _deepest_hit_squash(strength: float) -> float:
	var hit := _reaction(Reaction.Id.HIT, 0.5, strength)
	_motion.start(hit, Vector3.RIGHT)
	var deepest := 0.0
	for _frame in 30:
		_step([hit])
		deepest = minf(deepest, _motion.squash())
	return deepest


# The largest swell over [param seconds], restarting the one Reaction at [param restart_s]
# when that isn't negative.
func _peak_swell(reactions: Array, seconds: float, restart_s: float) -> float:
	var peak := 0.0
	var restarted := restart_s < 0.0
	var clock := 0.0
	for _frame in roundi(seconds / DELTA_S):
		clock += DELTA_S
		if not restarted and clock >= restart_s:
			restarted = true
			var active: ActiveReaction = reactions[0]
			active.elapsed_s = 0.0
			_motion.start(active, Vector3.ZERO)
		_step(reactions)
		peak = maxf(peak, _motion.swell())
	return peak
