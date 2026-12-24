class_name BreakApartBurst
extends Node3D
## The burst a Character breaks apart into (GDD Body Animation, #142): one shot of chunks
## and dust scattering across the Play Plane, and a flash. It is visual only and spawns no
## physics bodies. It belongs to the level, not the body, so it outlives the body, and it
## frees itself once every piece is gone.
## Chunks and dust each have a [CPUParticles3D] twin for phones whose GPU can't run
## particles (#59).

## Every piece is gone. The burst frees itself straight after.
signal finished

# The chunk's cross-section, from the prototype: a squat ball of few facets reads as rock.
const _CHUNK_SEGMENTS := 5
const _CHUNK_RINGS := 2
const _CHUNK_HEIGHT := 1.6

## Throws the chunks.
@export var chunks: GPUParticles3D
## Throws the chunks where the GPU can't.
@export var chunks_cpu: CPUParticles3D
## Throws the dust.
@export var dust: GPUParticles3D
## Throws the dust where the GPU can't.
@export var dust_cpu: CPUParticles3D
## The flash.
@export var flash: MeshInstance3D
## A chunk's look, before the Character's colour.
@export var chunk_material: StandardMaterial3D
## A puff's look, which each particle's colour tints.
@export var dust_material: StandardMaterial3D
## The flash's look, before its colour.
@export var flash_material: StandardMaterial3D

## Seeds the particles, so the Character's own randomness decides how they scatter. Set it
## before [method fire].
var particle_seed := 0

var _tuning: BreakApartTuning
var _age_s := 0.0
var _length_s := 0.0


## Whether the device's GPU, named [param adapter_name], needs the CPU twins: the Adreno
## 3xx family (#59).
static func needs_cpu_particles(adapter_name: String) -> bool:
	return RegEx.create_from_string("Adreno\\D*3\\d\\d\\b").search(adapter_name) != null


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_age_s += delta
	_step_flash()
	if _age_s < _length_s:
		return
	set_process(false)
	finished.emit()
	queue_free()


## Bursts a body of radius [param radius_m] and colour [param color] where this node is, as
## [param tuning] says, with the CPU twins when [param use_cpu].
func fire(tuning: BreakApartTuning, radius_m: float, color: Color, use_cpu: bool) -> void:
	_tuning = tuning
	var top_speed := tuning.scatter_speed_m_per_s * sqrt(radius_m)
	var dust_life_s := tuning.dust_lifetime_share * tuning.chunk_lifetime_s
	_set_up_chunks(radius_m, top_speed, color)
	_set_up_dust(radius_m, top_speed * tuning.dust_speed_share, dust_life_s, color)
	_set_up_flash(radius_m)
	_emit(chunks, chunks_cpu, use_cpu, particle_seed)
	_emit(dust, dust_cpu, use_cpu, particle_seed + 1)
	_age_s = 0.0
	_length_s = maxf(maxf(tuning.chunk_lifetime_s, dust_life_s), tuning.flash_s)
	set_process(true)


func _set_up_chunks(radius_m: float, top_speed: float, color: Color) -> void:
	var process := _scatter(radius_m, top_speed, _tuning.chunk_lifetime_s)
	process.particle_flag_rotate_y = true
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -_tuning.chunk_tumble_deg_per_s
	process.angular_velocity_max = _tuning.chunk_tumble_deg_per_s
	process.scale_min = _tuning.chunk_scale_min
	process.scale_max = _tuning.chunk_scale_max
	process.scale_curve = _curve(
		[Vector2(0.0, 1.0), Vector2(_tuning.shrink_from, 1.0), Vector2(1.0, 0.0)],
	)
	var rock := SphereMesh.new()
	rock.radius = _tuning.chunk_size_r * radius_m
	rock.height = _CHUNK_HEIGHT * rock.radius
	rock.radial_segments = _CHUNK_SEGMENTS
	rock.rings = _CHUNK_RINGS
	var look := chunk_material.duplicate() as StandardMaterial3D
	look.albedo_color = color
	rock.material = look
	chunks.amount = _tuning.chunk_count
	chunks.lifetime = _tuning.chunk_lifetime_s
	chunks.process_material = process
	chunks.draw_pass_1 = rock
	chunks.visibility_aabb = _reach(
		radius_m,
		top_speed * _tuning.chunk_lifetime_s + rock.radius * _tuning.chunk_scale_max,
	)


func _set_up_dust(radius_m: float, top_speed: float, life_s: float, color: Color) -> void:
	var process := _scatter(radius_m, top_speed, life_s)
	process.scale_min = _tuning.dust_scale_min
	process.scale_max = _tuning.dust_scale_max
	process.scale_curve = _curve([Vector2(0.0, _tuning.dust_scale_from), Vector2(1.0, 1.0)])
	var tint := color.lerp(_tuning.dust_grey, _tuning.dust_grey_blend)
	var fade := Gradient.new()
	fade.set_color(0, Color(tint, _tuning.dust_alpha))
	fade.set_color(1, Color(tint, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	process.color_ramp = ramp
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * _tuning.dust_size_r * radius_m
	puff.material = dust_material
	dust.amount = maxi(1, _tuning.dust_count)
	dust.lifetime = life_s
	dust.process_material = process
	dust.draw_pass_1 = puff
	dust.visibility_aabb = _reach(
		radius_m,
		top_speed * life_s + puff.size.x * _tuning.dust_scale_max,
	)


func _set_up_flash(radius_m: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = radius_m
	ball.height = 2.0 * radius_m
	ball.material = flash_material.duplicate()
	flash.mesh = ball
	flash.visible = true
	_step_flash()


# The flash grows as it fades, then goes.
func _step_flash() -> void:
	if not flash.visible:
		return
	var progress := clampf(_age_s / _tuning.flash_s, 0.0, 1.0)
	flash.scale = Vector3.ONE * lerpf(1.0, _tuning.flash_scale, progress)
	var look := (flash.mesh as SphereMesh).material as StandardMaterial3D
	look.albedo_color = Color(_tuning.flash_color, _tuning.flash_color.a * (1.0 - progress))
	if progress >= 1.0:
		flash.visible = false


# What chunks and dust share: they start inside the body, scatter flat across the Play
# Plane, which is the emitter's local XY, and the fastest comes to rest as it dies.
func _scatter(radius_m: float, top_speed: float, life_s: float) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = _tuning.emission_radius_r * radius_m
	process.direction = Vector3.RIGHT
	process.spread = _tuning.spread_deg
	process.flatness = _tuning.flatness
	process.gravity = Vector3.ZERO
	process.initial_velocity_min = _tuning.start_speed_min * top_speed
	process.initial_velocity_max = top_speed
	process.damping_min = top_speed / life_s
	process.damping_max = process.damping_min
	return process


func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point, 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


# A box round everything a piece can reach, so the burst is never culled early.
func _reach(radius_m: float, travel_m: float) -> AABB:
	var reach := _tuning.emission_radius_r * radius_m + travel_m
	return AABB(-Vector3.ONE * reach, 2.0 * Vector3.ONE * reach)


# Starts [param gpu], or its twin [param cpu] built from the same settings.
func _emit(gpu: GPUParticles3D, cpu: CPUParticles3D, use_cpu: bool, seed_value: int) -> void:
	if not use_cpu:
		gpu.use_fixed_seed = true
		gpu.seed = seed_value
		gpu.emitting = true
		return
	cpu.convert_from_particles(gpu)
	cpu.visibility_aabb = gpu.visibility_aabb
	cpu.use_fixed_seed = true
	cpu.seed = seed_value
	cpu.emitting = true
