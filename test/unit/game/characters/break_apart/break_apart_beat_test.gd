extends SimulationTestSuite
## The Doomed beat and the face dissolve (#142): the shake ramps and a held break pulses,
## the body swells, the pupils dart, and the face burns away or pops where it was.

const RUBBLEY_LOOK := preload("res://game/bodies/rubbley/rubbley_break_apart_tuning.tres")
const PLANET_LOOK := preload("res://game/characters/break_apart/character_break_apart_tuning.tres")
const FACE_TUNING := preload("res://game/characters/faces/floating_face_tuning.tres")
const COMMON_STYLE := preload("res://game/characters/faces/common/common_face.tres")
const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const RIG_SCENE := preload("res://game/camera/camera_rig.tscn")
const STEP_S := 1.0 / 60.0

var _motion: BodyMotion
var _break: ActiveReaction
var _time_s := 0.0
var _rubbley: PlayPlaneBody
var _layer: ReactionLayer
var _face: FloatingFace


## A motion with Rubbley's look, Idle's bob and breathe off, and a Break apart to play.
func before_test() -> void:
	var tuning := BodyMotionTuning.new()
	tuning.idle_bob_r = 0.0
	tuning.idle_breathe = 0.0
	_motion = BodyMotion.new(tuning, _rng(), 0.0)
	_motion.set_break_apart(RUBBLEY_LOOK)
	_break = ActiveReaction.new()
	_break.id = Reaction.Id.BREAK_APART
	_break.length_s = RUBBLEY_LOOK.beat_s
	_time_s = 0.0


## The body shakes harder at the end of the beat than at its start.
func test_shake_ramps_over_the_beat() -> void:
	var early := _mean_offset(0.1)
	_mean_offset(RUBBLEY_LOOK.beat_s - 0.2)
	var late := _mean_offset(0.1)
	assert_float(early).is_greater(0.0)
	assert_float(late).is_greater(early)


## The ramp runs from 35% of the full shake to all of it.
func test_shake_strength_runs_from_35_to_100_percent() -> void:
	_step_motion()
	var first := lerpf(0.35, 1.0, STEP_S / RUBBLEY_LOOK.beat_s)
	assert_float(_motion.shake_r()).is_equal_approx(RUBBLEY_LOOK.shake_r * first, 1e-5)
	_mean_offset(RUBBLEY_LOOK.beat_s - STEP_S)
	assert_float(_motion.shake_r()).is_equal_approx(RUBBLEY_LOOK.shake_r, 1e-5)


## Past its beat, a held break shakes at 80–100% of full strength, reaching both ends.
func test_held_break_pulses_between_80_and_100_percent() -> void:
	_break.held = true
	_mean_offset(RUBBLEY_LOOK.beat_s + STEP_S)
	var least := INF
	var most := 0.0
	for _frame in roundi(3.0 / STEP_S):
		_step_motion()
		least = minf(least, _motion.shake_r() / RUBBLEY_LOOK.shake_r)
		most = maxf(most, _motion.shake_r() / RUBBLEY_LOOK.shake_r)
		# The shake is chased, so it never leaves the box its targets are drawn from.
		assert_float(absf(_motion.offset().x)).is_less_equal(RUBBLEY_LOOK.shake_r + 1e-6)
	assert_float(least).is_between(0.8 - 1e-6, 0.81)
	assert_float(most).is_between(0.99, 1.0 + 1e-6)


## The swell grows all through the beat to about 15%, and a held break stays there.
func test_swell_reaches_its_maximum_at_the_end_of_the_beat() -> void:
	_break.held = true
	_mean_offset(0.5 * RUBBLEY_LOOK.beat_s)
	var half_way := _motion.swell()
	_mean_offset(0.5 * RUBBLEY_LOOK.beat_s)
	var at_end := _motion.swell()
	assert_float(half_way).is_between(1.04, 1.1)
	assert_float(at_end).is_equal_approx(1.0 + RUBBLEY_LOOK.swell, 0.025)
	_mean_offset(1.5)
	assert_float(_motion.swell()).is_equal_approx(1.0 + RUBBLEY_LOOK.swell, 1e-3)


## When the break ends the shake stops at once.
func test_shake_stops_when_the_break_ends() -> void:
	_mean_offset(0.5)
	var none: Array[ActiveReaction] = []
	_motion.step(STEP_S, _time_s, none, { })
	assert_vector(_motion.offset()).is_equal_approx(Vector3.ZERO, Vector3.ONE * 1e-6)


## A body type with no break-apart look plays the Reaction without moving.
func test_no_look_means_no_beat() -> void:
	_motion.set_break_apart(null)
	assert_float(_mean_offset(0.5)).is_equal_approx(0.0, 1e-6)
	assert_float(_motion.swell()).is_equal_approx(1.0, 1e-6)


## The pupils never settle while darting, and stay within the reach.
func test_doomed_pupils_dart() -> void:
	var state := FaceState.new(COMMON_STYLE, FACE_TUNING, _rng())
	state.set_break_apart(RUBBLEY_LOOK)
	var moved := 0
	var last := state.gaze()
	for _frame in 120:
		state.step(
			STEP_S,
			CharacterExpression.Id.DOOMED,
			ReactionCause.Kind.NONE,
			Vector2.ZERO,
			true,
		)
		var gaze := state.gaze()
		if gaze.distance_to(last) > 0.01:
			moved += 1
		assert_float(absf(gaze.x)).is_less_equal(RUBBLEY_LOOK.pupil_dart_reach + 1e-6)
		assert_float(absf(gaze.y)).is_less_equal(RUBBLEY_LOOK.pupil_dart_reach + 1e-6)
		last = gaze
	assert_int(moved).is_greater(60)


## On the real Rubbley, reseeding keeps the look, and he shakes and swells through the beat.
func test_rubbley_shakes_through_his_beat() -> void:
	_build_rubbley()
	var seeded := RandomNumberGenerator.new()
	seeded.seed = 5
	(_rubbley.get_node("Rng") as Rng).seeded.emit(seeded)
	_layer.play(Reaction.Id.BREAK_APART)
	await step_seconds(0.5)
	var motion := (_rubbley.get_node("ReactionBody") as ReactionBody).motion()
	assert_float(motion.shake_r()).is_greater(0.35 * RUBBLEY_LOOK.shake_r)
	assert_float(motion.swell()).is_greater(1.03)


## Rubbley's face burns where it was for 0.3 s, then hides.
func test_burn_dissolve_hides_the_face_after_0_3_s() -> void:
	_build_rubbley()
	await step_seconds(0.1)
	_dissolve(RUBBLEY_LOOK)
	var at := _face.global_transform
	_rubbley.global_position += Vector3(5.0, 0.0, 0.0)
	_face.advance(0.15)
	assert_bool(_face.visible).is_true()
	assert_bool(_face.global_transform.is_equal_approx(at)).is_true()
	assert_float(_shader_value(&"dissolve_mode")).is_equal(1.0)
	assert_float(_shader_value(&"dissolve")).is_equal_approx(0.5, 1e-4)
	_face.advance(0.16)
	assert_bool(_face.visible).is_false()


## A popping face grows to 1.6 × its size where it was, then hides.
func test_pop_dissolve_grows_the_face_to_1_6() -> void:
	_build_rubbley()
	await step_seconds(0.1)
	_dissolve(PLANET_LOOK)
	var at := _face.global_position
	var size_m := _face.global_basis.x.length()
	_face.advance(0.29)
	assert_bool(_face.visible).is_true()
	assert_float(_shader_value(&"dissolve_mode")).is_equal(2.0)
	assert_float(_face.global_basis.x.length() / size_m).is_equal_approx(1.6, 0.01)
	assert_vector(_face.global_position).is_equal_approx(at, Vector3.ONE * 1e-4)
	_face.advance(0.02)
	assert_bool(_face.visible).is_false()


## Moved out of its body, a dissolving face finishes after the body is freed.
func test_dissolve_outlives_the_body() -> void:
	_build_rubbley()
	await step_seconds(0.1)
	_face.reparent(_rubbley.get_parent())
	_dissolve(RUBBLEY_LOOK)
	_rubbley.free()
	_face.advance(0.15)
	assert_bool(_face.visible).is_true()
	_face.advance(0.16)
	assert_bool(_face.visible).is_false()


## A Character with no face plays its whole beat without error.
func test_a_character_with_no_face_plays_its_beat() -> void:
	_build_rubbley()
	_face.free()
	_layer.play(Reaction.Id.BREAK_APART)
	await step_seconds(0.5)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.BREAK_APART)
	await step_seconds(0.5)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.IDLE)


func _dissolve(look: BreakApartTuning) -> void:
	_face.set_process(false)
	_face.dissolve(look.face_dissolve, look.dissolve_s, look.pop_face_grow)


func _shader_value(parameter: StringName) -> float:
	var value: float = _face.get_instance_shader_parameter(parameter)
	return value


func _step_motion() -> void:
	_time_s += STEP_S
	_break.elapsed_s += STEP_S
	var active: Array[ActiveReaction] = [_break]
	_motion.step(STEP_S, _time_s, active, { })


# Steps the break for [param duration_s] seconds and returns the mean length of its offset.
func _mean_offset(duration_s: float) -> float:
	var total := 0.0
	var frames := roundi(duration_s / STEP_S)
	for _frame in frames:
		_step_motion()
		total += _motion.offset().length()
	return total / frames


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng


# A still Rubbley at the origin, followed by the camera rig.
func _build_rubbley() -> void:
	var world: Node3D = auto_free(Node3D.new())
	add_child(world)
	_rubbley = RUBBLEY_SCENE.instantiate() as PlayPlaneBody
	world.add_child(_rubbley)
	_rubbley.freeze = true
	_layer = _rubbley.get_node("ReactionLayer") as ReactionLayer
	# Headless has no rendering, so the notifier never sees the body.
	_layer.on_screen = null
	_face = _rubbley.get_node("Face") as FloatingFace
	var rig := RIG_SCENE.instantiate() as CameraRig
	rig.target = _rubbley
	rig.target_mass = _rubbley.get_node("Mass") as RubbleyMass
	world.add_child(rig)
