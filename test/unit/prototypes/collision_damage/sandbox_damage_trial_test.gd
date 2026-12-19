extends SimulationTestSuite
## PROTOTYPE (ticket 136): the five candidate rules in the shipped gravity sandbox, with
## Rubbley left alone for a minute from its launch over three stage seeds. Nobody plays,
## so every hit is one the field deals him. Each run prints its hits, so a run doubles as
## the evidence log. The bands assert directions between rules, not exact Mass (ADR 0018).

const MAIN := 0
const SOFT_DEBRIS := 2
const MIX := 4
const SEEDS: Array[int] = [1, 2, 3]
const RUN_S := 60.0
# gdUnit4's test timeout counts game time, which --fixed-fps makes simulated time. Five
# rules × three seeds × 60 s is 900 s; wall time stays under two minutes.
const TIMEOUT_MS := 1_200_000

var _level: Level


## Frees the sandbox a run left behind.
func after_test() -> void:
	if is_instance_valid(_level):
		_level.free()


## Left alone in the sandbox, Rubbley loses Mass to debris under main; Soft debris and Mix
## cut that loss by more than half. Under the main rule the prototype takes exactly what
## main's [CollisionDamage] would.
@warning_ignore("unused_parameter") # gdUnit4 reads the timeout parameter by name.
# gdlint-ignore-next-line unused-argument
func test_hands_off_rubbley_in_the_sandbox(timeout := TIMEOUT_MS) -> void:
	var rules := DamageRule.candidates()
	var debris_lost_kg: Array[float] = []
	var shipped := preload("res://game/bodies/rubbley/collision_damage_tuning.tres")
	var least_kg := preload("res://game/bodies/rubbley/rubbley_stats.tres").min_mass_kg
	for rule_index in rules.size():
		var total_kg := 0.0
		for stage_seed in SEEDS:
			var mass := await _run(rules[rule_index], stage_seed)
			total_kg += mass.lost_to(DamageRule.Kind.DEBRIS)
			assert_float(mass.body.mass).is_greater(least_kg)
			if rule_index == MAIN:
				for hit in mass.hits:
					assert_float(hit.lost_kg).is_equal_approx(
						CollisionDamage.mass_lost_kg(hit.impulse_n_s, shipped),
						1e-4,
					)
			_level.free()
		debris_lost_kg.append(total_kg)
	assert_float(debris_lost_kg[MAIN]).is_greater(1.0)
	assert_float(debris_lost_kg[SOFT_DEBRIS]).is_less(debris_lost_kg[MAIN] * 0.5)
	assert_float(debris_lost_kg[MIX]).is_less(debris_lost_kg[MAIN] * 0.5)


# Runs the sandbox for [constant RUN_S] under [param rule] and prints what hit Rubbley.
func _run(rule: DamageRule, stage_seed: int) -> DamageRuleMass:
	_level = SandboxDamageTrial.build(rule, stage_seed)
	add_child(_level)
	var mass := _level.rubbley_mass as DamageRuleMass
	await step_seconds(RUN_S)
	print(
		"%s | seed %d | %s"
		% [rule.label.get_slice(":", 0), stage_seed, SandboxDamageTrial.summary(mass)]
	)
	for hit in mass.hits:
		if hit.lost_kg > 0.0:
			print(
				"    %s %.2f kg at %.1f m/s: %.1f N·s, took %.2f kg of %.2f"
				% [
					"debris" if hit.kind == DamageRule.Kind.DEBRIS else "Anchored",
					hit.other_mass_kg,
					hit.closing_m_per_s,
					hit.impulse_n_s,
					hit.lost_kg,
					hit.rubbley_mass_kg,
				]
			)
	return mass
