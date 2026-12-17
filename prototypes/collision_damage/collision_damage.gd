extends Node
## PROTOTYPE (ticket 136). The gravity sandbox with Rubbley's collision damage taken by one
## of five candidate rules, to judge by feel. Press 1 to 5 to restart from the same seed
## with that rule. Rubbley plays as usual; the corner shows his Mass and the last hit.

const RULE_KEYS := { KEY_1: 0, KEY_2: 1, KEY_3: 2, KEY_4: 3, KEY_5: 4 }
const KIND_NAMES := ["debris", "free body", "Anchored"]

## The rule the sandbox restarts with, by index into [method DamageRule.candidates]; kept
## across restarts.
static var chosen_rule := 0

var _mass: DamageRuleMass
var _rule: DamageRule
var _status: Label


func _ready() -> void:
	_rule = DamageRule.candidates()[chosen_rule]
	var level := SandboxDamageTrial.build(_rule)
	_mass = level.rubbley_mass as DamageRuleMass
	add_child(level)

	var layer := CanvasLayer.new()
	add_child(layer)
	_status = Label.new()
	_status.position = Vector2(16, 16)
	layer.add_child(_status)


func _process(_delta: float) -> void:
	var last := "no hits yet"
	if not _mass.hits.is_empty():
		var hit: DamageRuleMass.Hit = _mass.hits[-1]
		last = "last hit: %s, %.1f N·s at %.1f m/s, took %.2f kg (%.0f%%)" % [
			KIND_NAMES[hit.kind],
			hit.impulse_n_s,
			hit.closing_m_per_s,
			hit.lost_kg,
			100.0 * hit.lost_kg / hit.rubbley_mass_kg,
		]
	_status.text = "%d  %s\nMass %.2f kg | %s\n%s\nPress 1 to 5 to restart with a rule." % [
		chosen_rule + 1,
		_rule.label,
		_mass.body.mass,
		SandboxDamageTrial.summary(_mass),
		last,
	]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not RULE_KEYS.has(key.physical_keycode):
		return
	chosen_rule = RULE_KEYS[key.physical_keycode]
	get_tree().reload_current_scene()
