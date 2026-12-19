class_name FaceSequence
extends Resource
## Parts shown one after another at a fixed 12 fps (ADR 0023), such as a blink or the talk
## mouth cycle.

## Frames per second every sequence plays at.
const FPS := 12.0

## The parts, by name, in the order they show.
@export var parts: Array[StringName] = []
