extends GdUnitTestSuite
## The ReactionLayer node (ADR 0022): it signals starts, ends and winner changes, keeps
## counting time while its Character is off screen, and Rubbley and planets ship with one.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")
const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")
const PLANET_SCENE := preload("res://game/bodies/planet/planet.tscn")

var _body: Node3D
var _layer: ReactionLayer


## Builds a bare body with a layer and no on-screen notifier.
func before_test() -> void:
	_body = auto_free(Node3D.new())
	_layer = ReactionLayer.new()
	_layer.catalog = CATALOG
	_layer.body = _body
	_body.add_child(_layer)
	add_child(_body)


## Playing a Reaction emits started with its entry, then winner_changed.
func test_play_emits_started_and_winner_changed() -> void:
	var started: Array[ActiveReaction] = []
	var winners: Array[ActiveReaction] = []
	_layer.started.connect(
		func(active: ActiveReaction) -> void:
			started.append(active),
	)
	_layer.winner_changed.connect(
		func(active: ActiveReaction) -> void:
			winners.append(active),
	)
	_layer.play(Reaction.Id.HIT)
	assert_int(started.size()).is_equal(1)
	assert_int(started[0].id).is_equal(Reaction.Id.HIT)
	assert_int(started[0].cause.kind).is_equal(ReactionCause.Kind.NONE)
	assert_int(winners.size()).is_equal(1)
	assert_int(winners[0].id).is_equal(Reaction.Id.HIT)
	assert_int(_layer.expression()).is_equal(CharacterExpression.Id.HURT)


## Replaying the winner emits started again and a winner change, since it is newer.
func test_replay_emits_started_again() -> void:
	var started: Array[ActiveReaction] = []
	_layer.started.connect(
		func(active: ActiveReaction) -> void:
			started.append(active),
	)
	_layer.play(Reaction.Id.GROW)
	_layer.play(Reaction.Id.GROW)
	assert_int(started.size()).is_equal(2)
	assert_int(_layer.active().size()).is_equal(2)


## A played Reaction that runs out emits ended, and Idle wins again.
func test_ended_fires_when_a_played_reaction_runs_out() -> void:
	var ended: Array[ActiveReaction] = []
	var winners: Array[ActiveReaction] = []
	_layer.ended.connect(
		func(active: ActiveReaction) -> void:
			ended.append(active),
	)
	_layer.play(Reaction.Id.HIT)
	_layer.winner_changed.connect(
		func(active: ActiveReaction) -> void:
			winners.append(active),
	)
	_layer.advance(0.4)
	assert_array(ended).is_empty()
	_layer.advance(0.2)
	assert_int(ended.size()).is_equal(1)
	assert_int(ended[0].id).is_equal(Reaction.Id.HIT)
	assert_int(winners.size()).is_equal(1)
	assert_int(winners[0].id).is_equal(Reaction.Id.IDLE)


## Releasing a held Reaction emits ended.
func test_release_emits_ended() -> void:
	var ended: Array[ActiveReaction] = []
	_layer.ended.connect(
		func(active: ActiveReaction) -> void:
			ended.append(active),
	)
	_layer.hold(Reaction.Id.ATTRACTING)
	_layer.advance(5.0)
	assert_array(ended).is_empty()
	_layer.release(Reaction.Id.ATTRACTING)
	assert_int(ended.size()).is_equal(1)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.IDLE)


## Off screen, the layer still counts time: Hit ends after its 0.5 s.
func test_reactions_keep_time_while_off_screen() -> void:
	var notifier := VisibleOnScreenNotifier3D.new()
	_body.add_child(notifier)
	_layer.on_screen = notifier
	assert_bool(_layer.is_on_screen()).is_false()
	_layer.play(Reaction.Id.HIT)
	_layer.advance(0.51)
	assert_int(_layer.winner().id).is_equal(Reaction.Id.IDLE)
	assert_int(_layer.active().size()).is_equal(1)


## Rubbley's and the planet's scenes each ship a wired ReactionLayer and OnScreen notifier.
func test_rubbley_and_planet_scenes_have_a_wired_layer() -> void:
	for scene: PackedScene in [RUBBLEY_SCENE, PLANET_SCENE]:
		var root: Node3D = auto_free(scene.instantiate())
		var layer := root.get_node_or_null("ReactionLayer") as ReactionLayer
		assert_object(layer).is_not_null()
		if layer == null:
			continue
		assert_object(layer.catalog).is_same(CATALOG)
		assert_object(layer.body).is_same(root)
		assert_object(layer.on_screen).is_same(root.get_node_or_null("OnScreen"))
		assert_object(layer.on_screen).is_not_null()
