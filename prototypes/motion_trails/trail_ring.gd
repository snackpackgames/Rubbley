class_name TrailRing
extends RefCounted
## PROTOTYPE (ticket 129). The shader option: every trail lives in one float texture,
## a row per body and a column per tick of history, and [code]trail_ring.gdshader[/code]
## builds the ribbons on the GPU from a mesh made once. Each tick the CPU writes one
## sample per body and uploads the texture; it never rebuilds geometry.

## The MultiMesh instance that draws every row.
var instance: MultiMeshInstance3D
## The samples, one row per trail.
var image: Image
## The texture the shader reads [member image] from.
var texture: ImageTexture
## How many samples each row keeps.
var capacity: int
## How many trails fit.
var rows: int

var _material: ShaderMaterial
var _head := -1


## Builds a ring of [param row_count] trails of [param sample_count] samples, ribbons
## [param width_m] wide.
func _init(row_count: int, sample_count: int, width_m: float) -> void:
	rows = row_count
	capacity = sample_count
	image = Image.create_empty(capacity, rows, false, Image.FORMAT_RGBAF)
	texture = ImageTexture.create_from_image(image)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://prototypes/motion_trails/trail_ring.gdshader")
	_material.set_shader_parameter(&"samples", texture)
	_material.set_shader_parameter(&"capacity", capacity)
	_material.set_shader_parameter(&"rows", rows)
	_material.set_shader_parameter(&"width_m", width_m)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = segment_mesh(capacity)
	multimesh.instance_count = rows
	multimesh.visible_instance_count = 0
	instance = MultiMeshInstance3D.new()
	instance.name = "TrailRing"
	instance.multimesh = multimesh
	instance.material_override = _material
	# The shader moves every vertex, so the mesh's own bounds mean nothing.
	instance.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))


## Starts the next tick: every row's sample this tick goes in the next column.
func advance() -> void:
	_head = (_head + 1) % capacity
	_material.set_shader_parameter(&"head", _head)


## Writes [param row]'s sample for this tick: where it is and its [TrailHistory] flag.
func write(row: int, position: Vector3, flag: int) -> void:
	image.set_pixel(_head, row, Color(position.x, position.y, position.z, flag))


## Clears [param row] for a new trail and gives it [param color].
func claim(row: int, color: Color) -> void:
	for column in capacity:
		image.set_pixel(column, row, Color(0, 0, 0, TrailHistory.EMPTY))
	var multimesh := instance.multimesh
	multimesh.set_instance_transform(row, Transform3D.IDENTITY)
	# The row rides in alpha as a fraction, which survives 8-bit or half-float storage.
	multimesh.set_instance_custom_data(row, Color(color.r, color.g, color.b, (row + 0.5) / rows))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, row + 1)


## Uploads this tick's samples.
func upload() -> void:
	texture.update(image)


## A mesh of [param sample_count] − 1 quads, one per segment. UV.x is the segment
## (0 newest), UV.y the end (0 newer sample, 1 older) and UV2.x the side (−1 or +1).
static func segment_mesh(sample_count: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var sides := PackedVector2Array()
	var indices := PackedInt32Array()
	for segment in sample_count - 1:
		var first := vertices.size()
		for end: float in [0.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				vertices.append(Vector3.ZERO)
				uvs.append(Vector2(segment, end))
				sides.append(Vector2(side, 0.0))
		indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = sides
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
