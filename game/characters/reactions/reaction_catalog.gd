class_name ReactionCatalog
extends Resource
## Every Reaction's [ReactionSpec] (ADRs 0017, 0022). Read-only at runtime.

## One spec per Reaction.
@export var specs: Array[ReactionSpec] = []


## Returns the spec for [param id], or null when the catalogue has none.
func spec(id: Reaction.Id) -> ReactionSpec:
	for candidate in specs:
		if candidate.reaction == id:
			return candidate
	return null
