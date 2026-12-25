class_name MoveInputService
extends Node
## Move Input, the autoload every control scheme feeds (ADR 0013). Once per physics tick, before
## gameplay, it latches the scheme's presses into one [MoveInputFrame]. Mouse + keyboard bind named
## [InputMap] actions and aim with the mouse. Touch goes through a [TouchRecogniser]: a swipe that
## starts on Rubbley is Spin, a pinch-in a Gravity Well, a pinch-out Repel and a two-finger drag
## Nudge, aimed at the pinch centre, and a long press on Rubbley or a glowing body Attracts it,
## aimed where the finger went down. A touch aim forgives by a hit radius that the [TouchReticle]
## shows. Both aim by a ray from the camera the [CameraRig] registers onto the Play Plane. A
## controller Attracts and Repels with the triggers, with hysteresis ([TriggerPress]), Spins with
## any face button, Nudges with the right stick and aims with a [ControllerAim] cursor around the
## Rubbley that registers himself, which the [AimCursor] shows. Every scheme is live at once. The
## mouse or a pinch takes the aim for its scheme, and any controller input takes it for the
## controller, so a trigger pulled with the stick at rest fires on Rubbley. Focus loss, pause, an
## open menu, a level unload, a touch cancel or a controller disconnect interrupt it: every move is
## released, fingers then down are ignored until they lift, and other input is swallowed until no
## button, key or trigger is held. Callers reach it through [member instance], typed, since Godot
## types a scene autoload's global only as its root's base type.

## A control scheme, as the owner of the aim.
enum Scheme {
	## The mouse aims.
	MOUSE_KEYBOARD,
	## A pinch centre aims.
	TOUCH,
	## The left stick's cursor aims.
	CONTROLLER,
}

## Runs before gameplay's physics tick, so gameplay reads this tick's frame.
const PHYSICS_PRIORITY := -100
## Every button action Move Input reads, all of which must be let go after an
## interruption. The triggers' actions are read through their [TriggerPress]es instead.
const ACTIONS: Array[StringName] = [
	&"attract",
	&"repel",
	&"spin",
	&"nudge_up",
	&"nudge_down",
	&"nudge_left",
	&"nudge_right",
	&"cycle_target",
]
# The Play Plane, y = 0, that the mouse aims onto.
const _PLAY_PLANE := Plane(Vector3.UP, 0.0)

## The running Move Input, set while the autoload is in the tree.
static var instance: MoveInputService

## The thresholds moves are recognised by.
@export var tuning: InputTuning
## Shows where a long press aims, and how forgiving that aim is.
@export var reticle: TouchReticle
## Shows where the controller aims, while it owns the aim.
@export var aim_cursor: AimCursor

## This tick's frame. Gameplay and the CameraRig read it and never write to it.
var frame := MoveInputFrame.new()

var _latch := MoveInputLatch.new()
var _touch: TouchRecogniser
var _controller: ControllerAim
var _cursor_fade: AimCursorFade
var _attract_trigger: TriggerPress
var _repel_trigger: TriggerPress
var _camera: Camera3D
# The Rubbley a controller aims around.
var _rubbley: Node3D
# Rubbley's sphere, whose radius decides when a long press is on him.
var _rubbley_sphere: SphereShape3D
var _aim_scheme := Scheme.MOUSE_KEYBOARD
# The last mouse or touch aim in the viewport: the mouse, or a pinch centre.
var _pointer := Vector2.ZERO
# Half the screen's short side in pixels, the unit screen lengths in tuning are shares of.
var _unit_px := 1.0
var _was_paused := false
# Whether the aim cursor shows: while the controller owns the aim.
var _cursor_shown := false
# Physics time in seconds, which the controller's release grace runs on.
var _physics_s := 0.0


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _enter_tree() -> void:
	instance = self


func _ready() -> void:
	assert(tuning != null, "Move Input needs an InputTuning")
	assert(reticle != null, "Move Input needs a TouchReticle")
	assert(aim_cursor != null, "Move Input needs an AimCursor")
	_controller = ControllerAim.new(tuning)
	_cursor_fade = AimCursorFade.new(aim_cursor.tuning)
	_attract_trigger = TriggerPress.new(tuning)
	_repel_trigger = TriggerPress.new(tuning)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_touch = TouchRecogniser.new(tuning)
	_touch.long_press_allowed = _is_on_attractable
	_touch.swipe_allowed = _is_on_rubbley
	_touch.spin_swiped.connect(_latch.fire_spin)
	_touch.pinched_in.connect(_on_pinched_in)
	_touch.pinched_out.connect(_on_pinched_out)
	_touch.long_pressed.connect(_on_long_pressed)
	_touch.long_press_released.connect(_latch.release_attract)
	_size_unit()
	get_viewport().size_changed.connect(_size_unit)
	# It keeps tracking releases while the game is paused, so input can stop being swallowed.
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = PHYSICS_PRIORITY


func _process(_delta: float) -> void:
	if _touch.is_long_pressing():
		reticle.show_at(_touch.long_press_point(), _touch_hit_radius_px())
	else:
		reticle.hide()
	if _cursor_shown and _camera != null:
		aim_cursor.show_at(
			_camera.unproject_position(frame.aim),
			_controller.is_on_rubbley(),
			_cursor_fade.opacity(),
		)
	else:
		aim_cursor.hide()


func _physics_process(delta: float) -> void:
	_physics_s += delta
	_touch.advance(_now_s())
	var paused := get_tree().paused
	if paused and not _was_paused:
		interrupt()
	_was_paused = paused
	var stick_nudge := _stick_nudge()
	var nudge := stick_nudge + _touch.nudge()
	_aim_controller()
	var aim := _play_plane_point(_pointer)
	var hit_radius_m := 0.0
	var rubbley_hit_radius_m := 0.0
	_cursor_shown = false
	# The one place the aim's owner decides how it aims and what shows.
	match _aim_scheme:
		Scheme.CONTROLLER:
			aim = Vector3(_controller.point().x, 0.0, _controller.point().y)
			_cursor_fade.advance(delta, _controller_is_active(stick_nudge))
			_cursor_shown = _cursor_fade.opacity() > 0.0
		Scheme.TOUCH:
			_cursor_fade.hide_now()
			hit_radius_m = _metres_across(_pointer, _touch_hit_radius_px())
			rubbley_hit_radius_m = _metres_across(_pointer, _rubbley_touch_radius_px())
		_:
			_cursor_fade.hide_now()
			rubbley_hit_radius_m = _metres_across(_pointer, _rubbley_mouse_radius_px())
	frame = _latch.tick(aim, nudge, _anything_held())
	frame.aim_hit_radius_m = hit_radius_m
	frame.aim_rubbley_hit_radius_m = rubbley_hit_radius_m


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _input(event: InputEvent) -> void:
	# On web, Godot turns a finger's moves into mouse motion too, even with emulation off, so
	# motion while a finger is down is that finger's. A real click still takes the aim.
	var mouse := event as InputEventMouse
	if mouse != null and not (mouse is InputEventMouseMotion and _touch.has_fingers_down()):
		_pointer = mouse.position
		_aim_scheme = Scheme.MOUSE_KEYBOARD
	# Drags and lifts are read here, before UI can take them, so no finger stays down for
	# good. Only a finger going down over UI is left to it.
	var touch := event as InputEventScreenTouch
	if event is InputEventScreenDrag or (touch != null and not touch.pressed):
		_touch_input(event)


func _unhandled_input(event: InputEvent) -> void:
	# Lifts were already read in _input.
	var touch := event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_touch_input(touch)
		return
	# Triggers press and release with hysteresis, not at the action's deadzone.
	var motion := event as InputEventJoypadMotion
	if motion != null:
		_trigger_input(motion)
		return
	if event is InputEventJoypadButton and event.is_pressed():
		_aim_scheme = Scheme.CONTROLLER
		_cursor_fade.mark_active()
	if event.is_action_pressed(&"cycle_target"):
		_controller.cycle()
	if event.is_action_pressed(&"attract"):
		_latch.press_attract()
	elif event.is_action_released(&"attract"):
		_latch.release_attract()
	if event.is_action_pressed(&"repel"):
		_latch.fire_repel()
	if event.is_action_pressed(&"spin"):
		_latch.fire_spin()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		interrupt()


## Releases every move and swallows input until nothing is held. Menus call it when they
## open, and Main when it unloads a level.
func interrupt() -> void:
	_latch.interrupt()
	_touch.drop()
	_attract_trigger.reset()
	_repel_trigger.reset()


## Which scheme owns the aim, the button prompts and whether the reticle or the aim
## cursor shows: the last to move the aim, or for a controller, the last used.
func aim_scheme() -> Scheme:
	return _aim_scheme


## Makes [param camera] the one the mouse aims through. The CameraRig calls it on
## entering the tree.
func register_camera(camera: Camera3D) -> void:
	_camera = camera


## Stops aiming through [param camera], if it is the registered one.
func unregister_camera(camera: Camera3D) -> void:
	if _camera == camera:
		_camera = null


## Makes [param body] the one a controller aims around, and at when its stick is at
## rest, with [param sphere] his collider's shape, whose radius decides when a long press
## or a rub is on him. Rubbley calls it on entering the tree.
func register_rubbley(body: Node3D, sphere: SphereShape3D) -> void:
	_rubbley = body
	_rubbley_sphere = sphere


## Stops aiming around [param body], if he is the registered one.
func unregister_rubbley(body: Node3D) -> void:
	if _rubbley == body:
		_rubbley = null
		_rubbley_sphere = null


## The registered Rubbley, or null when there is none in the tree.
func rubbley() -> Node3D:
	return _rubbley


# The point on the Play Plane under a point in the registered camera's viewport, or the
# last aim if there is no camera or its ray misses the plane.
func _play_plane_point(screen_point: Vector2) -> Vector3:
	if _camera == null:
		return frame.aim
	var origin := _camera.project_ray_origin(screen_point)
	var direction := _camera.project_ray_normal(screen_point)
	var hit: Variant = _PLAY_PLANE.intersects_ray(origin, direction)
	if hit is Vector3:
		return hit
	return frame.aim


# Feeds a touch or drag to the recogniser, timestamped now. A touch cancel interrupts.
func _touch_input(event: InputEvent) -> void:
	var now_s := _now_s()
	var drag := event as InputEventScreenDrag
	if drag != null:
		_touch.drag(drag.index, drag.position, now_s)
		return
	var touch := event as InputEventScreenTouch
	if touch.pressed:
		_touch.press(touch.index, touch.position, now_s)
		return
	if touch.canceled:
		interrupt()
	_touch.release(touch.index)


# A pinch-in places a Gravity Well at its centre, whatever is under it.
func _on_pinched_in(at: Vector2) -> void:
	_aim_by_touch(at)
	_latch.place_well()


# Whether [param screen_point] is on Rubbley or a glowing body, forgiving a finger, so a
# finger resting on empty space doesn't take the long press.
func _is_on_attractable(screen_point: Vector2) -> bool:
	if _rubbley == null or _camera == null:
		return false
	var positions := PackedVector3Array()
	var radii := PackedFloat64Array()
	for targetable in Targetable.all_in(get_tree()):
		positions.append(targetable.body_position())
		radii.append(targetable.radius_m())
	var target := AimTarget.resolve(
		_play_plane_point(screen_point),
		_rubbley.global_position,
		_rubbley_sphere.radius,
		positions,
		radii,
		_metres_across(screen_point, _touch_hit_radius_px()),
		_metres_across(screen_point, _rubbley_touch_radius_px()),
	)
	return target.kind != AimTarget.Kind.EMPTY_SPACE


# Whether [param screen_point] is on Rubbley, forgiving a finger by his touch radius, so
# only a finger that goes down on him can rub a Spin.
func _is_on_rubbley(screen_point: Vector2) -> bool:
	if _rubbley == null or _camera == null:
		return false
	var past_edge_m := (
		_flat(_play_plane_point(screen_point)).distance_to(_flat(_rubbley.global_position))
		- _rubbley_sphere.radius
	)
	return past_edge_m <= _metres_across(screen_point, _rubbley_touch_radius_px())


# A long press Attracts only on Rubbley or a glowing body, never placing a Gravity Well.
func _on_long_pressed(at: Vector2) -> void:
	_aim_by_touch(at)
	_latch.press_attract(true)


func _on_pinched_out(at: Vector2) -> void:
	_aim_by_touch(at)
	_latch.fire_repel()


# Makes the pinch centre [param at] the aim, forgiving a finger's imprecision.
func _aim_by_touch(at: Vector2) -> void:
	_pointer = at
	_aim_scheme = Scheme.TOUCH


# The clock touch events are timestamped on, in seconds.
func _now_s() -> float:
	return Time.get_ticks_usec() / 1_000_000.0


# How far past Rubbley's edge a finger still counts as on him, in pixels.
func _rubbley_touch_radius_px() -> float:
	return maxf(tuning.rubbley_touch_radius, tuning.touch_hit_radius) * _unit_px


# How far past Rubbley's edge a mouse click still counts as on him, in pixels.
func _rubbley_mouse_radius_px() -> float:
	return tuning.rubbley_mouse_radius * _unit_px


# How far a pinch centre or a long press forgives, in pixels.
func _touch_hit_radius_px() -> float:
	return tuning.touch_hit_radius * _unit_px


# Sizes the unit, half the screen's short side, to the viewport.
func _size_unit() -> void:
	var screen := get_viewport().get_visible_rect().size
	_unit_px = minf(screen.x, screen.y) / 2.0
	_touch.unit_px = _unit_px


# The right stick's Nudge: its raw travel once past the deadzone, as the prototype had.
func _stick_nudge() -> Vector2:
	var stick := Input.get_vector(&"nudge_left", &"nudge_right", &"nudge_down", &"nudge_up", 0.0)
	if stick.length() <= tuning.nudge_deadzone:
		return Vector2.ZERO
	return stick


# Moves the controller's cursor with the left stick, and gives the controller the aim
# when the stick tilts.
func _aim_controller() -> void:
	if _rubbley == null or _camera == null:
		return
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down", 0.0)
	var rubbley_at := _rubbley.global_position
	var unit_m := _metres_across(_camera.unproject_position(rubbley_at), _unit_px)
	_controller.update(stick, _flat(rubbley_at), unit_m, _aim_bodies(), _physics_s)
	if _controller.is_tilted():
		_aim_scheme = Scheme.CONTROLLER
		_cursor_fade.mark_active()


# Whether any controller stick or move is currently active, keeping the aim cursor lit.
func _controller_is_active(stick_nudge: Vector2) -> bool:
	return (
		_controller.is_tilted() or _attract_trigger.is_held()
		or _repel_trigger.is_held() or not stick_nudge.is_zero_approx()
	)


# Every glowing body the controller's cursor can pick.
func _aim_bodies() -> Array[ControllerAim.Body]:
	var bodies: Array[ControllerAim.Body] = []
	for targetable in Targetable.all_in(get_tree()):
		var at := _flat(targetable.body_position())
		var id := targetable.get_instance_id()
		bodies.append(ControllerAim.Body.new(id, at, targetable.radius_m()))
	return bodies


# How many metres on the Play Plane [param length_px] spans, rightward from
# [param screen_point].
func _metres_across(screen_point: Vector2, length_px: float) -> float:
	var from := _play_plane_point(screen_point)
	var to := _play_plane_point(screen_point + Vector2(length_px, 0.0))
	return _flat(to).distance_to(_flat(from))


# Presses or releases Attract and fires Repel as a trigger crosses its points. A trigger
# press gives the controller the aim.
func _trigger_input(motion: InputEventJoypadMotion) -> void:
	if motion.is_action(&"attract_trigger"):
		var edge := _attract_trigger.update(motion.axis_value)
		if edge == TriggerPress.Edge.PRESSED:
			_aim_scheme = Scheme.CONTROLLER
			_cursor_fade.mark_active()
			_latch.press_attract()
		elif edge == TriggerPress.Edge.RELEASED:
			_latch.release_attract()
	elif motion.is_action(&"repel_trigger"):
		if _repel_trigger.update(motion.axis_value) == TriggerPress.Edge.PRESSED:
			_aim_scheme = Scheme.CONTROLLER
			_cursor_fade.mark_active()
			_latch.fire_repel()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		interrupt()


# Whether a button, key or trigger is held, which swallowing waits on. Fingers don't
# count: the recogniser already ignores every finger down at an interruption until it
# lifts, and a finger whose lift the platform lost would otherwise swallow input for good.
func _anything_held() -> bool:
	if _attract_trigger.is_held() or _repel_trigger.is_held():
		return true
	for action in ACTIONS:
		if Input.is_action_pressed(action):
			return true
	return false
