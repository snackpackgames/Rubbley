extends GdUnitTestSuite
## PROTOTYPE (ticket 129): the shader option's data, checked on the CPU.


## The segment mesh has one quad per segment: 4 vertices and 6 indices each.
func test_the_segment_mesh_has_one_quad_per_segment() -> void:
	var mesh := TrailRing.segment_mesh(60)
	assert_int(mesh.surface_get_array_len(0)).is_equal(59 * 4)
	assert_int(mesh.surface_get_array_index_len(0)).is_equal(59 * 6)


## Every tick writes one column, and claiming a row clears it for a new trail.
func test_writes_land_in_the_head_column_and_claim_clears_the_row() -> void:
	var ring := TrailRing.new(4, 6, 0.3)
	ring.claim(2, Color.WHITE)
	ring.advance()
	ring.write(2, Vector3(1, 0, 2), TrailHistory.STARTS_RUN)
	ring.advance()
	ring.write(2, Vector3(1.5, 0, 2), TrailHistory.JOINED)
	assert_object(ring.image.get_pixel(1, 2)).is_equal(Color(1.5, 0, 2, TrailHistory.JOINED))
	ring.claim(2, Color.WHITE)
	assert_float(ring.image.get_pixel(1, 2).a).is_equal(float(TrailHistory.EMPTY))
	ring.instance.free()


## The row survives the trip through instance custom data at 8-bit precision.
func test_the_row_survives_8_bit_custom_data() -> void:
	var rows := 128
	for row in rows:
		var stored := roundf((row + 0.5) / rows * 255.0) / 255.0
		assert_int(int(stored * rows)).is_equal(row)
