class_name FaceMotion
extends RefCounted
## How one Floating Face moves off its body's nearest point (#62, lane D): it drifts toward
## where the Character looks and moves, bobbles on a spring when the body tumbles, and rolls
## through whole turns with Spin. Plain state; [FloatingFace] feeds it and places the face.

var _tuning: FloatingFaceTuning
var _drift := Vector2.ZERO
var _bobble := 0.0
var _bobble_vel := 0.0
var _spin_roll := 0.0


func _init(tuning: FloatingFaceTuning) -> void:
	assert(tuning != null, "FaceMotion needs a FloatingFaceTuning")
	_tuning = tuning


## Advances the motion by [param delta_s] seconds. [param look], the cause's offset in
## metres, and [param velocity], in m/s, are on the camera's x and y axes.
## [param angular_velocity_about_view] is the body's tumble about the camera's z axis, in
## rad/s. [param spin_angle] is Spin's angle in radians, 0 when it isn't active,
## [param spin_axis_along_view] its unit axis · the camera's z axis, and
## [param spin_turns] the whole turns its release makes.
func step(
	delta_s: float,
	look: Vector2,
	velocity: Vector2,
	angular_velocity_about_view: float,
	spin_angle: float,
	spin_axis_along_view: float,
	spin_turns: float,
) -> void:
	var drift_target := (
		(look / _tuning.drift_look_m + velocity / _tuning.drift_speed_m_per_s).limit_length(1.0)
	)
	_drift = _drift.lerp(drift_target, 1.0 - pow(0.5, delta_s / _tuning.drift_half_life_s))
	_step_bobble(delta_s, angular_velocity_about_view)
	_spin_roll = _spin_roll_at(spin_angle, spin_axis_along_view, spin_turns)


## Where the face drifts on the camera's x and y axes, at most 1 long.
func drift() -> Vector2:
	return _drift


## The face's roll about the camera's z axis, in radians: the bobble plus Spin's turns.
func roll() -> float:
	return _bobble + _spin_roll


# Semi-implicit Euler, as in the prototype's _step_face.
func _step_bobble(delta_s: float, angular_velocity: float) -> void:
	var most := _tuning.bobble_max_rad
	var target := clampf(angular_velocity * _tuning.bobble_gain, -most, most)
	_bobble_vel += (
		(-_tuning.bobble_stiffness * (_bobble - target) - _tuning.bobble_damping * _bobble_vel)
		* delta_s
	)
	_bobble += _bobble_vel * delta_s


# Spin's own angle, scaled so the face makes a whole number of turns and ends upright.
func _spin_roll_at(spin_angle: float, along_view: float, spin_turns: float) -> float:
	if spin_turns <= 0.0 or absf(along_view) <= _tuning.spin_roll_min_along_view:
		return 0.0
	var face_turns := signf(along_view) * maxf(1.0, roundf(spin_turns * absf(along_view)))
	return spin_angle * face_turns / spin_turns
