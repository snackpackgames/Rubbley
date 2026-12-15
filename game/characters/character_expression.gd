class_name CharacterExpression
extends RefCounted
## Names every Expression a Character's Floating Face can show (#60). The winning Reaction
## picks one through its [ReactionSpec]. Godot already has a built-in [Expression] class,
## so this one carries the Character prefix.

## Every Expression in the first set.
enum Id {
	NEUTRAL,
	HURT,
	STUNNED,
	STRAIN,
	SURPRISED,
	EFFORT,
	SPIN,
	EXCITED,
	HAPPY,
	SAD,
	SCARED,
	TALKING,
	DOOMED,
}
