class_name BodyMotionTuning
extends Resource
## How a Character's body moves under its Reactions (ADR 0017, GDD Body Animation): the
## shared spring, Idle's bob and breathe, and each Reaction's squash, stretch, swell,
## tremble and sway. Lengths of R are shares of the Character's radius. The shipped values
## are the subtle lane of the reaction-feel prototype (#220). Read-only at runtime.

@export_group("Spring")
## How hard the squash and swell springs pull back to their targets.
@export_range(1.0, 1000.0, 0.1, "or_greater") var spring_stiffness := 140.0
## How fast the squash and swell springs lose speed.
@export_range(0.0, 100.0, 0.1, "or_greater") var spring_damping := 9.0
## The deepest squash, as a share of size along the axis.
@export_range(0.0, 0.9, 0.01) var largest_squash := 0.2
## The longest stretch, as a multiple of [member largest_squash].
@export_range(0.0, 5.0, 0.01) var largest_stretch_multiple := 1.5

@export_group("Idle")
## How far Idle bobs up and down, in R.
@export_range(0.0, 1.0, 0.001) var idle_bob_r := 0.015
## How often Idle bobs, in Hz.
@export_range(0.0, 10.0, 0.01) var idle_bob_hz := 0.35
## How much Idle breathes, as a share of size.
@export_range(0.0, 1.0, 0.001) var idle_breathe := 0.008
## How often Idle breathes, in Hz.
@export_range(0.0, 10.0, 0.01) var idle_breathe_hz := 0.25

@export_group("Hit")
## How fast a strength-1 Hit starts the squash, per second.
@export_range(0.0, 50.0, 0.1) var hit_squash_impulse_per_s := 3.0
## How far a Hit's wobble stretches and squashes, as a share of size.
@export_range(0.0, 1.0, 0.001) var hit_wobble := 0.03
## How often a Hit's wobble swings, in Hz.
@export_range(0.0, 30.0, 0.1) var hit_wobble_hz := 5.0
## How fast a Hit's wobble dies away, per second.
@export_range(0.0, 50.0, 0.1) var hit_wobble_decay_per_s := 5.0

@export_group("Stunned")
## How far Stunned sways, in degrees.
@export_range(0.0, 90.0, 0.1) var stunned_sway_deg := 6.0
## How often Stunned sways, in Hz.
@export_range(0.0, 10.0, 0.01) var stunned_sway_hz := 0.7
## How far Stunned drifts round its circle, in R.
@export_range(0.0, 1.0, 0.001) var stunned_drift_r := 0.03
## How long Stunned's sway takes to fade in, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var stunned_fade_in_s := 0.2
## How long Stunned's sway takes to fade out at its end, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var stunned_fade_out_s := 0.3

@export_group("Pulled and Pulling")
## How far Pulled stretches toward the puller, as a share of size.
@export_range(0.0, 1.0, 0.001) var pulled_stretch := 0.1
## How long Pulled takes to reach its stretch, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var pulled_ease_in_s := 0.1
## How far Pulled trembles, in R.
@export_range(0.0, 1.0, 0.001) var pulled_tremble_r := 0.01
## How far Pulling stretches toward Rubbley, as a share of size.
@export_range(0.0, 1.0, 0.001) var pulling_stretch := 0.06
## How long Pulling takes to reach its stretch, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var pulling_ease_in_s := 0.1
## How far Pulling trembles, in R.
@export_range(0.0, 1.0, 0.001) var pulling_tremble_r := 0.005
## How often Pulled and Pulling pick a new tremble offset, in Hz.
@export_range(0.1, 120.0, 0.1) var pull_tremble_hz := 30.0

@export_group("Pushed")
## How fast Pushed starts its squash, per second.
@export_range(0.0, 50.0, 0.1) var pushed_squash_impulse_per_s := 3.0
## How much squash Pushed holds while it plays, as a share of size.
@export_range(0.0, 1.0, 0.001) var pushed_held_squash := 0.05

@export_group("Captured and Released")
## How far Captured stretches along its path, as a share of size.
@export_range(0.0, 1.0, 0.001) var captured_stretch := 0.1
## How long Captured takes to reach its stretch, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var captured_ease_in_s := 0.05
## How far Released stretches along its velocity at first, as a share of size.
@export_range(0.0, 1.0, 0.001) var released_stretch := 0.18
## How long Released takes to relax its stretch, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var released_relax_s := 0.4

@export_group("Swells")
## How much Orbited swells, as a share of size.
@export_range(0.0, 1.0, 0.001) var orbited_swell := 0.04
## How much Attracting swells, as a share of size.
@export_range(0.0, 1.0, 0.001) var attracting_swell := 0.04
## How far Attracting trembles, in R.
@export_range(0.0, 1.0, 0.001) var attracting_tremble_r := 0.01
## How often Attracting picks a new tremble offset, in Hz.
@export_range(0.1, 120.0, 0.1) var attracting_tremble_hz := 15.0
## How long Attracting's tremble takes to reach full strength, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var attracting_tremble_ramp_s := 0.15
## How much Cast pops, as a share of size.
@export_range(0.0, 1.0, 0.001) var cast_pop := 0.1
## How long Cast holds its pop before letting go, in seconds.
@export_range(0.0, 5.0, 0.01, "or_greater") var cast_pop_hold_s := 0.07
## How much Grow swells, as a share of size.
@export_range(0.0, 1.0, 0.001) var grow_swell := 0.1
## How long Grow takes to reach its swell, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var grow_rise_s := 0.05

@export_group("Tremble")
## How fast a tremble chases its next offset, per second.
@export_range(0.0, 500.0, 0.1) var tremble_chase_per_s := 60.0
## How far a tremble moves up and down, as a share of how far it moves across.
@export_range(0.0, 1.0, 0.01) var tremble_vertical_share := 0.3

@export_group("Spin")
## How far the Spin windup twists against the spin, in degrees.
@export_range(0.0, 180.0, 0.1) var spin_twist_deg := 25.0
## How much the Spin windup squashes, as a share of size.
@export_range(0.0, 1.0, 0.001) var spin_twist_squash := 0.06
## How many turns the Spin release makes.
@export_range(0.0, 10.0, 0.1) var spin_turns := 2.0
## How long the Spin release takes, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var spin_release_s := 0.45
## How long the Spin eases back after its release, in seconds.
@export_range(0.01, 5.0, 0.01, "or_greater") var spin_ease_back_s := 0.15
## How many 60 fps frames the Spin windup brakes for.
@export_range(0, 60) var spin_brake_frames := 2
## How many 60 fps frames the Spin windup twists for.
@export_range(0, 60) var spin_twist_frames := 3
## How many 60 fps frames the Spin windup holds its twist for.
@export_range(0, 60) var spin_hold_frames := 1
