class_name RubbleyReactionWiring
extends Node
## Turns what Rubbley's components signal into Reactions on his [ReactionLayer] (ADR 0022):
## Hit, Deflect, Spin, Cast, Attracting, Grow, Captured, Released and Stunned, and where
## Idle looks (#60, #220, #224, #228). It holds no gameplay state of its own and changes
## nothing in play.

## Rubbley's Reaction layer.
@export var layer: ReactionLayer
## Rubbley's moves: Attract, Repel, the Gravity Well and the aim.
@export var moves: RubbleyMoves
## Rubbley's Spin and its Deflects.
@export var spin: RubbleySpin
## Rubbley's Mass, which signals each absorb.
@export var mass: RubbleyMass
## Reports Rubbley's contacts and their speed.
@export var contacts: ContactReporter
## Rubbley's gravity component, which signals Captures.
@export var gravity_body: GravityBody
## Rubbley's body.
@export var body: RigidBody3D
## Rubbley's Stunnable. Optional: nothing stuns Rubbley yet.
@export var stunnable: Stunnable
## The wiring's numbers.
@export var tuning: ReactionWiringTuning


static func _flat(vector: Vector3) -> Vector2:
	return Vector2(vector.x, vector.z)


func _ready() -> void:
	contacts.contacted.connect(_on_contacted)
	spin.deflected.connect(_on_deflected)
	spin.fired.connect(_on_spin_fired)
	moves.gravity_well_placed.connect(_on_cast_at)
	moves.repel_pulse_fired.connect(_on_repel_fired)
	moves.gravity_ripple_fired.connect(_on_repel_fired)
	moves.targeted_repel_fired.connect(_on_targeted_repel_fired)
	moves.attract_started.connect(_on_attract_started)
	moves.attract_ended.connect(_on_attract_ended)
	mass.absorbed.connect(_on_absorbed)
	gravity_body.captured.connect(_on_captured)
	gravity_body.released.connect(_on_released)
	if stunnable != null:
		stunnable.stunned.connect(_on_stunned)


func _process(_delta: float) -> void:
	layer.set_idle_cause(idle_cause())


## What Idle looks at now: the glowing body under the aim, else the nearest body closing on
## Rubbley within the gaze range of his surface, else along his movement.
func idle_cause() -> ReactionCause:
	var aimed := moves.aim_target()
	if aimed != null and is_instance_valid(aimed.body()):
		return ReactionCause.of_node(aimed.body())
	var closing := _nearest_closing_body()
	if closing != null:
		return ReactionCause.of_node(closing)
	return ReactionCause.along_movement()


func _on_contacted(other: Node3D, relative_speed_m_per_s: float, _direction: Vector3) -> void:
	if spin.is_spinning() or relative_speed_m_per_s < tuning.hit_min_speed_m_per_s:
		return
	var strength := tuning.hit_strength(relative_speed_m_per_s)
	layer.play(Reaction.Id.HIT, ReactionCause.of_node(other).with_strength(strength))


func _on_deflected(other: RigidBody3D) -> void:
	layer.play(Reaction.Id.DEFLECT, ReactionCause.of_node(other))


func _on_spin_fired() -> void:
	layer.play(Reaction.Id.SPIN, ReactionCause.along_movement())


func _on_cast_at(at: Vector3) -> void:
	layer.play(Reaction.Id.CAST, ReactionCause.at_point(at))


func _on_repel_fired(at: Vector3, _radius_m: float) -> void:
	_on_cast_at(at)


func _on_targeted_repel_fired(target: Targetable) -> void:
	layer.play(Reaction.Id.CAST, ReactionCause.of_node(target.body()))


func _on_attract_started(target: Targetable) -> void:
	var cause_node: Node3D = target.body() if target != null else body
	layer.hold(Reaction.Id.ATTRACTING, ReactionCause.of_node(cause_node))


func _on_attract_ended() -> void:
	layer.release(Reaction.Id.ATTRACTING)


func _on_absorbed(_mass_kg: float, at: Vector3) -> void:
	layer.play(Reaction.Id.GROW, ReactionCause.at_point(at))


func _on_captured(primary: GravityBody) -> void:
	layer.play(Reaction.Id.CAPTURED, ReactionCause.of_node(primary.body))


func _on_released(_primary: GravityBody) -> void:
	layer.play(Reaction.Id.RELEASED, ReactionCause.along_movement())


func _on_stunned(duration_s: float) -> void:
	layer.play(Reaction.Id.STUNNED, ReactionCause.unfocused(), duration_s)


# The nearest body other than Rubbley whose surface is within the gaze range of his and
# which is moving toward him, or null.
func _nearest_closing_body() -> RigidBody3D:
	var own_position := _flat(body.global_position)
	var own_velocity := _flat(body.linear_velocity)
	var own_radius := CharacterRadius.of(body)
	var nearest: RigidBody3D = null
	var nearest_gap := INF
	for node in get_tree().get_nodes_in_group(GravityBody.GROUP):
		var other := (node as GravityBody).body
		if other == null or other == body or not is_instance_valid(other):
			continue
		var offset := own_position - _flat(other.global_position)
		var gap := offset.length() - own_radius - CharacterRadius.of(other)
		if gap > tuning.idle_gaze_range_m or gap >= nearest_gap:
			continue
		if (_flat(other.linear_velocity) - own_velocity).dot(offset) <= 0.0:
			continue
		nearest = other
		nearest_gap = gap
	return nearest
