class_name GravityBody
extends Node
## Makes a [RigidBody3D] take part in gravity (ADR 0016). It joins the
## [code]gravity_bodies[/code] group, which the level's [GravitySystem] reads every tick.
## Mass is read from [member RigidBody3D.mass], never stored here.
## It signals when a Repel reaches the body, Anchored or not, and when a Capture
## begins, ends or completes an Orbit (ADR 0018), for its Reactions.

## A Repel Pulse, Gravity Ripple or Targeted Repel from [param from] reached the body,
## whether or not it moved it.
signal repelled(from: Vector3)
## The capture assist took hold of this body round [param primary].
signal captured(primary: GravityBody)
## This body left the Orbit bound round [param primary], ending its Capture.
signal released(primary: GravityBody)
## [param other], captured by this body, completed its first Orbit of that Capture.
signal orbited_by(other: GravityBody)

## Whether the body pulls as well as being pulled (ADR 0006).
enum Role {
	## Pulls and is pulled: Rubbley, planets, asteroids, large enemies.
	CELESTIAL,
	## Is pulled but pulls nothing: debris, materials, small enemies.
	PASSIVE,
	## A Celestial Body level design holds in place: it pulls through Area point gravity
	## ([AnchoredPull]) and is never moved.
	ANCHORED,
}

## The group every [GravityBody] joins.
const GROUP := &"gravity_bodies"

## Whether this body pulls other bodies or is only pulled.
@export var role := Role.CELESTIAL
## The body gravity pulls and pushes. It is the component's own parent, wired in its scene.
@export var body: RigidBody3D
## An Anchored Body's Area point gravity, wired in its scene. Only [constant Role.ANCHORED] uses it.
@export var anchored_pull: AnchoredPull

## The current Gravega multiplier on every pair this body is in. Attract raises it above 1.
var gravega_multiplier := 1.0
## Extra Gravega multiplier on this body's pull on Passive Bodies (Debris, Materials,
## small enemies), on top of [member gravega_multiplier]. Attract on self raises it so
## Rubbley pulls collectibles in without pulling harder on Celestial Bodies.
var passive_gravega_multiplier := 1.0
## Gravega multipliers on single pairs, keyed by the other body, on top of both bodies'
## own. A Targeted Attract sets one on Rubbley's for the pair with its target.
var pair_multipliers: Dictionary[GravityBody, float] = { }


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if role == Role.ANCHORED:
		assert(anchored_pull != null, "%s is Anchored but has no AnchoredPull" % body.name)
		# Held in place for good: a static freeze still collides but never moves.
		body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		body.freeze = true


## Tells the body a Repel from [param from] reached it, and signals [signal repelled].
func note_repelled(from: Vector3) -> void:
	repelled.emit(from)


## Tells the body the capture assist took hold of it round [param primary], and
## signals [signal captured].
func note_captured(primary: GravityBody) -> void:
	captured.emit(primary)


## Tells the body it left the Orbit bound round [param primary], and signals
## [signal released].
func note_released(primary: GravityBody) -> void:
	released.emit(primary)


## Tells the body [param other] completed an Orbit round it, and signals
## [signal orbited_by].
func note_orbited_by(other: GravityBody) -> void:
	orbited_by.emit(other)
