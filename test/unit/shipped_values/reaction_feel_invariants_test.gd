extends GdUnitTestSuite
## Keeps each shipped Reaction feel value inside the range the reaction-feel prototype
## offered for it, the list the maintainer picked from (#220). Where the prototype had no
## list, the band's source is named beside it.

const CATALOG := preload("res://game/characters/reactions/reaction_catalog.tres")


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
