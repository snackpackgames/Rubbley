extends GdUnitTestSuite
## The shipped Reaction catalogue (ADR 0022): one spec per Reaction, priorities in the
## ADR's order with Deflect directly above Spin (#228), and the faces #60 picked.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")


## Every Reaction has exactly one spec.
func test_every_reaction_has_exactly_one_spec() -> void:
	for id: int in Reaction.Id.values():
		var count := 0
		for spec in CATALOG.specs:
			if spec.reaction == id:
				count += 1
		assert_int(count).override_failure_message("%s has %d specs"
		% [Reaction.Id.keys()[id], count]).is_equal(1)
	assert_int(CATALOG.specs.size()).is_equal(Reaction.Id.size())


## Sorted by descending priority, with ties grouped, the Reactions follow ADR 0022's order,
## then everything else sits at Idle's priority of 0.
func test_priority_order_matches_adr_0022() -> void:
	var expected: Array = [
		[Reaction.Id.BREAK_APART],
		[Reaction.Id.HIT],
		[Reaction.Id.STUNNED],
		[Reaction.Id.DEFLECT],
		[Reaction.Id.SPIN],
		[Reaction.Id.CAST],
		[Reaction.Id.CAPTURED, Reaction.Id.RELEASED],
		[Reaction.Id.PUSHED],
		[Reaction.Id.GROW],
		[Reaction.Id.ATTRACTING, Reaction.Id.PULLED, Reaction.Id.PULLING],
		[Reaction.Id.ORBITED],
	]
	var by_priority: Dictionary[int, Array] = { }
	for spec in CATALOG.specs:
		if spec.priority == 0:
			continue
		if not by_priority.has(spec.priority):
			by_priority[spec.priority] = []
		by_priority[spec.priority].append(spec.reaction)
	var priorities: Array = by_priority.keys()
	priorities.sort()
	priorities.reverse()
	var groups: Array = []
	for priority: int in priorities:
		var group: Array = by_priority[priority]
		group.sort()
		groups.append(group)
	for group: Array in expected:
		group.sort()
	assert_array(groups).is_equal(expected)
	var at_zero: Array = []
	for spec in CATALOG.specs:
		if spec.priority == 0:
			at_zero.append(spec.reaction)
	at_zero.sort()
	assert_array(at_zero).is_equal(
		[
			Reaction.Id.IDLE,
			Reaction.Id.HAPPY,
			Reaction.Id.SAD,
			Reaction.Id.SCARED,
			Reaction.Id.TALKING,
		],
	)


## Deflect shows Happy, and Spin's face settles to Neutral when its release ends.
func test_deflect_shows_happy_and_spin_settles_to_neutral() -> void:
	var deflect := CATALOG.spec(Reaction.Id.DEFLECT)
	assert_int(deflect.expression).is_equal(CharacterExpression.Id.HAPPY)
	var spin := CATALOG.spec(Reaction.Id.SPIN)
	assert_int(spin.expression).is_equal(CharacterExpression.Id.SPIN)
	assert_int(spin.settle_expression).is_equal(CharacterExpression.Id.NEUTRAL)
	assert_float(spin.settle_after_s).is_equal_approx(0.55, 1e-6)
