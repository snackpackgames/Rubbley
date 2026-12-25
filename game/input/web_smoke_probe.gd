class_name WebSmokeProbe
extends Node
## Tells [code]scripts/web_smoke.mjs[/code] which moves the exported web build recognised, so
## CI can play the build it deploys with a real browser's touches (ADR 0011). It frees
## itself unless the page defines [code]window.rubbleySmokeProbe[/code], which only that
## script does, so it does nothing in a player's build.

# The array on the page that the script reads, created before the game loads.
const _PROBE := "window.rubbleySmokeProbe"


func _ready() -> void:
	if not OS.has_feature("web") or not JavaScriptBridge.eval("!!%s" % _PROBE):
		queue_free()
		return
	_report("ready")


func _physics_process(_delta: float) -> void:
	var frame := MoveInputService.instance.frame
	if frame.well_placed:
		_report("well")
	if frame.repel_fired:
		_report("repel")
	if frame.spin_fired:
		_report("spin")


func _report(move: String) -> void:
	var scheme: String = MoveInputService.Scheme.find_key(MoveInputService.instance.aim_scheme())
	JavaScriptBridge.eval("%s.push('%s %s')" % [_PROBE, move, scheme])
