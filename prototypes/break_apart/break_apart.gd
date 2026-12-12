## PROTOTYPE (throwaway, never merged): answers "How should a Character's
## break-apart look and feel?" (Rubbley#142, map Rubbley#57).
##
## Four Characters in lanes break apart together, each under its own preset, so
## they compare side by side. A break is one beat of the Doomed ("oh no")
## Expression with the body shaking, then the body pops into a one-shot
## GPUParticles3D burst (Rubbley#59: particles only, no new bodies) while the
## Floating Face dissolves. A held break shakes until it is released, then pops
## (ADR 0022). The face is the billboarded, floating card settled in Rubbley#62.
##
## Run: godot --path . res://prototypes/break_apart/break_apart.tscn
## Round 2 (user call): Rubbley rumbles then bursts; enemies and planets snappy-pop.
## Each lane has its own body kind.
##
## Keys: Space break all   J hold all / release   P pause auto-loop   K lane's body kind
##       1-4 pick a lane   X copy this lane to all lanes
##       Q beat length   W shake   A shake ramps up   I swell   E face dissolve
##       D dissolve time   R chunk count   T chunk size   Y scatter speed
##       U chunk lifetime   F flash   G dust
extends Node3D

const PARTS_ATLAS := preload("res://prototypes/break_apart/parts_atlas.png")
const FACE_SHADER := preload("res://prototypes/break_apart/face.gdshader")

const LANE_X: Array[float] = [-8.1, -2.7, 2.7, 8.1]
const FACE_SIZE := 1.15  # quad side at radius 1
const FACE_GAP := 0.25  # off the surface, times the radius (Rubbley#62)
const RESPAWN_AFTER_S := 1.0  # after the last chunk is gone
const AUTO_BREAK_IDLE_S := 1.6

const BEATS: Array[float] = [0.25, 0.4, 0.6, 0.9, 1.3]
const SHAKES: Array[float] = [0.02, 0.05, 0.09, 0.14, 0.2]  # times the radius
const SWELLS: Array[float] = [0.0, 0.08, 0.15, 0.25]
const DISSOLVES := ["fade", "burn", "pop", "float away"]
const DISSOLVE_TIMES: Array[float] = [0.15, 0.3, 0.5, 0.8]
const COUNTS: Array[int] = [8, 14, 20, 28, 40]
const CHUNK_SIZES: Array[float] = [0.12, 0.18, 0.25, 0.35]  # times the radius
const SPEEDS: Array[float] = [3.0, 5.0, 8.0, 12.0, 16.0]  # m/s at radius 1
const LIFETIMES: Array[float] = [0.4, 0.7, 1.0, 1.5, 2.2]

const KINDS := [
	{name = "Rubbley", radius = 1.0, color = Color(0.45, 0.36, 0.29)},
	{name = "enemy", radius = 1.25, color = Color(0.5, 0.32, 0.6)},
	{name = "planet", radius = 2.0, color = Color(0.25, 0.4, 0.65)},
]

# Parts atlas indices (from the expression_layering prototype).
const EXPR_NEUTRAL := Vector4(0, 8, 10, 15)
const EXPR_DOOMED := Vector4(1, 9, 13, 20)  # wide eyes, tiny pupils, worried brows, wavy mouth
const EYE_CLOSED := 4


class LaneSettings:
	extends RefCounted
	var name := ""
	var beat := 2
	var shake := 2
	var ramp := true
	var swell := 1
	var dissolve := 0
	var dissolve_time := 1
	var count := 2
	var chunk := 1
	var speed := 2
	var lifetime := 2
	var flash := true
	var dust := true

	func _init(
		p_name: String, p_beat: int, p_shake: int, p_swell: int, p_dissolve: int,
		p_count: int, p_chunk: int, p_speed: int, p_lifetime: int
	) -> void:
		name = p_name
		beat = p_beat
		shake = p_shake
		swell = p_swell
		dissolve = p_dissolve
		count = p_count
		chunk = p_chunk
		speed = p_speed
		lifetime = p_lifetime

	func copy_from(o: LaneSettings) -> void:
		beat = o.beat
		shake = o.shake
		ramp = o.ramp
		swell = o.swell
		dissolve = o.dissolve
		dissolve_time = o.dissolve_time
		count = o.count
		chunk = o.chunk
		speed = o.speed
		lifetime = o.lifetime
		flash = o.flash
		dust = o.dust


class Character:
	extends RefCounted
	var lane := 0
	var settings: LaneSettings
	var root: Node3D
	var visual: Node3D
	var tumble: Node3D
	var face: MeshInstance3D
	var label: Label
	var body_mat: StandardMaterial3D
	var kind := 0
	# alive, beat, held, popped
	var state := "alive"
	var t := 0.0
	var idle_t := 0.0
	var gone_left := 0.0
	var shake := Vector3.ZERO
	var shake_target := Vector3.ZERO
	var shake_step := 0.0
	var scale := 1.0
	var scale_vel := 0.0
	var face_scale := 1.0
	var face_lift := 0.0
	var dissolve := 0.0
	var gaze := Vector2.ZERO


var selected := 0
var paused := false

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _next_blink := 1.2
var _blink_left := 0.0
var _camera: Camera3D
var _chars: Array[Character] = []
var _hud: Label


func _ready() -> void:
	_rng.seed = 142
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
	_camera.rotation = Vector3(deg_to_rad(15.0 - 90.0), 0.0, 0.0)
	_camera.global_position = Vector3(0, 0, 1.2) - (-_camera.global_basis.z) * 18.0

	var layer := CanvasLayer.new()
	add_child(layer)

	var presets: Array[LaneSettings] = [
		LaneSettings.new("rumble then burst", 3, 3, 2, 1, 3, 1, 2, 2),
		LaneSettings.new("snappy pop", 1, 2, 1, 2, 2, 1, 3, 1),
		LaneSettings.new("snappy pop", 1, 2, 1, 2, 2, 1, 3, 1),
		LaneSettings.new("snappy pop", 1, 2, 1, 2, 2, 1, 3, 1),
	]
	var lane_kinds: Array[int] = [0, 0, 1, 2]
	for i in LANE_X.size():
		var c := Character.new()
		c.lane = i
		c.settings = presets[i]
		c.kind = lane_kinds[i]
		c.root = Node3D.new()
		c.root.position = Vector3(LANE_X[i], 0, 0)
		add_child(c.root)
		c.visual = Node3D.new()
		c.root.add_child(c.visual)
		c.tumble = Node3D.new()
		c.visual.add_child(c.tumble)
		c.body_mat = StandardMaterial3D.new()
		c.body_mat.roughness = 0.9
		var body := MeshInstance3D.new()
		body.mesh = SphereMesh.new()
		body.material_override = c.body_mat
		c.tumble.add_child(body)
		var crater_mat := StandardMaterial3D.new()
		crater_mat.albedo_color = Color(0, 0, 0, 0.35)
		crater_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for k in 7:
			var crater := MeshInstance3D.new()
			var cm := SphereMesh.new()
			cm.radius = 0.22
			cm.height = 0.44
			crater.mesh = cm
			crater.material_override = crater_mat
			var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
			crater.position = dir * 0.4
			body.add_child(crater)

		c.face = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		c.face.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = FACE_SHADER
		mat.set_shader_parameter("atlas", PARTS_ATLAS)
		c.face.material_override = mat
		c.face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.face.top_level = true
		c.root.add_child(c.face)

		c.label = Label.new()
		c.label.add_theme_font_size_override("font_size", 14)
		c.label.add_theme_constant_override("outline_size", 4)
		c.label.add_theme_color_override("font_outline_color", Color.BLACK)
		c.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.label.size = Vector2(240, 160)
		layer.add_child(c.label)
		_chars.append(c)
	_apply_kind()

	_hud = Label.new()
	_hud.position = Vector2(16, 10)
	_hud.add_theme_font_size_override("font_size", 15)
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	_hud.visible = not OS.get_cmdline_user_args().has("--no-hud")  # for recordings


func _radius(c: Character) -> float:
	var r: float = KINDS[c.kind].radius
	return r


func _color(c: Character) -> Color:
	var col: Color = KINDS[c.kind].color
	return col


func _apply_kind() -> void:
	for c in _chars:
		c.body_mat.albedo_color = _color(c)
		c.visual.scale = Vector3.ONE * _radius(c)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var s := _chars[selected].settings
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			selected = key.keycode - KEY_1
		KEY_SPACE:
			for c in _chars:
				_start_break(c, false)
		KEY_J:
			var any_held := _chars.any(func(c: Character) -> bool: return c.state == "held")
			for c in _chars:
				if any_held:
					if c.state == "held":
						_pop(c)
				else:
					_start_break(c, true)
		KEY_P:
			paused = not paused
		KEY_K:
			_chars[selected].kind = (_chars[selected].kind + 1) % KINDS.size()
			_apply_kind()
		KEY_X:
			for c in _chars:
				if c != _chars[selected]:
					c.settings.copy_from(s)
		KEY_Q:
			s.beat = (s.beat + 1) % BEATS.size()
		KEY_W:
			s.shake = (s.shake + 1) % SHAKES.size()
		KEY_A:
			s.ramp = not s.ramp
		KEY_I:
			s.swell = (s.swell + 1) % SWELLS.size()
		KEY_E:
			s.dissolve = (s.dissolve + 1) % DISSOLVES.size()
		KEY_D:
			s.dissolve_time = (s.dissolve_time + 1) % DISSOLVE_TIMES.size()
		KEY_R:
			s.count = (s.count + 1) % COUNTS.size()
		KEY_T:
			s.chunk = (s.chunk + 1) % CHUNK_SIZES.size()
		KEY_Y:
			s.speed = (s.speed + 1) % SPEEDS.size()
		KEY_U:
			s.lifetime = (s.lifetime + 1) % LIFETIMES.size()
		KEY_F:
			s.flash = not s.flash
		KEY_G:
			s.dust = not s.dust


func _start_break(c: Character, held: bool) -> void:
	if c.state != "alive":
		return
	c.state = "held" if held else "beat"
	c.t = 0.0


func _pop(c: Character) -> void:
	var s := c.settings
	var r := _radius(c)
	var center := c.visual.global_position
	c.state = "popped"
	c.t = 0.0
	c.tumble.visible = false
	c.shake = Vector3.ZERO
	c.gone_left = LIFETIMES[s.lifetime] + RESPAWN_AFTER_S
	_spawn_chunks(center, s, r, _color(c))
	if s.dust:
		_spawn_dust(center, s, r, _color(c))
	if s.flash:
		_spawn_flash(center, r * c.scale)


func _spawn_chunks(center: Vector3, s: LaneSettings, r: float, color: Color) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = COUNTS[s.count]
	p.lifetime = LIFETIMES[s.lifetime]
	p.local_coords = false
	# Local XY is the Play Plane, so flatness keeps chunks scattering across it.
	p.rotation = Vector3(-PI / 2.0, 0, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * 0.6
	pm.direction = Vector3(1, 0, 0)
	pm.spread = 180.0
	pm.flatness = 0.6
	pm.gravity = Vector3.ZERO
	var v := SPEEDS[s.speed] * sqrt(r)
	pm.initial_velocity_min = v * 0.5
	pm.initial_velocity_max = v
	pm.damping_min = v * 0.6
	pm.damping_max = v * 1.0
	pm.particle_flag_rotate_y = true
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -360.0
	pm.angular_velocity_max = 360.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.scale_curve = _fade_curve(0.6)
	p.process_material = pm
	var rock := SphereMesh.new()
	var size := CHUNK_SIZES[s.chunk] * r
	rock.radius = size
	rock.height = size * 1.6
	rock.radial_segments = 5
	rock.rings = 2
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = color
	rock_mat.roughness = 0.9
	rock.material = rock_mat
	p.draw_pass_1 = rock
	_add_burst(p, center)


func _spawn_dust(center: Vector3, s: LaneSettings, r: float, color: Color) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 10
	p.lifetime = LIFETIMES[s.lifetime] * 0.8
	p.local_coords = false
	p.rotation = Vector3(-PI / 2.0, 0, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = r * 0.5
	pm.direction = Vector3(1, 0, 0)
	pm.spread = 180.0
	pm.flatness = 0.5
	pm.gravity = Vector3.ZERO
	var v := SPEEDS[s.speed] * sqrt(r) * 0.3
	pm.initial_velocity_min = v * 0.4
	pm.initial_velocity_max = v
	pm.damping_min = v
	pm.damping_max = v
	pm.scale_min = 0.8
	pm.scale_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.0))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	pm.scale_curve = grow_tex
	var ramp := Gradient.new()
	var dust_col := color.lerp(Color(0.85, 0.82, 0.78), 0.55)
	ramp.set_color(0, Color(dust_col, 0.7))
	ramp.set_color(1, Color(dust_col, 0.0))
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp
	pm.color_ramp = ramp_tex
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * r * 0.9
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _soft_dot()
	quad.material = mat
	p.draw_pass_1 = quad
	_add_burst(p, center)


func _spawn_flash(center: Vector3, r: float) -> void:
	var flash := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 2.0
	flash.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.95, 0.85, 0.9)
	flash.material_override = mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flash)
	flash.global_position = center
	var tw := create_tween().set_parallel()
	tw.tween_property(flash, "scale", Vector3.ONE * 1.6, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.chain().tween_callback(flash.queue_free)


func _add_burst(p: GPUParticles3D, center: Vector3) -> void:
	add_child(p)
	p.global_position = center
	p.emitting = true
	p.finished.connect(p.queue_free)


func _fade_curve(hold: float) -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(hold, 1))
	curve.add_point(Vector2(1, 0))
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex


func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _process(delta: float) -> void:
	_time += delta
	_update_blink(delta)
	var all_idle := true
	for c in _chars:
		_step(c, delta)
		if c.state != "alive" or c.idle_t < AUTO_BREAK_IDLE_S:
			all_idle = false
	if all_idle and not paused:
		for c in _chars:
			_start_break(c, false)
	_update_hud()


func _step(c: Character, delta: float) -> void:
	var s := c.settings
	var r := _radius(c)
	c.t += delta
	var beat_s := BEATS[s.beat]
	var swell_target := 1.0
	var amp := 0.0

	match c.state:
		"alive":
			c.idle_t += delta
		"beat", "held":
			c.idle_t = 0.0
			var k := clampf(c.t / beat_s, 0.0, 1.0)
			if c.state == "held":
				# A long hold pulses so it doesn't flatten into noise.
				k = 1.0
				amp = SHAKES[s.shake] * (0.8 + 0.2 * sin(c.t * 7.0))
			else:
				amp = SHAKES[s.shake] * (lerpf(0.35, 1.0, k) if s.ramp else 1.0)
			swell_target = 1.0 + SWELLS[s.swell] * k
			if c.state == "beat" and c.t >= beat_s:
				_pop(c)
		"popped":
			c.idle_t = 0.0
			c.gone_left -= delta
			if c.gone_left <= 0.0:
				c.state = "alive"
				c.tumble.visible = true
				c.scale = 0.0
				c.scale_vel = 0.0
				c.dissolve = 0.0
				c.face_scale = 1.0
				c.face_lift = 0.0

	# Shake: a new random offset 30 times a second, chased hard, so it reads as trembling.
	c.shake_step -= delta
	if c.shake_step <= 0.0:
		c.shake_step = 1.0 / 30.0
		c.shake_target = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)) * amp * r
	c.shake = c.shake.lerp(c.shake_target, 1.0 - exp(-delta * 60.0))
	if amp == 0.0:
		c.shake = Vector3.ZERO

	if c.state != "popped":
		c.scale_vel += (-200.0 * (c.scale - swell_target) - 14.0 * c.scale_vel) * delta
		c.scale += c.scale_vel * delta
	c.visual.position = c.shake
	c.visual.scale = Vector3.ONE * r * maxf(c.scale, 0.001)
	c.tumble.rotate(Vector3(0.3, 0.2, 1.0).normalized(), delta * 0.5)
	_step_face(c, delta)


func _step_face(c: Character, delta: float) -> void:
	var s := c.settings
	var r := _radius(c)
	var cam := _camera.global_basis
	var center := c.visual.global_position
	var to_cam := (_camera.global_position - center).normalized()
	var body_r := r * maxf(c.scale, 0.0)
	var parts := EXPR_NEUTRAL
	var gaze_want := Vector2(sin(_time * 0.7), cos(_time * 0.5) * 0.4) * 0.6
	if c.state == "beat" or c.state == "held":
		parts = EXPR_DOOMED
		gaze_want = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.35  # darting, panicked
	elif c.state == "popped":
		parts = EXPR_DOOMED
		var k := clampf(c.t / DISSOLVE_TIMES[s.dissolve_time], 0.0, 1.0)
		c.dissolve = k
		match DISSOLVES[s.dissolve]:
			"pop":
				c.face_scale = 1.0 + 0.6 * (1.0 - pow(1.0 - k, 3.0))
			"float away":
				c.face_lift = r * 1.2 * (1.0 - pow(1.0 - k, 2.0))
	elif _blink_left > 0.0:
		parts.x = EYE_CLOSED
	c.gaze = c.gaze.lerp(gaze_want, 1.0 - exp(-delta * 20.0))

	var popped_r := r if c.state == "popped" else body_r
	var hover := sin(_time * TAU * 0.6 + c.lane * 1.7) * 0.06 * r
	var pos := center + to_cam * (popped_r + FACE_GAP * r + 0.05 * r) + cam.y * (hover + c.face_lift)
	if c.state == "popped":
		pos -= c.shake  # the face stays where the body was
	var face_r := r * (c.scale if c.state == "alive" else 1.0)
	c.face.global_transform = Transform3D(cam.scaled(Vector3.ONE * FACE_SIZE * face_r * c.face_scale), pos)
	c.face.visible = not (c.state == "popped" and c.dissolve >= 1.0)
	c.face.set_instance_shader_parameter("frames", parts)
	c.face.set_instance_shader_parameter("gaze", c.gaze)
	c.face.set_instance_shader_parameter("dissolve", c.dissolve if c.state == "popped" else 0.0)
	var mode := float(s.dissolve) if c.state == "popped" else 0.0
	c.face.set_instance_shader_parameter("dissolve_mode", mode)

	var kind_name: String = KINDS[c.kind].name
	c.label.text = "%s%s: %s\nbeat %.2fs  swell %d%%\nshake %.2f R%s\nface: %s %.2fs\n%d chunks %.2f R\n%.0f m/s  %.1fs%s%s" % [
		"> " if c.lane == selected else "", kind_name, s.name,
		BEATS[s.beat], roundi(SWELLS[s.swell] * 100.0), SHAKES[s.shake], " ramp" if s.ramp else "",
		DISSOLVES[s.dissolve], DISSOLVE_TIMES[s.dissolve_time],
		COUNTS[s.count], CHUNK_SIZES[s.chunk], SPEEDS[s.speed], LIFETIMES[s.lifetime],
		"  flash" if s.flash else "", "  dust" if s.dust else ""]
	var p := _camera.unproject_position(Vector3(LANE_X[c.lane], 0.0, 3.0))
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
		"PROTOTYPE  How should a Character's break-apart look and feel?  (Rubbley#142)",
		"Round 2: Rubbley rumbles then bursts; enemies and planets snappy-pop",
		"Auto-loop %s (P)   Space break all   J hold all / release   K lane's body kind" % [
			"paused" if paused else "on"],
		"Keys for the selected lane (1-4, X copies it to all): Q beat  W shake  A ramp  I swell",
		"      E face dissolve  D dissolve time  R chunks  T chunk size  Y speed  U lifetime  F flash  G dust",
	])
