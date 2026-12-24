class_name BreakApart
extends Node
## Bursts a Character when its Break apart Reaction ends, played out or released (GDD Body
## Animation, #142, ADR 0022): the Visual pivot hides, the face dissolves where it is, and
## a [BreakApartBurst] goes off. The face and burst move out to the body's parent, so they
## finish even if the body is freed at once. It is visual only: it never frees the body or
## touches its collider.

## The burst has finished. Whatever owns the Character's destruction in play can free the
## body now.
signal burst_finished

## The burst every Character goes off in.
const BURST_SCENE := preload("res://game/characters/break_apart/break_apart_burst.tscn")

## The Character's Reaction layer, whose Break apart this waits on.
@export var layer: ReactionLayer
## The Character's body motion, which gives the body and how big it looks.
@export var reaction_body: ReactionBody
## The pivot over the body's mesh, which hides at the burst.
@export var visual: Node3D
## The Character's Floating Face. Null skips the dissolve.
@export var face: FloatingFace
## How the Character breaks apart. Null takes the body's [member BodyTuning.break_apart].
@export var tuning: BreakApartTuning
## The body's colour, which its chunks take and its dust leans on.
@export var color := Color.WHITE
## The entity's RNG component, whose [signal Rng.seeded] seeds how the pieces scatter.
@export var rng: Rng

var _has_burst := false
var _seed := 0


func _ready() -> void:
	assert(layer != null, "%s needs a ReactionLayer" % name)
	assert(reaction_body != null, "%s needs a ReactionBody" % name)
	assert(visual != null, "%s needs a Visual pivot" % name)
	if tuning == null:
		var play_plane_body := reaction_body.body as PlayPlaneBody
		if play_plane_body != null and play_plane_body.tuning != null:
			tuning = play_plane_body.tuning.break_apart
	assert(tuning != null, "%s needs a BreakApartTuning" % name)
	layer.ended.connect(_on_ended)
	if rng != null:
		rng.seeded.connect(_on_seeded)


## Whether the Character has burst. It bursts once.
func has_burst() -> bool:
	return _has_burst


func _on_seeded(source: RandomNumberGenerator) -> void:
	_seed = source.randi()


func _on_ended(active: ActiveReaction) -> void:
	if active.id != Reaction.Id.BREAK_APART or _has_burst:
		return
	_has_burst = true
	visual.hide()
	var level := reaction_body.body.get_parent()
	if is_instance_valid(face):
		face.reparent(level)
		face.dissolve(tuning.face_dissolve, tuning.dissolve_s, tuning.pop_face_grow)
	var burst := BURST_SCENE.instantiate() as BreakApartBurst
	level.add_child(burst)
	burst.global_position = reaction_body.body.global_position
	burst.particle_seed = _seed
	burst.finished.connect(_on_burst_finished)
	burst.fire(
		tuning,
		reaction_body.visual_radius_m(),
		color,
		BreakApartBurst.needs_cpu_particles(RenderingServer.get_video_adapter_name()),
	)


func _on_burst_finished() -> void:
	burst_finished.emit()
