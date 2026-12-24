class_name ReactionBody
extends Node
## Drives a Character's Visual pivot from its Reaction layer (GDD Body Animation, ADR 0022):
## a thin node over [BodyMotion] that works out each Reaction's axis and writes the
## deformation to [member visual] every rendered frame, in world space, after the body's own
## rotation, or after the orientation Spin turns it to. It is visual only: it never writes
## the body or its collider (ADR 0003).

## The Character's Reaction layer, whose active Reactions drive the motion.
@export var layer: ReactionLayer
## The Character's body, whose pose and velocity the motion reads.
@export var body: RigidBody3D
## The pivot between the body and its mesh, which the motion squashes, swells and moves.
@export var visual: Node3D
## The body's collider, whose sphere radius scales the motion's offsets.
@export var collider: CollisionShape3D
## How the body moves under each Reaction.
@export var tuning: BodyMotionTuning
## The entity's RNG component, whose [signal Rng.seeded] seeds the tremble and Idle's phase.
@export var rng: Rng

var _motion: BodyMotion
var _time_s := 0.0


func _ready() -> void:
	assert(layer != null, "%s needs a ReactionLayer" % name)
	assert(body != null, "%s needs a body" % name)
	assert(visual != null, "%s needs a Visual pivot" % name)
	assert(collider != null, "%s needs a collider" % name)
	assert(tuning != null, "%s needs a BodyMotionTuning" % name)
	var break_apart := _break_apart()
	if break_apart != null:
		layer.set_default_length(Reaction.Id.BREAK_APART, break_apart.beat_s)
	_motion = _new_motion(RandomNumberGenerator.new())
	layer.started.connect(_on_started)
	if rng != null:
		rng.seeded.connect(_on_seeded)


func _process(delta: float) -> void:
	advance(delta)


## The motion the face reads.
func motion() -> BodyMotion:
	return _motion


## The collider's sphere radius × the motion's swell, in metres: how big the Character looks.
func visual_radius_m() -> float:
	return _radius_m() * _motion.swell()


## Steps the motion by [param delta_s] seconds and writes it to [member visual]. Does nothing
## while the Character is off screen, so the pivot keeps its last pose. [method Node._process]
## calls it every frame.
func advance(delta_s: float) -> void:
	_time_s += delta_s
	if not layer.is_on_screen():
		return
	var camera := get_viewport().get_camera_3d()
	_motion.camera_back = camera.global_basis.z if camera != null else Vector3.BACK
	var active := layer.active()
	var axes: Dictionary[Reaction.Id, Vector3] = { }
	for entry in active:
		if _axis_moves(entry.id):
			axes[entry.id] = _axis(entry)
	_motion.step(delta_s, _time_s, active, axes)
	var pose := body.get_global_transform_interpolated().basis.orthonormalized()
	var unturn := pose.inverse()
	visual.basis = unturn * _motion.deform() * _motion.orientation(pose)
	visual.position = unturn * (_motion.offset() * _radius_m())


func _on_started(active: ActiveReaction) -> void:
	_motion.start(active, _axis(active))


func _on_seeded(source: RandomNumberGenerator) -> void:
	var seeded := RandomNumberGenerator.new()
	seeded.seed = source.randi()
	_motion = _new_motion(seeded)


func _new_motion(source: RandomNumberGenerator) -> BodyMotion:
	var motion_with_look := BodyMotion.new(tuning, source, source.randf() * TAU)
	motion_with_look.set_break_apart(_break_apart())
	return motion_with_look


# How the body's type breaks apart, or null when it doesn't.
func _break_apart() -> BreakApartTuning:
	var play_plane_body := body as PlayPlaneBody
	if play_plane_body == null or play_plane_body.tuning == null:
		return null
	return play_plane_body.tuning.break_apart


# The unit axis [param active] stretches or squashes along, on the Play Plane in world
# space, or zero when it has none.
func _axis(active: ActiveReaction) -> Vector3:
	var along := Vector3.ZERO
	match active.id:
		Reaction.Id.HIT, Reaction.Id.PUSHED:
			if _has_position(active.cause):
				along = body.global_position - _cause_position(active.cause)
		Reaction.Id.PULLED, Reaction.Id.PULLING:
			if _has_position(active.cause):
				along = _cause_position(active.cause) - body.global_position
		Reaction.Id.CAPTURED, Reaction.Id.RELEASED:
			along = body.linear_velocity
	along.y = 0.0
	if along.is_zero_approx():
		return Vector3.ZERO
	return along.normalized()


# Whether [param id]'s axis follows something that moves, so it is worked out every frame.
func _axis_moves(id: Reaction.Id) -> bool:
	return id in [
		Reaction.Id.PULLED,
		Reaction.Id.PULLING,
		Reaction.Id.CAPTURED,
		Reaction.Id.RELEASED,
	]


func _has_position(cause: ReactionCause) -> bool:
	match cause.kind:
		ReactionCause.Kind.NODE:
			return cause.is_live()
		ReactionCause.Kind.POINT:
			return true
	return false


func _cause_position(cause: ReactionCause) -> Vector3:
	if cause.kind == ReactionCause.Kind.NODE:
		return cause.node.global_position
	return cause.point


func _radius_m() -> float:
	var sphere := collider.shape as SphereShape3D
	return sphere.radius if sphere != null else 1.0
