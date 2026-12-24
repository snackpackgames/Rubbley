extends SimulationTestSuite
## Breaking apart on the shipped Rubbley and planet scenes (#142, ADR 0022): one burst when
## the Reaction ends, played or released, that outlives the body and leaves physics alone.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")
const RUBBLEY_MATERIAL := preload("res://game/bodies/rubbley/rubbley_material.tres")
const PLANET_MATERIAL := preload("res://game/bodies/planet/planet_material.tres")

var _level: Node3D
var _body: PlayPlaneBody
var _layer: ReactionLayer
var _break_apart: BreakApart


## Builds an empty level.
func before_test() -> void:
	_level = Node3D.new()
	add_child(_level)


## Frees the level.
func after_test() -> void:
	if is_instance_valid(_level):
		_level.free()


## A played break bursts when its type's beat is over: 0.4 s on a planet, 0.9 s on Rubbley.
func test_played_break_bursts_after_its_beat() -> void:
	var beats: Dictionary[PackedScene, float] = { PLANET_SCENE: 0.4, RUBBLEY_SCENE: 0.9 }
	for scene in beats:
		_add(scene)
		_layer.play(Reaction.Id.BREAK_APART)
		await step_seconds(beats[scene] - 0.1)
		assert_bool(_break_apart.has_burst()).is_false()
		await step_seconds(0.2)
		assert_bool(_break_apart.has_burst()).is_true()
		assert_int(_bursts().size()).is_equal(1)
		_body.free()
		_bursts()[0].free()


## A held break never bursts until it is released, then bursts once.
func test_held_break_bursts_only_on_release() -> void:
	_add(RUBBLEY_SCENE)
	_layer.hold(Reaction.Id.BREAK_APART)
	await step_seconds(3.0)
	assert_bool(_break_apart.has_burst()).is_false()
	_layer.release(Reaction.Id.BREAK_APART)
	assert_bool(_break_apart.has_burst()).is_true()
	assert_int(_bursts().size()).is_equal(1)


## Released mid-beat, it bursts at once, and not again when the beat would have ended.
func test_release_mid_beat_bursts_once() -> void:
	_add(RUBBLEY_SCENE)
	var added := _count_bursts()
	_layer.hold(Reaction.Id.BREAK_APART)
	await step_seconds(0.2)
	_layer.release(Reaction.Id.BREAK_APART)
	assert_int(added.size()).is_equal(1)
	await step_seconds(1.0)
	assert_int(added.size()).is_equal(1)


## The burst hides the Visual and leaves the body and its collider as they were.
func test_burst_hides_the_visual_and_keeps_the_collider() -> void:
	_add(PLANET_SCENE)
	var collider := _body.get_node("Collider") as CollisionShape3D
	var layer_before := _body.collision_layer
	var radius_m := (collider.shape as SphereShape3D).radius
	_burst_now()
	assert_bool((_body.get_node("Visual") as Node3D).visible).is_false()
	assert_bool(is_instance_valid(_body) and not _body.is_queued_for_deletion()).is_true()
	assert_bool(collider.disabled).is_false()
	assert_int(_body.collision_layer).is_equal(layer_before)
	assert_float((collider.shape as SphereShape3D).radius).is_equal(radius_m)


## Freed right after the burst, the body takes neither the burst nor the face with it: both
## finish and free themselves.
func test_burst_survives_the_body_being_freed() -> void:
	_add(RUBBLEY_SCENE)
	var face := _body.get_node("Face") as FloatingFace
	_burst_now()
	var burst := _bursts()[0]
	var finishes: Array[bool] = []
	burst.finished.connect(
		func() -> void:
			finishes.append(true),
	)
	_body.free()
	await step_seconds(0.2)
	assert_bool(is_instance_valid(face) and face.visible).is_true()
	await step_seconds(0.2)
	assert_bool(is_instance_valid(face)).is_false()
	await step_seconds(0.9)
	assert_int(finishes.size()).is_equal(1)
	assert_bool(is_instance_valid(burst)).is_false()


## While the body lives, the node passes on that the burst is over.
func test_signals_burst_finished() -> void:
	_add(PLANET_SCENE)
	var finishes: Array[bool] = []
	_break_apart.burst_finished.connect(
		func() -> void:
			finishes.append(true),
	)
	_burst_now()
	await step_seconds(1.0)
	assert_int(finishes.size()).is_equal(1)


## Playing or holding it again after the burst does nothing.
func test_replaying_after_the_burst_does_nothing() -> void:
	_add(PLANET_SCENE)
	var added := _count_bursts()
	_burst_now()
	_layer.play(Reaction.Id.BREAK_APART)
	await step_seconds(0.6)
	_burst_now()
	assert_int(added.size()).is_equal(1)


## A Character with no face skips the dissolve and still bursts.
func test_a_character_with_no_face_skips_the_dissolve() -> void:
	_add(PLANET_SCENE)
	_body.get_node("Face").free()
	_burst_now()
	assert_int(_bursts().size()).is_equal(1)


## Each scene's chunks take its body material's colour.
func test_chunks_take_the_bodys_colour() -> void:
	_add(RUBBLEY_SCENE)
	assert_bool(_break_apart.color.is_equal_approx(RUBBLEY_MATERIAL.albedo_color)).is_true()
	_add(PLANET_SCENE)
	assert_bool(_break_apart.color.is_equal_approx(PLANET_MATERIAL.albedo_color)).is_true()


func _add(scene: PackedScene) -> void:
	_body = scene.instantiate() as PlayPlaneBody
	_level.add_child(_body)
	_layer = _body.get_node("ReactionLayer") as ReactionLayer
	_break_apart = _body.get_node("BreakApart") as BreakApart


func _burst_now() -> void:
	_layer.hold(Reaction.Id.BREAK_APART)
	_layer.release(Reaction.Id.BREAK_APART)


func _bursts() -> Array[BreakApartBurst]:
	var bursts: Array[BreakApartBurst] = []
	for child in _level.get_children():
		var burst := child as BreakApartBurst
		if burst != null:
			bursts.append(burst)
	return bursts


# Collects every burst added to the level from now on, including ones since freed.
func _count_bursts() -> Array[bool]:
	var added: Array[bool] = []
	_level.child_entered_tree.connect(
		func(child: Node) -> void:
			if child is BreakApartBurst:
				added.append(true),
	)
	return added
