class_name BodyTuning
extends Resource
## Type-wide physics values for one body type, such as Rubbley, a planet or debris
## (ADR 0017). A placed body that needs other values gets a variant [code].tres[/code].

## The fastest the body may move across the Play Plane, in metres per second.
@export_range(0.1, 100.0, 0.1, "or_greater") var speed_cap_m_per_s := 20.0
## Light linear damping, as the fraction of speed lost per second. It replaces the project default.
@export_range(0.0, 5.0, 0.01) var linear_damp_per_second := 0.1
## Angular damping on the body's spin, per second. It replaces the project default.
@export_range(0.0, 5.0, 0.01) var angular_damp_per_second := 0.5
## The slowest the body starts spinning, round a random axis, in radians per second.
@export_range(0.0, 10.0, 0.01, "or_greater") var min_starting_spin_rad_per_s := 0.0
## The fastest the body starts spinning, round a random axis, in radians per second.
## 0 starts it still.
@export_range(0.0, 10.0, 0.01, "or_greater") var max_starting_spin_rad_per_s := 0.0
## Whether the body uses continuous collision detection, so it can't tunnel through others at speed.
@export var continuous_cd := false
## Whether a heavier body's capture assist can help this body into Orbit (ADR 0006).
@export var capturable := false
## As a primary, the distance in metres inside which a slower, lighter capturable body
## is helped into Orbit round it. 0 captures nothing. Keep it inside the max range.
@export_range(0.0, 100.0, 0.1, "or_greater") var capture_radius_m := 0.0
## The Character's Floating Face. Null for a body that wears none, such as debris.
@export var face: CharacterFace
## How the Character breaks apart. Null for a body that never does, such as debris.
@export var break_apart: BreakApartTuning
