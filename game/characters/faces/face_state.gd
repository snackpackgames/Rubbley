class_name FaceState
extends RefCounted
## What one Floating Face draws each frame (#61, #220): the winning Expression's parts, a
## blink over blinkable eyes, a looping mouth sequence, and gaze eased toward the Reaction's
## cause or Idle's look-around. Plain state; [FloatingFace] feeds it and draws the result.

# Below this length, in metres, a cause is at the face's centre and gives no direction.
const _CENTRED_M := 1e-4
# How long the pupils look at each dart before the next (#142).
const _DART_S := 1.0 / 60.0

var _style: FaceStyle
var _tuning: FloatingFaceTuning
var _rng: RandomNumberGenerator
var _time_s := 0.0
var _expression := CharacterExpression.Id.NEUTRAL
var _expression_s := 0.0
var _until_blink_s := 0.0
var _blink_s := -1.0
var _look_phase := 0.0
var _gaze := Vector2.ZERO
# How the Character breaks apart, or null when it doesn't, and its pupils' current dart.
var _break_apart: BreakApartTuning
var _dart := Vector2.ZERO
var _dart_left_s := 0.0
var _frames := Vector4(-1.0, -1.0, -1.0, -1.0)


func _init(style: FaceStyle, tuning: FloatingFaceTuning, rng: RandomNumberGenerator) -> void:
	assert(style != null, "FaceState needs a FaceStyle")
	assert(tuning != null, "FaceState needs a FloatingFaceTuning")
	assert(rng != null, "FaceState needs a RandomNumberGenerator")
	_style = style
	_tuning = tuning
	_rng = rng
	_until_blink_s = _blink_wait_s()


## Sets how the pupils dart while the Character breaks apart. Null means they don't.
func set_break_apart(break_apart: BreakApartTuning) -> void:
	_break_apart = break_apart


## Advances the face by [param delta_s] seconds showing [param expression]. [param look] is
## the cause's offset from the face's centre on the camera's x and y axes, in metres; only
## [constant ReactionCause.Kind.NODE], [constant ReactionCause.Kind.POINT] and
## [constant ReactionCause.Kind.ALONG_MOVEMENT] read it. On
## [constant CharacterExpression.Id.DOOMED], Break apart's Expression, the pupils dart in
## panic instead.
func step(
	delta_s: float,
	expression: CharacterExpression.Id,
	gaze_kind: ReactionCause.Kind,
	look: Vector2,
) -> void:
	_time_s += delta_s
	if expression != _expression:
		_expression = expression
		_expression_s = 0.0
	else:
		_expression_s += delta_s
	_step_blink(delta_s)
	_frames = _parts()
	if expression == CharacterExpression.Id.DOOMED and _break_apart != null:
		_step_dart(delta_s)
		return
	var target := _gaze_target(delta_s, gaze_kind, look)
	_gaze = _gaze.lerp(target, 1.0 - exp(-delta_s * _tuning.gaze_ease_per_s))


## The eye, pupil, brow and mouth cells to draw this frame. −1 draws nothing.
func frames() -> Vector4:
	return _frames


## Where the pupils look, −1 to 1 on each axis, +y up.
func gaze() -> Vector2:
	return _gaze


func _step_blink(delta_s: float) -> void:
	if _blink_s >= 0.0:
		_blink_s += delta_s
		if _blink_s < _sequence_length_s(_style.blink):
			return
		_blink_s = -1.0
		_until_blink_s = _blink_wait_s()
		return
	_until_blink_s -= delta_s
	if _until_blink_s <= 0.0:
		_blink_s = 0.0


func _step_dart(delta_s: float) -> void:
	_dart_left_s -= delta_s
	if _dart_left_s <= 0.0:
		_dart_left_s = _DART_S
		_dart = (
			Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
			* _break_apart.pupil_dart_reach
		)
	_gaze = _gaze.lerp(_dart, 1.0 - exp(-delta_s * _break_apart.pupil_dart_ease_per_s))


func _parts() -> Vector4:
	var parts := _style.parts_for(_expression)
	if parts == null:
		return Vector4(-1.0, -1.0, -1.0, -1.0)
	var eye := parts.eye
	if _blink_s >= 0.0 and _style.blinkable_eyes.has(eye):
		eye = _sequence_part(_style.blink, _blink_s, eye)
	var mouth := parts.mouth
	if parts.mouth_sequence != null:
		mouth = _sequence_part(parts.mouth_sequence, _expression_s, mouth, true)
	return Vector4(
		_style.cell(eye),
		_style.cell(parts.pupil),
		_style.cell(parts.brow),
		_style.cell(mouth),
	)


func _gaze_target(delta_s: float, gaze_kind: ReactionCause.Kind, look: Vector2) -> Vector2:
	match gaze_kind:
		ReactionCause.Kind.NODE, ReactionCause.Kind.POINT, ReactionCause.Kind.ALONG_MOVEMENT:
			if look.length() < _CENTRED_M:
				return Vector2.ZERO
			return look.normalized() * _tuning.reaction_gaze_reach
		ReactionCause.Kind.UNFOCUSED:
			var angle := _tuning.unfocused_rate * _time_s
			return Vector2(cos(angle), sin(angle)) * _tuning.unfocused_reach
		ReactionCause.Kind.CAMERA:
			return Vector2.ZERO
	_look_phase += delta_s * _tuning.look_around_speed
	return (Vector2(sin(_look_phase), 0.5 * cos(0.63 * _look_phase)) * _tuning.look_around_reach)


func _blink_wait_s() -> float:
	return _tuning.blink_mean_s * _rng.randf_range(0.5, 1.5)


func _sequence_length_s(sequence: FaceSequence) -> float:
	if sequence == null:
		return 0.0
	return sequence.parts.size() / FaceSequence.FPS


# The part [param sequence] shows [param elapsed_s] into it, or [param fallback] when it
# has none. A looping sequence wraps; one that doesn't holds its last part.
func _sequence_part(
	sequence: FaceSequence,
	elapsed_s: float,
	fallback: StringName,
	loops := false,
) -> StringName:
	if sequence == null or sequence.parts.is_empty():
		return fallback
	var count := sequence.parts.size()
	var frame := floori(elapsed_s * FaceSequence.FPS)
	frame = posmod(frame, count) if loops else mini(frame, count - 1)
	return sequence.parts[frame]
