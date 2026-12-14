extends Node
## PROTOTYPE (ticket 120). The gravity sandbox with its Debris fields held one of three
## ways, to judge by feel. Press 1 for Free, 2 for Rings, 3 for Kept: the sandbox
## restarts from the same seed with that hold. Rubbley plays as usual.

const SANDBOX := preload("res://game/levels/sandbox_level.tscn")
const GRAVITY_TUNING := preload("res://game/gravity/gravity_tuning.tres")
const FIELD_PATHS: Array[NodePath] = [
	^"Debris/Planet1Ring",
	^"Debris/Planet2Ellipses",
	^"Debris/Planet3WideOrbits",
]
const HOLD_KEYS := {
	KEY_1: OrbitKeeper.Hold.FREE,
	KEY_2: OrbitKeeper.Hold.RINGS,
	KEY_3: OrbitKeeper.Hold.KEPT,
}
const HOLD_LABELS := [
	"1  Free: nothing holds the Orbits (main today)",
	"2  Rings: capture assist rounds Orbits inside the Capture Radius",
	"3  Kept: each piece is held to the Orbit it was launched on",
]

## The hold the sandbox restarts with; kept across restarts.
static var chosen_hold := OrbitKeeper.Hold.FREE

var _keeper: OrbitKeeper
var _status: Label


func _ready() -> void:
	var level := SANDBOX.instantiate() as Level
	add_child(level)
	_keeper = OrbitKeeper.new()
	_keeper.name = "OrbitKeeper"
	_keeper.hold = chosen_hold
	_keeper.gravity_tuning = GRAVITY_TUNING
	for path in FIELD_PATHS:
		_keeper.fields.append(level.get_node(path) as DebrisField)
	add_child(_keeper)

	var layer := CanvasLayer.new()
	add_child(layer)
	_status = Label.new()
	_status.position = Vector2(16, 16)
	layer.add_child(_status)


func _process(_delta: float) -> void:
	var pieces := _keeper.pieces().size()
	_status.text = "%s\n%d orbiting pieces left. Press 1, 2 or 3 to restart with a hold." % [
		HOLD_LABELS[chosen_hold],
		pieces,
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not HOLD_KEYS.has(key.physical_keycode):
		return
	chosen_hold = HOLD_KEYS[key.physical_keycode]
	get_tree().reload_current_scene()
