class_name ContactReporter
extends Node
## Reports each contact its body starts, and how fast the two bodies met, for Reactions
## (ADR 0022). It changes nothing about the contact. The speed is measured from the
## velocities both bodies had before the tick's contact was solved, as [RubbleyMass]
## measures damage.
## A frozen body, such as an Anchored planet, may hear no contacts from the physics
## engine, so a reporter on one ignores its own and is told of each contact by the
## reporter on the other body instead. Each contact reaches each Character once.

## [param body] started touching [param other] at [param relative_speed_m_per_s].
## [param direction] is the unit vector from [param other] toward [param body] on the
## Play Plane.
signal contacted(other: Node3D, relative_speed_m_per_s: float, direction: Vector3)

# Every reporter in the tree, keyed by its body.
static var _by_body: Dictionary[Node3D, ContactReporter] = { }

## The body whose contacts this reports. It needs [member RigidBody3D.contact_monitor].
@export var body: RigidBody3D

# Every gravity body's velocity before this tick's physics step, this body's included,
# keyed by body: by the time a contact is reported, it has already been solved.
var _velocities_before: Dictionary[RigidBody3D, Vector3] = { }


## Returns the reporter on [param physics_body], or null when it has none.
static func of(physics_body: Node3D) -> ContactReporter:
	if _by_body.has(physics_body):
		return _by_body[physics_body]
	return null


func _enter_tree() -> void:
	if body != null:
		_by_body[body] = self


func _ready() -> void:
	assert(body != null, "%s needs a body" % name)
	assert(body.contact_monitor, "%s needs contact monitoring on its body" % name)
	body.body_entered.connect(_on_body_entered)


func _physics_process(_delta: float) -> void:
	_velocities_before.clear()
	_velocities_before[body] = body.linear_velocity
	for node in get_tree().get_nodes_in_group(GravityBody.GROUP):
		var other := (node as GravityBody).body
		if other != null:
			_velocities_before[other] = other.linear_velocity


func _exit_tree() -> void:
	if _by_body.has(body) and _by_body[body] == self:
		_by_body.erase(body)


## Tells the reporter [param other] started touching its body at
## [param relative_speed_m_per_s], from [param direction] (from [param other] toward the
## body), and signals [signal contacted]. The reporter on the other body calls it when
## this body is frozen.
func note_contact(other: Node3D, relative_speed_m_per_s: float, direction: Vector3) -> void:
	contacted.emit(other, relative_speed_m_per_s, direction)


func _on_body_entered(other_node: Node) -> void:
	var other := other_node as Node3D
	if other == null or other.is_queued_for_deletion() or body.freeze:
		return
	var speed := (_velocity_before(body) - _velocity_before(other)).length()
	var offset := body.global_position - other.global_position
	offset.y = 0.0
	var direction := offset.normalized()
	note_contact(other, speed, direction)
	var other_rigid := other as RigidBody3D
	if other_rigid != null and other_rigid.freeze:
		var other_reporter := ContactReporter.of(other_rigid)
		if other_reporter != null:
			other_reporter.note_contact(body, speed, -direction)


# Returns [param node]'s velocity before this tick's step: a rigid body's from the record,
# or its velocity now if it wasn't recorded, and zero for anything that isn't rigid.
func _velocity_before(node: Node3D) -> Vector3:
	var rigid := node as RigidBody3D
	if rigid == null:
		return Vector3.ZERO
	if _velocities_before.has(rigid):
		return _velocities_before[rigid]
	return rigid.linear_velocity
