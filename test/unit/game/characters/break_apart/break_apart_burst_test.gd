extends SimulationTestSuite
## The break-apart burst (#142, #59): everything comes from the tuning and scales with the
## body, only Adreno 3xx takes the CPU twins, and the burst frees itself.

const BURST_SCENE := preload("res://game/characters/break_apart/break_apart_burst.tscn")
const RUBBLEY_LOOK := preload("res://game/bodies/rubbley/rubbley_break_apart_tuning.tres")
const PLANET_LOOK := preload("res://game/characters/break_apart/character_break_apart_tuning.tres")


## Only the Adreno 3xx family needs the CPU twins.
func test_needs_cpu_particles_only_on_adreno_3xx() -> void:
	for adapter: String in ["Adreno (TM) 306", "Adreno 330"]:
		assert_bool(BreakApartBurst.needs_cpu_particles(adapter)) \
				.override_failure_message(adapter).is_true()
	for adapter: String in ["Adreno 610", "Adreno (TM) 730", "Mali-G52", "GeForce GTX 330", ""]:
		assert_bool(BreakApartBurst.needs_cpu_particles(adapter)) \
				.override_failure_message(adapter).is_false()


## Sizes grow with the radius, and speeds with its square root.
func test_burst_scales_with_radius() -> void:
	var burst := _fire(PLANET_LOOK, 8.0, false)
	var rock := burst.chunks.draw_pass_1 as SphereMesh
	var scatter := burst.chunks.process_material as ParticleProcessMaterial
	assert_float(rock.radius).is_equal_approx(0.18 * 8.0, 1e-4)
	assert_float(scatter.emission_sphere_radius).is_equal_approx(0.6 * 8.0, 1e-4)
	assert_float(scatter.initial_velocity_max).is_equal_approx(12.0 * sqrt(8.0), 1e-3)
	assert_float(scatter.initial_velocity_min).is_equal_approx(6.0 * sqrt(8.0), 1e-3)
	assert_float((burst.dust.draw_pass_1 as QuadMesh).size.x).is_equal_approx(0.9 * 8.0, 1e-4)
	assert_float((burst.flash.mesh as SphereMesh).radius).is_equal_approx(8.0, 1e-4)


## Counts and lifetimes are the tuning's, on the GPU emitters and their CPU twins alike.
func test_counts_and_lifetimes_come_from_the_tuning() -> void:
	for look: BreakApartTuning in [RUBBLEY_LOOK, PLANET_LOOK]:
		var burst := _fire(look, 1.0, false)
		assert_int(burst.chunks.amount).is_equal(look.chunk_count)
		assert_float(burst.chunks.lifetime).is_equal_approx(look.chunk_lifetime_s, 1e-6)
		assert_int(burst.dust.amount).is_equal(look.dust_count)
		assert_float(burst.dust.lifetime) \
				.is_equal_approx(look.dust_lifetime_share * look.chunk_lifetime_s, 1e-6)
		assert_bool(burst.chunks.emitting).is_true()
		assert_bool(burst.chunks_cpu.emitting).is_false()
		var on_cpu := _fire(look, 1.0, true)
		assert_int(on_cpu.chunks_cpu.amount).is_equal(look.chunk_count)
		assert_float(on_cpu.chunks_cpu.lifetime).is_equal_approx(look.chunk_lifetime_s, 1e-6)
		assert_float(on_cpu.chunks_cpu.initial_velocity_max) \
				.is_equal_approx(look.scatter_speed_m_per_s, 1e-4)
		assert_int(on_cpu.dust_cpu.amount).is_equal(look.dust_count)
		assert_bool(on_cpu.chunks_cpu.emitting).is_true()
		assert_bool(on_cpu.chunks.emitting).is_false()


## Both paths are one shot in world space and cast no shadow.
func test_every_piece_is_one_shot_and_casts_no_shadow() -> void:
	var burst := _fire(RUBBLEY_LOOK, 1.0, true)
	for gpu: GPUParticles3D in [burst.chunks, burst.dust]:
		assert_bool(gpu.one_shot and not gpu.local_coords).is_true()
	for cpu: CPUParticles3D in [burst.chunks_cpu, burst.dust_cpu]:
		assert_bool(cpu.one_shot and not cpu.local_coords).is_true()
	var pieces: Array[GeometryInstance3D] = [
		burst.chunks,
		burst.chunks_cpu,
		burst.dust,
		burst.dust_cpu,
		burst.flash,
	]
	for piece in pieces:
		assert_int(piece.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## The flash is gone after its 0.12 s, long before the chunks.
func test_flash_fades_out() -> void:
	var burst := _fire(RUBBLEY_LOOK, 1.0, true)
	assert_bool(burst.flash.visible).is_true()
	await step_seconds(RUBBLEY_LOOK.flash_s + 0.1)
	assert_bool(burst.flash.visible).is_false()


## The burst signals finished once its chunks' lifetime is over, then frees itself.
func test_burst_frees_itself_after_finishing() -> void:
	var burst := _fire(PLANET_LOOK, 1.0, true)
	var finishes: Array[bool] = []
	burst.finished.connect(
		func() -> void:
			finishes.append(true),
	)
	await step_seconds(PLANET_LOOK.chunk_lifetime_s - 0.1)
	assert_int(finishes.size()).is_equal(0)
	await step_seconds(0.3)
	assert_int(finishes.size()).is_equal(1)
	assert_bool(is_instance_valid(burst)).is_false()


func _fire(look: BreakApartTuning, radius_m: float, use_cpu: bool) -> BreakApartBurst:
	var world: Node3D = auto_free(Node3D.new())
	add_child(world)
	var burst := BURST_SCENE.instantiate() as BreakApartBurst
	world.add_child(burst)
	burst.fire(look, radius_m, Color.WHITE, use_cpu)
	return burst
