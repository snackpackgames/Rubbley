extends GdUnitTestSuite
## The Reaction stack's rules (ADR 0022), on the shipped catalogue: who wins, how long a
## played Reaction lasts, how holds and replays behave, and the script band.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")

var _stack: ReactionStack


## Builds an empty stack on the shipped catalogue.
func before_test() -> void:
	_stack = ReactionStack.new(CATALOG)


## With nothing played, Idle wins.
func test_idle_wins_when_nothing_is_active() -> void:
	assert_int(_stack.winner().id).is_equal(Reaction.Id.IDLE)
	assert_int(_stack.active().size()).is_equal(1)


## Hit outranks Pushed whichever came first.
func test_higher_priority_wins() -> void:
	_stack.play(Reaction.Id.PUSHED, ReactionCause.none())
	_stack.play(Reaction.Id.HIT, ReactionCause.none())
	assert_int(_stack.winner().id).is_equal(Reaction.Id.HIT)
	var other := ReactionStack.new(CATALOG)
	other.play(Reaction.Id.HIT, ReactionCause.none())
	other.play(Reaction.Id.PUSHED, ReactionCause.none())
	assert_int(other.winner().id).is_equal(Reaction.Id.HIT)


## Captured and Released share a priority, so the newer one wins.
func test_newest_wins_a_tie() -> void:
	_stack.play(Reaction.Id.CAPTURED, ReactionCause.none())
	_stack.play(Reaction.Id.RELEASED, ReactionCause.none())
	assert_int(_stack.winner().id).is_equal(Reaction.Id.RELEASED)


## Hit lasts its default 0.5 s, and the step that ends it returns it.
func test_played_reaction_ends_after_its_default_length() -> void:
	_stack.play(Reaction.Id.HIT, ReactionCause.none())
	var ended_early := _stack.advance(0.49)
	assert_array(ended_early).is_empty()
	assert_bool(_stack.is_active(Reaction.Id.HIT)).is_true()
	var ended := _stack.advance(0.02)
	assert_int(ended.size()).is_equal(1)
	assert_int(ended[0].id).is_equal(Reaction.Id.HIT)
	assert_bool(_stack.is_active(Reaction.Id.HIT)).is_false()


## A length given to play overrides the default.
func test_length_override() -> void:
	_stack.play(Reaction.Id.STUNNED, ReactionCause.none(), 3.0)
	_stack.advance(2.9)
	assert_bool(_stack.is_active(Reaction.Id.STUNNED)).is_true()
	_stack.advance(0.2)
	assert_bool(_stack.is_active(Reaction.Id.STUNNED)).is_false()


## When a played Reaction ends, the held one beneath it wins again.
func test_ending_hands_back_to_held() -> void:
	_stack.hold(Reaction.Id.ATTRACTING, ReactionCause.none())
	_stack.play(Reaction.Id.CAST, ReactionCause.none())
	assert_int(_stack.winner().id).is_equal(Reaction.Id.CAST)
	_stack.advance(0.3)
	assert_int(_stack.winner().id).is_equal(Reaction.Id.ATTRACTING)


## A held Reaction lasts until released, then Idle wins.
func test_held_reaction_never_ends_until_released() -> void:
	_stack.hold(Reaction.Id.PULLING, ReactionCause.none())
	for i in 60:
		_stack.advance(1.0)
	assert_bool(_stack.is_active(Reaction.Id.PULLING)).is_true()
	_stack.release(Reaction.Id.PULLING)
	assert_bool(_stack.is_active(Reaction.Id.PULLING)).is_false()
	assert_int(_stack.winner().id).is_equal(Reaction.Id.IDLE)


## Playing an active Reaction restarts it and never adds a second entry.
func test_replay_restarts_rather_than_stacking() -> void:
	_stack.play(Reaction.Id.GROW, ReactionCause.none())
	_stack.advance(0.3)
	_stack.play(Reaction.Id.GROW, ReactionCause.none())
	var grows := _entries(Reaction.Id.GROW)
	assert_int(grows.size()).is_equal(1)
	assert_float(grows[0].elapsed_s).is_equal(0.0)
	_stack.advance(0.39)
	assert_bool(_stack.is_active(Reaction.Id.GROW)).is_true()
	_stack.advance(0.02)
	assert_bool(_stack.is_active(Reaction.Id.GROW)).is_false()


## Deflect sits directly above Spin and below Stunned (#228).
func test_deflect_beats_spin_and_loses_to_stunned() -> void:
	_stack.play(Reaction.Id.DEFLECT, ReactionCause.none())
	_stack.play(Reaction.Id.SPIN, ReactionCause.none())
	assert_int(_stack.winner().id).is_equal(Reaction.Id.DEFLECT)
	_stack.play(Reaction.Id.STUNNED, ReactionCause.none())
	assert_int(_stack.winner().id).is_equal(Reaction.Id.STUNNED)


## Anything in the script band wins over every gameplay Reaction.
func test_script_band_beats_gameplay() -> void:
	_stack.play(Reaction.Id.SAD, ReactionCause.none(), -1.0, Reaction.Band.SCRIPT)
	_stack.play(Reaction.Id.BREAK_APART, ReactionCause.none())
	var winner := _stack.winner()
	assert_int(winner.id).is_equal(Reaction.Id.SAD)
	assert_int(winner.band).is_equal(Reaction.Band.SCRIPT)


## In the script band the newest call wins, whatever its priority.
func test_newest_script_call_wins_regardless_of_priority() -> void:
	_stack.play(Reaction.Id.BREAK_APART, ReactionCause.none(), -1.0, Reaction.Band.SCRIPT)
	_stack.play(Reaction.Id.HAPPY, ReactionCause.none(), -1.0, Reaction.Band.SCRIPT)
	assert_int(_stack.winner().id).is_equal(Reaction.Id.HAPPY)


## The same Reaction in each band is a separate entry.
func test_script_and_gameplay_entries_are_separate() -> void:
	_stack.play(Reaction.Id.HIT, ReactionCause.none())
	_stack.play(Reaction.Id.HIT, ReactionCause.none(), -1.0, Reaction.Band.SCRIPT)
	assert_int(_entries(Reaction.Id.HIT).size()).is_equal(2)
	_stack.release(Reaction.Id.HIT, Reaction.Band.SCRIPT)
	var hits := _entries(Reaction.Id.HIT)
	assert_int(hits.size()).is_equal(1)
	assert_int(hits[0].band).is_equal(Reaction.Band.GAMEPLAY)


## Captured's Surprised face settles to Neutral at 0.6 s.
func test_expression_settles() -> void:
	var captured := _stack.hold(Reaction.Id.CAPTURED, ReactionCause.none())
	_stack.advance(0.59)
	assert_int(captured.expression(CATALOG)).is_equal(CharacterExpression.Id.SURPRISED)
	_stack.advance(0.02)
	assert_int(captured.expression(CATALOG)).is_equal(CharacterExpression.Id.NEUTRAL)


## Releasing a Reaction that isn't active, or Idle, changes nothing.
func test_release_of_an_inactive_reaction_does_nothing() -> void:
	_stack.release(Reaction.Id.HIT)
	_stack.release(Reaction.Id.IDLE)
	assert_int(_stack.active().size()).is_equal(1)
	assert_int(_stack.winner().id).is_equal(Reaction.Id.IDLE)


## Idle's cause defaults to none and can be replaced.
func test_idle_cause_can_be_set() -> void:
	assert_int(_stack.winner().cause.kind).is_equal(ReactionCause.Kind.NONE)
	_stack.set_idle_cause(ReactionCause.camera())
	assert_int(_stack.winner().cause.kind).is_equal(ReactionCause.Kind.CAMERA)


func _entries(id: Reaction.Id) -> Array[ActiveReaction]:
	var found: Array[ActiveReaction] = []
	for entry in _stack.active():
		if entry.id == id:
			found.append(entry)
	return found
