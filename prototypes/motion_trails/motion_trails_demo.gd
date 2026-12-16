extends Node
## PROTOTYPE (ticket 129). The gravity sandbox with [MotionTrails] on every moving body.
## Press 1–5 to switch technique (lines, ribbons, batched ribbons, shader ring,
## particles), T to teleport Rubbley 20 m with a cut, Y to teleport him without one
## (the jump check must catch it), and F to free a random piece of debris.
##
## Run with [code]-- --capture=<dir>[/code] to cycle every technique by itself, save a
## screenshot of each into that directory, print frame stats and quit.

const SANDBOX := preload("res://game/levels/sandbox_level.tscn")
const TECHNIQUE_KEYS := {
	KEY_1: MotionTrails.Technique.LINES,
	KEY_2: MotionTrails.Technique.RIBBONS,
	KEY_3: MotionTrails.Technique.BATCHED,
	KEY_4: MotionTrails.Technique.SHADER_RING,
	KEY_5: MotionTrails.Technique.PARTICLES,
}
const NAMES: Array[String] = ["lines", "ribbons", "batched", "shader_ring", "particles"]
const TELEPORT_M := Vector3(20.0, 0.0, 0.0)

var _level: Node3D
var _rubbley: RigidBody3D
var _trails: MotionTrails
var _status: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 129
	_level = SANDBOX.instantiate() as Node3D
	add_child(_level)
	_rubbley = _level.get_node(^"Rubbley") as RigidBody3D
	_trails = MotionTrails.new()
	_trails.name = "MotionTrails"
	_trails.rubbley = _rubbley
	_level.add_child(_trails)

	var layer := CanvasLayer.new()
	add_child(layer)
	_status = Label.new()
	_status.position = Vector2(16, 16)
	layer.add_child(_status)

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_capture.call_deferred(argument.trim_prefix("--capture="))


func _process(_delta: float) -> void:
	_status.text = "%s\n%s" % [
		_stats_line(),
		"1-5 technique   T teleport (cut)   Y teleport (no cut)   F free a debris",
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if TECHNIQUE_KEYS.has(key.physical_keycode):
		_trails.technique = TECHNIQUE_KEYS[key.physical_keycode]
	elif key.physical_keycode == KEY_T:
		_teleport(true)
	elif key.physical_keycode == KEY_Y:
		_teleport(false)
	elif key.physical_keycode == KEY_F:
		_free_debris()


func _stats_line() -> String:
	return "%s: %d trails, %d CPU vertices, %.0f us CPU/call, %d draw calls, %.0f fps" % [
		NAMES[_trails.technique],
		_trails.trail_count(),
		_trails.vertex_count(),
		_trails.cpu_us_average(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		Engine.get_frames_per_second(),
	]


func _teleport(with_cut: bool) -> void:
	if with_cut:
		_trails.cut(_rubbley)
	_rubbley.global_position += TELEPORT_M
	_rubbley.reset_physics_interpolation()


func _free_debris() -> void:
	var debris: Array[RigidBody3D] = []
	for node in get_tree().get_nodes_in_group(GravityBody.GROUP):
		var component := node as GravityBody
		if component.role == GravityBody.Role.PASSIVE:
			debris.append(component.body)
	if not debris.is_empty():
		debris[_rng.randi_range(0, debris.size() - 1)].queue_free()


func _capture(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	await _wait_s(3.0)
	for technique: MotionTrails.Technique in TECHNIQUE_KEYS.values():
		_trails.technique = technique
		await _wait_s(2.0)
		print("[ticket-129] ", _stats_line())
		await _save(directory, NAMES[technique])
	for technique: MotionTrails.Technique in TECHNIQUE_KEYS.values():
		_trails.technique = technique
		await _wait_s(1.5)
		_teleport(false)
		for _i in 6:
			_free_debris()
		await _wait_s(0.3)
		await _save(directory, "%s_teleport_and_freed" % NAMES[technique])
	get_tree().quit()


func _wait_s(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _save(directory: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(directory.path_join(file_name + ".png"))

