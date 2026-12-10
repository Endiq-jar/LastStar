extends CharacterBody3D
## A light but dangerous Hollow scout with an evadable targeted strike.
signal defeated
const CREATURE := preload("res://assets/creatures/Ghost_Skull_Scout.glb")
const ORC := preload("res://assets/creatures/Orc_Scout.glb")
const FX := preload("res://scripts/fx.gd")
static var _warning_mesh: CylinderMesh
static var _warning_material: StandardMaterial3D
var is_orc := false
var hp := 260.0
var max_hp := 260.0
var max_poise := 90.0
var poise := 90.0
var _staggered := false
var _stagger_timer := 0.0
var _last_hit_element := -1
var _repeat_hits := 0
var _adapted_element := -1
var _power_multiplier := 1.0
var _player: Node3D
var _visual: Node3D
var _animation: AnimationPlayer
var _label: Label3D
var _warning: MeshInstance3D
var _target := Vector3.ZERO
var _timer := 2.5
var _slow_remaining := 0.0
var _state := "rest"
var _dead := false
var _view_culled := false


func set_view_culled(hidden: bool) -> void:
	if _view_culled == hidden:
		return
	_view_culled = hidden
	if _visual != null and is_instance_valid(_visual):
		_visual.visible = not hidden
	if _label != null and is_instance_valid(_label):
		_label.visible = not hidden


func is_view_culled() -> bool:
	return _view_culled


func _ready() -> void:
	hp *= _power_multiplier
	max_hp = hp
	poise = max_poise
	add_to_group("enemy")
	collision_layer = 8
	collision_mask = 1
	_player = get_tree().get_first_node_in_group("player") as Node3D
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.5
	collision.shape = capsule
	collision.position.y = 0.75
	add_child(collision)
	_visual = (ORC if is_orc else CREATURE).instantiate() as Node3D
	_visual.scale = Vector3.ONE * (0.52 if is_orc else 0.42)
	add_child(_visual)
	for child in _visual.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_animation = _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play("Idle" if is_orc else "Flying_Idle")
	_label = Label3D.new()
	_label.text = "%s · %d" % ["Vault raider" if is_orc else "Hollow scout", int(hp)]
	_label.position.y = 1.9
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.pixel_size = 0.004
	_label.outline_size = 6
	_label.visibility_range_end = 22.0
	_label.visibility_range_end_margin = 3.0
	add_child(_label)
	_warning = MeshInstance3D.new()
	_warning.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if _warning_mesh == null:
		_warning_mesh = CylinderMesh.new()
		_warning_mesh.top_radius = 1.65
		_warning_mesh.bottom_radius = 1.65
		_warning_mesh.height = 0.03
		_warning_mesh.radial_segments = 24
	if _warning_material == null:
		_warning_material = StandardMaterial3D.new()
		_warning_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_material.albedo_color = Color(1.0, 0.32, 0.16, 0.48)
	_warning.mesh = _warning_mesh
	_warning.material_override = _warning_material
	_warning.visible = false
	# Own the marker so it cannot be orphaned by a deferred parent add after a
	# rapid encounter unload. Top-level keeps the committed target in world space.
	_warning.top_level = true
	add_child(_warning)


func _active_target() -> Node3D:
	if get_tree().get_node_count_in_group("decoy") == 0:
		return _player
	for node in get_tree().get_nodes_in_group("decoy"):
		if node is Node3D and is_instance_valid(node) and not node.is_queued_for_deletion():
			var r := float(node.get_meta("taunt_radius", 9.0))
			if global_position.distance_squared_to(node.global_position) <= r * r:
				return node
	return _player


func _physics_process(delta: float) -> void:
	if _dead or _view_culled or Game.is_paused or not is_instance_valid(_player): return
	if _staggered:
		_stagger_timer -= delta
		if _stagger_timer <= 0.0:
			_staggered = false
			poise = max_poise
			_refresh_label()
		return
	poise = minf(max_poise, poise + delta * 5.0)
	_timer -= delta
	_slow_remaining = maxf(0.0, _slow_remaining - delta)
	var focus := _active_target()
	if _state == "rest":
		var toward := focus.global_position - global_position
		toward.y = 0
		if toward.length() > 2.5:
			var move_speed := 1.3 if _slow_remaining > 0.0 else 2.6
			velocity.x = toward.normalized().x * move_speed
			velocity.z = toward.normalized().z * move_speed
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(toward.x, toward.z), 6.0 * delta)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		velocity.y = maxf(velocity.y - 20.0 * delta, -30.0)
		move_and_slide()
		if _timer <= 0.0 and _can_target(10.0, focus):
			_target = focus.global_position
			_target.y = global_position.y + 0.08
			if is_instance_valid(_warning):
				_warning.global_position = _target
				_warning.visible = true
			_state = "warning"
			_timer = 1.25
			_play("Punch" if is_orc else "Headbutt")
	elif _timer <= 0.0:
		if is_instance_valid(_warning): _warning.visible = false
		var diff := _player.global_position - _target
		diff.y = 0
		if diff.length() < 1.65 and absf(_player.global_position.y - _target.y) < 2.5:
			_player.call("take_damage", Game.max_hp() * 0.10 * _power_multiplier, global_position)
		_state = "rest"
		_timer = 3.0
		_play("Idle" if is_orc else "Flying_Idle")


func apply_slow(duration: float) -> void:
	if not _dead: _slow_remaining = maxf(_slow_remaining, duration)


func interrupt_attack(recovery: float) -> void:
	if _dead: return
	_state = "rest"
	_timer = maxf(_timer, recovery)
	if is_instance_valid(_warning): _warning.visible = false
	_play("Idle" if is_orc else "Flying_Idle")


func is_staggered() -> bool:
	return _staggered


func take_stagger(amount: float) -> void:
	if _dead or _staggered: return
	poise = maxf(0.0, poise - maxf(0.0, amount))
	if poise <= 0.0:
		_staggered = true
		_stagger_timer = 2.6
		interrupt_attack(1.6)
	_refresh_label()


func take_hit(power: float, element: int, direction: Vector3) -> void:
	if _dead: return
	var final_power := maxf(0.0, power)
	if direction.length_squared() > 0.001:
		if _staggered:
			final_power *= 1.65
		else:
			var facing := Vector3(sin(_visual.rotation.y), 0.0, cos(_visual.rotation.y))
			if direction.normalized().dot(facing) > 0.25:
				final_power *= 1.45
		if element == _last_hit_element:
			_repeat_hits += 1
			if _repeat_hits >= 3:
				_adapted_element = element
		else:
			if (_last_hit_element == 0 and element == 1) or (_last_hit_element == 1 and element == 0):
				Game.toast.emit("✦ SWIRL · PYRO ✦")
				Game.play_audio("play_reaction")
				final_power *= 1.8
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1.0, 0.45, 0.15), 4.0)
			elif (_last_hit_element == 1 and element == 2) or (_last_hit_element == 2 and element == 1):
				Game.toast.emit("✦ OVERLOAD ✦")
				Game.play_audio("play_reaction")
				final_power *= 2.2
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1.0, 0.25, 0.85), 5.0)
			elif (_last_hit_element == 0 and element == 2) or (_last_hit_element == 2 and element == 0):
				Game.toast.emit("✦ SWIRL · ELECTRO ✦")
				Game.play_audio("play_reaction")
				final_power *= 1.8
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.75, 0.45, 1.0), 4.0)
			if _adapted_element >= 0 and element != _adapted_element:
				final_power *= 1.25
				_adapted_element = -1
			_last_hit_element = element
			_repeat_hits = 1
		if _adapted_element == element:
			final_power *= 0.72
	hp = maxf(0.0, hp - final_power)
	_refresh_label()
	if hp <= 0.0:
		_dead = true
		Game.roll_echo_drop("Hollow Sentry", element, 2)
		defeated.emit()
		queue_free()


func _refresh_label() -> void:
	if _label == null: return
	var tag := " · STAGGERED" if _staggered else ""
	_label.text = "%s · %d%s" % ["Vault raider" if is_orc else "Hollow scout", int(hp), tag]


func take_combined_hit(power: float, first: int, _second: int, direction: Vector3) -> void:
	take_hit(power, first, direction)


func _play(part: String) -> void:
	if _animation == null: return
	for name in _animation.get_animation_list():
		if str(name).to_lower().ends_with(part.to_lower()):
			if _animation.current_animation != name or not _animation.is_playing():
				_animation.play(name)
			return


func _can_target(reach: float, focus: Node3D = null) -> bool:
	var tgt := focus if is_instance_valid(focus) else _player
	if not is_instance_valid(tgt): return false
	var origin := global_position + Vector3(0, 0.8, 0)
	var target := tgt.global_position + Vector3(0, 0.8, 0)
	if origin.distance_squared_to(target) > reach * reach: return false
	var ray := PhysicsRayQueryParameters3D.create(origin, target, 1)
	ray.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
