## PROTOTYPE (throwaway, never merged): answers "How does a Floating Face sit on
## a moving, squashing body?" (Rubbley#62, map Rubbley#57).
##
## Three Characters in lanes run the same scripted motion (wander, look at the
## orb, Hit, Spin, Grow) under different face presets, so they compare side by side.
## Each lane's settings can be changed live. Body animation follows Rubbley#59: a
## `Visual` pivot carries squash and Spin, and a `Tumble` node under it rolls the mesh.
## The face is a camera-facing quad (Rubbley#58) with the layered parts from Rubbley#61.
## Round 2 (user feedback): the face floats off the surface and is always billboarded
## to the camera. It never squashes, skews, foreshortens or goes round the back.
## The body's squash and swell only move it; a soft shadow of the face on the body
## sells the gap.
##
## Run: godot --path . res://prototypes/face_placement/face_placement.tscn
## Keys: 1-4 pick a lane   Q drift angle   W drift half-life   E tumble response
##       R float gap   T Spin mode   F face shadow   B hover bob   L drift toward look/move/both
##       H hit   S spin   G grow   P pause the event loop   M orb follows mouse
##       V side view (debug only: shows the float gap in profile)
extends Node3D

const PARTS_ATLAS := preload("res://prototypes/face_placement/parts_atlas.png")
const FACE_SHADER := preload("res://prototypes/face_placement/face.gdshader")

const BODY_RADIUS := 1.0
const FACE_SIZE := 1.15  # quad side at radius 1
const FACE_CLEARANCE := 0.03  # extra pull toward the camera so the card never clips the body
const LANE_X: Array[float] = [-5.4, -1.8, 1.8, 5.4]
const GAZE_RANGE_M := 4.0

const DRIFT_ANGLES: Array[float] = [0.0, 10.0, 20.0, 30.0, 45.0]
const DRIFT_HALF_LIVES: Array[float] = [0.03, 0.08, 0.15, 0.3, 0.6]
const TUMBLE_MODES := ["ignore", "bobble", "drag"]
const FLOAT_GAPS: Array[float] = [0.1, 0.25, 0.4, 0.7, 1.0]  # off the surface, times the radius
const SPIN_MODES := ["stays", "rolls"]
const DRIFT_TARGETS := ["look", "move", "both"]
const HOVER_AMPLITUDE := 0.06  # times the radius
const HOVER_HZ := 0.6

# Spin windup from Rubbley#60, in 60 fps frames: brake, counter-twist, hold. Then the twist.
const SPIN_BRAKE_F := 2
const SPIN_COUNTER_F := 3
const SPIN_HOLD_F := 1
const SPIN_TWIST_S := 0.45
const SPIN_TURNS := 2.0
const SPIN_COUNTER_DEG := 14.0

# Event loop: [time in loop, event]
const LOOP_S := 12.5
const EVENTS := [[1.5, "hit"], [4.5, "spin"], [7.0, "hit"], [9.0, "grow"], [11.0, "shrink"]]

# Parts atlas indices (from the expression_layering prototype).
const EXPR := {
	neutral = Vector4(0, 8, 10, 15),
	hurt = Vector4(3, -1, 13, 19),
	spin = Vector4(2, 8, 12, 16),
	surprised = Vector4(1, 9, 11, 17),
	effort = Vector4(2, 8, 12, 17),
}
const EYE_CLOSED := 4

const PRESETS := [
	# Round 3: gap, shadow, hover and drift settled with the user; lanes differ only in roll.
	{name = "A  upright", gap = 1, drift = 1, half_life = 1, tumble = 0, spin = 0, shadow = false, hover = true},
	{name = "B  bobble on tumble", gap = 1, drift = 1, half_life = 1, tumble = 1, spin = 0, shadow = false, hover = true},
	{name = "C  roll with Spin", gap = 1, drift = 1, half_life = 1, tumble = 0, spin = 1, shadow = false, hover = true},
	{name = "D  both", gap = 1, drift = 1, half_life = 1, tumble = 1, spin = 1, shadow = false, hover = true},
]


class Character:
	extends RefCounted
	var lane := 0
	var settings := {}
	var root: Node3D
	var visual: Node3D
	var tumble: Node3D
	var face: MeshInstance3D
	var shadow: MeshInstance3D
	var label: Label
	# squash spring (1 = round), along a world axis
	var squash := 1.0
	var squash_vel := 0.0
	var squash_axis := Vector3.RIGHT
	# radius (Grow / shrink) spring
	var radius := BODY_RADIUS
	var radius_vel := 0.0
	var radius_target := BODY_RADIUS
	# tumble
	var omega := Vector3(0.2, 0.0, 0.5)
	# Spin
	var spin_t := -1.0
	var spin_axis := Vector3.UP
	var spin_basis := Basis.IDENTITY
	var spin_roll := 0.0
	# face state
	var drift := Vector2.ZERO
	var drag := Vector2.ZERO
	var drag_vel := Vector2.ZERO
	var roll := 0.0
	var roll_vel := 0.0
	var expr_override := ""
	var expr_left := 0.0
	var gaze := Vector2.ZERO
	var last_pos := Vector3.ZERO
	var velocity := Vector3.ZERO


var selected := 0
var paused := false
var orb_mouse := false
var drift_target := 2  # index into DRIFT_TARGETS
var side_view := OS.get_cmdline_user_args().has("--side-view")

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _loop_t := 0.0
var _next_event := 0
var _next_blink := 1.2
var _blink_left := 0.0
var _camera: Camera3D
var _debug_camera: Camera3D
var _orb: MeshInstance3D
var _chars: Array[Character] = []
var _hud: Label
var _caption := ""
var _caption_left := 0.0


func _ready() -> void:
	_rng.seed = 62
	_build_world()


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.6)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	add_child(sun)

	# ADR 0007 angle: fixed yaw, tilted 15 degrees back from top-down, 40 degree FOV.
	_camera = Camera3D.new()
	_camera.fov = 40.0
	add_child(_camera)
	_place_camera()

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.58, 0.47, 0.4)
	body_mat.roughness = 0.9
	var crater_mat := StandardMaterial3D.new()
	crater_mat.albedo_color = Color(0.32, 0.25, 0.22)
	var layer := CanvasLayer.new()
	add_child(layer)

	for i in PRESETS.size():
		var c := Character.new()
		c.lane = i
		var preset: Dictionary = PRESETS[i]
		c.settings = preset.duplicate()
		c.root = Node3D.new()
		c.root.position = Vector3(LANE_X[i], 0, 0)
		add_child(c.root)
		c.visual = Node3D.new()
		c.visual.name = "Visual"
		c.root.add_child(c.visual)
		c.tumble = Node3D.new()
		c.tumble.name = "Tumble"
		c.visual.add_child(c.tumble)
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = BODY_RADIUS
		sphere.height = BODY_RADIUS * 2.0
		body.mesh = sphere
		body.material_override = body_mat
		c.tumble.add_child(body)
		# Craters so the tumble reads.
		for k in 7:
			var crater := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.22
			cm.height = 0.44
			crater.mesh = cm
			crater.material_override = crater_mat
			var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
			crater.position = dir * 0.88
			c.tumble.add_child(crater)

		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		c.face = _make_face_quad(quad, 0)
		c.root.add_child(c.face)
		c.shadow = _make_face_quad(quad, -1)
		c.shadow.set_instance_shader_parameter("tint", Color(0.12, 0.08, 0.07, 0.45))
		c.shadow.set_instance_shader_parameter("silhouette", 1.0)
		c.root.add_child(c.shadow)

		c.label = Label.new()
		c.label.add_theme_font_size_override("font_size", 14)
		c.label.add_theme_constant_override("outline_size", 4)
		c.label.add_theme_color_override("font_outline_color", Color.BLACK)
		c.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.label.size = Vector2(300, 120)
		layer.add_child(c.label)
		_chars.append(c)

	_orb = MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.2
	orb_mesh.height = 0.4
	_orb.mesh = orb_mesh
	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.albedo_color = Color(1.0, 0.85, 0.3)
	_orb.material_override = orb_mat
	add_child(_orb)

	_hud = Label.new()
	_hud.position = Vector2(16, 10)
	_hud.add_theme_font_size_override("font_size", 15)
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	_hud.visible = not OS.get_cmdline_user_args().has("--no-hud")  # for recordings


func _place_camera() -> void:
	# The game camera (ADR 0007 angle) always drives the faces. V renders from a
	# separate low side camera instead, only to see the float gap in profile.
	_camera.rotation = Vector3(deg_to_rad(15.0 - 90.0), 0.0, 0.0)
	_camera.global_position = Vector3(0, 0, 0.9) - (-_camera.global_basis.z) * 16.0
	if _debug_camera == null:
		_debug_camera = Camera3D.new()
		_debug_camera.fov = 40.0
		add_child(_debug_camera)
		_debug_camera.rotation = Vector3(deg_to_rad(-12.0), deg_to_rad(-35.0), 0.0)
		_debug_camera.global_position = Vector3(1.0, 0, 0.0) - (-_debug_camera.global_basis.z) * 15.0
	_debug_camera.current = side_view
	_camera.current = not side_view


func _make_face_quad(quad: QuadMesh, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = FACE_SHADER
	mat.set_shader_parameter("atlas", PARTS_ATLAS)
	mat.render_priority = priority
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	return mi


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var s := _chars[selected].settings
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			selected = key.keycode - KEY_1
		KEY_Q:
			s.drift = (s.drift + 1) % DRIFT_ANGLES.size()
		KEY_W:
			s.half_life = (s.half_life + 1) % DRIFT_HALF_LIVES.size()
		KEY_E:
			s.tumble = (s.tumble + 1) % TUMBLE_MODES.size()
		KEY_R:
			s.gap = (s.gap + 1) % FLOAT_GAPS.size()
		KEY_T:
			s.spin = (s.spin + 1) % SPIN_MODES.size()
		KEY_F:
			s.shadow = not s.shadow
		KEY_B:
			s.hover = not s.hover
		KEY_L:
			drift_target = (drift_target + 1) % DRIFT_TARGETS.size()
		KEY_H:
			_fire("hit")
		KEY_S:
			_fire("spin")
		KEY_G:
			_fire("grow" if _chars[0].radius_target <= BODY_RADIUS else "shrink")
		KEY_P:
			paused = not paused
		KEY_M:
			orb_mouse = not orb_mouse
		KEY_V:
			side_view = not side_view
			_place_camera()


func _fire(ev: String) -> void:
	var hit_dir := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	var kick := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	var spin_axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	_caption = ev.capitalize()
	_caption_left = 1.5
	for c in _chars:
		match ev:
			"hit":
				c.squash_axis = hit_dir
				c.squash_vel -= 6.0
				c.omega += kick * 9.0
				c.expr_override = "hurt"
				c.expr_left = 0.6
			"spin":
				c.spin_t = 0.0
				c.spin_axis = spin_axis
			"grow":
				c.radius_target = BODY_RADIUS * 1.45
				c.expr_override = "surprised"
				c.expr_left = 0.5
			"shrink":
				c.radius_target = BODY_RADIUS


func _process(delta: float) -> void:
	_time += delta
	if not paused:
		_loop_t += delta
		if _next_event < EVENTS.size():
			var ev: Array = EVENTS[_next_event]
			var at: float = ev[0]
			var ev_name: String = ev[1]
			if _loop_t >= at:
				_fire(ev_name)
				_next_event += 1
		if _loop_t >= LOOP_S:
			_loop_t = 0.0
			_next_event = 0
	_caption_left -= delta
	_update_blink(delta)
	var target := _update_orb()
	for c in _chars:
		_step_body(c, delta)
		_step_face(c, delta, target)
	_update_hud()


func _update_orb() -> Vector3:
	var target := Vector3(cos(_time * 0.7) * 8.0, 0, sin(_time * 1.1) * 3.5)
	if orb_mouse:
		var mouse := get_viewport().get_mouse_position()
		var origin := _camera.project_ray_origin(mouse)
		var dir := _camera.project_ray_normal(mouse)
		if dir.y < -0.001:
			target = origin + dir * (-origin.y / dir.y)
	_orb.global_position = target
	return target


func _step_body(c: Character, delta: float) -> void:
	# Same wander in every lane.
	var t := _time
	var pos := Vector3(LANE_X[c.lane] + sin(t * 0.9) * 1.1, 0, sin(t * 1.4 + 0.5) * 1.3 + cos(t * 0.5) * 0.4)
	c.velocity = c.velocity.lerp((pos - c.root.position) / maxf(delta, 0.0001), 1.0 - exp(-delta * 12.0))
	c.root.position = pos

	# Squash spring. Rest target stretches a little along the velocity.
	var speed := c.velocity.length()
	var rest := 1.0 + clampf(speed * 0.03, 0.0, 0.12)
	if speed > 0.3 and c.squash_vel > -1.0:
		c.squash_axis = c.squash_axis.slerp(c.velocity.normalized(), 1.0 - exp(-delta * 4.0)).normalized()
	rest *= 1.0 + 0.015 * sin(_time * 2.2)  # idle breathing
	c.squash_vel += (-220.0 * (c.squash - rest) - 12.0 * c.squash_vel) * delta
	c.squash = clampf(c.squash + c.squash_vel * delta, 0.55, 1.6)

	# Radius spring with overshoot (Grow / shrink).
	c.radius_vel += (-90.0 * (c.radius - c.radius_target) - 9.0 * c.radius_vel) * delta
	c.radius += c.radius_vel * delta

	# Tumble: damped back toward a slow roll.
	c.omega = c.omega.lerp(Vector3(0.2, 0.0, 0.5), 1.0 - exp(-delta * 1.2))
	if c.omega.length() > 0.0001:
		c.tumble.basis = (Basis(c.omega.normalized(), c.omega.length() * delta) * c.tumble.basis).orthonormalized()

	# Spin: brake, counter-twist, hold, then twist about a random axis.
	var spin_angle := 0.0
	var brake_s := SPIN_BRAKE_F / 60.0
	var counter_s := SPIN_COUNTER_F / 60.0
	var windup_s := (SPIN_BRAKE_F + SPIN_COUNTER_F + SPIN_HOLD_F) / 60.0
	if c.spin_t >= 0.0:
		c.spin_t += delta
		var st := c.spin_t
		if st < brake_s:
			c.squash = lerpf(c.squash, 0.88, 0.5)
		elif st < brake_s + counter_s:
			spin_angle = -deg_to_rad(SPIN_COUNTER_DEG) * (st - brake_s) / counter_s
		elif st < windup_s:
			spin_angle = -deg_to_rad(SPIN_COUNTER_DEG)
		elif st < windup_s + SPIN_TWIST_S:
			var k := (st - windup_s) / SPIN_TWIST_S
			var eased := 1.0 - pow(1.0 - k, 3.0)
			spin_angle = lerpf(-deg_to_rad(SPIN_COUNTER_DEG), TAU * SPIN_TURNS, eased)
			c.expr_override = "spin"
			c.expr_left = 0.1
		else:
			c.spin_t = -1.0
	c.spin_basis = Basis(c.spin_axis, spin_angle)
	# How much of the Spin turns about the view axis (what a face could roll with).
	var view := _camera.global_basis.z
	c.spin_roll = spin_angle * c.spin_axis.dot(view)

	c.visual.basis = _squash_basis(c.squash_axis, c.squash).scaled(Vector3.ONE * (c.radius / BODY_RADIUS)) * c.spin_basis


func _squash_basis(axis: Vector3, s: float) -> Basis:
	# Volume-preserving: s along the axis, 1/sqrt(s) across it.
	var a := axis.normalized()
	var p := 1.0 / sqrt(s)
	var aa := Basis(a * a.x, a * a.y, a * a.z)  # outer product a a^T (columns)
	var ident := Basis.IDENTITY
	return _badd(_bscale(ident, p), _bscale(aa, s - p))


func _bscale(b: Basis, k: float) -> Basis:
	return Basis(b.x * k, b.y * k, b.z * k)


func _badd(a: Basis, b: Basis) -> Basis:
	return Basis(a.x + b.x, a.y + b.y, a.z + b.z)


func _step_face(c: Character, delta: float, target: Vector3) -> void:
	var s := c.settings
	var cam := _camera.global_basis
	var center := c.root.global_position
	var to_cam := (_camera.global_position - center).normalized()
	var r := c.radius / BODY_RADIUS

	# Drift: toward the look target, the move direction or both, eased by a half-life.
	var look := target - center
	var look_2d := Vector2(look.dot(cam.x), look.dot(cam.y)) / GAZE_RANGE_M
	var move_2d := Vector2(c.velocity.dot(cam.x), c.velocity.dot(cam.y)) / 3.0
	var want: Vector2 = [look_2d, move_2d, look_2d + move_2d][drift_target]
	want = want.limit_length(1.0)
	var hl: float = DRIFT_HALF_LIVES[s.half_life]
	c.drift = c.drift.lerp(want, 1.0 - pow(0.5, delta / hl))
	var gaze_want := Vector2((target - center).dot(cam.x), (target - center).dot(cam.y)) / GAZE_RANGE_M
	c.gaze = c.gaze.lerp(gaze_want.limit_length(1.0), 1.0 - exp(-delta * 14.0))

	# Tumble response.
	var mode: String = TUMBLE_MODES[s.tumble]
	var d := c.drift
	if mode == "drag":
		# The surface under the face drags it along, then it springs back.
		var surf_v := c.omega.cross(to_cam * c.radius)
		var push := Vector2(surf_v.dot(cam.x), surf_v.dot(cam.y)) * 0.06
		c.drag_vel += (push - 40.0 * c.drag - 7.0 * c.drag_vel) * delta * 10.0
		c.drag += c.drag_vel * delta
		c.drag = c.drag.limit_length(0.9)
		d += c.drag
	else:
		c.drag = Vector2.ZERO
		c.drag_vel = Vector2.ZERO
	var roll_target := 0.0
	if mode == "bobble":
		roll_target = clampf(c.omega.dot(cam.z) * 0.1, -0.5, 0.5)
	c.roll_vel += (-160.0 * (c.roll - roll_target) - 10.0 * c.roll_vel) * delta
	c.roll += c.roll_vel * delta
	var face_roll := c.roll
	if c.spin_t >= 0.0 and SPIN_MODES[s.spin] == "rolls":
		face_roll += c.spin_roll

	# Anchor: the point on the (squashed, swollen) surface the face hangs off.
	var drift_i: int = s.drift
	var max_angle := deg_to_rad(DRIFT_ANGLES[drift_i])
	d = d.limit_length(1.0)
	var n := (to_cam + (cam.x * d.x + cam.y * d.y) * tan(max_angle)).normalized()
	var anchor := center + _squash_basis(c.squash_axis, c.squash) * (n * BODY_RADIUS * r)

	# Float off the surface along that normal, with an optional hover bob.
	var gap_i: int = s.gap
	var lift: float = FLOAT_GAPS[gap_i] * r
	if s.hover:
		lift += sin(_time * TAU * HOVER_HZ + c.lane * 1.7) * HOVER_AMPLITUDE * r
	lift = maxf(lift, 0.0)
	# A tilted anchor would let the flat card's far edge dip into the body: pull just enough.
	var tilt := sqrt(maxf(0.0, 1.0 - pow(n.dot(to_cam), 2.0)))
	var clearance := (FACE_SIZE * 0.5 * tilt + FACE_CLEARANCE) * r
	var pos := anchor + n * lift + to_cam * clearance

	# Always billboarded: the camera's basis, rolled only in the screen plane.
	# Size follows the radius; squash never reaches the face's shape.
	var face_basis := _bscale(cam * Basis(Vector3(0, 0, 1), face_roll), FACE_SIZE * r)
	c.face.global_transform = Transform3D(face_basis, pos)

	# Shadow of the features on the body, offset away from the light by the gap.
	c.shadow.visible = s.shadow and lift > 0.01
	var light_offset := (cam.x * 0.35 - cam.y * 0.55) * lift
	c.shadow.global_transform = Transform3D(face_basis, anchor + to_cam * clearance + light_offset)

	# Expression parts.
	if c.expr_left > 0.0:
		c.expr_left -= delta
	else:
		c.expr_override = ""
	var parts: Vector4 = EXPR[c.expr_override] if c.expr_override != "" else EXPR.neutral
	if _blink_left > 0.0 and c.expr_override == "":
		parts.x = EYE_CLOSED
	for m: MeshInstance3D in [c.face, c.shadow]:
		m.set_instance_shader_parameter("frames", parts)
		m.set_instance_shader_parameter("gaze", c.gaze)

	c.label.text = "%s%s\ntumble: %s   Spin: %s" % [
		"> " if c.lane == selected else "", s.name, mode, SPIN_MODES[s.spin]]
	var view_cam := _debug_camera if side_view else _camera
	var p := view_cam.unproject_position(Vector3(LANE_X[c.lane], -1.6 if side_view else 0.0, 2.9))
	c.label.position = p - Vector2(c.label.size.x / 2.0, 0)


func _update_blink(delta: float) -> void:
	if _blink_left > 0.0:
		_blink_left -= delta
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink_left = 0.12
		_next_blink = _rng.randf_range(1.5, 3.5)


func _update_hud() -> void:
	_hud.text = "\n".join([
		"PROTOTYPE  How does a Floating Face sit on a moving, squashing body?  (Rubbley#62)",
		"Event loop %s: hit 1.5s, Spin 4.5s, hit 7s, grow 9s, shrink 11s   drift toward: %s   %s" % [
			"paused" if paused else "%.1fs" % _loop_t, DRIFT_TARGETS[drift_target],
			_caption if _caption_left > 0.0 else ""],
		_shared_settings(),
		"Keys: 1-4 lane  Q drift angle  W half-life  E tumble  R float gap  T Spin  F shadow  B hover",
		"      L look/move  H hit  S spin  G grow  P pause loop  M orb on mouse  V side view%s" % [
			" (debug, not the game camera)" if side_view else ""],
	])


func _shared_settings() -> String:
	var s := _chars[selected].settings
	var gap_i: int = s.gap
	var drift_i: int = s.drift
	var hl_i: int = s.half_life
	return "Lane %d: float gap %.2f R%s, shadow %s, drift %d deg, half-life %.2fs" % [
		selected + 1, FLOAT_GAPS[gap_i], " + hover" if s.hover else "", "on" if s.shadow else "off",
		DRIFT_ANGLES[drift_i], DRIFT_HALF_LIVES[hl_i]]
