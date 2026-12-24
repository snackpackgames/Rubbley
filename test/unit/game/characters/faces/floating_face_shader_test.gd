extends GdUnitTestSuite
## The Floating Face shader (#58): it compiles, takes its per-style uniforms on the shared
## material and keeps every per-face value in an instance uniform.

const SHADER := preload("res://game/characters/faces/floating_face.gdshader")


## The shader compiles and declares the material's uniforms and the face's instance uniforms.
func test_shader_compiles_and_declares_its_uniforms() -> void:
	var names: Array[String] = []
	for parameter: Dictionary in RenderingServer.get_shader_parameter_list(SHADER.get_rid()):
		names.append(parameter["name"])
	for uniform_name: String in ["atlas", "tint_mask", "grid", "pupil_travel", "burn_color"]:
		assert_array(names).contains([uniform_name])
	var instance_names: Array[String] = [
		"frames",
		"gaze",
		"tint",
		"dissolve",
		"dissolve_mode",
		"depth_pull",
	]
	for instance_name in instance_names:
		var declared := RegEx.create_from_string("instance uniform \\w+ %s\\b" % instance_name)
		assert_object(declared.search(SHADER.code)) \
				.override_failure_message("no instance uniform %s" % instance_name) \
				.is_not_null()
