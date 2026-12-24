class_name ReactionStack
extends RefCounted
## Decides which Reactions are active on one Character and which one wins (ADR 0022).
## There is one entry per Reaction and band. Playing or holding an active one restarts it.
## The winner is the newest script entry, then the highest-priority gameplay entry with
## the newest winning a tie, then Idle, which is always active.

var _catalog: ReactionCatalog
var _entries: Array[ActiveReaction] = []
var _idle: ActiveReaction
var _next_order := 0
# Default lengths that replace the catalog's for this Character, in seconds.
var _own_lengths_s: Dictionary[Reaction.Id, float] = { }


## Builds a stack that reads priorities and default lengths from [param catalog].
func _init(catalog: ReactionCatalog) -> void:
	assert(catalog != null, "ReactionStack needs a ReactionCatalog")
	_catalog = catalog
	_idle = ActiveReaction.new()
	_idle.id = Reaction.Id.IDLE
	_idle.band = Reaction.Band.GAMEPLAY
	_idle.held = true
	_idle.order = _take_order()
	_entries.append(_idle)


## Plays [param id] in [param band] for [param length_s] seconds, or its default length
## when negative, and returns its entry. An active entry restarts, and stays held if it
## was held.
func play(
	id: Reaction.Id,
	cause: ReactionCause,
	length_s := -1.0,
	band := Reaction.Band.GAMEPLAY,
) -> ActiveReaction:
	var entry := _start(id, cause, band)
	if entry != _idle:
		entry.length_s = length_s if length_s >= 0.0 else _default_length_s(id)
	return entry


## Holds [param id] in [param band] until [method release], and returns its entry.
func hold(id: Reaction.Id, cause: ReactionCause, band := Reaction.Band.GAMEPLAY) -> ActiveReaction:
	var entry := _start(id, cause, band)
	entry.length_s = _default_length_s(id)
	entry.held = true
	return entry


## Ends [param id] in [param band], held or played. Does nothing when it isn't active,
## or for gameplay Idle, which is permanent.
func release(id: Reaction.Id, band := Reaction.Band.GAMEPLAY) -> void:
	var entry := _find(id, band)
	if entry == null or entry == _idle:
		return
	_entries.erase(entry)


## Sets how long [param id] lasts on this Character when [method play] is given no length,
## in seconds, in place of the catalog's default. Entries already playing keep theirs.
func set_default_length(id: Reaction.Id, length_s: float) -> void:
	_own_lengths_s[id] = length_s


## Sets what Idle looks at. Null means no cause.
func set_idle_cause(cause: ReactionCause) -> void:
	_idle.cause = cause if cause != null else ReactionCause.none()


## Advances every entry by [param delta_s] seconds, and returns the played entries that
## ran out in this step, which are no longer active.
func advance(delta_s: float) -> Array[ActiveReaction]:
	var ended: Array[ActiveReaction] = []
	for entry in _entries:
		entry.elapsed_s += delta_s
		if not entry.held and entry.elapsed_s >= entry.length_s:
			ended.append(entry)
	for entry in ended:
		_entries.erase(entry)
	return ended


## The entry that owns the face and gaze. Never null: Idle when nothing else is active.
func winner() -> ActiveReaction:
	var best_script: ActiveReaction = null
	var best_gameplay := _idle
	var best_priority := _priority(_idle.id)
	for entry in _entries:
		if entry.band == Reaction.Band.SCRIPT:
			if best_script == null or entry.order > best_script.order:
				best_script = entry
			continue
		var priority := _priority(entry.id)
		if (
			priority > best_priority
			or (priority == best_priority and entry.order > best_gameplay.order)
		):
			best_gameplay = entry
			best_priority = priority
	if best_script != null:
		return best_script
	return best_gameplay


## Every active entry, Idle included, oldest first.
func active() -> Array[ActiveReaction]:
	var sorted := _entries.duplicate()
	sorted.sort_custom(
		func(a: ActiveReaction, b: ActiveReaction) -> bool:
			return a.order < b.order,
	)
	return sorted


## Whether [param id] is active in either band.
func is_active(id: Reaction.Id) -> bool:
	for entry in _entries:
		if entry.id == id:
			return true
	return false


func _start(id: Reaction.Id, cause: ReactionCause, band: Reaction.Band) -> ActiveReaction:
	var entry := _find(id, band)
	if entry == null:
		entry = ActiveReaction.new()
		entry.id = id
		entry.band = band
		_entries.append(entry)
	entry.cause = cause if cause != null else ReactionCause.none()
	entry.elapsed_s = 0.0
	entry.order = _take_order()
	return entry


func _find(id: Reaction.Id, band: Reaction.Band) -> ActiveReaction:
	for entry in _entries:
		if entry.id == id and entry.band == band:
			return entry
	return null


func _take_order() -> int:
	_next_order += 1
	return _next_order


func _priority(id: Reaction.Id) -> int:
	var spec := _catalog.spec(id)
	return spec.priority if spec != null else 0


func _default_length_s(id: Reaction.Id) -> float:
	if _own_lengths_s.has(id):
		return _own_lengths_s[id]
	var spec := _catalog.spec(id)
	return spec.default_length_s if spec != null else 0.0
