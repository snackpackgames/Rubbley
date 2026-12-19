extends GdUnitTestSuite
## Face Style lookups (ADR 0023): parts by Expression with the Neutral fallback, cells by
## part name, and the Character Face each body type's Tuning carries.

const RUBBLEY_TUNING := preload("res://game/bodies/rubbley/rubbley_tuning.tres")
const PLANET_TUNING := preload("res://game/bodies/planet/planet_tuning.tres")


## A style that lacks an Expression shows Neutral's parts instead of erroring.
func test_missing_expression_falls_back_to_neutral() -> void:
	var style := FaceStyle.new()
	var neutral := _expression(CharacterExpression.Id.NEUTRAL, &"eye_open", &"mouth_neutral")
	style.expressions = [neutral]

	assert_object(style.parts_for(CharacterExpression.Id.DOOMED)).is_same(neutral)
	assert_object(style.parts_for(CharacterExpression.Id.NEUTRAL)).is_same(neutral)


## A style that has the Expression shows its own parts.
func test_present_expression_is_returned() -> void:
	var style := FaceStyle.new()
	var neutral := _expression(CharacterExpression.Id.NEUTRAL, &"eye_open", &"mouth_neutral")
	var doomed := _expression(CharacterExpression.Id.DOOMED, &"eye_wide", &"mouth_o")
	style.expressions = [neutral, doomed]

	assert_object(style.parts_for(CharacterExpression.Id.DOOMED)).is_same(doomed)


## Cells are looked up by part name through the style's atlas.
func test_cell_looks_parts_up_by_name() -> void:
	var style := _style_with_cells({ &"brow_neutral": 0, &"eye_open": 1, &"mouth_o": 2 })

	assert_int(style.cell(&"eye_open")).is_equal(1)
	assert_int(style.cell(&"mouth_o")).is_equal(2)


## An empty part name, such as an Expression with no pupil, has no cell.
func test_empty_pupil_has_no_cell() -> void:
	var style := _style_with_cells({ &"eye_open": 0 })

	assert_int(style.cell(&"")).is_equal(-1)


## Rubbley's and the planet's Tunings each carry a Character Face at face scale 1.15 (#220).
func test_rubbley_and_planet_tunings_carry_a_face() -> void:
	var rubbley_face: CharacterFace = RUBBLEY_TUNING.face
	var planet_face: CharacterFace = PLANET_TUNING.face
	assert_object(rubbley_face).is_not_null()
	assert_object(planet_face).is_not_null()
	if rubbley_face == null or planet_face == null:
		return
	assert_object(rubbley_face.style).is_not_null()
	assert_object(planet_face.style).is_not_null()
	assert_str(rubbley_face.style.resource_path) \
			.is_equal("res://game/bodies/rubbley/face/rubbley_face.tres")
	assert_str(planet_face.style.resource_path) \
			.is_equal("res://game/characters/faces/common/common_face.tres")
	assert_float(rubbley_face.face_scale).is_equal_approx(1.15, 1e-4)
	assert_float(planet_face.face_scale).is_equal_approx(1.15, 1e-4)
	assert_that(rubbley_face.tint).is_equal(Color.WHITE)
	var planet_material := load("res://game/bodies/planet/planet_material.tres") \
			as StandardMaterial3D
	assert_that(planet_face.tint).is_equal(planet_material.albedo_color)


func _expression(id: CharacterExpression.Id, eye: StringName, mouth: StringName) -> FaceExpression:
	var expression := FaceExpression.new()
	expression.expression = id
	expression.eye = eye
	expression.mouth = mouth
	return expression


func _style_with_cells(cells: Dictionary[StringName, int]) -> FaceStyle:
	var atlas := FaceAtlas.new()
	atlas.cells = cells
	var style := FaceStyle.new()
	style.atlas = atlas
	return style
