class_name TrailHistory
extends RefCounted
## PROTOTYPE (ticket 129). The last positions one body passed through, one sample per
## physics tick, in a ring buffer. Every renderer in this prototype reads it.
##
## A sample further than [member max_step_m] from the one before starts a new run, so a
## teleport leaves a gap instead of a stray segment across the stage. [method cut] does
## the same on purpose, for game code that knows it moved a body. A body that is gone
## pushes gaps ([method push_gap]), so its trail drains away over one lifetime.

## A sample slot nothing has been written to, or a gap.
const EMPTY := 0
## A sample joined to the one before it by a segment.
const JOINED := 1
## A sample that starts a new run: no segment to the one before it.
const STARTS_RUN := 2

## How many samples the trail keeps: its lifetime in physics ticks.
var capacity: int
## The furthest a body can move in one tick and stay joined, in metres.
var max_step_m: float

var _positions := PackedVector3Array()
var _flags := PackedByteArray()
## The ring index of the newest sample, or -1 before the first.
var _head := -1
var _cut_next := false


## Makes an empty trail of [param sample_count] samples that splits on any step longer
## than [param step_limit_m].
func _init(sample_count: int, step_limit_m: float) -> void:
	assert(sample_count >= 2, "A trail needs at least two samples")
	capacity = sample_count
	max_step_m = step_limit_m
	_positions.resize(capacity)
	_flags.resize(capacity)


## Adds this tick's [param position] as the newest sample.
func push(position: Vector3) -> void:
	var flag := JOINED
	var previous := _flags[_head] if _head >= 0 else EMPTY
	if _cut_next or previous == EMPTY:
		flag = STARTS_RUN
	elif position.distance_to(_positions[_head]) > max_step_m:
		flag = STARTS_RUN
	_cut_next = false
	_advance(position, flag)


## Adds an empty sample for this tick: the body is gone, or hidden.
func push_gap() -> void:
	_advance(Vector3.ZERO, EMPTY)


## Starts a new run at the next sample: call it when a body is moved on purpose.
func cut() -> void:
	_cut_next = true


## Whether no sample is left: a gone body's trail has drained away.
func is_drained() -> bool:
	return not _flags.has(JOINED) and not _flags.has(STARTS_RUN)


## The ring index of the newest sample, or -1 before the first push.
func head() -> int:
	return _head


## The sample [param steps_back] ticks before the newest, as its position.
func position_back(steps_back: int) -> Vector3:
	return _positions[_index_back(steps_back)]


## The flag ([constant EMPTY], [constant JOINED] or [constant STARTS_RUN]) of the sample
## [param steps_back] ticks before the newest.
func flag_back(steps_back: int) -> int:
	if _head < 0:
		return EMPTY
	return _flags[_index_back(steps_back)]


## The trail's unbroken runs, newest first. Each run's points go from newest to oldest,
## with ages from 0 (this tick) towards 1 (one lifetime ago). A run of one point has no
## segment and is left out. [param live_head], if finite, is added in front of the newest
## run at age 0, so the trail meets a body drawn between physics ticks.
func runs(live_head := Vector3.INF) -> Array[Run]:
	var found: Array[Run] = []
	var run := Run.new()
	if live_head.is_finite() and flag_back(0) != EMPTY:
		run.add(live_head, 0.0)
	for steps_back in capacity:
		var flag := flag_back(steps_back)
		if flag == EMPTY:
			_keep(found, run)
			run = Run.new()
			continue
		run.add(position_back(steps_back), float(steps_back + 1) / capacity)
		if flag == STARTS_RUN:
			_keep(found, run)
			run = Run.new()
	_keep(found, run)
	return found


func _advance(position: Vector3, flag: int) -> void:
	_head = (_head + 1) % capacity
	_positions[_head] = position
	_flags[_head] = flag


func _index_back(steps_back: int) -> int:
	return posmod(_head - steps_back, capacity)


static func _keep(found: Array[Run], run: Run) -> void:
	if run.points.size() >= 2:
		found.append(run)


## One unbroken stretch of a trail, newest point first.
class Run:
	extends RefCounted

	## Positions from newest to oldest.
	var points := PackedVector3Array()
	## Each point's age from 0 (newest) to 1 (one lifetime old).
	var ages := PackedFloat32Array()

	## Appends an older point.
	func add(point: Vector3, age: float) -> void:
		points.append(point)
		ages.append(age)
