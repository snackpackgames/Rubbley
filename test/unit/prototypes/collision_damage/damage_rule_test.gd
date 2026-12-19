extends GdUnitTestSuite
## PROTOTYPE (ticket 136): the five candidate collision damage rules on a table of
## typical hits. Each hit is Rubbley at rest struck by debris, or Rubbley flying into an
## Anchored planet. The table test prints the share of his Mass each rule takes, so a run
## doubles as the evidence log.

const TOLERANCE := 1e-4
const MAIN := 0
const SIZED := 1
const SOFT_DEBRIS := 2
const HARD_ANCHORS := 3
const MIX := 4
## The sandbox planets' mass, in kg.
const PLANET_KG := 250.0
## Debris hits: Rubbley's Mass, the piece's mass and their closing speed. Pieces weigh
## 0.1 to 2 kg; orbiting pieces meet Rubbley head-on at 20 to 30 m/s in the sandbox.
const DEBRIS_HITS: Array[Vector3] = [
	Vector3(10, 0.1, 25),
	Vector3(10, 0.5, 10),
	Vector3(10, 0.5, 25),
	Vector3(10, 1, 10),
	Vector3(10, 1, 25),
	Vector3(10, 2, 10),
	Vector3(10, 2, 25),
	Vector3(3, 1, 25),
	Vector3(25, 1, 25),
	Vector3(50, 2, 25),
]
## Anchored hits: Rubbley's Mass and his speed into the planet. 1 m/s is the regrazing
## of a captured Rubbley; 12 m/s is the sandbox launch; 20 m/s his speed cap.
const ANCHORED_HITS: Array[Vector2] = [
	Vector2(10, 1),
	Vector2(10, 6),
	Vector2(10, 12),
	Vector2(10, 20),
	Vector2(3, 12),
	Vector2(50, 6),
]

var _rules := DamageRule.candidates()


## With its defaults, a rule is main's: the same Mass as [CollisionDamage] for any hit.
func test_the_default_rule_is_mains() -> void:
	var tuning := CollisionDamageTuning.new()
	var rule := DamageRule.new()
	for impulse: float in [0.0, 4.9, 5.0, 12.0, 60.0, 400.0]:
		for kind: DamageRule.Kind in [DamageRule.Kind.DEBRIS, DamageRule.Kind.ANCHORED]:
			assert_float(rule.mass_lost_kg(impulse, 10.0, kind)).is_equal_approx(
				CollisionDamage.mass_lost_kg(impulse, tuning),
				TOLERANCE,
			)


## Debris, frozen bodies and other bodies are told apart.
func test_kinds_are_told_apart() -> void:
	var debris := RigidBody3D.new()
	debris.add_to_group(RubbleyMass.DEBRIS_GROUP)
	var anchored := RigidBody3D.new()
	anchored.freeze = true
	var loose := RigidBody3D.new()
	assert_int(DamageRule.kind_of(debris)).is_equal(DamageRule.Kind.DEBRIS)
	assert_int(DamageRule.kind_of(anchored)).is_equal(DamageRule.Kind.ANCHORED)
	assert_int(DamageRule.kind_of(loose)).is_equal(DamageRule.Kind.FREE_BODY)
	for body: RigidBody3D in [debris, anchored, loose]:
		body.free()


## Prints the share of Rubbley's Mass each rule takes for every hit in the table, and
## checks what each knob does to it.
func test_the_hit_table() -> void:
	var header := "| Hit | Impulse | " + " | ".join(
		_rules.map(
			func(rule: DamageRule) -> String:
				return rule.label.get_slice(":", 0),
		)
	) + " |"
	var lines: Array[String] = [header, "|---|---|---|---|---|---|---|"]
	for hit in DEBRIS_HITS:
		var impulse := _debris_impulse(hit)
		lines.append(
			"| %.1f kg debris at %d m/s into %d kg | %.1f N·s | %s |"
			% [hit.y, hit.z, hit.x, impulse, _shares(impulse, hit.x, DamageRule.Kind.DEBRIS)],
		)
	for hit in ANCHORED_HITS:
		var impulse := hit.x * hit.y
		lines.append(
			"| %d kg into a planet at %d m/s | %.1f N·s | %s |"
			% [hit.x, hit.y, impulse, _shares(impulse, hit.x, DamageRule.Kind.ANCHORED)],
		)
	print("\n".join(lines))

	# Main takes over a third of a 10 kg Rubbley for the sandbox's own launch speed.
	assert_float(_share(MAIN, 120.0, 10.0, DamageRule.Kind.ANCHORED)).is_greater(0.33)
	# Sized: a 50 kg Rubbley takes about half what main takes from a 2 kg piece...
	var big_hit := _debris_impulse(Vector3(50, 2, 25))
	assert_float(_share(SIZED, big_hit, 50.0, DamageRule.Kind.DEBRIS)).is_less(
		_share(MAIN, big_hit, 50.0, DamageRule.Kind.DEBRIS) * 0.6,
	)
	# ...but a 3 kg Rubbley takes more from the same 1 kg piece than under main.
	var small_hit := _debris_impulse(Vector3(3, 1, 25))
	assert_float(_share(SIZED, small_hit, 3.0, DamageRule.Kind.DEBRIS)).is_greater(
		_share(MAIN, small_hit, 3.0, DamageRule.Kind.DEBRIS),
	)
	# Soft debris more than halves a hard debris hit and leaves planets alone.
	var hard_debris := _debris_impulse(Vector3(10, 2, 25))
	assert_float(_share(SOFT_DEBRIS, hard_debris, 10.0, DamageRule.Kind.DEBRIS)).is_less(
		_share(MAIN, hard_debris, 10.0, DamageRule.Kind.DEBRIS) * 0.5,
	)
	assert_float(_share(SOFT_DEBRIS, 60.0, 10.0, DamageRule.Kind.ANCHORED)).is_equal(
		_share(MAIN, 60.0, 10.0, DamageRule.Kind.ANCHORED),
	)
	# Hard anchors takes half as much again from a planet hit.
	assert_float(_share(HARD_ANCHORS, 60.0, 10.0, DamageRule.Kind.ANCHORED)).is_equal_approx(
		1.5 * _share(MAIN, 60.0, 10.0, DamageRule.Kind.ANCHORED),
		TOLERANCE,
	)
	# A planet hit costs about the same share of Mass at any size under every rule: the
	# impulse already grows with Rubbley's Mass.
	for rule_index in _rules.size():
		assert_float(_share(rule_index, 300.0, 50.0, DamageRule.Kind.ANCHORED)).is_equal_approx(
			_share(rule_index, 60.0, 10.0, DamageRule.Kind.ANCHORED),
			0.02,
		)


# The impulse of [param hit] (Rubbley's Mass, the piece's mass, closing speed): Rubbley at
# rest, the piece flying straight at him.
func _debris_impulse(hit: Vector3) -> float:
	return CollisionDamage.hit_impulse_n_s(
		Vector3.ZERO,
		Vector3.ZERO,
		hit.x,
		Vector3(2, 0, 0),
		Vector3(-hit.z, 0, 0),
		hit.y,
		false,
	)


# The share of a Rubbley of [param mass_kg] that rule [param rule_index] takes.
func _share(rule_index: int, impulse: float, mass_kg: float, kind: DamageRule.Kind) -> float:
	return _rules[rule_index].mass_lost_kg(impulse, mass_kg, kind) / mass_kg


# One table row's cells: each rule's share of [param mass_kg] as a percentage.
func _shares(impulse: float, mass_kg: float, kind: DamageRule.Kind) -> String:
	var cells: Array[String] = []
	for rule_index in _rules.size():
		cells.append("%.1f %%" % (100.0 * _share(rule_index, impulse, mass_kg, kind)))
	return " | ".join(cells)
