class_name TrailStrips
extends RefCounted
## PROTOTYPE (ticket 129). Turns [TrailHistory.Run]s into geometry on the CPU, three
## ways: a 1 px line strip (the Repel demo's trails), a flat ribbon with a width in an
## [ImmediateMesh], and the same ribbon appended to packed arrays so every trail can
## share one [ArrayMesh] and one draw call. Ribbons lie flat on the Play Plane, facing
## the camera above, and narrow and fade with age.


## How opaque a trail is at [param age] (0 newest, 1 oldest).
static func fade(age: float) -> float:
	return clampf(1.0 - age, 0.0, 1.0)


## Adds [param run] to [param mesh] as one line strip in [param color], fading with age.
static func add_line(mesh: ImmediateMesh, run: TrailHistory.Run, color: Color) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in run.points.size():
		mesh.surface_set_color(_faded(color, run.ages[i]))
		mesh.surface_add_vertex(run.points[i])
	mesh.surface_end()


## Adds [param run] to [param mesh] as one triangle strip [param width_m] wide at its
## newest point, narrowing and fading to nothing at its oldest.
static func add_ribbon(
	mesh: ImmediateMesh,
	run: TrailHistory.Run,
	color: Color,
	width_m: float,
) -> void:
	var edges := ribbon_edges(run, width_m)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in run.points.size():
		mesh.surface_set_color(_faded(color, run.ages[i]))
		mesh.surface_add_vertex(edges[2 * i])
		mesh.surface_add_vertex(edges[2 * i + 1])
	mesh.surface_end()


## Appends [param run] as a ribbon to shared packed arrays: two vertices per point and
## two triangles per segment, indexed, so many runs fit in one surface.
static func append_ribbon(
	vertices: PackedVector3Array,
	colors: PackedColorArray,
	indices: PackedInt32Array,
	run: TrailHistory.Run,
	color: Color,
	width_m: float,
) -> void:
	var first := vertices.size()
	vertices.append_array(ribbon_edges(run, width_m))
	for i in run.points.size():
		var faded := _faded(color, run.ages[i])
		colors.append(faded)
		colors.append(faded)
	for segment in run.points.size() - 1:
		var a := first + 2 * segment
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])


## The ribbon's left and right edge for each point of [param run], interleaved (left 0,
## right 0, left 1, ...). Each point's sides are square to the run's direction there on
## the Play Plane, [param width_m] apart at age 0 and closing to nothing at age 1.
static func ribbon_edges(run: TrailHistory.Run, width_m: float) -> PackedVector3Array:
	var edges := PackedVector3Array()
	var count := run.points.size()
	edges.resize(2 * count)
	for i in count:
		var newer := run.points[maxi(i - 1, 0)]
		var older := run.points[mini(i + 1, count - 1)]
		var along := Vector3(newer.x - older.x, 0.0, newer.z - older.z)
		var side := Vector3.ZERO
		if along.length_squared() > 1e-10:
			side = along.normalized().cross(Vector3.UP)
		var half := side * width_m * 0.5 * (1.0 - run.ages[i])
		edges[2 * i] = run.points[i] - half
		edges[2 * i + 1] = run.points[i] + half
	return edges


static func _faded(color: Color, age: float) -> Color:
	var faded := color
	faded.a *= fade(age)
	return faded
