extends SimulationTestSuite
## The two break-apart looks (#142): Rubbley's rumble and the snappy pop for planets. Each
## body type names its own, and its beat becomes that type's Break apart length.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")
const RUBBLEY_TUNING := preload("res://game/bodies/rubbley/rubbley_tuning.tres")
const PLANET_TUNING := preload("res://game/bodies/planet/planet_tuning.tres")
const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")


## Rubbley's face burns away, and a planet's pops.
func test_rubbley_and_planets_name_their_break_apart() -> void:
	assert_int(RUBBLEY_TUNING.break_apart.face_dissolve) \
			.is_equal(BreakApartTuning.FaceDissolve.BURN)
	assert_int(PLANET_TUNING.break_apart.face_dissolve) \
			.is_equal(BreakApartTuning.FaceDissolve.POP)


## A play with no length takes the layer's own default once it is set, and an explicit
## length still wins.
func test_set_default_length_changes_an_unspecified_play() -> void:
	var layer: ReactionLayer = auto_free(ReactionLayer.new())
	layer.catalog = CATALOG
	layer.set_default_length(Reaction.Id.BREAK_APART, 0.4)
	layer.play(Reaction.Id.BREAK_APART)
	layer.advance(0.39)
	assert_int(layer.winner().id).is_equal(Reaction.Id.BREAK_APART)
	layer.advance(0.02)
	assert_int(layer.winner().id).is_equal(Reaction.Id.IDLE)
	layer.play(Reaction.Id.BREAK_APART, null, 0.7)
	layer.advance(0.6)
	assert_int(layer.winner().id).is_equal(Reaction.Id.BREAK_APART)


## One Character's default length leaves the shared catalog, and other Characters, alone.
func test_set_default_length_is_per_character() -> void:
	var before_s := CATALOG.spec(Reaction.Id.BREAK_APART).default_length_s
	var first: ReactionLayer = auto_free(ReactionLayer.new())
	var second: ReactionLayer = auto_free(ReactionLayer.new())
	first.catalog = CATALOG
	second.catalog = CATALOG
	first.set_default_length(Reaction.Id.BREAK_APART, 0.1)
	second.play(Reaction.Id.BREAK_APART)
	assert_float(second.winner().length_s).is_equal(before_s)
	assert_float(CATALOG.spec(Reaction.Id.BREAK_APART).default_length_s).is_equal(before_s)


## In the shipped scenes a Break apart lasts its type's beat.
func test_shipped_characters_break_apart_for_their_beat() -> void:
	var beats: Dictionary[PackedScene, float] = {
		RUBBLEY_SCENE: RUBBLEY_TUNING.break_apart.beat_s,
		PLANET_SCENE: PLANET_TUNING.break_apart.beat_s,
	}
	for scene in beats:
		var world: Node3D = auto_free(Node3D.new())
		add_child(world)
		var gravity_system := GravitySystem.new()
		gravity_system.tuning = GravityTuning.new()
		world.add_child(gravity_system)
		var body := scene.instantiate() as PlayPlaneBody
		world.add_child(body)
		var layer := body.get_node("ReactionLayer") as ReactionLayer
		layer.play(Reaction.Id.BREAK_APART)
		assert_float(layer.winner().length_s).is_equal(beats[scene])
