class_name FloatingFace
extends MeshInstance3D
## A Character's Floating Face (GDD VISUALS → Characters → Floating Faces; #58, #62): one
## billboarded quad hanging a small gap off the side of the body nearest the camera, which
## drifts, bobbles and rolls with [FaceMotion]. It shows the winning Reaction's Expression
## and looks at its cause through [FaceState], and draws with one material shared by every
## face of its Face Style. It moves every rendered frame, and does nothing while the
## Character is off screen (ADR 0022).

# Every atlas cell is this many pixels across (ADR 0023).
const _CELL_PX := 256.0
# The shader's dissolve_mode for each way a face goes.
const _SHADER_BURN := 1.0
const _SHADER_POP := 2.0

# The shared material for each Face Style, so faces of one style batch together.
static var _materials: Dictionary[FaceStyle, ShaderMaterial] = { }

## The Character's Reaction layer, whose winner sets the Expression and gaze.
@export var layer: ReactionLayer
## The Character's body motion, whose swell and squash the face follows.
@export var reaction_body: ReactionBody
## The Character's body.
@export var body: RigidBody3D
## The Face Style, tint and size. Null takes the body's [member BodyTuning.face].
@export var character_face: CharacterFace
## How every face blinks, looks and floats.
@export var tuning: FloatingFaceTuning
## The entity's RNG component, whose [signal Rng.seeded] seeds blinking and the hover.
@export var rng: Rng

var _state: FaceState
var _motion: FaceMotion
var _time_s := 0.0
var _hover_phase := 0.0
var _gaze_kind := ReactionCause.Kind.NONE
var _anchor_normal := Vector3.BACK

# The dissolve: how it goes, its length and growth, how far in it is, and where it froze.
var _dissolving := false
var _dissolve_mode := BreakApartTuning.FaceDissolve.BURN
var _dissolve_s := 0.0
var _dissolve_grow := 1.0
var _dissolve_t := 0.0
var _dissolve_from := Transform3D.IDENTITY


## The material every face of [param style] shares, built on first use.
static func material_for(style: FaceStyle) -> ShaderMaterial:
	if _materials.has(style):
		return _materials[style]
	var material := ShaderMaterial.new()
	material.shader = preload("res://game/characters/faces/floating_face.gdshader")
	if style.atlas != null:
		material.set_shader_parameter(&"atlas", style.atlas.color)
		material.set_shader_parameter(&"tint_mask", style.atlas.tint)
		material.set_shader_parameter(&"grid", Vector2(style.atlas.columns, style.atlas.rows))
	material.set_shader_parameter(&"pupil_travel", style.pupil_travel_px / _CELL_PX)
	_materials[style] = material
	return material


func _ready() -> void:
	assert(layer != null, "%s needs a ReactionLayer" % name)
	assert(reaction_body != null, "%s needs a ReactionBody" % name)
	assert(body != null, "%s needs a body" % name)
	assert(tuning != null, "%s needs a FloatingFaceTuning" % name)
	if character_face == null:
		var play_plane_body := body as PlayPlaneBody
		if play_plane_body != null and play_plane_body.tuning != null:
			character_face = play_plane_body.tuning.face
	assert(character_face != null, "%s needs a CharacterFace" % name)
	assert(character_face.style != null, "%s's CharacterFace needs a FaceStyle" % name)
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	material_override = material_for(character_face.style)
	_motion = FaceMotion.new(tuning)
	_reseed(RandomNumberGenerator.new())
	if rng != null:
		rng.seeded.connect(_on_seeded)


func _process(delta: float) -> void:
	advance(delta)


## Steps the face by [param delta_s] seconds and places it. Does nothing while the
## Character is off screen or no camera is current. [method Node._process] calls it every
## frame.
func advance(delta_s: float) -> void:
	if _dissolving:
		_step_dissolve(delta_s)
		return
	_time_s += delta_s
	if not layer.is_on_screen():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var cam := camera.global_basis.orthonormalized()
	var pose := body.get_global_transform_interpolated()
	var centre := pose.origin + pose.basis.orthonormalized() * reaction_body.visual.position
	var to_cam := centre.direction_to(camera.global_position)
	if to_cam.is_zero_approx():
		to_cam = cam.z
	var radius_m := reaction_body.visual_radius_m()
	var size_m := face_size_m()
	var look := _look(centre, cam)
	_step_motion(delta_s, look, cam)
	var drift := _motion.drift()
	var reach := tan(deg_to_rad(tuning.drift_max_deg))
	_anchor_normal = (to_cam + (cam.x * drift.x + cam.y * drift.y) * reach).normalized()
	var n := _anchor_normal
	var anchor := centre + (reaction_body.motion().deform() * n) * _collider_radius_m()
	var hover := sin(_time_s * TAU * tuning.hover_hz + _hover_phase) * tuning.hover_r
	var lift := maxf(0.0, (tuning.float_gap_r + hover) * radius_m)
	var tilt := sqrt(maxf(0.0, 1.0 - pow(n.dot(to_cam), 2.0)))
	var clearance := 0.5 * size_m * tilt + tuning.clearance_r * radius_m
	global_transform = Transform3D(
		cam * Basis(Vector3.BACK, _motion.roll()) * Basis.from_scale(Vector3.ONE * size_m),
		anchor + n * lift + to_cam * clearance,
	)
	_state.step(delta_s, layer.expression(), _gaze_kind, look)
	set_instance_shader_parameter(&"frames", _state.frames())
	set_instance_shader_parameter(&"gaze", _state.gaze())
	set_instance_shader_parameter(&"tint", character_face.tint)
	set_instance_shader_parameter(&"depth_pull", radius_m)


## Freezes the face where it is and takes it away over [param duration_s] seconds: burning
## it, or fading it while it grows to [param grow] times its size, as [param mode] says.
## Then it hides and frees itself. From here on it reads nothing from its body or
## Reactions, which may already be freed. Does nothing when it is already dissolving.
func dissolve(mode: BreakApartTuning.FaceDissolve, duration_s: float, grow: float) -> void:
	if _dissolving:
		return
	_dissolving = true
	_dissolve_mode = mode
	_dissolve_s = duration_s
	_dissolve_grow = grow
	_dissolve_from = global_transform
	var burns := mode == BreakApartTuning.FaceDissolve.BURN
	set_instance_shader_parameter(&"dissolve_mode", _SHADER_BURN if burns else _SHADER_POP)


## The camera-facing normal the face hangs on, as of the last frame it moved.
func anchor_normal() -> Vector3:
	return _anchor_normal


## The face's width and height in metres: its scale × the body's visual radius, so it
## follows Mass and the swell.
func face_size_m() -> float:
	return character_face.face_scale * reaction_body.visual_radius_m()


## The kind of cause the face looked at last frame. A freed node reads as
## [constant ReactionCause.Kind.NONE].
func gaze_kind() -> ReactionCause.Kind:
	return _gaze_kind


func _step_motion(delta_s: float, look: Vector2, cam: Basis) -> void:
	var velocity := body.linear_velocity
	var body_motion := reaction_body.motion()
	_motion.step(
		delta_s,
		look,
		Vector2(velocity.dot(cam.x), velocity.dot(cam.y)),
		body.angular_velocity.dot(cam.z),
		body_motion.spin_angle(),
		body_motion.spin_axis().dot(cam.z),
		body_motion.spin_turns(),
	)


func _on_seeded(source: RandomNumberGenerator) -> void:
	var seeded := RandomNumberGenerator.new()
	seeded.seed = source.randi()
	_reseed(seeded)


func _reseed(source: RandomNumberGenerator) -> void:
	_hover_phase = source.randf() * TAU
	_state = FaceState.new(character_face.style, tuning, source)
	var play_plane_body := body as PlayPlaneBody
	if play_plane_body != null and play_plane_body.tuning != null:
		_state.set_break_apart(play_plane_body.tuning.break_apart)


func _step_dissolve(delta_s: float) -> void:
	_dissolve_t += delta_s
	var progress := clampf(_dissolve_t / _dissolve_s, 0.0, 1.0) if _dissolve_s > 0.0 else 1.0
	set_instance_shader_parameter(&"dissolve", progress)
	if _dissolve_mode == BreakApartTuning.FaceDissolve.POP:
		# The growth eases out, as in the prototype.
		var grown := lerpf(1.0, _dissolve_grow, 1.0 - pow(1.0 - progress, 3.0))
		global_transform = Transform3D(
			_dissolve_from.basis * Basis.from_scale(Vector3.ONE * grown),
			_dissolve_from.origin,
		)
	if progress >= 1.0:
		visible = false
		queue_free()


# The winner's cause on the camera's x and y axes, from [param centre], and sets the gaze
# kind it is looked at as.
func _look(centre: Vector3, cam: Basis) -> Vector2:
	var cause := layer.winner().cause
	_gaze_kind = cause.kind
	var offset := Vector3.ZERO
	match cause.kind:
		ReactionCause.Kind.NODE:
			if cause.is_live():
				offset = cause.node.global_position - centre
			else:
				_gaze_kind = ReactionCause.Kind.NONE
		ReactionCause.Kind.POINT:
			offset = cause.point - centre
		ReactionCause.Kind.ALONG_MOVEMENT:
			offset = body.linear_velocity
	return Vector2(offset.dot(cam.x), offset.dot(cam.y))


func _collider_radius_m() -> float:
	var sphere := reaction_body.collider.shape as SphereShape3D
	return sphere.radius if sphere != null else 1.0
