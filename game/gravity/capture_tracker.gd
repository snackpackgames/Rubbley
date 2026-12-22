class_name CaptureTracker
extends RefCounted
## Follows one capturable body's Capture (ADR 0018, #224) and says when it was
## Captured, Released or Orbited. Captured is the tick the capture assist first takes
## hold, Released the tick the body leaves the Orbit bound (a multiple of the
## primary's Capture Radius), and Orbited the tick the [Orbit] predicate first holds
## during that Capture. [GravitySystem] keeps one per capturable [GravityBody] and
## feeds it every tick.

## What happened to the body this tick.
enum Event {
	## Nothing changed.
	NONE,
	## The capture assist took hold of the body for a new primary.
	CAPTURED,
	## The body left the Orbit bound round its primary, which is now forgotten.
	RELEASED,
	## The body completed its first Orbit of this Capture.
	ORBITED,
}

var _tuning: GravityTuning
var _primary: Variant = null
var _capture_radius_m := 0.0
var _orbit: Orbit
var _orbited := false


func _init(tuning: GravityTuning) -> void:
	_tuning = tuning


## Records this tick and returns what happened. [param engaged_primary] keys the
## primary the capture assist engaged this tick, or is null. While the body is
## captured, [param primary_capture_radius_m] and [param offset_to_current] are for
## the primary it is captured by ([method current_primary]); otherwise for
## [param engaged_primary]. The offset is the body's position minus the primary's.
## A different primary engaging a captured body is ignored until it is Released.
func track(
	engaged_primary: Variant,
	primary_capture_radius_m: float,
	offset_to_current: Vector3,
) -> Event:
	if _primary == null:
		if engaged_primary == null:
			return Event.NONE
		_primary = engaged_primary
		_capture_radius_m = primary_capture_radius_m
		_orbit = Orbit.new(_tuning, _capture_radius_m)
		_orbited = false
		_orbit.track(offset_to_current)
		return Event.CAPTURED

	var on_plane := Vector3(offset_to_current.x, 0.0, offset_to_current.z)
	if on_plane.length() > _capture_radius_m * _tuning.orbit_radius_multiple:
		_primary = null
		_orbit = null
		return Event.RELEASED
	_orbit.track(offset_to_current)
	if not _orbited and _orbit.is_in_orbit():
		_orbited = true
		return Event.ORBITED
	return Event.NONE


## The primary the body is captured by, or null.
func current_primary() -> Variant:
	return _primary
