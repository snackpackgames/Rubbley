class_name FaceExpression
extends Resource
## The parts one Expression shows in a Face Style (ADR 0023). Parts are named, never cells,
## so a re-pack can't make it show the wrong one.

## The Expression these parts show.
@export var expression := CharacterExpression.Id.NEUTRAL
## The eye part.
@export var eye: StringName
## The pupil part. Empty shows no pupils.
@export var pupil: StringName
## The brow part.
@export var brow: StringName
## The mouth part, shown when there is no [member mouth_sequence].
@export var mouth: StringName
## When set, it loops in place of [member mouth].
@export var mouth_sequence: FaceSequence
