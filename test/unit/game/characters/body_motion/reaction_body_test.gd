extends SimulationTestSuite
## ReactionBody on the real Rubbley scene (GDD Body Animation, ADR 0003): the deform lands
## in world space on a rotated body, never touches physics, and leaves the pivot alone
## while he is off screen.

const RUBBLEY_SCENE := preload("res://game/bodies/rubbley/rubbley.tscn")

var _rubbley: PlayPlaneBody
var _layer: ReactionLayer
var _visual: Node3D


## A Hit from +X squashes along world X however Rubbley is turned.
func test_hit_squashes_along_world_x_on_a_rotated_body() -> void:
	_build_world(true)
	_rubbley.freeze = true
	_rubbley.global_basis = (
		Basis(Vector3.UP, deg_to_rad(90.0)) * Basis(Vector3.RIGHT, deg_to_rad(40.0))
	)
	await get_tree().physics_frame
	_layer.play(Reaction.Id.HIT, ReactionCause.at_point(_rubbley.global_position + Vector3.RIGHT))
	await step_seconds(0.05)
	assert_float(_extent(Vector3.RIGHT)).is_less(1.0)
	assert_float(_extent(Vector3.BACK)).is_greater(1.0)


## Hit, Grow and Attracting together leave the body's scale and collider untouched.
func test_body_motion_never_touches_physics() -> void:
	_build_world(true)
	await get_tree().physics_frame
	var collider := _rubbley.get_node("Collider") as CollisionShape3D
	var sphere := collider.shape as SphereShape3D
	var scale := _rubbley.scale
	var collider_transform := collider.transform
	var radius_m := sphere.radius
	_layer.play(Reaction.Id.HIT, ReactionCause.at_point(_rubbley.global_position + Vector3.LEFT))
	_layer.play(Reaction.Id.GROW)
	_layer.hold(Reaction.Id.ATTRACTING)
	await step_seconds(1.0)
	assert_bool(_visual.transform.is_equal_approx(Transform3D.IDENTITY)).is_false()
	assert_vector(_rubbley.scale).is_equal(scale)
	assert_bool(collider.transform.is_equal_approx(collider_transform)).is_true()
	assert_float(sphere.radius).is_equal(radius_m)


## Off screen, a Hit leaves the pivot where it was.
func test_off_screen_leaves_the_pivot_alone() -> void:
	_build_world(false)
	await get_tree().physics_frame
	assert_bool(_layer.is_on_screen()).is_false()
	var resting := _visual.transform
	_layer.play(Reaction.Id.HIT, ReactionCause.at_point(_rubbley.global_position + Vector3.LEFT))
	await step_seconds(0.3)
	assert_bool(_visual.transform.is_equal_approx(resting)).is_true()


## Spin turns only the mesh: Rubbley's angular velocity and basis come out exactly as they
## do when nothing plays, while the pivot shows the spin.
func test_spin_never_touches_the_body() -> void:
	var still := await _tumble_for(0.4, false)
	var spun := await _tumble_for(0.4, true)
	var still_velocity: Vector3 = still[0]
	var spun_velocity: Vector3 = spun[0]
	var still_basis: Basis = still[1]
	var spun_basis: Basis = spun[1]
	assert_vector(spun_velocity).is_equal_approx(still_velocity, Vector3.ONE * 1e-5)
	assert_bool(spun_basis.is_equal_approx(still_basis)).is_true()
	assert_bool(_visual.transform.basis.is_equal_approx(Basis.IDENTITY)).is_false()


# Rubbley alone at the origin with gravity. On screen drops the layer's notifier, which
# counts as on screen; off screen gives it one that is never in view.
func _build_world(on_screen: bool) -> void:
	var world: Node3D = auto_free(Node3D.new())
	add_child(world)
	var gravity_system := GravitySystem.new()
	gravity_system.tuning = GravityTuning.new()
	world.add_child(gravity_system)
	_rubbley = RUBBLEY_SCENE.instantiate() as PlayPlaneBody
	world.add_child(_rubbley)
	_layer = _rubbley.get_node("ReactionLayer") as ReactionLayer
	_visual = _rubbley.get_node("Visual") as Node3D
	_layer.on_screen = null if on_screen else auto_free(VisibleOnScreenNotifier3D.new())


# How far the deformed unit sphere reaches along world [param direction].
func _extent(direction: Vector3) -> float:
	return (_visual.global_basis.transposed() * direction).length()


# Sets Rubbley tumbling, plays Spin when [param spin], and steps [param seconds]. Returns
# his angular velocity and basis. The run without Spin leaves the tree afterwards.
func _tumble_for(seconds: float, spin: bool) -> Array:
	_build_world(true)
	_rubbley.angular_velocity = Vector3(0.3, 1.2, -0.4)
	await get_tree().physics_frame
	if spin:
		_layer.play(Reaction.Id.SPIN)
	await step_seconds(seconds)
	var result := [_rubbley.angular_velocity, _rubbley.global_basis]
	if not spin:
		# Take this world out of the tree so the next Rubbley tumbles alone.
		remove_child(_rubbley.get_parent())
	return result
