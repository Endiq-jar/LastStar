extends CharacterBody3D
## Two-phase guardian using Quaternius CC0 animated creature models.
## Visible ground telegraphs, deliberate recovery windows and a distinct second
## pattern make this a readable encounter rather than a contact-damage sponge.
signal defeated
const KEEPER := preload("res://assets/creatures/Ninja.gltf")
const DEMON := preload("res://assets/creatures/Demon.gltf")
const DRAGON := preload("res://assets/creatures/Dragon_Evolved.gltf")
const BLUE_DEMON := preload("res://assets/creatures/BlueDemon.gltf")
const FX := preload("res://scripts/fx.gd")
static var _warning_discs: Dictionary = {}
static var _warning_stripe: BoxMesh
static var _warning_ring: TorusMesh
static var _warning_material: StandardMaterial3D
var is_vault := false
var is_dragon := false
var is_keeper := false
var custom_name := ""
var difficulty_scale := 1.0
var _power_multiplier := 1.0
# Story guardians can favour one readable technique; default keeps old fights.
var attack_profile := ""
var _radius := 2.6
const LINE_LENGTH := 12.0
const LINE_HALF_WIDTH := 1.0
const RING_INNER := 2.2
const RING_OUTER := 5.0
var _attack_kind := "circle"
var _line_origin := Vector3.ZERO
var _line_direction := Vector3.FORWARD
var _visual: Node3D
var _animation: AnimationPlayer
var _attack_number := 0
var max_hp := 1100.0
var hp := 1100.0
var max_poise := 160.0
var poise := 160.0
var _staggered := false
var _stagger_timer := 0.0
var _last_hit_element := -1
var _repeat_hits := 0
var _adapted_element := -1
var phase := 1
var _player: Node3D
var _timer := 2.5
var _state := "rest"
var _target := Vector3.ZERO
var _warning: MeshInstance3D
var _label: Label3D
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
	add_to_group("enemy")
	collision_layer = 8
	collision_mask = 1
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if is_keeper:
		max_hp = 4500.0
		max_poise = 240.0
	elif is_dragon:
		max_hp = 1800.0
		max_poise = 190.0
	elif is_vault:
		max_hp = 1550.0
		max_poise = 175.0
	max_hp *= clampf(difficulty_scale, 1.0, 1.5) * _power_multiplier
	hp = max_hp
	poise = max_poise
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.7
	shape.height = 2.0
	collider.shape = shape
	collider.position.y = 1.0
	add_child(collider)
	_visual = (KEEPER if is_keeper else (DRAGON if is_dragon else (BLUE_DEMON if is_vault else DEMON))).instantiate() as Node3D
	_visual.scale = Vector3.ONE * (0.72 if is_dragon else 0.68)
	add_child(_visual)
	for child in _visual.find_children("*", "MeshInstance3D", true, false):
		(child as MeshInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_animation = _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_play_animation("Flying_Idle" if is_dragon else "Idle")
	_label = Label3D.new()
	_label.position.y = 2.7
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 48
	_label.pixel_size = 0.006
	_label.outline_size = 8
	_label.visibility_range_end = 22.0
	_label.visibility_range_end_margin = 3.0
	add_child(_label)
	_update_label()
	_warning = MeshInstance3D.new()
	_warning.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_warning.mesh = _disc_mesh(2.6)
	if _warning_material == null:
		_warning_material = StandardMaterial3D.new()
		_warning_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_material.albedo_color = Color(1.0, 0.18, 0.12, 0.48)
	_warning.material_override = _warning_material
	_warning.visible = false
	_warning.top_level = true
	add_child(_warning)


static func _disc_mesh(radius: float) -> CylinderMesh:
	if not _warning_discs.has(radius):
		var disc := CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius
		disc.height = 0.03
		disc.radial_segments = 32
		_warning_discs[radius] = disc
	return _warning_discs[radius]


static func _line_mesh() -> BoxMesh:
	if _warning_stripe == null:
		_warning_stripe = BoxMesh.new()
		_warning_stripe.size = Vector3(LINE_HALF_WIDTH * 2.0, 0.04, LINE_LENGTH)
	return _warning_stripe


static func _ring_mesh() -> TorusMesh:
	if _warning_ring == null:
		_warning_ring = TorusMesh.new()
		_warning_ring.outer_radius = RING_OUTER
		_warning_ring.inner_radius = RING_INNER
		_warning_ring.rings = 32
		_warning_ring.ring_segments = 8
	return _warning_ring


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
	if _dead or _view_culled or Game.is_paused or not is_instance_valid(_player):
		return
	if _staggered:
		_stagger_timer -= delta
		if _stagger_timer <= 0.0:
			_staggered = false
			poise = max_poise
			_update_label()
		return
	poise = minf(max_poise, poise + delta * 6.0)
	_timer -= delta
	var focus := _active_target()
	if _state == "rest":
		var toward := focus.global_position - global_position
		toward.y = 0
		if toward.length() > 3.0:
			var spd := 2.0 if phase == 1 else (2.6 if phase == 2 else (3.1 if phase == 3 else 3.6))
			velocity = toward.normalized() * spd
			_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(toward.x, toward.z), 6.0 * delta)
			_play_animation("Fast_Flying" if is_dragon else "Walk")
			move_and_slide()
		else:
			_play_animation("Flying_Idle" if is_dragon else "Idle")
		if _timer <= 0.0 and _can_target(15.0, focus):
			_state = "warning"
			_timer = 1.6 if phase == 1 else (0.95 if phase >= 4 else (1.05 if phase == 3 else (1.15 if is_vault else 1.25)))
			_attack_number += 1
			var targeted := phase == 1 or ((is_vault or is_dragon or is_keeper or phase >= 3) and _attack_number % 2 == 0)
			_attack_kind = _choose_attack(_attack_number, phase)
			_radius = 4.0 if (phase >= 3 and not targeted) else (3.4 if is_dragon and phase >= 2 and not targeted else 2.6)
			_play_animation("Headbutt" if is_dragon else "Punch")
			_warning.scale = Vector3.ONE
			if _attack_kind == "line":
				_line_origin = global_position
				_line_direction = focus.global_position - _line_origin
				_line_direction.y = 0
				if _line_direction.length_squared() < 0.01: _line_direction = Vector3.FORWARD
				_line_direction = _line_direction.normalized()
				_target = _line_origin + _line_direction * LINE_LENGTH * 0.5
				_target.y = global_position.y + 0.08
				_warning.mesh = _line_mesh()
				_warning.rotation.y = atan2(_line_direction.x, _line_direction.z)
				_timer = 1.25 if (is_keeper or phase >= 4) and phase >= 4 else 1.45 # Readable committed wind-up.
				Game.toast.emit("%s: star slash — dodge sideways!" % _boss_name())
			elif _attack_kind == "ring":
				# A flat annulus leaves safe space inside and outside its visible band.
				_target = global_position + Vector3(0, 0.08, 0)
				_warning.mesh = _ring_mesh()
				_warning.scale.y = 0.03
				_warning.rotation.y = 0.0
				_timer = 1.5
				Game.toast.emit("%s: eclipse ring — move inside or beyond the ring!" % _boss_name())
			else:
				_warning.mesh = _disc_mesh(_radius)
				_warning.rotation.y = 0.0
				_target = focus.global_position if targeted else global_position
				_target.y = global_position.y + 0.08
				Game.toast.emit("%s: %s — dodge the red circle!" % [_boss_name(), "strike" if targeted else "shockwave"])
			if is_instance_valid(_warning):
				_warning.global_position = _target
				_warning.visible = true
	elif _timer <= 0.0:
		if is_instance_valid(_warning): _warning.visible = false
		var delta_pos := _player.global_position - _target
		delta_pos.y = 0
		var hit := delta_pos.length() < _radius
		if _attack_kind == "ring":
			hit = delta_pos.length() >= RING_INNER and delta_pos.length() <= RING_OUTER
		elif _attack_kind == "line":
			var offset := _player.global_position - _line_origin
			offset.y = 0
			var along := offset.dot(_line_direction)
			var across := absf(offset.x * _line_direction.z - offset.z * _line_direction.x)
			hit = along >= 0.0 and along <= LINE_LENGTH and across < LINE_HALF_WIDTH
		if hit and absf(_player.global_position.y - _target.y) < 2.5:
			_player.call("take_damage", Game.max_hp() * (0.22 if phase == 1 else (0.28 if phase <= 3 else 0.34)) * _power_multiplier, global_position)
		_state = "rest"
		_timer = 2.4 if phase == 1 else (1.35 if phase >= 4 else (1.55 if phase == 3 else 1.8))



func _choose_attack(number: int, current_phase: int) -> String:
	if current_phase < 2: return "circle"
	if _adapted_element >= 0 and number % 2 == 1:
		return "ring" if _attack_kind != "ring" else "line"
	if current_phase >= 4:
		match number % 3:
			0: return "line"
			1: return "ring"
			_: return "circle"
	match attack_profile:
		"slash":
			if number % 2 == 0: return "line"
			if number % 3 == 0: return "ring"
		"ring":
			if number % 2 == 0: return "ring"
			if number % 3 == 0: return "line"
		"circle":
			if number % 4 == 0: return "ring"
			if number % 5 == 0: return "line"
		_:
			if number % 3 == 0: return "line"
			if number % 4 == 0: return "ring"
	return "circle"


func is_staggered() -> bool:
	return _staggered


func take_stagger(amount: float) -> void:
	if _dead or _staggered: return
	poise = maxf(0.0, poise - maxf(amount, 0.0))
	if poise <= 0.0:
		_staggered = true
		_stagger_timer = 3.0
		interrupt_attack(1.8)
		Game.toast.emit("%s STAGGERED! Weak point exposed!" % _boss_name())
	_update_label()


func interrupt_attack(recovery: float) -> void:
	if _dead: return
	_state = "rest"
	_timer = maxf(_timer, recovery)
	if is_instance_valid(_warning): _warning.visible = false
	_play_animation("Idle" if is_dragon == false else "Flying_Idle")


func take_hit(power: float, element: int, direction: Vector3) -> void:
	if _dead: return
	var final_power := maxf(power, 0.0)
	if direction.length_squared() > 0.001:
		if _staggered:
			final_power *= 1.65
		else:
			var facing := Vector3(sin(_visual.rotation.y), 0.0, cos(_visual.rotation.y))
			if direction.normalized().dot(facing) > 0.25:
				final_power *= 1.45
		if element == _last_hit_element:
			_repeat_hits += 1
			if _repeat_hits >= 3 and _adapted_element != element:
				_adapted_element = element
				Game.toast.emit("%s adapts — switch elements or break poise!" % _boss_name())
		else:
			if (_last_hit_element == 0 and element == 1) or (_last_hit_element == 1 and element == 0):
				Game.toast.emit("✦ SWIRL · PYRO ✦")
				Game.play_audio("play_reaction")
				final_power *= 1.8
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(1.0, 0.45, 0.15), 4.5)
			elif (_last_hit_element == 1 and element == 2) or (_last_hit_element == 2 and element == 1):
				Game.toast.emit("✦ OVERLOAD ✦")
				Game.play_audio("play_reaction")
				final_power *= 2.2
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(1.0, 0.25, 0.85), 5.5)
			elif (_last_hit_element == 0 and element == 2) or (_last_hit_element == 2 and element == 0):
				Game.toast.emit("✦ SWIRL · ELECTRO ✦")
				Game.play_audio("play_reaction")
				final_power *= 1.8
				FX.ring_burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.75, 0.45, 1.0), 4.5)
			if _adapted_element >= 0 and element != _adapted_element:
				final_power *= 1.25
				_adapted_element = -1
			_last_hit_element = element
			_repeat_hits = 1
		if _adapted_element == element:
			final_power *= 0.72
	hp = maxf(0.0, hp - final_power)
	var next_phase := 1
	if is_keeper:
		if hp <= max_hp * 0.25: next_phase = 4
		elif hp <= max_hp * 0.5: next_phase = 3
		elif hp <= max_hp * 0.75: next_phase = 2
	else:
		if hp <= max_hp * 0.18: next_phase = 4
		elif hp <= max_hp * 0.38: next_phase = 3
		elif hp <= max_hp * 0.75: next_phase = 2
	if next_phase > phase:
		phase = next_phase
		if is_keeper:
			Game.toast.emit(str(Game.STORY_CHRONICLE.KEEPER_PHASES[mini(phase - 1, 3)]))
		else:
			Game.toast.emit("%s phase %d: watch the strike patterns!" % [_boss_name(), phase])
	_update_label()
	if hp <= 0.0:
		_dead = true
		Game.roll_echo_drop(_boss_name(), element, 4)
		defeated.emit()
		queue_free()


func take_combined_hit(power: float, first: int, _second: int, direction: Vector3) -> void:
	take_hit(power, first, direction)


func _update_label() -> void:
	var tag := " [STAGGERED]" if _staggered else (" [ADAPTED]" if _adapted_element >= 0 else "")
	_label.text = "%s · Phase %d%s\n%d / %d" % [_boss_name(), phase, tag, int(hp), int(max_hp)]


func _play_animation(part: String) -> void:
	if _animation == null:
		return
	for name in _animation.get_animation_list():
		if str(name).to_lower().ends_with(part.to_lower()):
			if _animation.current_animation != name or not _animation.is_playing():
				_animation.play(name)
			return


func _boss_name() -> String:
	if not custom_name.is_empty(): return custom_name
	if is_keeper: return "The Keeper"
	if is_dragon: return "Suncrest Dragon"
	return "Vault Sentinel" if is_vault else "Hollow Warden"


func _can_target(reach: float, focus: Node3D = null) -> bool:
	var tgt := focus if is_instance_valid(focus) else _player
	if not is_instance_valid(tgt): return false
	var origin := global_position + Vector3(0, 1.0, 0)
	var target := tgt.global_position + Vector3(0, 1.0, 0)
	if origin.distance_squared_to(target) > reach * reach: return false
	var ray := PhysicsRayQueryParameters3D.create(origin, target, 1)
	ray.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func reset_encounter() -> void:
	if _dead: return
	hp = max_hp
	phase = 1
	_attack_number = 0
	_state = "rest"
	_timer = 2.5
	velocity = Vector3.ZERO
	if is_instance_valid(_warning): _warning.visible = false
	_update_label()
