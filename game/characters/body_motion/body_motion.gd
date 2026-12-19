class_name BodyMotion
extends RefCounted
## Turns a Character's active Reactions into a world-space deformation and offset (GDD
## Body Animation, #59, #220). One damped spring squashes or stretches along an axis with
## volume kept, a second swells uniformly, and both share the same stiffness and damping.
## Every active Reaction's effect adds up. It is visual only: a node writes the result to
## the Character's Visual pivot, never to its body or collider.

## The camera's +Z axis in world space, which Stunned sways around. The node sets it each
## frame.
var camera_back := Vector3.BACK

var _tuning: BodyMotionTuning
var _rng: RandomNumberGenerator
var _phase := 0.0

# The squash spring: above 0 stretches along the axis, below 0 squashes along it.
var _s := 0.0
var _s_vel := 0.0
var _s_target := 0.0
# The swell spring: 1 is the Character's own size.
var _u := 1.0
var _u_vel := 0.0
var _axis := Vector3.RIGHT
# The axis each active entry started with, keyed by its ActiveReaction.
var _start_axes: Dictionary[ActiveReaction, Vector3] = { }
# Seconds since the last Hit started its wobble, or negative for no wobble.
var _wobble_t := -1.0
var _tremble := Vector3.ZERO
var _tremble_target := Vector3.ZERO
var _tremble_left_s := 0.0

var _deform := Basis.IDENTITY
var _offset := Vector3.ZERO
var _swell := 1.0


## Builds a motion from [param tuning]. [param rng] drives the tremble, and [param phase]
## offsets Idle's bob and breathe so Characters don't move in step.
func _init(tuning: BodyMotionTuning, rng: RandomNumberGenerator, phase: float) -> void:
	assert(tuning != null, "BodyMotion needs a BodyMotionTuning")
	assert(rng != null, "BodyMotion needs a RandomNumberGenerator")
	_tuning = tuning
	_rng = rng
	_phase = phase


## Fires the opening impulse of [param active], a Reaction that just started or restarted.
## [param axis] is a unit vector on the Play Plane in world space, or [constant Vector3.ZERO]
## when it has none. A Reaction with no axis never stretches or squashes.
func start(active: ActiveReaction, axis: Vector3) -> void:
	_start_axes[active] = axis
	if axis.is_zero_approx():
		return
	_axis = axis
	match active.id:
		Reaction.Id.HIT:
			_s_vel -= _tuning.hit_squash_impulse_per_s * active.cause.strength
			_wobble_t = 0.0
		Reaction.Id.PUSHED:
			_s_vel -= _tuning.pushed_squash_impulse_per_s
		Reaction.Id.RELEASED:
			_s = 0.6 * _tuning.released_stretch


## Steps the motion by [param delta_s] seconds. [param time_s] is the clock Idle runs on,
## [param active] every active Reaction, and [param axes] this frame's axis for the
## Reactions that stretch along one that moves, such as toward a cause or along velocity.
func step(
	delta_s: float,
	time_s: float,
	active: Array[ActiveReaction],
	axes: Dictionary[Reaction.Id, Vector3],
) -> void:
	_forget_ended(active)
	_s_target = 0.0
	var u_target := 1.0
	var tremble_r := 0.0
	var tremble_hz := 0.0
	var sway := 0.0
	var drift := Vector3.ZERO
	var newest_order := -1
	for entry in active:
		var t := entry.elapsed_s
		var axis: Vector3 = axes.get(entry.id, _start_axes.get(entry, Vector3.ZERO))
		var has_axis := not axis.is_zero_approx()
		if has_axis and _stretches(entry.id) and entry.order > newest_order:
			newest_order = entry.order
			_axis = axis
		var amp := 0.0
		var amp_hz := 0.0
		match entry.id:
			Reaction.Id.STUNNED:
				var env := (
					clampf(t / _tuning.stunned_fade_in_s, 0.0, 1.0)
					* clampf((entry.length_s - t) / _tuning.stunned_fade_out_s, 0.0, 1.0)
				)
				var hz := _tuning.stunned_sway_hz
				sway += deg_to_rad(_tuning.stunned_sway_deg) * sin(TAU * hz * t) * env
				var around := TAU * hz * 0.5 * t
				drift += Vector3(cos(around), 0.0, sin(around)) * _tuning.stunned_drift_r * env
			Reaction.Id.PULLED:
				var k := smoothstep(0.0, _tuning.pulled_ease_in_s, t)
				if has_axis:
					_s_target += _tuning.pulled_stretch * k
				amp = _tuning.pulled_tremble_r * k
				amp_hz = _tuning.pull_tremble_hz
			Reaction.Id.PULLING:
				var k := smoothstep(0.0, _tuning.pulling_ease_in_s, t)
				if has_axis:
					_s_target += _tuning.pulling_stretch * k
				amp = _tuning.pulling_tremble_r * k
				amp_hz = _tuning.pull_tremble_hz
			Reaction.Id.PUSHED:
				if has_axis:
					_s_target -= _tuning.pushed_held_squash
			Reaction.Id.CAPTURED:
				if has_axis:
					_s_target += (
						_tuning.captured_stretch * smoothstep(0.0, _tuning.captured_ease_in_s, t)
					)
			Reaction.Id.RELEASED:
				if has_axis:
					_s_target += (
						_tuning.released_stretch
						* clampf(1.0 - t / _tuning.released_relax_s, 0.0, 1.0)
					)
			Reaction.Id.ORBITED:
				u_target += _tuning.orbited_swell
			Reaction.Id.ATTRACTING:
				u_target += _tuning.attracting_swell
				amp = (
					_tuning.attracting_tremble_r
					* clampf(t / _tuning.attracting_tremble_ramp_s, 0.0, 1.0)
				)
				amp_hz = _tuning.attracting_tremble_hz
			Reaction.Id.CAST:
				if t < _tuning.cast_pop_hold_s:
					u_target += _tuning.cast_pop
			Reaction.Id.GROW:
				u_target += _tuning.grow_swell * smoothstep(0.0, _tuning.grow_rise_s, t)
		if amp > 0.0 and amp > tremble_r:
			tremble_hz = amp_hz
		tremble_r += amp

	_step_springs(delta_s, u_target)
	var wobble := _step_wobble(delta_s)
	_step_tremble(delta_s, tremble_r, tremble_hz)

	var bob := _tuning.idle_bob_r * sin(TAU * _tuning.idle_bob_hz * time_s + _phase)
	var breathe := (
		1.0 + _tuning.idle_breathe * sin(TAU * _tuning.idle_breathe_hz * time_s + 1.3 * _phase)
	)
	var sway_basis := Basis(Vector3.UP, 0.5 * sway) * Basis(camera_back.normalized(), sway)
	_swell = _u * breathe
	_deform = sway_basis * _stretch(1.0 + _s + wobble) * Basis.from_scale(Vector3.ONE * _swell)
	_offset = drift + _tremble + Vector3(0.0, bob, 0.0)


## World-space sway × the volume-kept stretch along the current axis × the uniform swell
## and breathe.
func deform() -> Basis:
	return _deform


## World-space Stunned drift, tremble and Idle bob, in units of R.
func offset() -> Vector3:
	return _offset


## The uniform size factor, swell × breathe, which the face uses for the visual radius.
func swell() -> float:
	return _swell


## The squash spring's current value: above 0 stretches, below 0 squashes. For tests.
func squash() -> float:
	return _s


## What the squash spring was pulled toward on the last step. For tests.
func squash_target() -> float:
	return _s_target


# Semi-implicit Euler, as in the prototype's _step.
func _step_springs(delta_s: float, u_target: float) -> void:
	var k := _tuning.spring_stiffness
	var d := _tuning.spring_damping
	var largest := _tuning.largest_squash
	_s_vel += (-k * (_s - _s_target) - d * _s_vel) * delta_s
	_s = clampf(_s + _s_vel * delta_s, -largest, largest * _tuning.largest_stretch_multiple)
	_u_vel += (-k * (_u - u_target) - d * _u_vel) * delta_s
	_u += _u_vel * delta_s


func _step_wobble(delta_s: float) -> float:
	if _wobble_t < 0.0:
		return 0.0
	_wobble_t += delta_s
	return (
		_tuning.hit_wobble * exp(-_tuning.hit_wobble_decay_per_s * _wobble_t)
		* sin(TAU * _tuning.hit_wobble_hz * _wobble_t)
	)


# A new random offset at the tremble rate, chased hard. Nothing when there's no tremble.
func _step_tremble(delta_s: float, amplitude_r: float, rate_hz: float) -> void:
	if amplitude_r <= 0.0:
		_tremble = Vector3.ZERO
		_tremble_left_s = 0.0
		return
	_tremble_left_s -= delta_s
	if _tremble_left_s <= 0.0:
		_tremble_left_s = 1.0 / rate_hz
		var v := _tuning.tremble_vertical_share
		_tremble_target = (
			Vector3(
				_rng.randf_range(-1.0, 1.0),
				_rng.randf_range(-v, v),
				_rng.randf_range(-1.0, 1.0),
			)
			* amplitude_r
		)
	_tremble = _tremble.lerp(_tremble_target, 1.0 - exp(-delta_s * _tuning.tremble_chase_per_s))


# R · diag(1/√st, 1/√st, st) · R⁻¹, where R turns local Z onto the axis.
func _stretch(along: float) -> Basis:
	var st := maxf(along, 0.01)
	var z := _axis.normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var turn := Basis(x, z.cross(x), z)
	var across := 1.0 / sqrt(st)
	return turn * Basis.from_scale(Vector3(across, across, st)) * turn.transposed()


func _forget_ended(active: Array[ActiveReaction]) -> void:
	for entry: ActiveReaction in _start_axes.keys():
		if not active.has(entry):
			_start_axes.erase(entry)


func _stretches(id: Reaction.Id) -> bool:
	return id in [
		Reaction.Id.HIT,
		Reaction.Id.PULLED,
		Reaction.Id.PULLING,
		Reaction.Id.PUSHED,
		Reaction.Id.CAPTURED,
		Reaction.Id.RELEASED,
	]
