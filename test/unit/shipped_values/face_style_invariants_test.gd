extends GdUnitTestSuite
## Every shipped Face Style against the asset contract (ADR 0023). Styles are discovered
## under [code]game/[/code], so a new style can't slip past CI, and none may lean on the
## runtime fallback to Neutral.

const GAME_DIR := "res://game"
const RUBBLEY_STYLE := "res://game/bodies/rubbley/face/rubbley_face.tres"
const REQUIRED_PARTS: Array[StringName] = [
	&"eye_open",
	&"eye_closed",
	&"pupil_dot",
	&"brow_neutral",
	&"mouth_neutral",
]
const SHARED_EXPRESSIONS: Array[CharacterExpression.Id] = [
	CharacterExpression.Id.NEUTRAL,
	CharacterExpression.Id.HURT,
	CharacterExpression.Id.STUNNED,
	CharacterExpression.Id.STRAIN,
	CharacterExpression.Id.SURPRISED,
	CharacterExpression.Id.EXCITED,
	CharacterExpression.Id.HAPPY,
	CharacterExpression.Id.SAD,
	CharacterExpression.Id.SCARED,
	CharacterExpression.Id.TALKING,
	CharacterExpression.Id.DOOMED,
]


## Both placeholder styles ship, so the checks below never pass on an empty list.
func test_the_placeholder_styles_are_discovered() -> void:
	var paths := _style_paths()
	assert_array(paths).contains(
		["res://game/characters/faces/common/common_face.tres", RUBBLEY_STYLE]
	)


## Every style's atlas has the parts the contract requires.
func test_every_style_has_the_required_parts() -> void:
	for path in _style_paths():
		var style := _load(path)
		assert_object(style.atlas).override_failure_message("%s has no atlas" % path).is_not_null()
		if style.atlas == null:
			continue
		for part in REQUIRED_PARTS:
			assert_bool(style.atlas.cells.has(part)) \
					.override_failure_message("%s lacks %s" % [path, part]).is_true()


## Every style has a blink and a talk cycle, and neither is empty.
func test_every_style_has_a_blink_and_a_talk_cycle() -> void:
	for path in _style_paths():
		var style := _load(path)
		for pair: Array in [["blink", style.blink], ["talk", style.talk]]:
			var sequence: FaceSequence = pair[1]
			assert_bool(sequence != null and not sequence.parts.is_empty()) \
					.override_failure_message("%s has no %s sequence" % [path, pair[0]]).is_true()


## Every style has its own entry for each of the 11 shared Expressions, and one only.
func test_every_style_has_all_eleven_shared_expressions() -> void:
	for path in _style_paths():
		var counts := _expression_counts(_load(path))
		for id in SHARED_EXPRESSIONS:
			var label: String = CharacterExpression.Id.keys()[id]
			assert_int(counts.get(id, 0)) \
					.override_failure_message("%s has %d %s entries"
			% [path, counts.get(id, 0), label]) \
					.is_equal(1)


## Rubbley's style adds Effort and Spin.
func test_rubbleys_style_adds_effort_and_spin() -> void:
	var counts := _expression_counts(_load(RUBBLEY_STYLE))
	assert_int(counts.get(CharacterExpression.Id.EFFORT, 0)).is_equal(1)
	assert_int(counts.get(CharacterExpression.Id.SPIN, 0)).is_equal(1)


## Every part an Expression, a sequence or the blinkable eyes name has a cell, so a
## renamed or missing part fails here rather than showing the wrong cell.
func test_every_named_part_is_in_the_atlas() -> void:
	for path in _style_paths():
		var style := _load(path)
		if style.atlas == null:
			continue
		for part in _named_parts(style):
			assert_bool(style.cell(part) >= 0) \
					.override_failure_message("%s names %s, which its atlas lacks" % [path, part]) \
					.is_true()


## Every style moves its pupils with gaze.
func test_every_style_has_a_positive_pupil_travel() -> void:
	for path in _style_paths():
		assert_float(_load(path).pupil_travel_px) \
				.override_failure_message("%s has no pupil travel" % path).is_greater(0.0)


func _named_parts(style: FaceStyle) -> Array[StringName]:
	var parts: Array[StringName] = []
	for entry in style.expressions:
		parts.append_array([entry.eye, entry.brow])
		if not entry.pupil.is_empty():
			parts.append(entry.pupil)
		if entry.mouth_sequence != null:
			parts.append_array(entry.mouth_sequence.parts)
		else:
			parts.append(entry.mouth)
	var sequences: Array[FaceSequence] = [style.blink, style.talk]
	for sequence in sequences:
		if sequence != null:
			parts.append_array(sequence.parts)
	parts.append_array(style.blinkable_eyes)
	return parts


func _expression_counts(style: FaceStyle) -> Dictionary[int, int]:
	var counts: Dictionary[int, int] = { }
	for entry in style.expressions:
		counts[entry.expression] = counts.get(entry.expression, 0) + 1
	return counts


func _load(path: String) -> FaceStyle:
	return ResourceLoader.load(path) as FaceStyle


func _style_paths() -> Array[String]:
	var styles: Array[String] = []
	for path in _find_tres_files(GAME_DIR):
		if ResourceLoader.load(path) is FaceStyle:
			styles.append(path)
	return styles


func _find_tres_files(dir_path: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full := "%s/%s" % [dir_path, entry]
			if dir.current_is_dir():
				found.append_array(_find_tres_files(full))
			elif entry.ends_with(".tres"):
				found.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found
