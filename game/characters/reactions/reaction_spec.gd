class_name ReactionSpec
extends Resource
## How one Reaction plays (ADRs 0017, 0022): its priority, default length, face and gaze.
## Read-only at runtime.

## The Reaction this spec describes.
@export var reaction := Reaction.Id.IDLE
## Where it sits in the gameplay band. The highest priority wins, and the newest wins a tie.
@export var priority := 0
## How long a play lasts when no length is given, in seconds. 0 never ends.
@export_range(0.0, 10.0, 0.01, "or_greater") var default_length_s := 0.0
## Whether gameplay holds it until release rather than playing it for a length.
@export var held_by_gameplay := false
## The Expression it shows while it wins.
@export var expression := CharacterExpression.Id.NEUTRAL
## The Expression it settles to after [member settle_after_s].
@export var settle_expression := CharacterExpression.Id.NEUTRAL
## When its Expression settles, in seconds after it starts. Negative never settles.
@export var settle_after_s := -1.0
## Where its gaze goes when the cause it is played with doesn't say.
@export var default_gaze := ReactionCause.Kind.NODE
