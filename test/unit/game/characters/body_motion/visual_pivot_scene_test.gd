extends GdUnitTestSuite
## Each Character's mesh sits under a Visual pivot that body animation is free to squash
## and swell, with no collider under it (GDD Body Animation, ADR 0003).

const SCENES: Dictionary[String, String] = {
	"res://game/bodies/rubbley/rubbley.tscn": "Visual/Pop/Mesh",
	"res://game/bodies/planet/planet.tscn": "Visual/Mesh",
	"res://game/bodies/planet/anchored_planet.tscn": "Visual/Mesh",
}


## Visual is a direct child of the body, the mesh is under it, and no collider is.
func test_visual_sits_between_body_and_mesh() -> void:
	for path: String in SCENES:
		var scene: PackedScene = load(path)
		var body: Node3D = auto_free(scene.instantiate())
		var visual := body.get_node_or_null("Visual") as Node3D
		assert_object(visual).override_failure_message("%s has no Visual" % path).is_not_null()
		if visual == null:
			continue
		assert_int(visual.physics_interpolation_mode).is_equal(Node.PHYSICS_INTERPOLATION_MODE_OFF)
		var mesh_path: String = SCENES[path]
		var mesh := body.get_node_or_null(mesh_path) as Node3D
		assert_object(mesh).override_failure_message("%s has no mesh under Visual" % path) \
				.is_not_null()
		assert_array(visual.find_children("*", "CollisionShape3D", true, false)).is_empty()
