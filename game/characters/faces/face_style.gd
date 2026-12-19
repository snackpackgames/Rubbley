class_name FaceStyle
extends Resource
## One Face Style (ADR 0023): its packed atlas, the parts each Expression shows, its blink
## and talk sequences and how far gaze moves its pupils. Hand-written; the packer never
## touches it.

## The style's packed parts.
@export var atlas: FaceAtlas
## The parts for each Expression the style has. One that is missing shows Neutral's.
@export var expressions: Array[FaceExpression] = []
## The eye parts a blink shows, in place of the Expression's eye.
@export var blink: FaceSequence
## The mouth cycle Talking loops.
@export var talk: FaceSequence
## The eye parts that blink. Others, such as closed or squinting eyes, never do.
@export var blinkable_eyes: Array[StringName] = []
## How far gaze moves the pupils, in cell pixels. The eye-white hides any overshoot.
@export_range(0.0, 64.0, 0.1, "or_greater") var pupil_travel_px := 0.0


## The parts [param expression] shows, or Neutral's when the style lacks it. Null only when
## the style has neither.
func parts_for(expression: CharacterExpression.Id) -> FaceExpression:
	var neutral: FaceExpression = null
	for entry in expressions:
		if entry == null:
			continue
		if entry.expression == expression:
			return entry
		if entry.expression == CharacterExpression.Id.NEUTRAL:
			neutral = entry
	return neutral


## [param part]'s cell in the atlas, or −1 for an empty name or a part the atlas lacks.
func cell(part: StringName) -> int:
	if part.is_empty() or atlas == null:
		return -1
	return atlas.cells.get(part, -1)
