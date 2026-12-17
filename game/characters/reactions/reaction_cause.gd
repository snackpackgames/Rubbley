class_name ReactionCause
extends RefCounted
## What caused a Reaction, and so where its gaze and body motion point (ADR 0022): a node,
## a point in the world, the Character's own movement, nothing, or the camera.

## What kind of cause this is.
enum Kind {
	NONE,
	NODE,
	POINT,
	ALONG_MOVEMENT,
	UNFOCUSED,
	CAMERA,
}

## What kind of cause this is.
var kind := Kind.NONE
## The causing node, for a [constant NODE] cause.
var node: Node3D
## The causing point in world space, for a [constant POINT] cause.
var point := Vector3.ZERO
## How hard the cause hit, scaling a Reaction's opening impulse. 1 is a normal hit.
var strength := 1.0


## A Reaction with no cause.
static func none() -> ReactionCause:
	return ReactionCause.new()


## A Reaction caused by [param cause_node].
static func of_node(cause_node: Node3D) -> ReactionCause:
	var cause := ReactionCause.new()
	cause.kind = Kind.NODE
	cause.node = cause_node
	return cause


## A Reaction caused at [param world_point].
static func at_point(world_point: Vector3) -> ReactionCause:
	var cause := ReactionCause.new()
	cause.kind = Kind.POINT
	cause.point = world_point
	return cause


## A Reaction that looks along the Character's own movement.
static func along_movement() -> ReactionCause:
	var cause := ReactionCause.new()
	cause.kind = Kind.ALONG_MOVEMENT
	return cause


## A Reaction whose gaze wanders, focused on nothing.
static func unfocused() -> ReactionCause:
	var cause := ReactionCause.new()
	cause.kind = Kind.UNFOCUSED
	return cause


## A Reaction that looks at the camera.
static func camera() -> ReactionCause:
	var cause := ReactionCause.new()
	cause.kind = Kind.CAMERA
	return cause


## Sets how hard the cause hit and returns this cause, for chaining.
func with_strength(value: float) -> ReactionCause:
	strength = value
	return self


## Whether the cause can still be followed: false for a [constant NODE] cause whose node has
## been freed.
func is_live() -> bool:
	if kind == Kind.NODE:
		return is_instance_valid(node)
	return true
