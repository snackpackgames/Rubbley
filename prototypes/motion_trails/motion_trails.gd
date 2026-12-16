class_name MotionTrails
extends Node3D
## PROTOTYPE (ticket 129). Gives moving bodies fading motion trails, drawn one of five
## ways so they can be compared on screen and on a device. It samples every tracked
## body once per physics tick into a [TrailHistory] and draws in [method _process].
##
## With [member follow_gravity_bodies] on, it tracks every non-Anchored [GravityBody]
## by itself. Freed bodies drain away ([member linger_when_gone]), and [method cut]
## breaks a trail on purpose. Keep this node at the world origin: trails are drawn in
## world space.

## How the trails are drawn.
enum Technique {
	## The Repel demo: one [ImmediateMesh] line strip per body, rebuilt every frame. 1 px wide.
	LINES,
	## One [ImmediateMesh] ribbon per body, rebuilt every frame.
	RIBBONS,
	## Every ribbon in one [ArrayMesh], rebuilt every frame: one draw call.
	BATCHED,
	## A fixed mesh and a float texture of samples ([TrailRing]): no geometry rebuilt.
	SHADER_RING,
	## A [GPUParticles3D] per body leaving a dot each tick. No segments at all.
	PARTICLES,
}

## How the trails are drawn. Change it while running to switch; every trail restarts.
@export var technique := Technique.BATCHED:
	set = set_technique
## How long a trail lasts, in seconds.
@export_range(0.1, 5.0, 0.05) var lifetime_s := 1.0
## How wide a ribbon or particle is at its newest point, in metres.
@export_range(0.01, 2.0, 0.01) var width_m := 0.3
## The furthest a body can move in one tick and stay joined, in metres. Further is a
## teleport. 3 m a tick is 180 m/s, well over anything gravity throws today.
@export_range(0.1, 50.0, 0.1) var max_step_m := 3.0
## Whether a freed body's trail drains away over one lifetime, or vanishes with it.
@export var linger_when_gone := true
## Whether to track every non-Anchored [GravityBody] in the tree by itself.
@export var follow_gravity_bodies := true
## The trail colour for debris and any other body.
@export var debris_color := Color(1.0, 1.0, 1.0, 0.8)
## The trail colour for [member rubbley].
@export var rubbley_color := Color(1.0, 0.55, 0.15, 0.9)
## Rubbley, whose trail is [member rubbley_color].
@export var rubbley: Node3D
## The most trails [constant Technique.SHADER_RING] holds at once.
@export_range(1, 1024) var ring_rows := 128

var _trails: Dictionary[int, Trail] = { }
var _material: StandardMaterial3D
var _batched: MeshInstance3D
var _ring: TrailRing
var _free_rows: Array[int] = []
var _cpu_us := 0.0
var _vertex_count := 0


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = false
	_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	set_technique(technique)


func _physics_process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	sample_tick()
	_note_cpu(start)


func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	redraw()
	_note_cpu(start)


## A running average of the CPU time this node spends per call, in microseconds.
func cpu_us_average() -> float:
	return _cpu_us


## Starts tracking [param body] in [param color], if it isn't tracked already.
func track(body: Node3D, color: Color) -> void:
	var id := body.get_instance_id()
	if _trails.has(id):
		return
	var trail := Trail.new(body, color, TrailHistory.new(sample_count(), max_step_m))
	_trails[id] = trail
	_attach(trail)


## Breaks [param body]'s trail at its next sample: call it when moving a body on purpose.
func cut(body: Node3D) -> void:
	var trail: Trail = _trails.get(body.get_instance_id())
	if trail != null:
		trail.history.cut()
		if trail.particles != null:
			trail.particles.restart(true)


## How many samples a trail keeps: its lifetime in physics ticks.
func sample_count() -> int:
	return maxi(2, roundi(lifetime_s * Engine.physics_ticks_per_second))


## How many trails are being drawn, including ones draining away.
func trail_count() -> int:
	return _trails.size()


## How many vertices the CPU built for this frame's trails (0 for the GPU techniques).
func vertex_count() -> int:
	return _vertex_count


## Switches how trails are drawn. Every trail starts again empty.
func set_technique(value: Technique) -> void:
	technique = value
	if not is_node_ready():
		return
	var bodies: Array[Trail] = []
	for trail: Trail in _trails.values():
		if is_instance_valid(trail.body):
			bodies.append(trail)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_trails.clear()
	_batched = null
	_ring = null
	_free_rows.clear()
	if technique == Technique.BATCHED:
		_batched = _mesh_instance(ArrayMesh.new())
		_batched.name = "BatchedTrails"
	elif technique == Technique.SHADER_RING:
		_ring = TrailRing.new(ring_rows, sample_count(), width_m)
		add_child(_ring.instance)
		for row in range(ring_rows - 1, -1, -1):
			_free_rows.append(row)
	for trail in bodies:
		track(trail.body, trail.color)


## Takes this tick's sample of every tracked body, and drops trails that have drained.
func sample_tick() -> void:
	if follow_gravity_bodies:
		_find_bodies()
	if _ring != null:
		_ring.advance()
	for id: int in _trails.keys():
		var trail := _trails[id]
		var alive := is_instance_valid(trail.body) and trail.body.is_inside_tree()
		if alive:
			trail.history.push(trail.body.global_position)
		elif not linger_when_gone:
			_drop(id)
			continue
		else:
			trail.history.push_gap()
			if trail.particles != null:
				trail.particles.emitting = false
		if _ring != null and trail.row >= 0:
			_ring.write(trail.row, trail.history.position_back(0), trail.history.flag_back(0))
		if not alive and trail.history.is_drained():
			_drop(id)
	if _ring != null:
		_ring.upload()


## Rebuilds this frame's trail geometry for the CPU techniques.
func redraw() -> void:
	_vertex_count = 0
	match technique:
		Technique.LINES, Technique.RIBBONS:
			for trail: Trail in _trails.values():
				var mesh := trail.mesh_instance.mesh as ImmediateMesh
				mesh.clear_surfaces()
				for run in trail.history.runs(_live_head(trail)):
					if technique == Technique.LINES:
						TrailStrips.add_line(mesh, run, trail.color)
						_vertex_count += run.points.size()
					else:
						TrailStrips.add_ribbon(mesh, run, trail.color, _width(trail))
						_vertex_count += 2 * run.points.size()
		Technique.BATCHED:
			var vertices := PackedVector3Array()
			var colors := PackedColorArray()
			var indices := PackedInt32Array()
			for trail: Trail in _trails.values():
				for run in trail.history.runs(_live_head(trail)):
					TrailStrips.append_ribbon(
						vertices,
						colors,
						indices,
						run,
						trail.color,
						_width(trail),
					)
			_vertex_count = vertices.size()
			var mesh := _batched.mesh as ArrayMesh
			mesh.clear_surfaces()
			if indices.is_empty():
				return
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_INDEX] = indices
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, _material)
		Technique.PARTICLES:
			for trail: Trail in _trails.values():
				var head := _live_head(trail)
				if head.is_finite():
					trail.particles.global_position = head


func _find_bodies() -> void:
	for node in get_tree().get_nodes_in_group(GravityBody.GROUP):
		var component := node as GravityBody
		if component == null or component.role == GravityBody.Role.ANCHORED:
			continue
		if component.body != null and component.body.is_inside_tree():
			var color := rubbley_color if component.body == rubbley else debris_color
			track(component.body, color)


func _attach(trail: Trail) -> void:
	match technique:
		Technique.LINES, Technique.RIBBONS:
			trail.mesh_instance = _mesh_instance(ImmediateMesh.new())
		Technique.SHADER_RING:
			if _free_rows.is_empty():
				push_warning("MotionTrails: ring full, %s gets no trail" % trail.body.name)
				trail.row = -1
				return
			trail.row = _free_rows.pop_back()
			_ring.claim(trail.row, trail.color)
		Technique.PARTICLES:
			# The emitter is ours, not the body's, so it outlives a freed body and its
			# dots can fade out. It is moved onto the body every frame instead.
			trail.particles = _particles(trail.color)
			trail.particles.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(trail.particles)
			trail.particles.global_position = trail.body.global_position


func _drop(id: int) -> void:
	var trail := _trails[id]
	_trails.erase(id)
	if trail.mesh_instance != null:
		trail.mesh_instance.queue_free()
	if trail.particles != null and is_instance_valid(trail.particles):
		trail.particles.queue_free()
	if trail.row >= 0 and _ring != null:
		_ring.claim(trail.row, Color.TRANSPARENT)
		_free_rows.append(trail.row)


func _mesh_instance(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Trails are written in world space every frame; interpolating them would lag them.
	instance.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(instance)
	return instance


func _particles(color: Color) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.gravity = Vector3.ZERO
	process.initial_velocity_min = 0.0
	process.initial_velocity_max = 0.0
	process.color = color
	var fade_out := Gradient.new()
	fade_out.set_color(0, Color.WHITE)
	fade_out.set_color(1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade_out
	process.color_ramp = ramp
	var taper := Curve.new()
	taper.add_point(Vector2(0, 1))
	taper.add_point(Vector2(1, 0))
	var scale_curve := CurveTexture.new()
	scale_curve.curve = taper
	process.scale_curve = scale_curve
	var quad := QuadMesh.new()
	quad.size = Vector2(width_m, width_m)
	quad.orientation = PlaneMesh.FACE_Y
	var dot := StandardMaterial3D.new()
	dot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot.vertex_color_use_as_albedo = true
	dot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = dot
	var particles := GPUParticles3D.new()
	particles.name = "TrailParticles"
	particles.amount = sample_count()
	particles.lifetime = lifetime_s
	particles.local_coords = false
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.visibility_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	return particles


func _note_cpu(start_us: int) -> void:
	_cpu_us = lerpf(_cpu_us, float(Time.get_ticks_usec() - start_us), 0.05)


func _live_head(trail: Trail) -> Vector3:
	if not is_instance_valid(trail.body) or not trail.body.is_inside_tree():
		return Vector3.INF
	return trail.body.get_global_transform_interpolated().origin


func _width(trail: Trail) -> float:
	return width_m * (1.5 if trail.body == rubbley else 1.0)


## One body's trail and whatever draws it.
class Trail:
	extends RefCounted

	## The body it follows. Freed bodies leave this invalid.
	var body: Node3D
	## The trail's colour at its newest point.
	var color: Color
	## Where the body has been.
	var history: TrailHistory
	## The mesh drawing it, for [constant Technique.LINES] and [constant Technique.RIBBONS].
	var mesh_instance: MeshInstance3D
	## The emitter, for [constant Technique.PARTICLES].
	var particles: GPUParticles3D
	## Its row in the [TrailRing], for [constant Technique.SHADER_RING].
	var row := -1

	func _init(followed: Node3D, trail_color: Color, trail_history: TrailHistory) -> void:
		body = followed
		color = trail_color
		history = trail_history
