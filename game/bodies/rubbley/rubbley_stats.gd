class_name RubbleyStats
extends Resource
## Rubbley's numbers that advancement can change (ADR 0017): his Mass limits and size, his
## Stamina, what each move costs and his Gravega values. Read-only at runtime:
## [RubbleyStatsBuilder] folds Stat Modifiers over a copy.

## Every Stat a [StatModifier] can change, one per field below. Adding a Stat means adding
## its field, its entry here and its arm in [RubbleyStatsBuilder].
enum Stat {
	STARTING_MASS_KG,
	MIN_MASS_KG,
	MAX_MASS_KG,
	STAMINA_MAX,
	STAMINA_REGEN_PER_SECOND,
	STAMINA_REGEN_DELAY_S,
	ATTRACT_SELF_DRAIN_PER_SECOND,
	ATTRACT_CELESTIAL_DRAIN_PER_SECOND,
	GRAVITY_WELL_COST,
	REPEL_COST,
	REPEL_PULSE_COST,
	SPIN_COST,
	ATTRACT_SELF_MULTIPLIER,
	ATTRACT_SELF_PASSIVE_MULTIPLIER,
	ATTRACT_CELESTIAL_MULTIPLIER,
	GRAVITY_WELL_STRENGTH_M_PER_S2,
	GRAVITY_WELL_RADIUS_M,
	GRAVITY_WELL_DURATION_S,
	GRAVITY_WELL_FADE_S,
	REPEL_PULSE_SPEED_M_PER_S,
	REPEL_PULSE_RADIUS_M,
	REPEL_PULSE_STUN_S,
	GRAVITY_RIPPLE_SPEED_M_PER_S,
	GRAVITY_RIPPLE_RADIUS_M,
	RADIAL_REPEL_REFERENCE_MASS_KG,
	RADIAL_REPEL_MASS_FALLOFF,
	TARGETED_REPEL_IMPULSE_N_S,
}

## Rubbley's Mass when a level starts, in kg: his health, his gravitational weight and,
## through [member mass_to_radius_m], his size. Held inside the min–max.
@export_range(0.1, 1000.0, 0.1, "or_greater") var starting_mass_kg := 10.0
## The least Mass collisions can leave Rubbley with, in kg.
@export_range(0.1, 1000.0, 0.1, "or_greater") var min_mass_kg := 2.0
## The most Mass absorbing debris can give Rubbley, in kg.
@export_range(0.1, 1000.0, 0.1, "or_greater") var max_mass_kg := 100.0
## Rubbley's radius in metres, for his Mass in kg along the curve's domain: his collider
## and his mesh both take it, and the camera zooms out to keep it in view (ADR 0007).
## Shipped as the square root of Mass, density by area on the Play Plane, so growth shows
## more than a cube root would. It must only ever rise. Stat Modifiers can't change it.
@export var mass_to_radius_m: Curve

## The most Stamina Rubbley can hold. Every move draws on this one pool.
@export_range(1.0, 1000.0, 0.1, "or_greater") var stamina_max := 100.0
## How fast Stamina refills while no move uses it, per second.
@export_range(0.0, 1000.0, 0.1, "or_greater") var stamina_regen_per_second := 25.0
## How long after a move last used Stamina before it starts to refill, in seconds.
@export_range(0.0, 10.0, 0.01, "or_greater") var stamina_regen_delay_s := 0.0
## The Stamina Attract on self drains per second while held.
@export_range(0.0, 1000.0, 0.1, "or_greater") var attract_self_drain_per_second := 20.0
## The Stamina a Targeted Attract on a glowing Celestial Body drains per second while
## held. Lower than on self (GDD).
@export_range(0.0, 1000.0, 0.1, "or_greater") var attract_celestial_drain_per_second := 10.0
## The Stamina a Gravity Well costs. Under half the max, so two can be placed in quick
## succession from a full pool, but not a third.
@export_range(0.0, 1000.0, 0.1, "or_greater") var gravity_well_cost := 35.0
## The Stamina a Targeted Repel or a Gravity Ripple costs.
@export_range(0.0, 1000.0, 0.1, "or_greater") var repel_cost := 15.0
## The Stamina a Repel Pulse costs.
@export_range(0.0, 1000.0, 0.1, "or_greater") var repel_pulse_cost := 25.0
## The Stamina one Spin costs. A Spin its lockout refuses costs nothing.
@export_range(0.0, 1000.0, 0.1, "or_greater") var spin_cost := 10.0

## The Gravega multiplier on every pair Rubbley is in while he Attracts on self.
@export_range(1.0, 10.0, 0.01, "or_greater") var attract_self_multiplier := 3.0
## Extra Gravega multiplier on Passive Bodies (Debris, Materials, small enemies) while
## Rubbley Attracts on self, on top of [member attract_self_multiplier], so he pulls
## collectibles in without pulling harder on Celestial Bodies.
@export_range(1.0, 50.0, 0.1, "or_greater") var attract_self_passive_multiplier := 12.0
## The Gravega multiplier on Rubbley's pair with a glowing Celestial Body while he
## Attracts it. The body's other pairs keep their pull.
@export_range(1.0, 10.0, 0.01, "or_greater") var attract_celestial_multiplier := 2.0
## How hard a Gravity Well pulls at its centre, in m/s². The pull falls off to nothing
## at its edge. Strong enough to fling Rubbley through, which can leave him nearly
## stopped against Drift for a while after it ends (ADR 0018).
@export_range(0.0, 200.0, 0.1, "or_greater") var gravity_well_strength_m_per_s2 := 50.0
## How far a Gravity Well reaches, in metres.
@export_range(0.1, 100.0, 0.1, "or_greater") var gravity_well_radius_m := 20.0
## How long a Gravity Well pulls at full strength, in seconds.
@export_range(0.1, 30.0, 0.1, "or_greater") var gravity_well_duration_s := 3.0
## How long a Gravity Well's pull then takes to fade to nothing, in seconds.
@export_range(0.0, 30.0, 0.1, "or_greater") var gravity_well_fade_s := 0.0
## The speed change a Repel Pulse gives a body at Rubbley's centre, in m/s, falling off
## to nothing at its radius; bodies past the reference mass take less. The controller-aim
## prototype's 800 px/s.
@export_range(0.0, 100.0, 0.1, "or_greater") var repel_pulse_speed_m_per_s := 36.4
## How far a Repel Pulse reaches from Rubbley, in metres. The prototype's 380 px.
@export_range(0.1, 100.0, 0.1, "or_greater") var repel_pulse_radius_m := 17.3
## How long a Repel Pulse stuns what it reaches, in seconds.
@export_range(0.0, 10.0, 0.01, "or_greater") var repel_pulse_stun_s := 1.5
## The speed change a Gravity Ripple gives a body at its centre, in m/s, Rubbley's
## included, falling off to nothing at its radius; bodies past the reference mass take
## less. Weaker than a Repel Pulse.
@export_range(0.0, 100.0, 0.1, "or_greater") var gravity_ripple_speed_m_per_s := 27.3
## How far a Gravity Ripple reaches, in metres.
@export_range(0.1, 100.0, 0.1, "or_greater") var gravity_ripple_radius_m := 17.3
## The heaviest a body can be and still take a Repel Pulse's or Gravity Ripple's whole
## speed change, in kg. Heavier bodies take less, by [member radial_repel_mass_falloff].
## Five times Rubbley's 10 kg, so debris, Rubbley and small planets all take the whole push.
@export_range(0.1, 1000.0, 0.1, "or_greater") var radial_repel_reference_mass_kg := 50.0
## How fast a heavier body's share of a radial push shrinks: (reference ÷ mass) to this.
## 0 pushes every body alike, as in the prototype; 1 gives bodies past the reference mass
## the same impulse. At 0.5 a 400 kg planet takes about a third, picked from recorded
## variants as moving heavy planets noticeably but slowly.
@export_range(0.0, 2.0, 0.01, "or_greater") var radial_repel_mass_falloff := 0.5
## The impulse a Targeted Repel pushes Rubbley and its target apart with, in N·s; each moves
## by it divided by its own mass. The prototype's 550 px/s slingshot on Rubbley's 10 kg.
@export_range(0.0, 2000.0, 1.0, "or_greater") var targeted_repel_impulse_n_s := 250.0
