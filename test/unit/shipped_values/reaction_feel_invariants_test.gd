extends GdUnitTestSuite
## Keeps each shipped Reaction feel value inside the range the reaction-feel prototype
## offered for it, the list the maintainer picked from (#220). Where the prototype had no
## list, the band's source is named beside it.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")
const BODY_MOTION_TUNING := preload("res://game/characters/body_motion/body_motion_tuning.tres")
const WIRING_TUNING := preload("res://game/characters/reactions/reaction_wiring_tuning.tres")


## Every played Reaction's default length sits in its band.
func test_shipped_reaction_lengths_sit_in_their_bands() -> void:
	# [Reaction, least length, most length] in seconds.
	var bands: Array = [
		# The two break-apart beats (#142).
		[Reaction.Id.BREAK_APART, 0.4, 0.9],
		[Reaction.Id.HIT, 0.3, 1.2],
		[Reaction.Id.STUNNED, 1.0, 3.0],
		# Hit's list, the other face-only beat; #228 set no list.
		[Reaction.Id.DEFLECT, 0.3, 1.2],
		# Windup 0.1 s, plus the release (0.3–0.8 s) and the ease back (0.15–0.5 s).
		[Reaction.Id.SPIN, 0.1 + 0.3 + 0.15, 0.1 + 0.8 + 0.5],
		[Reaction.Id.CAST, 0.25, 0.6],
		[Reaction.Id.CAPTURED, 0.6, 1.5],
		[Reaction.Id.RELEASED, 0.5, 1.2],
		[Reaction.Id.PUSHED, 0.3, 1.2],
		[Reaction.Id.GROW, 0.4, 1.0],
		[Reaction.Id.ORBITED, 0.8, 2.0],
		# The prototype's hold list.
		[Reaction.Id.HAPPY, 1.0, 2.5],
		[Reaction.Id.SAD, 1.0, 2.5],
		[Reaction.Id.SCARED, 1.0, 2.5],
		[Reaction.Id.TALKING, 1.0, 2.5],
	]
	for band: Array in bands:
		var id: Reaction.Id = band[0]
		var least: float = band[1]
		var most: float = band[2]
		var spec := CATALOG.spec(id)
		assert_object(spec).is_not_null()
		if spec == null:
			continue
		assert_float(spec.default_length_s) \
				.override_failure_message("%s lasts %.2f s, outside %.2f–%.2f s"
		% [Reaction.Id.keys()[id], spec.default_length_s, least, most]) \
				.is_between(least - 1e-6, most + 1e-6)


## Every shipped body motion value sits in its band.
func test_shipped_body_motion_values_sit_in_their_bands() -> void:
	# [export, least, most]. Bands are the prototype's lists (#220) unless a comment says.
	var bands: Array = [
		["spring_stiffness", 80.0, 450.0],
		["spring_damping", 6.0, 22.0],
		["largest_squash", 0.12, 0.5],
		# A prototype constant.
		["largest_stretch_multiple", 1.5, 1.5],
		["idle_bob_r", 0.0, 0.08],
		["idle_bob_hz", 0.2, 0.8],
		["idle_breathe", 0.0, 0.04],
		["idle_breathe_hz", 0.15, 0.6],
		["hit_squash_impulse_per_s", 1.5, 12.0],
		["hit_wobble", 0.0, 0.15],
		["hit_wobble_hz", 3.0, 10.0],
		["hit_wobble_decay_per_s", 3.0, 12.0],
		["stunned_sway_deg", 3.0, 22.0],
		["stunned_sway_hz", 0.4, 1.5],
		["stunned_drift_r", 0.0, 0.1],
		# Prototype constants.
		["stunned_fade_in_s", 0.2, 0.2],
		["stunned_fade_out_s", 0.3, 0.3],
		["pulled_stretch", 0.05, 0.3],
		["pulled_ease_in_s", 0.05, 0.35],
		["pulled_tremble_r", 0.0, 0.04],
		["pulling_stretch", 0.03, 0.22],
		["pulling_ease_in_s", 0.05, 0.35],
		["pulling_tremble_r", 0.0, 0.02],
		# The prototype's default tremble rate.
		["pull_tremble_hz", 30.0, 30.0],
		["pushed_squash_impulse_per_s", 1.5, 8.0],
		["pushed_held_squash", 0.0, 0.15],
		["captured_stretch", 0.05, 0.25],
		["captured_ease_in_s", 0.05, 0.2],
		["released_stretch", 0.1, 0.35],
		["released_relax_s", 0.2, 1.0],
		["orbited_swell", 0.02, 0.1],
		["attracting_swell", 0.02, 0.1],
		["attracting_tremble_r", 0.005, 0.035],
		["attracting_tremble_hz", 15.0, 45.0],
		# A prototype constant.
		["attracting_tremble_ramp_s", 0.15, 0.15],
		["cast_pop", 0.06, 0.22],
		["cast_pop_hold_s", 0.04, 0.15],
		["grow_swell", 0.05, 0.22],
		["grow_rise_s", 0.05, 0.2],
		# Pinned exactly by #142 and #220.
		["tremble_chase_per_s", 60.0, 60.0],
		["tremble_vertical_share", 0.3, 0.3],
		["spin_twist_deg", 15.0, 60.0],
		# A prototype constant.
		["spin_twist_squash", 0.06, 0.06],
		["spin_turns", 1.0, 4.0],
		["spin_release_s", 0.3, 0.8],
		["spin_ease_back_s", 0.15, 0.5],
		# The windup's frames at 60 fps, pinned exactly by #60.
		["spin_brake_frames", 2.0, 2.0],
		["spin_twist_frames", 3.0, 3.0],
		["spin_hold_frames", 1.0, 1.0],
	]
	for band: Array in bands:
		var export_name: String = band[0]
		var least: float = band[1]
		var most: float = band[2]
		var value: float = BODY_MOTION_TUNING.get(export_name)
		assert_float(value) \
				.override_failure_message("%s is %.3f, outside %.3f–%.3f"
		% [export_name, value, least, most]) \
				.is_between(least - 1e-6, most + 1e-6)


## Every shipped Character Face's size sits between the neighbours of the 1.15 R the
## maintainer picked from the prototype's face size list (0.8, 0.95, 1.15, 1.35, 1.6).
func test_shipped_face_scales_sit_in_their_band() -> void:
	var faces: Array[CharacterFace] = [
		load("res://game/bodies/rubbley/rubbley_character_face.tres"),
		load("res://game/characters/faces/planet_character_face.tres"),
	]
	for face in faces:
		assert_float(face.face_scale) \
				.override_failure_message("%s face_scale %.2f is outside 0.95–1.35"
		% [face.resource_path, face.face_scale]) \
				.is_between(0.95, 1.35)


## Both shipped break-apart looks sit in their bands: between #142's two lanes where they
## differ, its list for the chunk lifetime, otherwise pinned to the value #142 approved.
func test_shipped_break_apart_values_sit_in_their_bands() -> void:
	# [export, least, most].
	var bands: Array = [
		["beat_s", 0.4, 0.9],
		["shake_r", 0.09, 0.14],
		["swell", 0.08, 0.15],
		["dissolve_s", 0.3, 0.3],
		["pop_face_grow", 1.6, 1.6],
		["chunk_count", 20.0, 28.0],
		["chunk_size_r", 0.18, 0.18],
		["scatter_speed_m_per_s", 8.0, 12.0],
		["chunk_lifetime_s", 0.4, 2.2],
		["shake_rate_hz", 30.0, 30.0],
		["shake_chase_per_s", 60.0, 60.0],
		["shake_vertical_share", 0.3, 0.3],
		["shake_ramp_from", 0.35, 0.35],
		["held_pulse_low", 0.8, 0.8],
		["held_pulse_rad_per_s", 7.0, 7.0],
		["pupil_dart_reach", 0.35, 0.35],
		["pupil_dart_ease_per_s", 20.0, 20.0],
		["emission_radius_r", 0.6, 0.6],
		["spread_deg", 180.0, 180.0],
		["flatness", 0.6, 0.6],
		["start_speed_min", 0.5, 0.5],
		["chunk_scale_min", 0.6, 0.6],
		["chunk_scale_max", 1.4, 1.4],
		["shrink_from", 0.6, 0.6],
		["dust_count", 10.0, 10.0],
		# Prototype constants the plan's table leaves out.
		["chunk_tumble_deg_per_s", 360.0, 360.0],
		["dust_size_r", 0.9, 0.9],
		["dust_scale_min", 0.8, 0.8],
		["dust_scale_max", 1.6, 1.6],
		["dust_grey_blend", 0.55, 0.55],
		["dust_speed_share", 0.3, 0.3],
		["dust_scale_from", 0.4, 0.4],
		["dust_alpha", 0.7, 0.7],
		["dust_lifetime_share", 0.8, 0.8],
		["flash_scale", 1.6, 1.6],
		["flash_s", 0.12, 0.12],
	]
	var tunings: Array[BreakApartTuning] = [
		load("res://game/bodies/rubbley/rubbley_break_apart_tuning.tres"),
		load("res://game/characters/break_apart/character_break_apart_tuning.tres"),
	]
	for tuning in tunings:
		for band: Array in bands:
			var export_name: String = band[0]
			var least: float = band[1]
			var most: float = band[2]
			var value: float = tuning.get(export_name)
			assert_float(value) \
					.override_failure_message("%s %s is %.3f, outside %.3f–%.3f"
			% [tuning.resource_path, export_name, value, least, most]) \
					.is_between(least - 1e-6, most + 1e-6)
		assert_bool(tuning.dust_grey.is_equal_approx(Color(0.85, 0.82, 0.78))) \
				.override_failure_message("%s dust_grey" % tuning.resource_path) \
				.is_true()
		assert_bool(tuning.flash_color.is_equal_approx(Color(1.0, 0.95, 0.85, 0.9))) \
				.override_failure_message("%s flash_color" % tuning.resource_path) \
				.is_true()


## Every shipped Floating Face value sits in its band: the prototype's list (#220) where it
## offered one, otherwise pinned to the value #62 or #220 chose.
func test_shipped_face_values_sit_in_their_bands() -> void:
	var tuning: FloatingFaceTuning = load("res://game/characters/faces/floating_face_tuning.tres")
	# [export, least, most].
	var bands: Array = [
		["blink_mean_s", 1.5, 5.0],
		# #220 chose it; pinned exactly.
		["reaction_gaze_reach", 0.8, 0.8],
		["look_around_speed", 0.2, 1.0],
		["look_around_reach", 0.3, 0.8],
		# Prototype constants.
		["gaze_ease_per_s", 18.0, 18.0],
		["unfocused_rate", 5.0, 5.0],
		["unfocused_reach", 0.5, 0.5],
		# #62 chose 0.25 over 0.4 and 0.7; the rest are its lane D constants.
		["float_gap_r", 0.25, 0.25],
		["clearance_r", 0.03, 0.03],
		["hover_r", 0.06, 0.06],
		["hover_hz", 0.6, 0.6],
		# Lane D's drift, bobble and Spin roll (#62).
		["drift_max_deg", 10.0, 10.0],
		["drift_half_life_s", 0.08, 0.08],
		["drift_look_m", 4.0, 4.0],
		["drift_speed_m_per_s", 3.0, 3.0],
		["bobble_gain", 0.1, 0.1],
		["bobble_max_rad", 0.5, 0.5],
		["bobble_stiffness", 160.0, 160.0],
		["bobble_damping", 10.0, 10.0],
		["spin_roll_min_along_view", 0.25, 0.25],
	]
	for band: Array in bands:
		var export_name: String = band[0]
		var least: float = band[1]
		var most: float = band[2]
		var value: float = tuning.get(export_name)
		assert_float(value) \
				.override_failure_message("%s is %.3f, outside %.3f–%.3f"
		% [export_name, value, least, most]) \
				.is_between(least - 1e-6, most + 1e-6)


## The wiring's three values are pinned exactly: #220 and #224 chose them and offered no list.
func test_shipped_wiring_values_are_pinned() -> void:
	# [export, value].
	var pins: Array = [
		# Gaze reach, surface to surface (#220, #224).
		["idle_gaze_range_m", 8.0],
		# Hit's floor and full-strength speed (#220).
		["hit_min_speed_m_per_s", 1.0],
		["hit_full_speed_m_per_s", 10.0],
	]
	for pin: Array in pins:
		var export_name: String = pin[0]
		var expected: float = pin[1]
		var value: float = WIRING_TUNING.get(export_name)
		assert_float(value) \
				.override_failure_message("%s is %.3f, not %.3f" % [export_name, value, expected]) \
				.is_equal_approx(expected, 1e-6)
