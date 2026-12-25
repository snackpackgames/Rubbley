extends GdUnitTestSuite
## Invariants on the touch settings in [code]project.godot[/code] (ADR 0013). Touch breaks on
## phones without them and no desktop run notices, so a change must fail here.


## Android forwards every touch move. Without this it holds back a pinch's moves, because
## the midpoint of an even pinch stays still.
func test_android_forwards_every_touch_move() -> void:
	assert_bool(_setting("input_devices/pointing/android/disable_scroll_deadzone")).is_true()
	assert_bool(_setting("input_devices/pointing/android/enable_pan_and_scale_gestures")).is_false()


## Neither pointer pretends to be the other.
func test_mouse_and_touch_do_not_emulate_each_other() -> void:
	assert_bool(_setting("input_devices/pointing/emulate_touch_from_mouse")).is_false()
	assert_bool(_setting("input_devices/pointing/emulate_mouse_from_touch")).is_false()


# The setting at [param path], failing if this Godot no longer has it under that name.
func _setting(path: String) -> bool:
	assert_bool(ProjectSettings.has_setting(path)) \
			.override_failure_message("Godot has no setting %s" % path) \
			.is_true()
	return ProjectSettings.get_setting(path)
