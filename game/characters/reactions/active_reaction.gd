class_name ActiveReaction
extends RefCounted
## One Reaction a [ReactionStack] is playing or holding, in one band (ADR 0022).

## Which Reaction this is.
var id := Reaction.Id.IDLE
## Which band played it.
var band := Reaction.Band.GAMEPLAY
## What caused it.
var cause := ReactionCause.none()
## How long it has run since it last started, in seconds.
var elapsed_s := 0.0
## How long a played entry lasts, in seconds. A held entry ignores it.
var length_s := 0.0
## Whether it lasts until released rather than for [member length_s].
var held := false
## Rises with every play or hold, so a higher order is newer.
var order := 0


## The Expression it shows now, from [param catalog]: its spec's settle Expression once
## [member elapsed_s] reaches the settle time, otherwise its own.
func expression(catalog: ReactionCatalog) -> CharacterExpression.Id:
	var spec := catalog.spec(id)
	if spec == null:
		return CharacterExpression.Id.NEUTRAL
	if spec.settle_after_s >= 0.0 and elapsed_s >= spec.settle_after_s:
		return spec.settle_expression
	return spec.expression
