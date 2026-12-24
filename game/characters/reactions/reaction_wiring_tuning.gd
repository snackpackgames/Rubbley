class_name ReactionWiringTuning
extends Resource
## The numbers a Character's Reaction wiring reads (ADR 0017, ADR 0022): how far Idle looks
## for a closing body, and how contact speed turns into Hit (#220, #224). Read-only at
## runtime.

## How far Idle's gaze reaches, in metres, measured surface to surface (#224).
@export_range(0.0, 50.0, 0.1, "or_greater") var idle_gaze_range_m := 8.0
## The slowest contact that plays Hit, in m/s. Slower contacts play nothing (#220).
@export_range(0.0, 10.0, 0.1, "or_greater") var hit_min_speed_m_per_s := 1.0
## The contact speed that plays Hit at full strength, in m/s (#220).
@export_range(0.1, 50.0, 0.1, "or_greater") var hit_full_speed_m_per_s := 10.0


## Hit's strength for a contact at [param speed_m_per_s]: speed over full speed, at most 1.
func hit_strength(speed_m_per_s: float) -> float:
	return minf(speed_m_per_s / hit_full_speed_m_per_s, 1.0)
