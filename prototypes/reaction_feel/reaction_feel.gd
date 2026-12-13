## PROTOTYPE (throwaway, never merged): answers "How should each Reaction's body
## animation and face timing feel?" (Rubbley#220, map Rubbley#57).
##
## One page per Reaction. Three lanes play the page's Reaction on the same kind of
## body, at subtle, medium and bold settings, so they compare side by side. Every
## value cycles live for the selected lane; pick a lane per page, or mix values.
## The motion follows Rubbley#59: a damped spring squashes the Visual pivot along
## an axis (volume kept), a second spring swells it, tweens and sines do the rest.
## Idle's bob and breathe always run underneath (ADR 0022: body animations add up).
## The small white ball is the Reaction's cause; the eyes look at it.
##
## Run: godot --path . res://prototypes/reaction_feel/reaction_feel.tscn
##      add `-- --page 5` to open on a page, `-- --no-hud` for recordings
##
## Keys: Left/Right page   Space play   P pause auto-loop   K body kind
##       1-3 pick a lane   X copy the lane's page values to all lanes
##       Q W E R T Y U I cycle the page's values (Shift goes back)
@warning_ignore_start("untyped_declaration", "unsafe_method_access", "unsafe_call_argument", "unsafe_property_access", "inferred_declaration", "unsafe_cast", "return_value_discarded", "shadowed_variable_base_class", "shadowed_global_identifier")
extends Node3D

const PARTS_ATLAS := preload("res://prototypes/reaction_feel/parts_atlas.png")
const FACE_SHADER := preload("res://prototypes/reaction_feel/face.gdshader")

const LANE_X: Array[float] = [-6.6, 0.0, 6.6]
const LANE_NAMES := ["subtle", "medium", "bold"]
const LANE_PICK: Array[float] = [0.25, 0.5, 0.75]  # where each lane starts in a value list
const FACE_GAP := 0.25  # Rubbley#62
const AUTO_PLAY_IDLE_S := 1.2
const PARAM_KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I]
const PARAM_KEY_NAMES := "QWERTYUI"

const KINDS := [
	{name = "Rubbley", radius = 1.0, color = Color(0.45, 0.36, 0.29)},
	{name = "enemy", radius = 1.25, color = Color(0.5, 0.32, 0.6)},
	{name = "planet", radius = 2.0, color = Color(0.25, 0.4, 0.65)},
]

# Parts atlas indices (from the expression_layering prototype).
const EYE := {open = 0, wide = 1, half = 2, squint = 3, closed = 4, happy = 5, dizzy = 6, sad = 7}
const PUPIL := {none = -1, normal = 8, small = 9}
const BROW := {neutral = 10, raised = 11, angry = 12, worried = 13, furrow = 14}
const MOUTH := {smile = 15, grin = 16, o = 17, frown = 18, gritted = 19, wavy = 20, flat = 21}
const BLINKABLE := [0, 1, 2, 7]
const EXPRESSIONS := {
	Neutral = ["open", "normal", "neutral", "smile"],
	Hurt = ["squint", "none", "worried", "gritted"],
	Stunned = ["dizzy", "none", "neutral", "wavy"],
	Strain = ["squint", "none", "furrow", "gritted"],
	Surprised = ["wide", "small", "raised", "o"],
	Effort = ["half", "normal", "angry", "o"],
	Spin = ["half", "normal", "angry", "grin"],
	Excited = ["wide", "normal", "raised", "grin"],
	Happy = ["happy", "none", "raised", "smile"],
}

# Each page: who can play it, its Expression, and its values. A value is
# [name, list (ascending), unit]. Lanes start at 25%, 50% and 75% along each list.
const PAGES := [
	{name = "Idle", kinds = [0, 1, 2], expr = "Neutral", note = "idle life: bob and breathe (runs under every page)", params = [
		["bob", [0.0, 0.015, 0.03, 0.05, 0.08], "R"],
		["bob rate", [0.2, 0.35, 0.5, 0.8], "Hz"],
		["breathe", [0.0, 0.008, 0.015, 0.025, 0.04], "of size"],
		["breathe rate", [0.15, 0.25, 0.4, 0.6], "Hz"],
	]},
	{name = "Hit", kinds = [0, 1, 2], expr = "Hurt", note = "squash along the impact, then wobble. Its spring drives every squash and swell", params = [
		["spring stiffness", [80.0, 140.0, 220.0, 320.0, 450.0], ""],
		["spring damping", [6.0, 9.0, 12.0, 16.0, 22.0], ""],
		["hit strength", [1.5, 3.0, 5.0, 8.0, 12.0], "/s"],
		["largest squash", [0.12, 0.2, 0.3, 0.4, 0.5], ""],
		["wobble", [0.0, 0.03, 0.06, 0.1, 0.15], ""],
		["wobble rate", [3.0, 5.0, 7.0, 10.0], "Hz"],
		["wobble decay", [3.0, 5.0, 8.0, 12.0], "/s"],
		["length", [0.3, 0.5, 0.8, 1.2], "s"],
	]},
	{name = "Stunned", kinds = [0, 1], expr = "Stunned", note = "slow wobbly sway for the stun's length; eyes unfocused", params = [
		["sway", [3.0, 6.0, 10.0, 15.0, 22.0], "deg"],
		["sway rate", [0.4, 0.7, 1.0, 1.5], "Hz"],
		["drift", [0.0, 0.03, 0.06, 0.1], "R"],
		["length", [1.0, 1.5, 2.0, 3.0], "s"],
	]},
	{name = "Pulled", kinds = [1], expr = "Strain", note = "Rubbley's Attract drags it: stretches toward the puller (held)", params = [
		["stretch", [0.05, 0.1, 0.15, 0.22, 0.3], ""],
		["ease in", [0.05, 0.1, 0.2, 0.35], "s"],
		["tremble", [0.0, 0.01, 0.02, 0.04], "R"],
		["hold", [1.0, 1.5, 2.5], "s"],
	]},
	{name = "Pulling", kinds = [2], expr = "Strain", note = "Rubbley holds Attract on the planet: stretches toward him (held)", params = [
		["stretch", [0.03, 0.06, 0.1, 0.15, 0.22], ""],
		["ease in", [0.05, 0.1, 0.2, 0.35], "s"],
		["tremble", [0.0, 0.005, 0.01, 0.02], "R"],
		["hold", [1.0, 1.5, 2.5], "s"],
	]},
	{name = "Pushed", kinds = [1, 2], expr = "Surprised", note = "a Repel Pulse, Ripple or targeted Repel: squashes away from the source", params = [
		["push strength", [1.5, 3.0, 5.0, 8.0], "/s"],
		["held squash", [0.0, 0.05, 0.1, 0.15], ""],
		["length", [0.3, 0.5, 0.8, 1.2], "s"],
	]},
	{name = "Captured", kinds = [0, 1], expr = "Surprised", note = "falls into an Orbit: stretches along its path, Surprised settles to Neutral", params = [
		["stretch", [0.05, 0.1, 0.15, 0.25], ""],
		["ease in", [0.05, 0.1, 0.2], "s"],
		["settle to Neutral", [0.3, 0.6, 1.0, 1.5], "s"],
		["length", [0.6, 1.0, 1.5], "s"],
	]},
	{name = "Released", kinds = [0, 1], expr = "Excited", note = "slingshots out of an Orbit: stretches along its velocity, then relaxes", params = [
		["stretch", [0.1, 0.18, 0.25, 0.35], ""],
		["relax over", [0.2, 0.4, 0.7, 1.0], "s"],
		["length", [0.5, 0.8, 1.2], "s"],
	]},
	{name = "Orbited", kinds = [2], expr = "Happy", note = "something is captured into its Orbit: small swell", params = [
		["swell", [0.02, 0.04, 0.07, 0.1], ""],
		["length", [0.8, 1.2, 2.0], "s"],
	]},
	{name = "Attracting", kinds = [0], expr = "Strain", note = "Rubbley holds Attract: slight swell and tremble (held)", params = [
		["swell", [0.02, 0.04, 0.07, 0.1], ""],
		["tremble", [0.005, 0.01, 0.02, 0.035], "R"],
		["tremble rate", [15.0, 30.0, 45.0], "Hz"],
		["hold", [1.0, 1.5, 2.5], "s"],
	]},
	{name = "Cast", kinds = [0], expr = "Effort", note = "a one-shot move: quick outward pop", params = [
		["pop", [0.06, 0.1, 0.15, 0.22], ""],
		["pop rise", [0.04, 0.07, 0.1, 0.15], "s"],
		["length", [0.25, 0.4, 0.6], "s"],
	]},
	{name = "Spin", kinds = [0], expr = "Spin", note = "windup 2 brake, 3 twist, 1 hold frames (fixed), then the release", params = [
		["twist", [15.0, 25.0, 40.0, 60.0], "deg"],
		["turns", [1.0, 2.0, 3.0, 4.0], ""],
		["spin time", [0.3, 0.45, 0.6, 0.8], "s"],
		["ease back", [0.15, 0.3, 0.5], "s"],
	]},
	{name = "Grow", kinds = [0], expr = "Excited", note = "absorbs Debris: swell", params = [
		["swell", [0.05, 0.1, 0.15, 0.22], ""],
		["rise", [0.05, 0.1, 0.2], "s"],
		["length", [0.4, 0.6, 1.0], "s"],
	]},
	{name = "Face", kinds = [0, 1, 2], expr = "Neutral", note = "face size per body kind (K), blinking and Idle's look-around", params = [
		["face size", [0.8, 0.95, 1.15, 1.35, 1.6], "R"],
		["blink every", [1.5, 2.5, 3.5, 5.0], "s (avg)"],
		["blink length", [0.08, 0.12, 0.18], "s"],
		["look-around speed", [0.2, 0.4, 0.7, 1.0], "rad/s"],
		["look-around reach", [0.3, 0.5, 0.8], ""],
	]},
]


class Character:
	extends RefCounted
	var lane := 0
	var values := {}  # page name -> Array[int] (index into each value list)
	var root: Node3D
	var visual: Node3D
	var tumble: Node3D
	var face: MeshInstance3D
	var cause: MeshInstance3D
	var label: Label
	var body_mat: StandardMaterial3D
	var playing := false
	var t := 0.0
	var idle_t := 0.0
	var cause_dir := Vector3.RIGHT  # on the Play Plane, from the body
	var axis := Vector3.RIGHT
	var s := 0.0  # squash spring: >0 stretch along axis, <0 squash
	var s_vel := 0.0
	var s_target := 0.0
	var u := 1.0  # swell spring
	var u_vel := 0.0
	var u_target := 1.0
	var wobble_t := -1.0
	var sway := 0.0
	var offset := Vector3.ZERO
	var tremble := Vector3.ZERO
	var tremble_target := Vector3.ZERO
	var tremble_step := 0.0
	var spin_axis := Vector3.UP
	var spin_angle := 0.0
	var expr := "Neutral"
	var gaze := Vector2.ZERO
	var look_phase := 0.0
	var blink_left := 0.0
	var next_blink := 1.0


var page := 1
var kind := 0
var selected := 1
var paused := false

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _camera: Camera3D
var _chars: Array[Character] = []
var _hud: Label


func _ready() -> void:
	_rng.seed = 220
	var args := OS.get_cmdline_user_args()
	var at := args.find("--page")
	if at >= 0 and at + 1 < args.size():
		page = clampi(int(args[at + 1]) - 1, 0, PAGES.size() - 1)
	_build_world()
	_enter_page()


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
	_camera.global_position = Vector3(0, 0, 1.0) - (-_camera.global_basis.z) * 14.0

	var layer := CanvasLayer.new()
	add_child(layer)

	var cause_mat := StandardMaterial3D.new()
	cause_mat.albedo_color = Color(0.95, 0.95, 0.9)
	cause_mat.emission_enabled = true
	cause_mat.emission = Color(0.5, 0.5, 0.45)

	for i in LANE_X.size():
		var c := Character.new()
		c.lane = i
		for p in PAGES:
			var idx: Array[int] = []
			for v in p.params:
				var n: int = v[1].size()
				idx.append(clampi(roundi((n - 1) * LANE_PICK[i]), 0, n - 1))
			c.values[p.name] = idx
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

		c.cause = MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.44
		c.cause.mesh = ball
		c.cause.material_override = cause_mat
		c.cause.top_level = true
		c.root.add_child(c.cause)

		c.label = Label.new()
		c.label.add_theme_font_size_override("font_size", 14)
		c.label.add_theme_constant_override("outline_size", 4)
		c.label.add_theme_color_override("font_outline_color", Color.BLACK)
		c.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.label.size = Vector2(300, 200)
		layer.add_child(c.label)
		c.look_phase = i * 2.1
		c.next_blink = 0.6 + i * 0.7
		_chars.append(c)

	_hud = Label.new()
	_hud.position = Vector2(16, 10)
	_hud.add_theme_font_size_override("font_size", 15)
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	_hud.visible = not OS.get_cmdline_user_args().has("--no-hud")  # for recordings


func _page() -> Dictionary:
	return PAGES[page]


func _v(c: Character, page_name: String, param: String) -> float:
	for p in PAGES:
		if p.name == page_name:
			for i in p.params.size():
				if p.params[i][0] == param:
					var list: Array = p.params[i][1]
					return float(list[c.values[page_name][i]])
	push_error("no value %s/%s" % [page_name, param])
	return 0.0


func _radius() -> float:
	return float(KINDS[kind].radius)


func _enter_page() -> void:
	var kinds: Array = _page().kinds
	if not kinds.has(kind):
		kind = kinds[0]
	for c in _chars:
		c.body_mat.albedo_color = KINDS[kind].color
		_stop(c)
		c.idle_t = AUTO_PLAY_IDLE_S * 0.5


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var c := _chars[selected]
	match key.keycode:
		KEY_LEFT:
			page = (page - 1 + PAGES.size()) % PAGES.size()
			_enter_page()
		KEY_RIGHT:
			page = (page + 1) % PAGES.size()
			_enter_page()
		KEY_1, KEY_2, KEY_3:
			selected = key.keycode - KEY_1
		KEY_SPACE:
			for ch in _chars:
				_play(ch)
		KEY_P:
			paused = not paused
		KEY_K:
			var kinds: Array = _page().kinds
			kind = kinds[(kinds.find(kind) + 1) % kinds.size()]
			_enter_page()
		KEY_X:
			for ch in _chars:
				if ch != c:
					ch.values[_page().name] = c.values[_page().name].duplicate()
		_:
			var slot := PARAM_KEYS.find(key.keycode)
			var params: Array = _page().params
			if slot >= 0 and slot < params.size():
				var n: int = params[slot][1].size()
				var step := -1 if key.shift_pressed else 1
				c.values[_page().name][slot] = (c.values[_page().name][slot] + step + n) % n


func _play(c: Character) -> void:
	var name: String = _page().name
	if name == "Idle" or name == "Face":
		return
	_stop(c)
	c.playing = true
	c.t = 0.0
	var a := _rng.randf_range(0.0, TAU)
	c.cause_dir = Vector3(cos(a), 0.0, sin(a))
	match name:
		"Hit":
			c.t = -0.2  # the rock flies in first
		"Captured", "Released":
			c.axis = Vector3(-c.cause_dir.z, 0.0, c.cause_dir.x)  # along the path, round the centre
		"Spin":
			c.spin_axis = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
		_:
			c.axis = c.cause_dir


func _stop(c: Character) -> void:
	c.playing = false
	c.t = 0.0
	c.s_target = 0.0
	c.u_target = 1.0
	c.wobble_t = -1.0
	c.sway = 0.0
	c.offset = Vector3.ZERO
	c.spin_angle = 0.0
	c.expr = "Neutral"


func _process(delta: float) -> void:
	_time += delta
	var all_idle := true
	for c in _chars:
		_step(c, delta)
		if c.playing or c.idle_t < AUTO_PLAY_IDLE_S:
			all_idle = false
	if all_idle and not paused:
		for c in _chars:
			_play(c)
	_update_hud()


func _length(c: Character) -> float:
	var name: String = _page().name
	for key in ["length", "hold"]:
		for v in _page().params:
			if v[0] == key:
				return _v(c, name, key)
	if name == "Spin":
		return 0.1 + _v(c, "Spin", "spin time") + _v(c, "Spin", "ease back")
	return 1.0


func _step(c: Character, delta: float) -> void:
	var name: String = _page().name
	var r := _radius()
	c.t += delta
	var amp := 0.0
	var amp_rate := 30.0
	c.cause.visible = false
	var cause_pos := c.root.global_position + c.cause_dir * (r + 2.0)

	if c.playing:
		c.idle_t = 0.0
		c.expr = _page().expr
		var t := c.t
		var length_s := _length(c)
		match name:
			"Hit":
				c.cause.visible = true
				if t < 0.0:
					cause_pos = c.root.global_position + c.cause_dir * lerpf(r + 0.25, r + 4.0, -t / 0.2)
					c.expr = "Neutral"
				else:
					if c.wobble_t < 0.0:
						c.axis = c.cause_dir
						c.s_vel -= _v(c, "Hit", "hit strength")
						c.wobble_t = 0.0
					cause_pos = c.root.global_position + c.cause_dir * (r + 0.25 + t * 5.0)
			"Stunned":
				var env := clampf(t / 0.2, 0.0, 1.0) * clampf((length_s - t) / 0.3, 0.0, 1.0)
				var f := _v(c, "Stunned", "sway rate")
				c.sway = deg_to_rad(_v(c, "Stunned", "sway")) * sin(TAU * f * t) * env
				var d := _v(c, "Stunned", "drift") * r * env
				c.offset = Vector3(cos(TAU * f * 0.5 * t), 0.0, sin(TAU * f * 0.5 * t)) * d
			"Pulled", "Pulling":
				c.cause.visible = true
				var k := smoothstep(0.0, maxf(_v(c, name, "ease in"), 0.01), t)
				c.s_target = _v(c, name, "stretch") * k
				amp = _v(c, name, "tremble") * k
			"Pushed":
				c.cause.visible = t < 0.25
				if t <= delta * 1.5:
					c.s_vel -= _v(c, "Pushed", "push strength")
				c.s_target = -_v(c, "Pushed", "held squash")
			"Captured":
				c.cause.visible = true
				var k := smoothstep(0.0, maxf(_v(c, "Captured", "ease in"), 0.01), t)
				c.s_target = _v(c, "Captured", "stretch") * k
				if t > _v(c, "Captured", "settle to Neutral"):
					c.expr = "Neutral"
			"Released":
				var k := clampf(1.0 - t / _v(c, "Released", "relax over"), 0.0, 1.0)
				c.s_target = _v(c, "Released", "stretch") * k
				if t <= delta * 1.5:
					c.s = c.s_target * 0.6
			"Orbited":
				c.cause.visible = true
				var a := atan2(c.cause_dir.z, c.cause_dir.x) + t * 2.5
				cause_pos = c.root.global_position + Vector3(cos(a), 0.0, sin(a)) * (r + 1.6)
				c.u_target = 1.0 + _v(c, "Orbited", "swell")
			"Attracting":
				c.cause.visible = true
				c.u_target = 1.0 + _v(c, "Attracting", "swell")
				amp = _v(c, "Attracting", "tremble") * clampf(t / 0.15, 0.0, 1.0)
				amp_rate = _v(c, "Attracting", "tremble rate")
			"Cast":
				c.cause.visible = t < 0.3
				var rise := _v(c, "Cast", "pop rise")
				c.u_target = 1.0 + _v(c, "Cast", "pop") * (1.0 if t < rise else 0.0)
			"Grow":
				c.cause.visible = t < 0.15
				cause_pos = c.root.global_position + c.cause_dir * lerpf(r + 1.0, r * 0.5, clampf(t / 0.15, 0.0, 1.0))
				var k := smoothstep(0.0, maxf(_v(c, "Grow", "rise"), 0.01), t)
				c.u_target = 1.0 + _v(c, "Grow", "swell") * k
			"Spin":
				_step_spin(c, t)
		if t >= length_s:
			_stop(c)
	else:
		c.idle_t += delta

	# Squash spring (Hit page's values drive every squash and swell).
	var k_s := _v(c, "Hit", "spring stiffness")
	var d_s := _v(c, "Hit", "spring damping")
	var max_s := _v(c, "Hit", "largest squash")
	c.s_vel += (-k_s * (c.s - c.s_target) - d_s * c.s_vel) * delta
	c.s = clampf(c.s + c.s_vel * delta, -max_s, max_s * 1.5)
	c.u_vel += (-k_s * (c.u - c.u_target) - d_s * c.u_vel) * delta
	c.u += c.u_vel * delta

	var wob := 0.0
	if c.wobble_t >= 0.0:
		c.wobble_t += delta
		wob = _v(c, "Hit", "wobble") * exp(-c.wobble_t * _v(c, "Hit", "wobble decay")) \
			* sin(TAU * _v(c, "Hit", "wobble rate") * c.wobble_t)

	# Tremble: a new random offset at the tremble rate, chased hard.
	c.tremble_step -= delta
	if c.tremble_step <= 0.0:
		c.tremble_step = 1.0 / amp_rate
		c.tremble_target = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)) * amp * r
	c.tremble = c.tremble.lerp(c.tremble_target, 1.0 - exp(-delta * 60.0)) if amp > 0.0 else Vector3.ZERO

	# Idle life always runs underneath.
	var bob := _v(c, "Idle", "bob") * r * sin(TAU * _v(c, "Idle", "bob rate") * _time + c.lane)
	var breathe := 1.0 + _v(c, "Idle", "breathe") * sin(TAU * _v(c, "Idle", "breathe rate") * _time + c.lane * 1.3)

	# Visual pivot: sway * volume-kept stretch along the axis * uniform size.
	var st := 1.0 + c.s + wob
	var rot := Basis.looking_at(-c.axis, Vector3.UP)  # local Z = axis
	var stretch := rot * Basis.from_scale(Vector3(1.0 / sqrt(st), 1.0 / sqrt(st), st)) * rot.inverse()
	var sway := Basis(Vector3.UP, c.sway * 0.5) * Basis(-_camera.global_basis.z, c.sway)
	c.visual.basis = sway * stretch * Basis.from_scale(Vector3.ONE * r * c.u * breathe)
	c.visual.position = c.offset + c.tremble + Vector3(0.0, bob, 0.0)
	if not (c.playing and name == "Spin"):
		c.tumble.rotate(Vector3(0.3, 0.2, 1.0).normalized(), delta * 0.4)

	c.cause.global_position = cause_pos
	_step_face(c, delta, cause_pos)


func _step_spin(c: Character, t: float) -> void:
	# Windup at 60 fps: frames 1-2 brake, 3-5 twist against the spin, 6 hold.
	var twist := deg_to_rad(_v(c, "Spin", "twist"))
	var spin_t := _v(c, "Spin", "spin time")
	var turns := _v(c, "Spin", "turns")
	var base := c.tumble.basis.orthonormalized()
	var angle := 0.0
	if t < 2.0 / 60.0:
		angle = 0.0
	elif t < 5.0 / 60.0:
		angle = -twist * (t - 2.0 / 60.0) / (3.0 / 60.0)
		c.s_target = -0.06
	elif t < 6.0 / 60.0:
		angle = -twist
	else:
		c.s_target = 0.0
		var k := clampf((t - 0.1) / spin_t, 0.0, 1.0)
		angle = -twist + (turns * TAU + twist) * (1.0 - pow(1.0 - k, 3.0))
		if k >= 1.0:
			c.expr = "Neutral"
	c.tumble.basis = base.rotated(c.spin_axis, angle - c.spin_angle)
	c.spin_angle = angle


func _parts(expr: String) -> Vector4:
	var e: Array = EXPRESSIONS[expr]
	return Vector4(EYE[e[0]], PUPIL[e[1]], BROW[e[2]], MOUTH[e[3]])


func _step_face(c: Character, delta: float, cause_pos: Vector3) -> void:
	var r := _radius()
	var cam := _camera.global_basis
	var center := c.visual.global_position
	var to_cam := (_camera.global_position - center).normalized()
	var parts := _parts(c.expr)

	# Blinking: random intervals around the average, half to one and a half times it.
	if c.blink_left > 0.0:
		c.blink_left -= delta
	else:
		c.next_blink -= delta
		if c.next_blink <= 0.0:
			c.blink_left = _v(c, "Face", "blink length")
			var avg := _v(c, "Face", "blink every")
			c.next_blink = _rng.randf_range(avg * 0.5, avg * 1.5)
	if c.blink_left > 0.0 and BLINKABLE.has(int(parts.x)):
		parts.x = EYE.closed

	# Gaze: the cause while playing (Stunned rolls unfocused), else Idle's look-around.
	var want := Vector2.ZERO
	if c.playing and c.cause.visible:
		var d := cause_pos - center
		want = Vector2(d.dot(cam.x), d.dot(cam.y)).normalized() * 0.8
	elif c.playing and _page().name == "Stunned":
		want = Vector2(cos(_time * 5.0), sin(_time * 5.0)) * 0.5
	else:
		c.look_phase += delta * _v(c, "Face", "look-around speed")
		var reach := _v(c, "Face", "look-around reach")
		want = Vector2(sin(c.look_phase), cos(c.look_phase * 0.63) * 0.5) * reach
	c.gaze = c.gaze.lerp(want, 1.0 - exp(-delta * 18.0))

	var body_r := r * c.u
	var hover := sin(_time * TAU * 0.6 + c.lane * 1.7) * 0.06 * r
	var pos := center + to_cam * (body_r + FACE_GAP * r + 0.05 * r) + cam.y * hover
	var size := _v(c, "Face", "face size") * r * c.u
	c.face.global_transform = Transform3D(cam.scaled(Vector3.ONE * size), pos)
	c.face.set_instance_shader_parameter("frames", parts)
	c.face.set_instance_shader_parameter("gaze", c.gaze)
	c.face.set_instance_shader_parameter("dissolve", 0.0)
	c.face.set_instance_shader_parameter("dissolve_mode", 0.0)

	var lines: Array[String] = ["%s%s" % ["> " if c.lane == selected else "", LANE_NAMES[c.lane]]]
	var params: Array = _page().params
	for i in params.size():
		var v: Array = params[i]
		var value: float = v[1][c.values[_page().name][i]]
		lines.append("%s %s %s %s" % [PARAM_KEY_NAMES[i], v[0], _fmt(value), v[2]])
	c.label.text = "\n".join(lines)
	var p := _camera.unproject_position(Vector3(LANE_X[c.lane], 0.0, 3.2))
	c.label.position = p - Vector2(c.label.size.x / 2.0, 0)


func _fmt(v: float) -> String:
	if is_equal_approx(v, roundf(v)) and absf(v) >= 1.0:
		return "%d" % roundi(v)
	return ("%.3f" % v).rstrip("0").rstrip(".")


func _update_hud() -> void:
	var p := _page()
	var who: Array[String] = []
	for k in p.kinds:
		who.append(KINDS[k].name)
	_hud.text = "\n".join([
		"PROTOTYPE  How should each Reaction's body animation and face timing feel?  (Rubbley#220)",
		"Page %d/%d  %s  (%s)   body: %s (K)   Expression: %s" % [
			page + 1, PAGES.size(), p.name, ", ".join(who), KINDS[kind].name, p.expr],
		p.note,
		"Left/Right page   Space play   Auto-loop %s (P)   1-3 lane   X copy lane to all   Q-I values (Shift back)" % [
			"paused" if paused else "on"],
	])
