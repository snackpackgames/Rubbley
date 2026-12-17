class_name DamageRuleMass
extends RubbleyMass
## PROTOTYPE (ticket 136). [RubbleyMass] with its collision damage taken by a
## [DamageRule] instead of [CollisionDamageTuning], and every hit logged, hurting or
## not. Absorbing and Spin's shield work as on main. Swap it onto a Rubbley's Mass node
## with [method swap_into] before the node enters the tree.

## A hit landed on Rubbley, whether it took Mass or not.
signal hit_landed(hit: Hit)

## The rule that decides how much Mass a hit takes.
var rule: DamageRule
## Every hit since the scene started.
var hits: Array[Hit] = []


## Turns [param mass], a Rubbley's Mass node not yet in the tree, into a
## [DamageRuleMass] using [param with_rule], keeping its wiring. Returns it.
static func swap_into(mass: RubbleyMass, with_rule: DamageRule) -> DamageRuleMass:
	assert(not mass.is_inside_tree(), "swap %s before it enters the tree" % mass.name)
	var wiring := { }
	for property: StringName in [
		&"damage_tuning",
		&"live_stats",
		&"body",
		&"collider",
		&"mesh",
		&"moves",
		&"spin",
	]:
		wiring[property] = mass.get(property)
	mass.set_script(DamageRuleMass)
	for property: StringName in wiring:
		mass.set(property, wiring[property])
	var swapped := mass as DamageRuleMass
	swapped.rule = with_rule
	return swapped


## Returns the Mass taken by hits of [param kind], in kg.
func lost_to(kind: DamageRule.Kind) -> float:
	var total := 0.0
	for hit in hits:
		if hit.kind == kind:
			total += hit.lost_kg
	return total


func _on_body_entered(other: Node) -> void:
	var other_body := other as RigidBody3D
	if other_body == null or other_body.is_queued_for_deletion():
		return
	if moves.is_attracting_self() and _absorb_if_debris(other_body):
		return
	if spin.is_spinning():
		return
	var rubbley_velocity := _velocity_before(body)
	var other_velocity := _velocity_before(other_body)
	var hit := Hit.new()
	hit.kind = DamageRule.kind_of(other_body)
	hit.rubbley_mass_kg = body.mass
	hit.other_mass_kg = other_body.mass
	hit.impulse_n_s = CollisionDamage.hit_impulse_n_s(
		body.global_position,
		rubbley_velocity,
		body.mass,
		other_body.global_position,
		other_velocity,
		other_body.mass,
		other_body.freeze,
	)
	var toward := other_body.global_position - body.global_position
	toward.y = 0.0
	if not toward.is_zero_approx():
		hit.closing_m_per_s = maxf(
			(rubbley_velocity - other_velocity).dot(toward.normalized()),
			0.0,
		)
	var lost_kg := rule.mass_lost_kg(hit.impulse_n_s, body.mass, hit.kind)
	if lost_kg > 0.0:
		var before_kg := body.mass
		_set_mass(body.mass - lost_kg)
		hit.lost_kg = before_kg - body.mass
		hurt.emit(hit.lost_kg)
	hits.append(hit)
	hit_landed.emit(hit)


## One hit on Rubbley.
class Hit:
	## What he hit.
	var kind: DamageRule.Kind
	## The hit's impulse, in N·s.
	var impulse_n_s := 0.0
	## His Mass before the hit, in kg.
	var rubbley_mass_kg := 0.0
	## The other body's mass, in kg.
	var other_mass_kg := 0.0
	## The closing speed along the line between them, in m/s.
	var closing_m_per_s := 0.0
	## The Mass the hit took, in kg, after his least Mass.
	var lost_kg := 0.0
