class_name SandboxDamageTrial
extends RefCounted
## PROTOTYPE (ticket 136). Builds the gravity sandbox with Rubbley's collision damage
## taken by a [DamageRule], for the playable scene and the headless trials.

const SANDBOX := preload("res://game/levels/sandbox_level.tscn")


## Returns a fresh sandbox level, not yet in the tree, seeded with [param stage_seed]
## and with Rubbley's damage taken by [param rule].
static func build(rule: DamageRule, stage_seed := 1) -> Level:
	var level := SANDBOX.instantiate() as Level
	level.stage_seed = stage_seed
	level.rubbley_mass = DamageRuleMass.swap_into(level.rubbley_mass, rule)
	return level


## Returns one report line for [param mass]'s hits so far: how many landed, how many took
## Mass, and the Mass taken from debris and from Anchored bodies.
static func summary(mass: DamageRuleMass) -> String:
	var debris := 0
	var debris_hurting := 0
	var anchored := 0
	var anchored_hurting := 0
	for hit in mass.hits:
		if hit.kind == DamageRule.Kind.DEBRIS:
			debris += 1
			debris_hurting += 1 if hit.lost_kg > 0.0 else 0
		elif hit.kind == DamageRule.Kind.ANCHORED:
			anchored += 1
			anchored_hurting += 1 if hit.lost_kg > 0.0 else 0
	const LINE := (
		"debris hits %d (%d hurt, %.2f kg) | Anchored hits %d (%d hurt, %.2f kg) | Mass %.2f kg"
	)
	return LINE % [
		debris,
		debris_hurting,
		mass.lost_to(DamageRule.Kind.DEBRIS),
		anchored,
		anchored_hurting,
		mass.lost_to(DamageRule.Kind.ANCHORED),
		mass.body.mass,
	]
