class_name FloatingFaceTuning
extends Resource
## How every Character's Floating Face moves (ADR 0017): blinking, gaze, the look-around,
## and where the face floats off its body. Lengths in R are shares of the body's visual
## radius. The shipped values are #62's lane D and #220's subtle lane. Read-only at runtime.

@export_group("Blink")
## The mean wait between blinks, in seconds. Each wait is half to one and a half times it.
@export_range(0.1, 20.0, 0.01, "or_greater") var blink_mean_s := 2.5

@export_group("Gaze")
## How far the pupils look toward a Reaction's cause, from 0 (centred) to 1.
@export_range(0.0, 1.0, 0.01) var reaction_gaze_reach := 0.8
## How fast the look-around wanders, in radians of its phase per second.
@export_range(0.0, 10.0, 0.01) var look_around_speed := 0.4
## How far the look-around wanders, from 0 (centred) to 1.
@export_range(0.0, 1.0, 0.01) var look_around_reach := 0.3
## How fast gaze eases toward where it looks, per second.
@export_range(0.0, 100.0, 0.1, "or_greater") var gaze_ease_per_s := 18.0
## How fast an unfocused gaze circles, in radians per second.
@export_range(0.0, 30.0, 0.1) var unfocused_rate := 5.0
## How far an unfocused gaze circles, from 0 (centred) to 1.
@export_range(0.0, 1.0, 0.01) var unfocused_reach := 0.5

@export_group("Placement")
## The gap between the body's surface and the face, in R.
@export_range(0.0, 2.0, 0.001) var float_gap_r := 0.25
## The extra lift toward the camera that keeps the face's edge clear of the body, in R.
@export_range(0.0, 1.0, 0.001) var clearance_r := 0.03
## How far the face hovers up and down, in R.
@export_range(0.0, 1.0, 0.001) var hover_r := 0.06
## How often the face hovers, in Hz.
@export_range(0.0, 10.0, 0.01) var hover_hz := 0.6

@export_group("Drift")
## How far the face drifts off the camera's side at most, in degrees.
@export_range(0.0, 45.0, 0.1) var drift_max_deg := 10.0
## How long the drift takes to cover half the way to its target, in seconds.
@export_range(0.001, 2.0, 0.001) var drift_half_life_s := 0.08
## How far away a cause gives a full drift, in metres.
@export_range(0.1, 50.0, 0.1, "or_greater") var drift_look_m := 4.0
## How fast a movement gives a full drift, in m/s.
@export_range(0.1, 50.0, 0.1, "or_greater") var drift_speed_m_per_s := 3.0

@export_group("Bobble")
## How far a tumble tilts the face, in radians per rad/s.
@export_range(0.0, 2.0, 0.001) var bobble_gain := 0.1
## The most a tumble tilts the face toward, in radians.
@export_range(0.0, 3.0, 0.01) var bobble_max_rad := 0.5
## The bobble spring's stiffness, per second squared.
@export_range(1.0, 1000.0, 1.0) var bobble_stiffness := 160.0
## The bobble spring's damping, per second.
@export_range(0.1, 100.0, 0.1) var bobble_damping := 10.0

@export_group("Spin roll")
## How far a Spin's axis must lie along the view for the face to roll, from 0 to 1.
@export_range(0.0, 1.0, 0.01) var spin_roll_min_along_view := 0.25
