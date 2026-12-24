class_name PlanetReactionWiring
extends Node
## Turns what a planet's components signal into Reactions on its [ReactionLayer] (ADR 0022):
## Hit, Pushed, Pulling and Orbited, and makes Idle look at Rubbley when he is near (#60,
## #224, #228). It holds no gameplay state of its own and changes nothing in play.

## The planet's Reaction layer.
@export var layer: ReactionLayer
## The planet's gravity component, which signals Repels and completed Orbits.
@export var gravity_body: GravityBody
## The planet's Targetable, which signals a Targeted Attract holding it.
@export var targetable: Targetable
## Reports the planet's contacts and their speed.
@export var contacts: ContactReporter
## The planet's body.
@export var body: RigidBody3D
## The wiring's numbers.
@export var tuning: ReactionWiringTuning


static func _flat(vector: Vector3) -> Vector2:
	return Vector2(vector.x, vector.z)


func _ready() -> void:
	contacts.contacted.connect(_on_contacted)
	gravity_body.repelled.connect(_on_repelled)
	gravity_body.orbited_by.connect(_on_orbited_by)
	targetable.attract_held.connect(_on_attract_held)
	targetable.attract_released.connect(_on_attract_released)


func _process(_delta: float) -> void:
	layer.set_idle_cause(idle_cause())


## What Idle looks at now: Rubbley while his surface is within the gaze range of the
## planet's, else nothing, which the face turns into its look-around.
func idle_cause() -> ReactionCause:
	if MoveInputService.instance == null:
		return ReactionCause.none()
	var rubbley := MoveInputService.instance.rubbley()
	if rubbley == null:
		return ReactionCause.none()
	var gap_m := (
		_flat(body.global_position).distance_to(_flat(rubbley.global_position))
		- CharacterRadius.of(body) - CharacterRadius.of(rubbley)
	)
	if gap_m > tuning.idle_gaze_range_m:
		return ReactionCause.none()
	return ReactionCause.of_node(rubbley)


# A planet plays Hit whether or not Rubbley is Spinning (#228).
func _on_contacted(other: Node3D, relative_speed_m_per_s: float, _direction: Vector3) -> void:
	if relative_speed_m_per_s < tuning.hit_min_speed_m_per_s:
		return
	var strength := tuning.hit_strength(relative_speed_m_per_s)
	layer.play(Reaction.Id.HIT, ReactionCause.of_node(other).with_strength(strength))


func _on_repelled(from: Vector3) -> void:
	layer.play(Reaction.Id.PUSHED, ReactionCause.at_point(from))


func _on_orbited_by(other: GravityBody) -> void:
	layer.play(Reaction.Id.ORBITED, ReactionCause.of_node(other.body))


func _on_attract_held(by: Node3D) -> void:
	layer.hold(Reaction.Id.PULLING, ReactionCause.of_node(by))


func _on_attract_released() -> void:
	layer.release(Reaction.Id.PULLING)
