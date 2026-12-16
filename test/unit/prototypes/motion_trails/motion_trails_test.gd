extends SimulationTestSuite
## PROTOTYPE (ticket 129): tracking, freed bodies and switching technique, plus a
## headless CPU benchmark of every technique with 60 bodies (printed, not asserted).

const BENCH_BODIES := 60
const BENCH_TICKS := 300


## A freed body's trail drains away over one lifetime, then the trail is dropped.
func test_a_freed_body_lingers_for_one_lifetime() -> void:
	var trails := _trails(MotionTrails.Technique.BATCHED)
	var body := _body()
	trails.track(body, Color.WHITE)
	await step_seconds(0.5)
	body.free()
	await step_seconds(0.5)
	assert_int(trails.trail_count()).is_equal(1)
	# One lifetime (1 s) of gaps after the free, plus a tick for the drop.
	await step_seconds(0.6)
	assert_int(trails.trail_count()).is_equal(0)


## Without lingering, a freed body's trail goes on the next tick.
func test_without_lingering_a_freed_body_drops_at_once() -> void:
	var trails := _trails(MotionTrails.Technique.SHADER_RING)
	trails.linger_when_gone = false
	var body := _body()
	trails.track(body, Color.WHITE)
	await step_seconds(0.2)
	body.free()
	await step_seconds(2.0 / Engine.physics_ticks_per_second)
	assert_int(trails.trail_count()).is_equal(0)


## Switching technique keeps every live body tracked.
func test_switching_technique_keeps_every_body() -> void:
	var trails := _trails(MotionTrails.Technique.LINES)
	for _i in 3:
		trails.track(_body(), Color.WHITE)
	for technique: MotionTrails.Technique in MotionTrails.Technique.values():
		trails.technique = technique
		await step_seconds(0.1)
		assert_int(trails.trail_count()).is_equal(3)
	for child in get_children():
		if child is Node3D and child != trails:
			child.free()


## Not a gate: prints each technique's CPU cost per tick with 60 bodies on circles.
## Headless, so it measures GDScript and engine-side mesh building, not the GPU.
func test_benchmark_every_technique() -> void:
	var bodies: Array[Node3D] = []
	for i in BENCH_BODIES:
		bodies.append(_body())
	for technique: MotionTrails.Technique in MotionTrails.Technique.values():
		var trails := _trails(technique)
		trails.set_process(false)
		trails.set_physics_process(false)
		for body in bodies:
			trails.track(body, Color.WHITE)
		var sample_us := 0
		var draw_us := 0
		for tick in BENCH_TICKS + 60:
			_move(bodies, tick)
			var start := Time.get_ticks_usec()
			trails.sample_tick()
			var sampled := Time.get_ticks_usec()
			trails.redraw()
			if tick >= 60:
				sample_us += sampled - start
				draw_us += Time.get_ticks_usec() - sampled
		prints(
			"[ticket-129] bench %-11s bodies=%d sample=%4d us/tick redraw=%5d us/frame vertices=%d"
			% [
				str(MotionTrails.Technique.keys()[technique]).to_lower(),
				BENCH_BODIES,
				roundi(float(sample_us) / BENCH_TICKS),
				roundi(float(draw_us) / BENCH_TICKS),
				trails.vertex_count(),
			],
		)
		assert_int(trails.trail_count()).is_equal(BENCH_BODIES)
		remove_child(trails)
		trails.free()
	for body in bodies:
		body.free()


func _trails(technique: MotionTrails.Technique) -> MotionTrails:
	var trails := MotionTrails.new()
	trails.follow_gravity_bodies = false
	trails.technique = technique
	add_child(trails)
	auto_free(trails)
	return trails


func _body() -> Node3D:
	var body := Node3D.new()
	add_child(body)
	return body


func _move(bodies: Array[Node3D], tick: int) -> void:
	for i in bodies.size():
		var radius := 10.0 + i % 10
		var angle := tick / 60.0 * (0.5 + 0.02 * i) + i
		bodies[i].position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
