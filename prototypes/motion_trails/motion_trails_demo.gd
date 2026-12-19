extends Node
## PROTOTYPE (ticket 129). The gravity sandbox with [MotionTrails] on every moving body.
## Press 1–5 to switch technique (lines, ribbons, batched ribbons, shader ring,
## particles), T to teleport Rubbley 20 m with a cut, Y to teleport him without one
## (the jump check must catch it), and F to free a random piece of debris.
##
## Run with [code]-- --capture=<dir>[/code] to cycle every technique by itself, save a
## screenshot of each into that directory, print frame stats and quit.
##
## Run with [code]-- --bench[/code], or press B, to benchmark on a device: vsync off, no
## trails then each technique for 5 s, a [code][bench][/code] line each (fps, average,
## p95 and p99 frame time, trail CPU, draw calls), screenshots in [code]user://bench[/code],
## then quit. On Android, put [code]--bench[/code] in the export preset's
## [code]command_line/extra_args[/code] and read the lines with [code]adb logcat -s godot[/code].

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
	if "--bench" in OS.get_cmdline_user_args():
		_bench.call_deferred()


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
	elif key.physical_keycode == KEY_B:
		_bench()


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


func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var directory := OS.get_user_data_dir().path_join("bench")
	DirAccess.make_dir_recursive_absolute(directory)
	print("[bench] device=%s gpu=%s %s cores=%d" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), OS.get_processor_count()])
	await _wait_s(3.0)
	var order: Array = [-1]
	order.append_array(TECHNIQUE_KEYS.values())
	for technique: int in order:
		_trails.visible = technique >= 0
		_trails.process_mode = Node.PROCESS_MODE_INHERIT if technique >= 0 else Node.PROCESS_MODE_DISABLED
		if technique >= 0:
			_trails.technique = technique as MotionTrails.Technique
		await _wait_s(1.0)
		var frames: Array[float] = []
		var physics_ms := 0.0
		var start := Time.get_ticks_usec()
		var last := start
		while Time.get_ticks_usec() - start < 5_000_000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			frames.append((now - last) / 1000.0)
			physics_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			last = now
		frames.sort()
		var total := 0.0
		for f in frames:
			total += f
		var label := "none" if technique < 0 else NAMES[technique]
		print("[bench] %-11s fps=%6.1f avg=%5.2fms p95=%5.2fms p99=%5.2fms trail_cpu=%5.0fus physics=%5.2fms draws=%d trails=%d" % [
			label, frames.size() / (total / 1000.0), total / frames.size(),
			frames[int(frames.size() * 0.95)], frames[int(frames.size() * 0.99)],
			_trails.cpu_us_average() if technique >= 0 else 0.0,
			physics_ms / frames.size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			_trails.trail_count()])
		await _save(directory, label)
	_trails.visible = true
	_trails.process_mode = Node.PROCESS_MODE_INHERIT
	_trails.technique = MotionTrails.Technique.SHADER_RING
	await _wait_s(1.5)
	_teleport(true)
	for _i in 6:
		_free_debris()
	await _wait_s(0.3)
	await _save(directory, "shader_ring_teleport_and_freed")
	print("[bench] done dir=%s" % directory)
	get_tree().quit()
