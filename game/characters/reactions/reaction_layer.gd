class_name ReactionLayer
extends Node
## A Character's Reaction layer (ADR 0022): the only presentation state machine. It adapts
## a [ReactionStack] to the scene, advances it every frame whether or not the Character is
## on screen, and signals what started, ended and won. It knows nothing about gameplay;
## wiring nodes call [method play], [method hold] and [method release].

## A Reaction started or restarted. Body motion reads it to fire its opening impulse.
signal started(active: ActiveReaction)
## A Reaction ran out or was released.
signal ended(active: ActiveReaction)
## A different entry now owns the face and gaze.
signal winner_changed(active: ActiveReaction)

## Every Reaction's priority, length and face.
@export var catalog: ReactionCatalog
## The Character's body.
@export var body: Node3D
## Tells the layer whether the Character is on screen. Null counts as on screen.
@export var on_screen: VisibleOnScreenNotifier3D

var _stack: ReactionStack
var _shown_id := Reaction.Id.IDLE
var _shown_band := Reaction.Band.GAMEPLAY
var _shown_order := -1


func _ready() -> void:
	_ensure_stack()


func _process(delta: float) -> void:
	advance(delta)


## Advances every Reaction by [param delta_s] seconds, on screen or off, emitting
## [signal ended] for each that runs out. [method Node._process] calls it every frame.
func advance(delta_s: float) -> void:
	_ensure_stack()
	for entry in _stack.advance(delta_s):
		ended.emit(entry)
	_check_winner()


## Plays [param id] for [param length_s] seconds, or its default length when negative.
## A null [param cause] means no cause.
func play(
	id: Reaction.Id,
	cause: ReactionCause = null,
	length_s := -1.0,
	band := Reaction.Band.GAMEPLAY,
) -> void:
	_ensure_stack()
	started.emit(_stack.play(id, _or_none(cause), length_s, band))
	_check_winner()


## Holds [param id] until [method release]. A null [param cause] means no cause.
func hold(id: Reaction.Id, cause: ReactionCause = null, band := Reaction.Band.GAMEPLAY) -> void:
	_ensure_stack()
	started.emit(_stack.hold(id, _or_none(cause), band))
	_check_winner()


## Ends [param id] in [param band]. Does nothing when it isn't active.
func release(id: Reaction.Id, band := Reaction.Band.GAMEPLAY) -> void:
	_ensure_stack()
	var released: ActiveReaction = null
	for entry in _stack.active():
		if entry.id == id and entry.band == band:
			released = entry
	_stack.release(id, band)
	if released != null and not _stack.active().has(released):
		ended.emit(released)
	_check_winner()


## Sets how long [param id] lasts on this Character when [method play] is given no length,
## in seconds, in place of the catalog's default.
func set_default_length(id: Reaction.Id, length_s: float) -> void:
	_ensure_stack()
	_stack.set_default_length(id, length_s)


## Sets what Idle looks at.
func set_idle_cause(cause: ReactionCause) -> void:
	_ensure_stack()
	_stack.set_idle_cause(cause)


## The entry that owns the face and gaze. Never null.
func winner() -> ActiveReaction:
	_ensure_stack()
	return _stack.winner()


## Every active entry, Idle included, oldest first.
func active() -> Array[ActiveReaction]:
	_ensure_stack()
	return _stack.active()


## The winner's Expression.
func expression() -> CharacterExpression.Id:
	return winner().expression(catalog)


## Whether the Character is on screen. True when there is no notifier.
func is_on_screen() -> bool:
	if on_screen == null:
		return true
	return on_screen.is_on_screen()


func _ensure_stack() -> void:
	if _stack != null:
		return
	assert(catalog != null, "%s needs a ReactionCatalog" % name)
	_stack = ReactionStack.new(catalog)
	var idle := _stack.winner()
	_shown_id = idle.id
	_shown_band = idle.band
	_shown_order = idle.order


func _check_winner() -> void:
	var current := _stack.winner()
	if current.id == _shown_id and current.band == _shown_band and current.order == _shown_order:
		return
	_shown_id = current.id
	_shown_band = current.band
	_shown_order = current.order
	winner_changed.emit(current)


func _or_none(cause: ReactionCause) -> ReactionCause:
	return cause if cause != null else ReactionCause.none()
