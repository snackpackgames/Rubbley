class_name CharacterFace
extends Resource
## How one Character type wears its Floating Face (ADRs 0017, 0023): the Face Style, a tint
## and the face's size. The type's [BodyTuning] holds it. A placed body that needs another
## tint gets a variant [code].tres[/code].

## The Face Style the face draws.
@export var style: FaceStyle
## Multiplies the parts the style's tint mask covers, so the lids take the body's colour.
@export var tint := Color.WHITE
## The face's size as a multiple of the body's visual radius, so it follows Mass.
@export_range(0.1, 3.0, 0.01) var face_scale := 1.0
