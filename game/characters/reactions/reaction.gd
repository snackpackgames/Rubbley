class_name Reaction
extends RefCounted
## Names every Reaction a Character's Reaction layer can play, and the two bands it plays
## them in (ADR 0022). The rules for each live in the [ReactionCatalog].

## Every Reaction in the first set (#60, #228).
enum Id {
	IDLE,
	HIT,
	STUNNED,
	PULLED,
	PUSHED,
	CAPTURED,
	RELEASED,
	ORBITED,
	PULLING,
	ATTRACTING,
	CAST,
	SPIN,
	DEFLECT,
	GROW,
	BREAK_APART,
	HAPPY,
	SAD,
	SCARED,
	TALKING,
}

## Who played a Reaction. Anything in the script band wins over every gameplay Reaction.
enum Band {
	GAMEPLAY,
	SCRIPT,
}
