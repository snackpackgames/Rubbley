## PROTOTYPE (throwaway, never merged): answers "Should Expressions be whole
## frames or layered parts?" (Rubbley#61, map Rubbley#57).
##
## Two Floating Faces side by side, driven by the same state:
##   A (left)  = whole frames: every face is one complete atlas cell.
##   B (right) = layered parts: eyes, pupils, brows, mouth composited in one shader.
## Both are one quad, one material and one draw call (per the rendering research).
##
## Run: godot --path . res://prototypes/expression_layering/expression_layering.tscn
## Keys: Left/Right Expression, Space tour on/off, B blinking, T talk over,
##       G gaze (orb / mouse / camera), K "talk combos authored" for A.
extends Node3D

const PARTS_ATLAS := preload("res://prototypes/expression_layering/parts_atlas.png")
const FRAMES_ATLAS := preload("res://prototypes/expression_layering/frames_atlas.png")
const LAYERED_SHADER := preload("res://prototypes/expression_layering/face_layered.gdshader")
const WHOLE_SHADER := preload("res://prototypes/expression_layering/face_whole.gdshader")

# Parts atlas indices (must match make_placeholder_atlases.py).
const EYE := {open = 0, wide = 1, half = 2, squint = 3, closed = 4, happy = 5, dizzy = 6, sad = 7}
const PUPIL := {none = -1, normal = 8, small = 9}
const BROW := {neutral = 10, raised = 11, angry = 12, worried = 13, furrow = 14}
const MOUTH := {
	smile = 15, grin = 16, o = 17, frown = 18, gritted = 19, wavy = 20, flat = 21,
	talk_a = 22, talk_b = 23, talk_c = 24,
}
const TALK_MOUTHS := ["talk_a", "talk_b", "talk_c"]
const BLINKABLE := ["open", "wide", "half", "sad"]
const TALKING := 11

# The 13 Expressions from Rubbley#60, as a table of parts.
const EXPRESSIONS := [
	["Neutral", "open", "normal", "neutral", "smile"],
	["Hurt", "squint", "none", "worried", "gritted"],
	["Stunned", "dizzy", "none", "neutral", "wavy"],
	["Strain", "squint", "none", "furrow", "gritted"],
	["Surprised", "wide", "small", "raised", "o"],
	["Effort", "half", "normal", "angry", "o"],
	["Spin", "half", "normal", "angry", "grin"],
	["Excited", "wide", "normal", "raised", "grin"],
	["Happy", "happy", "none", "raised", "smile"],
	["Sad", "sad", "normal", "worried", "frown"],
	["Scared", "wide", "small", "worried", "wavy"],
	["Talking", "open", "normal", "neutral", "flat"],
	["Doomed", "wide", "small", "worried", "o"],
]

# Scripted tour: [seconds, expression, talk over, combos authored for A, caption]
const TOUR := [
	[2.5, 0, false, false, "Neutral, blinking, eyes on the orb"],
	[2.0, 8, false, false, "Switch: Happy"],
	[2.0, 9, false, false, "Switch: Sad"],
	[2.0, 4, false, false, "Switch: Surprised"],
	[2.0, 10, false, false, "Switch: Scared"],
	[1.5, 2, false, false, "Switch: Stunned"],
	[2.0, 7, false, false, "Switch: Excited"],
	[2.5, 0, true, false, "Talking over Neutral"],
	[2.5, 8, true, false, "Talking over Happy: A has no Happy+talk frames"],
	[2.5, 9, true, false, "Talking over Sad: A falls back to Talking"],
	[2.5, 9, true, true, "...unless A authors Sad+talk frames (+60 cells)"],
	[2.0, 12, false, false, "Doomed"],
]

const BODY_RADIUS := 1.0
const FACE_SIZE := 1.5
const FACE_DRIFT_M := 0.12
const GAZE_RANGE_M := 3.0
const GAZE_NAMES := ["orb", "mouse", "camera"]

var expression := 0
var tour := true
var tour_step := 0
var tour_time := 0.0
var blinking := true
var talk_over := false
var combos_authored := false
var gaze_mode := 0
var caption := ""

var _rng := RandomNumberGenerator.new()
var _next_blink := 1.2
var _blink_left := 0.0
var _talk_left := 0.0
var _talk_mouth := -1  # -1 = rest beat
var _time := 0.0
var _gaze := Vector2.ZERO

var _camera: Camera3D
var _orb: MeshInstance3D
var _bodies: Array[Node3D] = []
var _faces: Array[MeshInstance3D] = []
var _hud: Label
var _face_labels: Array[Label] = []


func _ready() -> void:
	_rng.seed = 57
	_build_world()
	_apply_tour_step()


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.55, 0.65)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	add_child(sun)

	# Camera like ADR 0007: fixed yaw, tilted back 15 degrees from top-down, 40 deg FOV.
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.rotation = Vector3(deg_to_rad(15.0 - 90.0), 0.0, 0.0)
	add_child(_camera)
	_camera.global_position = Vector3(0, 0, -0.9) - (-_camera.global_basis.z) * 9.5

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.58, 0.47, 0.4)
	body_mat.roughness = 0.9
	for i in 2:
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = BODY_RADIUS
		sphere.height = BODY_RADIUS * 2.0
		body.mesh = sphere
		body.material_override = body_mat
		body.position = Vector3(-1.8 if i == 0 else 1.8, 0, 0)
		add_child(body)
		_bodies.append(body)

		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * FACE_SIZE
		face.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = WHOLE_SHADER if i == 0 else LAYERED_SHADER
		mat.set_shader_parameter("atlas", FRAMES_ATLAS if i == 0 else PARTS_ATLAS)
		face.material_override = mat
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(face)
		_faces.append(face)

	_orb = MeshInstance3D.new()
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.18
	orb_mesh.height = 0.36
	_orb.mesh = orb_mesh
	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.albedo_color = Color(1.0, 0.85, 0.3)
	_orb.material_override = orb_mat
	add_child(_orb)

	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = Label.new()
	_hud.position = Vector2(16, 12)
	_hud.add_theme_font_size_override("font_size", 15)
	_hud.add_theme_constant_override("outline_size", 4)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_hud)
	for i in 2:
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(440, 120)
		layer.add_child(l)
		_face_labels.append(l)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_RIGHT:
			tour = false
			expression = (expression + 1) % EXPRESSIONS.size()
		KEY_LEFT:
			tour = false
			expression = (expression - 1 + EXPRESSIONS.size()) % EXPRESSIONS.size()
		KEY_SPACE:
			tour = not tour
			if tour:
				tour_step = 0
				tour_time = 0.0
				_apply_tour_step()
		KEY_B:
			blinking = not blinking
		KEY_T:
			tour = false
			talk_over = not talk_over
		KEY_G:
			gaze_mode = (gaze_mode + 1) % GAZE_NAMES.size()
		KEY_K:
			tour = false
			combos_authored = not combos_authored
	if not tour:
		caption = "Manual"


func _apply_tour_step() -> void:
	var s: Array = TOUR[tour_step]
	expression = s[1]
	talk_over = s[2]
	combos_authored = s[3]
	caption = "Tour %d/%d: %s" % [tour_step + 1, TOUR.size(), s[4]]


func _process(delta: float) -> void:
	_time += delta
	if tour:
		tour_time += delta
		if tour_time >= TOUR[tour_step][0]:
			tour_time = 0.0
			tour_step = (tour_step + 1) % TOUR.size()
			_apply_tour_step()

	_update_blink(delta)
	_update_talk(delta)
	_update_gaze(delta)

	var row: Array = EXPRESSIONS[expression]
	var blink_closed := blinking and _blink_left > 0.0
	var mouth_talking := (talk_over or expression == TALKING) and _talk_mouth >= 0

	for i in 2:
		var body := _bodies[i]
		var breathe := 1.0 + 0.015 * sin(_time * 2.2 + i)
		body.scale = Vector3.ONE * breathe
		var to_cam := (_camera.global_position - body.global_position).normalized()
		var drift := (_camera.global_basis.x * _gaze.x + _camera.global_basis.y * _gaze.y) * FACE_DRIFT_M
		_faces[i].global_basis = _camera.global_basis
		_faces[i].global_position = body.global_position + to_cam * (BODY_RADIUS * breathe * 1.05) + drift

	# --- A: whole frames -------------------------------------------------
	var a_expr := expression
	var a_note := ""
	var talk_i := 0
	if mouth_talking:
		talk_i = _talk_mouth + 1
	if talk_i > 0 and expression != TALKING and not combos_authored:
		a_expr = TALKING
		a_note = "\nno %s+talk frames: fell back to Talking" % row[0]
	var a_eye: String = EXPRESSIONS[a_expr][1]
	var a_blink := 1 if blink_closed and a_eye in BLINKABLE else 0
	var frame := a_expr * 8 + a_blink * 4 + talk_i
	_faces[0].set_instance_shader_parameter("frame", float(frame))

	# --- B: layered parts --------------------------------------------------
	var eye: String = row[1]
	if blink_closed and eye in BLINKABLE:
		eye = "closed"
	var mouth: String = row[4]
	if mouth_talking:
		mouth = TALK_MOUTHS[_talk_mouth]
	var pupil: String = row[2]
	var gaze := _gaze if gaze_mode != 2 and row[0] != "Stunned" else Vector2.ZERO
	var eye_i: int = EYE[eye]
	var pupil_i: int = PUPIL[pupil]
	var brow_i: int = BROW[row[3]]
	var mouth_i: int = MOUTH[mouth]
	_faces[1].set_instance_shader_parameter("frames", Vector4(eye_i, pupil_i, brow_i, mouth_i))
	_faces[1].set_instance_shader_parameter("gaze", gaze)

	_update_hud(frame, a_note, eye, pupil, str(row[3]), mouth)


func _update_blink(delta: float) -> void:
	if _blink_left > 0.0:
		_blink_left -= delta
		return
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink_left = 0.12
		_next_blink = _rng.randf_range(1.5, 3.5)


func _update_talk(delta: float) -> void:
	_talk_left -= delta
	if _talk_left <= 0.0:
		_talk_left = _rng.randf_range(0.07, 0.14)
		_talk_mouth = -1 if _rng.randf() < 0.2 else _rng.randi_range(0, 2)


func _update_gaze(delta: float) -> void:
	var target := Vector3(cos(_time * 0.9) * 3.8, 0, sin(_time * 0.9) * 2.2)
	if gaze_mode == 1:
		var mouse := get_viewport().get_mouse_position()
		var origin := _camera.project_ray_origin(mouse)
		var dir := _camera.project_ray_normal(mouse)
		if dir.y < -0.001:
			target = origin + dir * (-origin.y / dir.y)
	_orb.visible = gaze_mode != 2
	_orb.global_position = target
	var want := Vector2.ZERO
	if gaze_mode != 2:
		# Both faces share one gaze here; a real Character aims from its own centre.
		var d := target
		want = Vector2(d.dot(_camera.global_basis.x), d.dot(_camera.global_basis.y)) / GAZE_RANGE_M
		want = want.limit_length(1.0)
	_gaze = _gaze.lerp(want, 1.0 - exp(-delta * 10.0))


func _authored_counts() -> Vector2i:
	var base := 0
	var combos := 0
	for e in EXPRESSIONS.size():
		var blinks := 2 if EXPRESSIONS[e][1] in BLINKABLE else 1
		base += blinks
		if e == TALKING:
			base += 3 * blinks
		else:
			combos += 3 * blinks
	return Vector2i(base, base + combos)


func _update_hud(frame: int, a_note: String, eye: String, pupil: String, brow: String, mouth: String) -> void:
	var counts := _authored_counts()
	_hud.text = "\n".join([
		"PROTOTYPE  Should Expressions be whole frames or layered parts?  (Rubbley#61)",
		caption,
		"Expression: %s   talk over: %s   blinking: %s   gaze: %s   A talk combos authored: %s" % [
			EXPRESSIONS[expression][0], talk_over, blinking, GAZE_NAMES[gaze_mode], combos_authored],
		"Art to author  A: %d faces (%d if talking runs over every Expression; x9 more for pupil gaze)" % [counts.x, counts.y],
		"               B: 25 parts (8 eyes, 2 pupils, 5 brows, 10 mouths); a new Expression is a table row",
		"Keys: Left/Right Expression  Space tour  B blink  T talk  G gaze  K A-combos",
	])
	var infos := [
		"A  WHOLE FRAMES\nframe %d%s" % [frame, a_note],
		"B  LAYERED PARTS\neyes %s  pupil %s\nbrows %s  mouth %s" % [eye, pupil, brow, mouth],
	]
	for i in 2:
		var p := _camera.unproject_position(_bodies[i].global_position - Vector3(0, 0, -1.25))
		_face_labels[i].text = infos[i]
		_face_labels[i].position = p - Vector2(_face_labels[i].size.x / 2.0, 0)
