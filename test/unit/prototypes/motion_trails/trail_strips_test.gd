extends GdUnitTestSuite
## PROTOTYPE (ticket 129): ribbon geometry built on the CPU.


## The newest point's edges are the full width apart, square to the way it moves.
func test_the_newest_edges_are_full_width_and_square() -> void:
	var edges := TrailStrips.ribbon_edges(_straight_run(5), 0.4)
	assert_float(edges[0].distance_to(edges[1])).is_equal_approx(0.4, 1e-5)
	assert_float((edges[1] - edges[0]).dot(Vector3.RIGHT)).is_equal_approx(0.0, 1e-5)
	assert_float(edges[0].y).is_equal(0.0)


## The ribbon closes to nothing at the oldest point.
func test_the_ribbon_closes_at_the_oldest_point() -> void:
	var edges := TrailStrips.ribbon_edges(_straight_run(5), 0.4)
	assert_float(edges[8].distance_to(edges[9])).is_equal_approx(0.0, 1e-5)


## Batched runs share arrays but no triangle: each run's indices stay inside its own
## vertices, two triangles per segment.
func test_batched_runs_share_no_triangle() -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	TrailStrips.append_ribbon(vertices, colors, indices, _straight_run(4), Color.WHITE, 0.3)
	TrailStrips.append_ribbon(vertices, colors, indices, _straight_run(3), Color.WHITE, 0.3)
	assert_int(vertices.size()).is_equal(14)
	assert_int(colors.size()).is_equal(14)
	assert_int(indices.size()).is_equal(6 * (3 + 2))
	for i in range(0, 18):
		assert_int(indices[i]).is_less(8)
	for i in range(18, indices.size()):
		assert_int(indices[i]).is_greater_equal(8)


## The newest point is drawn at the trail's own opacity, the oldest fully faded.
func test_fade_runs_from_opaque_to_clear() -> void:
	assert_float(TrailStrips.fade(0.0)).is_equal(1.0)
	assert_float(TrailStrips.fade(1.0)).is_equal(0.0)


func _straight_run(count: int) -> TrailHistory.Run:
	var run := TrailHistory.Run.new()
	for i in count:
		run.add(Vector3(-i, 0, 0), float(i) / (count - 1))
	return run
