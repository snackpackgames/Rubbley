class_name TouchRecogniser
extends RefCounted
## Recognises the touch moves from timestamped touch events (ADRs 0012, 0013). Uses no
## Node and no [Input], so it runs headless.
## [br][br]
## Fingers are allocated as ADR 0013 lays out. A finger going down on its own is a swipe
## candidate. If [member swipe_allowed] allows where it went down, which Move Input
## allows only on Rubbley, it swipes a Spin, a rub on him, once it moves far and fast
## enough, so a pinch away from Rubbley is never read as a rub. A second finger down
## within the second-finger window of a swipe candidate pairs with it instead, while no
## pair is active. The pair is classified once, early, and locked until lift: if the gap
## between the fingers changes first it is a pinch, and if their midpoint moves first it
## is a Nudge. A pinch-in places a Gravity Well and a pinch-out fires Repel, both at the
## moment of classification, aimed at the pinch centre. When either paired finger lifts,
## the pair ends (and with it the Nudge), and the other finger is ignored until it lifts
## too. Any finger down while a pair is active is a swipe candidate only, so a third
## finger on Rubbley can Spin.
## [br][br]
## A swipe candidate that stays within the long-press slop of where it went down for the
## long-press time is a long press, once [method advance] reaches that time, if
## [member long_press_allowed] allows where it went down: it starts Attract aimed there,
## held until it lifts. Only one long press holds at a time. A finger refused, or that
## wanders past the slop first, can still swipe, but never long-presses. Any other
## finger that crosses no threshold stays unclassified.
## [br][br]
## A press on a touch index that is still down means its lift was lost, as when the
## platform drops a touch: the old finger is released first, so nothing it was doing is
## left holding for good.

## A one-finger swipe crossed the swipe thresholds.
signal spin_swiped
## A pair classified as a pinch-in, with its centre [param at] in pixels: a Gravity Well
## is placed there.
signal pinched_in(at: Vector2)
## A pair classified as a pinch-out, with its centre [param at] in pixels: Repel fires.
signal pinched_out(at: Vector2)
## A finger held still long enough, where it went down [param at] in pixels: Attract
## starts, on Rubbley or a glowing body only.
signal long_pressed(at: Vector2)
## The long-pressing finger lifted: Attract ends.
signal long_press_released

## Pixels in half the screen's short side, the unit tuning lengths are fractions of.
## Move Input keeps it in step with the viewport's size.
var unit_px := 1.0
## Whether a finger resting at a point in pixels may long-press there. Move Input allows
## only Rubbley and glowing bodies, so a finger resting on empty space never takes the
## long press from one that lands later.
var long_press_allowed: Callable = func(_at: Vector2) -> bool:
	return true
## Whether a finger going down at a point in pixels may swipe a Spin. Move Input allows
## only Rubbley, so a pinch whose first finger moves fast is never read as a rub.
var swipe_allowed: Callable = func(_at: Vector2) -> bool:
	return true

var _tuning: InputTuning
# Each finger down, by touch index.
var _fingers: Dictionary[int, Finger] = { }
# The two paired fingers, or null when no pair is active.
var _pair: Pair
# The long-pressing finger, or null when none is.
var _long_press: Finger


func _init(tuning: InputTuning) -> void:
	_tuning = tuning


## Records finger [param index] going down at [param position] at [param time_s].
func press(index: int, position: Vector2, time_s: float) -> void:
	if _fingers.has(index):
		release(index)
	var finger := Finger.new(index, position, time_s)
	finger.can_swipe = swipe_allowed.call(position)
	var partner: Finger = null if _pair != null else _partner_for(time_s)
	_fingers[index] = finger
	if partner != null:
		_pair = Pair.new(partner.index, index, partner.position, position)
		partner.role = Finger.Role.PAIRED
		finger.role = Finger.Role.PAIRED


## Records finger [param index] moving to [param position] at [param time_s].
func drag(index: int, position: Vector2, time_s: float) -> void:
	var finger: Finger = _fingers.get(index)
	if finger == null:
		return
	var elapsed := time_s - finger.moved_s
	var travel := finger.position.distance_to(position) / unit_px
	finger.position = position
	finger.moved_s = time_s
	if finger.down_at.distance_to(position) / unit_px > _tuning.long_press_slop:
		finger.long_press_ruled_out = true
	# Fingers move in bursts: a slow stretch restarts the swipe from where it is now.
	if elapsed > 0.0 and travel / elapsed < _tuning.swipe_speed_per_s:
		finger.swipe_from = position
	match finger.role:
		Finger.Role.SWIPE_CANDIDATE:
			var swept := finger.swipe_from.distance_to(position) / unit_px
			if finger.can_swipe and swept >= _tuning.swipe_distance:
				finger.role = Finger.Role.IGNORED
				spin_swiped.emit()
		Finger.Role.PAIRED:
			if _pair.kind == Pair.Kind.UNCLASSIFIED:
				_classify()


## Records finger [param index] lifting. Ends its pair, if it was in one.
func release(index: int) -> void:
	var finger: Finger = _fingers.get(index)
	if finger == null:
		return
	_fingers.erase(index)
	if finger.role == Finger.Role.LONG_PRESS:
		_long_press = null
		long_press_released.emit()
		return
	if finger.role != Finger.Role.PAIRED:
		return
	var other := _pair.second if _pair.first == index else _pair.first
	var other_finger: Finger = _fingers.get(other)
	if other_finger != null:
		other_finger.role = Finger.Role.IGNORED
	_pair = null


## Drops every gesture, emitting nothing, and ignores every finger down until it lifts:
## for a touch cancel or any other interruption. Move Input releases the moves itself.
func drop() -> void:
	_pair = null
	_long_press = null
	for finger: Finger in _fingers.values():
		finger.role = Finger.Role.IGNORED


## Moves the recogniser's clock to [param time_s], so a finger resting without events
## becomes a long press once it has rested long enough. Move Input calls it every tick.
func advance(time_s: float) -> void:
	if _long_press != null:
		return
	for finger: Finger in _fingers.values():
		if (
			finger.role != Finger.Role.SWIPE_CANDIDATE or finger.long_press_ruled_out
			or time_s - finger.down_s < _tuning.long_press_s
		):
			continue
		if not long_press_allowed.call(finger.down_at):
			finger.long_press_ruled_out = true
			continue
		finger.role = Finger.Role.LONG_PRESS
		_long_press = finger
		long_pressed.emit(finger.down_at)
		return


## The Nudge from a two-finger drag in screen terms, x right and y up, length up to 1;
## zero when no pair is Nudging.
func nudge() -> Vector2:
	if _pair == null or _pair.kind != Pair.Kind.NUDGE:
		return Vector2.ZERO
	var moved := (_midpoint() - _pair.start_midpoint) / unit_px / _tuning.nudge_full_drag
	return Vector2(moved.x, -moved.y).limit_length(1.0)


## Whether any finger is down, whatever it is doing.
func has_fingers_down() -> bool:
	return not _fingers.is_empty()


## Whether a long press is holding Attract: from when it was recognised until it lifts.
func is_long_pressing() -> bool:
	return _long_press != null


## Where the long-pressing finger went down, in pixels; zero when
## [method is_long_pressing] is false.
func long_press_point() -> Vector2:
	return _long_press.down_at if is_long_pressing() else Vector2.ZERO


# The most recent swipe candidate still inside the second-finger window at
# [param time_s], or null if there is none. No touch index can stand for "none": on web an
# index is the browser's own identifier, which may be any integer.
func _partner_for(time_s: float) -> Finger:
	var partner: Finger
	var latest := -INF
	for finger: Finger in _fingers.values():
		if finger.role != Finger.Role.SWIPE_CANDIDATE:
			continue
		var since := time_s - finger.down_s
		if since <= _tuning.second_finger_window_s and finger.down_s > latest and since >= 0.0:
			partner = finger
			latest = finger.down_s
	return partner


# Classifies the pair as a pinch or a Nudge once its gap or its midpoint has changed
# enough. If both cross in one move, the one further past its threshold wins.
func _classify() -> void:
	var gap := _fingers[_pair.first].position.distance_to(_fingers[_pair.second].position)
	var gap_change := (gap - _pair.start_gap) / unit_px
	var pinch := absf(gap_change) / _tuning.pinch_distance
	var shift := _midpoint().distance_to(_pair.start_midpoint) / unit_px / _tuning.nudge_distance
	if pinch < 1.0 and shift < 1.0:
		return
	if shift > pinch:
		_pair.kind = Pair.Kind.NUDGE
		return
	if gap_change < 0.0:
		_pair.kind = Pair.Kind.PINCH_IN
		pinched_in.emit(_midpoint())
	else:
		_pair.kind = Pair.Kind.PINCH_OUT
		pinched_out.emit(_midpoint())


func _midpoint() -> Vector2:
	return (_fingers[_pair.first].position + _fingers[_pair.second].position) / 2.0


## One finger on the screen.
class Finger:
	extends RefCounted

	## What the finger is doing.
	enum Role {
		## On its own, and may still swipe a Spin if [member can_swipe], long-press or pair.
		SWIPE_CANDIDATE,
		## One of the active pair.
		PAIRED,
		## Held still long enough to Attract, until it lifts.
		LONG_PRESS,
		## Has done its move, or was left over or dropped: nothing more until it lifts.
		IGNORED,
	}

	## The finger's touch index: any integer, even a negative one.
	var index: int
	## What the finger is doing.
	var role := Role.SWIPE_CANDIDATE
	## Where the finger is now, in pixels.
	var position: Vector2
	## When the finger went down.
	var down_s: float
	## When the finger last moved, or went down.
	var moved_s: float
	## Where the finger last moved slower than a swipe.
	var swipe_from: Vector2
	## Where the finger went down.
	var down_at: Vector2
	## Whether the finger went down where it may swipe a Spin: on Rubbley.
	var can_swipe := true
	## Whether the finger has moved past the long-press slop, or was refused a long
	## press, so it can't long-press.
	var long_press_ruled_out := false


	func _init(touch_index: int, at: Vector2, at_time_s: float) -> void:
		index = touch_index
		position = at
		down_s = at_time_s
		moved_s = at_time_s
		swipe_from = at
		down_at = at


## Two fingers classified together as a pinch or a Nudge.
class Pair:
	extends RefCounted

	## What the pair was classified as.
	enum Kind {
		## Neither threshold crossed yet.
		UNCLASSIFIED,
		## The gap closed first: a Gravity Well.
		PINCH_IN,
		## The gap opened first: Repel.
		PINCH_OUT,
		## The midpoint moved first.
		NUDGE,
	}

	## What the pair was classified as.
	var kind := Kind.UNCLASSIFIED
	## The first finger's touch index.
	var first: int
	## The second finger's touch index.
	var second: int
	## The gap between the fingers when they paired, in pixels.
	var start_gap: float
	## The fingers' midpoint when they paired, in pixels.
	var start_midpoint: Vector2


	func _init(first_index: int, second_index: int, first_at: Vector2, second_at: Vector2) -> void:
		first = first_index
		second = second_index
		start_gap = first_at.distance_to(second_at)
		start_midpoint = (first_at + second_at) / 2.0
