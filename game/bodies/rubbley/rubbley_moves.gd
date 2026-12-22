class_name RubbleyMoves
extends Node
## Turns each tick's Move Input frame into Rubbley's moves (ADR 0012). When Attract
## starts, whatever is under the aim decides its use, and that target stays locked
## until release: Attract on self raises Rubbley's Gravega multiplier, a Targeted
## Attract raises the multiplier on his pair with the glowing body, and Attract into empty
## space places a Gravity Well, replacing any Well still active. Repel fires once, and the
## aim decides its use too: a Repel Pulse on Rubbley, a Targeted Repel on a glowing body,
## or a Gravity Ripple in empty space ([RepelImpulse] has the maths). Spin fires whatever
## else is going on, and [RubbleySpin] decides whether its lockout lets it.
## Every move draws on Rubbley's Stamina (ADR 0017): Attract drains it while held, less on
## a Celestial Body, and ends when it runs out; a Gravity Well, Repel and Spin each cost a
## fixed amount. A move Rubbley can't afford doesn't fire.
## It runs before the [GravitySystem] in the tick, so a multiplier applies at once.
## It signals each Repel, for its cue, and each move refused for want of Stamina, for
## the HUD. For Reactions it also signals Attract on self or a body starting and ending,
## and each Gravity Well placed, and tells each body a Repel reaches, and a Targeted
## Attract's body, through their components.

## An Attract on self, when [param target] is null, or a Targeted Attract on
## [param target] started. Attract into empty space places a Gravity Well instead.
signal attract_started(target: Targetable)
## The Attract that [signal attract_started] signalled ended.
signal attract_ended
## A Gravity Well was placed at [param at].
signal gravity_well_placed(at: Vector3)

## A Repel Pulse fired from [param at], reaching [param radius_m].
signal repel_pulse_fired(at: Vector3, radius_m: float)
## A Gravity Ripple went out from [param at], reaching [param radius_m].
signal gravity_ripple_fired(at: Vector3, radius_m: float)
## A Targeted Repel pushed Rubbley and [param target] apart.
signal targeted_repel_fired(target: Targetable)
## A move didn't fire because Rubbley hadn't the Stamina for it. A Spin its lockout
## refuses isn't one.
signal move_refused

## Rubbley's effective Stats and live Stamina.
@export var live_stats: RubbleyLiveStats
## Rubbley's gravity, whose Gravega multipliers Attract raises.
@export var gravity_body: GravityBody
## Rubbley's sphere collider, whose radius decides when the aim is on him.
@export var collider: CollisionShape3D
## What an untargeted Attract places.
@export var gravity_well_scene: PackedScene
## Rubbley's Spin, which a Spin press fires.
@export var spin: RubbleySpin

## A frame to read instead of Move Input's, for simulation tests (ADR 0018). Null in play.
var injected_frame: MoveInputFrame

var _attracting_self := false
# The frame this tick's moves read, for the aim target. Null before the first tick.
var _frame: MoveInputFrame
# The glowing body a Targeted Attract has locked, until release.
var _attract_target: Targetable
# The one Gravity Well that may be active, until it ends or a new one replaces it.
var _gravity_well: GravityWell


# Registers Rubbley as the one a controller aims around.
func _enter_tree() -> void:
	if MoveInputService.instance != null:
		MoveInputService.instance.register_rubbley(
			gravity_body.body,
			collider.shape as SphereShape3D,
		)


func _ready() -> void:
	assert(live_stats != null, "%s needs RubbleyLiveStats" % name)
	assert(gravity_body != null, "%s needs a GravityBody" % name)
	assert(collider != null and collider.shape is SphereShape3D, "%s needs a sphere" % name)
	assert(gravity_well_scene != null, "%s needs a Gravity Well scene" % name)
	assert(spin != null, "%s needs a RubbleySpin" % name)


func _physics_process(delta: float) -> void:
	var frame := injected_frame
	if frame == null:
		frame = MoveInputService.instance.frame
	_frame = frame
	match frame.attract:
		MoveInputFrame.Attract.PRESSED:
			_end_attract()
			_start_attract(
				frame.aim,
				frame.aim_hit_radius_m,
				frame.aim_rubbley_hit_radius_m,
				frame.attract_needs_body,
			)
		MoveInputFrame.Attract.HELD:
			pass
		_:
			# Released, or idle after a release missed while the tree was paused.
			_end_attract()
	_drain_attract(delta)
	if frame.well_placed:
		_try_place_gravity_well(frame.aim)
	if frame.repel_fired:
		_repel(frame.aim, frame.aim_hit_radius_m, frame.aim_rubbley_hit_radius_m)
	if frame.spin_fired:
		_spin()


func _exit_tree() -> void:
	if MoveInputService.instance != null:
		MoveInputService.instance.unregister_rubbley(gravity_body.body)


## Whether Rubbley is Attracting on self this tick, so debris that hits him is absorbed.
func is_attracting_self() -> bool:
	return _attracting_self


## The glowing body a Targeted Attract has locked, or null when there is none.
func attract_target() -> Targetable:
	return _attract_target if is_instance_valid(_attract_target) else null


## The glowing body under this tick's aim, resolved as a Repel resolves it, or null when
## the aim is on Rubbley or empty space, or before the first tick.
func aim_target() -> Targetable:
	if _frame == null:
		return null
	var targetables := Targetable.all_in(get_tree())
	var target := _target_under(
		_frame.aim,
		_frame.aim_hit_radius_m,
		_frame.aim_rubbley_hit_radius_m,
		targetables,
	)
	if target.kind != AimTarget.Kind.CELESTIAL_BODY:
		return null
	return targetables[target.body_index]


func _start_attract(
	aim: Vector3,
	hit_radius_m: float,
	rubbley_hit_radius_m: float,
	needs_body: bool,
) -> void:
	var stats := live_stats.effective
	var targetables := Targetable.all_in(get_tree())
	var target := _target_under(aim, hit_radius_m, rubbley_hit_radius_m, targetables)
	match target.kind:
		AimTarget.Kind.RUBBLEY:
			_refuse_if_empty()
			_attracting_self = true
			gravity_body.gravega_multiplier = stats.attract_self_multiplier
			gravity_body.passive_gravega_multiplier = stats.attract_self_passive_multiplier
			attract_started.emit(null)
		AimTarget.Kind.CELESTIAL_BODY:
			_refuse_if_empty()
			_attract_target = targetables[target.body_index]
			gravity_body.pair_multipliers[_attract_target.gravity_body] = (
				stats.attract_celestial_multiplier
			)
			_attract_target.note_attract_started(gravity_body.body)
			attract_started.emit(_attract_target)
		AimTarget.Kind.EMPTY_SPACE:
			if not needs_body:
				_try_place_gravity_well(aim)


# Drains Stamina for a held Attract on self or on a body, ending it once Stamina is gone.
# The press tick drains too, so an Attract pressed with none left never takes effect.
func _drain_attract(delta: float) -> void:
	var stats := live_stats.effective
	var per_second := 0.0
	if _attracting_self:
		per_second = stats.attract_self_drain_per_second
	elif _attract_target != null:
		per_second = stats.attract_celestial_drain_per_second
	else:
		return
	if not live_stats.stamina.drain(per_second, delta):
		_end_attract()


func _repel(aim: Vector3, hit_radius_m: float, rubbley_hit_radius_m: float) -> void:
	var stats := live_stats.effective
	var targetables := Targetable.all_in(get_tree())
	var target := _target_under(aim, hit_radius_m, rubbley_hit_radius_m, targetables)
	var cost := stats.repel_cost
	if target.kind == AimTarget.Kind.RUBBLEY:
		cost = stats.repel_pulse_cost
	if not live_stats.stamina.spend(cost):
		move_refused.emit()
		return
	var rubbley := gravity_body.body
	match target.kind:
		AimTarget.Kind.RUBBLEY:
			_push_away(
				rubbley.global_position,
				stats.repel_pulse_speed_m_per_s,
				stats.repel_pulse_radius_m,
				rubbley,
			)
			_stun_around(rubbley.global_position)
			repel_pulse_fired.emit(rubbley.global_position, stats.repel_pulse_radius_m)
		AimTarget.Kind.CELESTIAL_BODY:
			var body := targetables[target.body_index].body()
			var impulse := RepelImpulse.targeted_impulse(
				rubbley.global_position,
				body.global_position,
				stats.targeted_repel_impulse_n_s,
			)
			# An Anchored Body is frozen and takes none of it: Rubbley takes the whole push.
			if not body.freeze:
				body.apply_central_impulse(impulse)
			rubbley.apply_central_impulse(-impulse)
			targetables[target.body_index].gravity_body.note_repelled(rubbley.global_position)
			targeted_repel_fired.emit(targetables[target.body_index])
		AimTarget.Kind.EMPTY_SPACE:
			_push_away(aim, stats.gravity_ripple_speed_m_per_s, stats.gravity_ripple_radius_m, null)
			gravity_ripple_fired.emit(aim, stats.gravity_ripple_radius_m)


# Fires Spin if Rubbley can afford it, charging only a Spin its lockout lets fire.
func _spin() -> void:
	var cost := live_stats.effective.spin_cost
	if not live_stats.stamina.can_afford(cost):
		move_refused.emit()
	elif spin.fire():
		live_stats.stamina.spend(cost)


# Signals a refusal for a held Attract starting with no Stamina to drain, which this
# tick's drain then ends.
func _refuse_if_empty() -> void:
	if live_stats.stamina.current() <= 0.0:
		move_refused.emit()


# What is under [param aim], forgiving [param hit_radius_m], and
# [param rubbley_hit_radius_m] around Rubbley, with [param targetables] as the glowing
# bodies to pick from.
func _target_under(
	aim: Vector3,
	hit_radius_m: float,
	rubbley_hit_radius_m: float,
	targetables: Array[Targetable],
) -> AimTarget:
	var positions := PackedVector3Array()
	var radii := PackedFloat64Array()
	for targetable in targetables:
		positions.append(targetable.body_position())
		radii.append(targetable.radius_m())
	var sphere := collider.shape as SphereShape3D
	var rubbley_at := gravity_body.body.global_position
	return AimTarget.resolve(
		aim,
		rubbley_at,
		sphere.radius,
		positions,
		radii,
		hit_radius_m,
		rubbley_hit_radius_m,
	)


# Gives every gravity body in range of [param centre], except [param spared], a radial
# speed change, shrunk for bodies past the reference mass. Frozen bodies don't move, but
# every body in range, frozen or not, is told the Repel reached it.
func _push_away(
	centre: Vector3,
	speed_m_per_s: float,
	radius_m: float,
	spared: RigidBody3D,
) -> void:
	var stats := live_stats.effective
	var flat_centre := Vector2(centre.x, centre.z)
	for node in get_tree().get_nodes_in_group(GravityBody.GROUP):
		var gravity := node as GravityBody
		var body := gravity.body
		if body == null or body == spared:
			continue
		var at := body.global_position
		if flat_centre.distance_to(Vector2(at.x, at.z)) < radius_m:
			gravity.note_repelled(centre)
		if body.freeze:
			continue
		var change := RepelImpulse.radial_velocity_change(
			centre,
			body.global_position,
			radius_m,
			speed_m_per_s,
		)
		if change != Vector3.ZERO:
			var share := RepelImpulse.mass_share(
				body.mass,
				stats.radial_repel_reference_mass_kg,
				stats.radial_repel_mass_falloff,
			)
			body.apply_central_impulse(change * share * body.mass)


# Stuns every Stunnable body other than Rubbley within a Repel Pulse's radius of
# [param centre], measured on the Play Plane.
func _stun_around(centre: Vector3) -> void:
	var stats := live_stats.effective
	var flat_centre := Vector2(centre.x, centre.z)
	for stunnable in Stunnable.all_in(get_tree()):
		if stunnable.body == gravity_body.body:
			continue
		var at := stunnable.body.global_position
		if flat_centre.distance_to(Vector2(at.x, at.z)) < stats.repel_pulse_radius_m:
			stunnable.stun(stats.repel_pulse_stun_s)


func _end_attract() -> void:
	var was_attracting := _attracting_self or _attract_target != null
	if _attracting_self:
		gravity_body.gravega_multiplier = 1.0
		gravity_body.passive_gravega_multiplier = 1.0
		_attracting_self = false
	if is_instance_valid(_attract_target):
		gravity_body.pair_multipliers.erase(_attract_target.gravity_body)
		_attract_target.note_attract_ended()
	elif _attract_target != null:
		# The target was freed mid-Attract, so its pair can only be found as a freed key.
		for other: Variant in gravity_body.pair_multipliers.keys():
			if not is_instance_valid(other):
				gravity_body.pair_multipliers.erase(other)
	_attract_target = null
	if was_attracting:
		attract_ended.emit()


# Places a Gravity Well at [param aim] if Rubbley can afford it, else refuses.
func _try_place_gravity_well(aim: Vector3) -> void:
	if live_stats.stamina.spend(live_stats.effective.gravity_well_cost):
		_place_gravity_well(aim)
	else:
		move_refused.emit()


func _place_gravity_well(aim: Vector3) -> void:
	# Freed now, not queued, so the old Well pulls nothing more this tick.
	if is_instance_valid(_gravity_well):
		_gravity_well.free()
	var stats := live_stats.effective
	var well := gravity_well_scene.instantiate() as GravityWell
	well.strength_m_per_s2 = stats.gravity_well_strength_m_per_s2
	well.radius_m = stats.gravity_well_radius_m
	well.duration_s = stats.gravity_well_duration_s
	well.fade_s = stats.gravity_well_fade_s
	well.position = Vector3(aim.x, 0.0, aim.z)
	# This component is a plain Node, so a Well under it sits in world space and stays
	# where it was placed while Rubbley moves on.
	add_child(well)
	_gravity_well = well
	gravity_well_placed.emit(well.global_position)
