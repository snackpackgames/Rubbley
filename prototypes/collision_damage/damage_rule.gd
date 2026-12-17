class_name DamageRule
extends Resource
## PROTOTYPE (ticket 136). A candidate collision damage rule: main's [CollisionDamage]
## rule plus three knobs the ticket asks about. The safe impulse can scale with
## Rubbley's Mass, debris can get its own safe impulse, and each kind of body Rubbley hits
## can take a different share of the Mass the rule gives. The impulse is always main's
## [method CollisionDamage.hit_impulse_n_s].

## What Rubbley hit.
enum Kind {
	## A body in the debris group.
	DEBRIS,
	## A free Celestial Body that isn't debris (a loose planet, later an enemy).
	FREE_BODY,
	## A frozen body: an Anchored planet. Rubbley takes his whole momentum into it.
	ANCHORED,
}

## The name shown in the playable sandbox and the trial reports.
@export var label := ""
## The hardest hit that takes nothing, in N·s, at [member reference_mass_kg].
@export var safe_impulse_n_s := 5.0
## The Mass a hit takes per N·s past the safe impulse, in kg.
@export var mass_lost_kg_per_n_s := 0.03
## When on, the safe impulse grows in proportion to Rubbley's Mass, so a bigger Rubbley
## shrugs off harder hits: [member safe_impulse_n_s] × Mass ÷ [member reference_mass_kg].
@export var safe_scales_with_mass := false
## The Mass at which the safe impulse is [member safe_impulse_n_s]: Rubbley's starting
## Mass.
@export var reference_mass_kg := 10.0
## Multiplies the safe impulse for a debris hit.
@export var debris_safe_multiple := 1.0
## Multiplies the Mass a debris hit takes.
@export var debris_loss_multiple := 1.0
## Multiplies the Mass a free Celestial Body's hit takes.
@export var free_body_loss_multiple := 1.0
## Multiplies the Mass an Anchored body's hit takes.
@export var anchored_loss_multiple := 1.0


## Returns the five candidates the prototype compares, in the order the sandbox's 1 to 5
## keys pick them.
static func candidates() -> Array[DamageRule]:
	var main := DamageRule.new()
	main.label = "Main: 5 N·s safe, 0.03 kg per N·s past it"

	var sized := DamageRule.new()
	sized.label = "Sized: safe impulse grows with Mass (0.5 N·s per kg)"
	sized.safe_scales_with_mass = true

	var soft_debris := DamageRule.new()
	soft_debris.label = "Soft debris: debris safe to 10 N·s and takes half"
	soft_debris.debris_safe_multiple = 2.0
	soft_debris.debris_loss_multiple = 0.5

	var hard_anchors := DamageRule.new()
	hard_anchors.label = "Hard anchors: Anchored bodies take 1.5 ×"
	hard_anchors.anchored_loss_multiple = 1.5

	var mix := DamageRule.new()
	mix.label = "Mix: Sized + Soft debris + Hard anchors"
	mix.safe_scales_with_mass = true
	mix.debris_safe_multiple = 2.0
	mix.debris_loss_multiple = 0.5
	mix.anchored_loss_multiple = 1.5

	return [main, sized, soft_debris, hard_anchors, mix]


## Returns which [enum Kind] [param other] is.
static func kind_of(other: RigidBody3D) -> Kind:
	if other.is_in_group(RubbleyMass.DEBRIS_GROUP):
		return Kind.DEBRIS
	if other.freeze:
		return Kind.ANCHORED
	return Kind.FREE_BODY


## Returns the safe impulse in N·s for a hit of [param kind] on a Rubbley of
## [param rubbley_mass_kg].
func safe_impulse_for(rubbley_mass_kg: float, kind: Kind) -> float:
	var safe := safe_impulse_n_s
	if safe_scales_with_mass:
		safe *= rubbley_mass_kg / reference_mass_kg
	if kind == Kind.DEBRIS:
		safe *= debris_safe_multiple
	return safe


## Returns the Mass in kg a hit of [param impulse_n_s] from a body of [param kind] takes
## from a Rubbley of [param rubbley_mass_kg], before his least Mass is applied.
func mass_lost_kg(impulse_n_s: float, rubbley_mass_kg: float, kind: Kind) -> float:
	var past := maxf(impulse_n_s - safe_impulse_for(rubbley_mass_kg, kind), 0.0)
	return past * mass_lost_kg_per_n_s * _loss_multiple(kind)


func _loss_multiple(kind: Kind) -> float:
	match kind:
		Kind.DEBRIS:
			return debris_loss_multiple
		Kind.ANCHORED:
			return anchored_loss_multiple
	return free_body_loss_multiple
