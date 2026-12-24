extends SimulationTestSuite
## The Floating Face on the real Rubbley and planet scenes (#58, #62): it floats a small gap
## off the side nearest the camera, stays billboarded and unsquashed, follows Mass, casts no
## shadow, shares its style's material, and survives a freed cause.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const RIG_SCENE := preload("res://game/camera/camera_rig.tscn")
const TUNING := preload("res://game/characters/faces/floating_face_tuning.tres")

var _world: Node3D
var _rubbley: PlayPlaneBody
var _layer: ReactionLayer
var _face: FloatingFace
var _camera: Camera3D


## Builds a world with a still Rubbley at the origin and the camera rig following him.
func before_test() -> void:
	_world = auto_free(Node3D.new())
	add_child(_world)
	_rubbley = _add_body(RUBBLEY_SCENE, Vector3.ZERO)
	_rubbley.freeze = true
	_layer = _rubbley.get_node("ReactionLayer") as ReactionLayer
	_face = _rubbley.get_node("Face") as FloatingFace
	var rig := RIG_SCENE.instantiate() as CameraRig
	rig.target = _rubbley
	rig.target_mass = _rubbley.get_node("Mass") as RubbleyMass
	_world.add_child(rig)
	_camera = rig.camera


## On a still Rubbley the face floats the 0.25 R gap, give or take the hover and clearance,
## past his surface on the camera's side.
func test_face_sits_off_the_camera_side() -> void:
	await step_seconds(0.5)
	var radius_m := _visual_radius_m()
	var to_cam := _rubbley.global_position.direction_to(_camera.global_position)
	var along_m := (_face.global_position - _rubbley.global_position).dot(to_cam)
	var gap := TUNING.float_gap_r
	assert_float(along_m).is_between(
		radius_m * (1.0 + gap - TUNING.hover_r),
		radius_m * (1.0 + gap + TUNING.hover_r + 0.6),
	)


## During a Hit's squash the face's basis stays square, of one scale, and faces the camera.
func test_face_is_billboarded_and_never_squashed() -> void:
	await step_seconds(0.1)
	_layer.play(Reaction.Id.HIT, ReactionCause.at_point(Vector3.RIGHT * 3.0))
	for _frame in 12:
		await step_seconds(0.02)
		var basis := _face.global_basis
		var size := basis.x.length()
		assert_float(basis.y.length()).is_equal_approx(size, 1e-4)
		assert_float(basis.z.length()).is_equal_approx(size, 1e-4)
		assert_float(basis.x.dot(basis.y)).is_equal_approx(0.0, 1e-4)
		assert_float(basis.y.dot(basis.z)).is_equal_approx(0.0, 1e-4)
		assert_float(basis.z.dot(basis.x)).is_equal_approx(0.0, 1e-4)
		var camera_z := _camera.global_basis.z.normalized()
		assert_float(basis.z.normalized().dot(camera_z)).is_equal_approx(1.0, 1e-4)


## A cause to the right hangs the face on a normal tilted that way, never past 10°.
func test_face_drifts_toward_its_cause() -> void:
	await step_seconds(0.1)
	var right := _camera.global_basis.x.normalized()
	_layer.hold(Reaction.Id.PULLING, ReactionCause.at_point(right * 20.0))
	await step_seconds(0.8)
	var to_cam := _rubbley.global_position.direction_to(_camera.global_position)
	assert_float(_face.anchor_normal().dot(right)).is_greater(0.1)
	assert_float(rad_to_deg(_face.anchor_normal().angle_to(to_cam))) \
			.is_between(8.0, TUNING.drift_max_deg + 0.5)


## Doubling Rubbley's collider radius doubles his face.
func test_face_follows_mass() -> void:
	await step_seconds(0.1)
	var before_m := _face.face_size_m()
	var sphere := (_rubbley.get_node("Collider") as CollisionShape3D).shape as SphereShape3D
	sphere.radius *= 2.0
	await step_seconds(0.1)
	assert_float(_face.face_size_m()).is_equal_approx(2.0 * before_m, 0.01 * 2.0 * before_m)


## The face casts no shadow.
func test_face_casts_no_shadow() -> void:
	await step_seconds(0.05)
	assert_int(_face.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Two planets' faces draw with the one material their Face Style shares.
func test_faces_of_one_style_share_a_material() -> void:
	var first := _add_body(PLANET_SCENE, Vector3(30.0, 0.0, 0.0))
	var second := _add_body(PLANET_SCENE, Vector3(-30.0, 0.0, 0.0))
	await step_seconds(0.05)
	var first_face := first.get_node("Face") as FloatingFace
	var second_face := second.get_node("Face") as FloatingFace
	assert_object(first_face.material_override).is_not_null()
	assert_object(first_face.material_override).is_same(second_face.material_override)
	assert_object(_face.material_override).is_not_same(first_face.material_override)


## A Pushed whose causing node is freed mid-Reaction falls back to the look-around.
func test_freed_cause_falls_back_to_look_around() -> void:
	var pusher: Node3D = Node3D.new()
	_world.add_child(pusher)
	pusher.global_position = Vector3(4.0, 0.0, 0.0)
	_layer.play(Reaction.Id.PUSHED, ReactionCause.of_node(pusher))
	await step_seconds(0.05)
	assert_int(_face.gaze_kind()).is_equal(ReactionCause.Kind.NODE)
	pusher.free()
	await step_seconds(0.1)
	assert_int(_face.gaze_kind()).is_equal(ReactionCause.Kind.NONE)


func _add_body(scene: PackedScene, at: Vector3) -> PlayPlaneBody:
	var body := scene.instantiate() as PlayPlaneBody
	_world.add_child(body)
	body.global_position = at
	# Headless has no rendering, so the notifier never sees the body. No notifier counts as
	# on screen.
	(body.get_node("ReactionLayer") as ReactionLayer).on_screen = null
	return body


func _visual_radius_m() -> float:
	return (_rubbley.get_node("ReactionBody") as ReactionBody).visual_radius_m()
