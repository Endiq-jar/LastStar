extends CharacterBody3D
## Vorath, the Null Sovereign
## Colossal four-phase cosmic boss battle marking the transition into The Seven Seals.
## Phases:
## - Phase 1: Null Shards & Void Spikes (Melee claws, ground shockwaves)
## - Phase 2: Cosmic Rift & Gravity Vortex (Gravitational pull, minion summoning)
## - Phase 3: Dimensional Collapse (Radial beam sweep, bullet hell void orbs)
## - Phase 4: Desperation Core Overload (High aggression, exposed vulnerable core)

signal defeated

const BLUE_DEMON := preload("res://assets/creatures/BlueDemon.gltf")
const DEMON := preload("res://assets/creatures/Demon.gltf")

var max_hp := 4800.0
var hp := 4800.0
var max_poise := 240.0
var poise := 240.0
var _staggered := false
var _stagger_timer := 0.0
var phase := 1
var _dead := false

var _visual: Node3D
var _animation: AnimationPlayer
var _label: Label3D
var _warning: MeshInstance3D
var _player: Node3D
var _timer := 2.5
var _state := "rest"
var _target := Vector3.ZERO
var _last_hit_element := -1
var _attack_count := 0
var _beam_sweep_angle := 0.0

static var _warning_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("enemy")
	add_to_group("boss")
	_build_visuals()
	_build_collision()
	_build_ui()
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _build_visuals() -> void:
	var scene: PackedScene = BLUE_DEMON if BLUE_DEMON != null else DEMON
	if scene != null:
		var model: Node3D = scene.instantiate()
		model.name = "Model"
		model.scale = Vector3.ONE * 2.6
		add_child(model)
		_visual = model
		_animation = model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if _animation != null and _animation.has_animation("Idle"):
			_animation.play("Idle")

	# Void ambient aura
	var aura := OmniLight3D.new()
	aura.name = "VoidAura"
	aura.light_color = Color(0.65, 0.25, 0.95)
	aura.light_energy = 4.0
	aura.omni_range = 16.0
	add_child(aura)

	# Telegraph warning disc
	_warning = MeshInstance3D.new()
	_warning.name = "Telegraph"
	var torus := TorusMesh.new()
	torus.inner_radius = 2.0
	torus.outer_radius = 7.5
	_warning.mesh = torus
	_warning.position.y = 0.1
	if _warning_material == null:
		_warning_material = StandardMaterial3D.new()
		_warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning_material.albedo_color = Color(0.85, 0.15, 0.85, 0.45)
	_warning.material_override = _warning_material
	_warning.visible = false
	add_child(_warning)


func _build_collision() -> void:
	collision_layer = 4 # enemy layer
	collision_mask = 1  # environment
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.4
	shape.height = 5.2
	col.shape = shape
	col.position.y = 2.6
	add_child(col)


func _build_ui() -> void:
	_label = Label3D.new()
	_label.name = "HealthBar"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.position.y = 6.2
	_label.font_size = 32
	_label.pixel_size = 0.004
	_label.outline_size = 6
	_label.modulate = Color(1.0, 0.35, 0.85)
	add_child(_label)
	_update_label()


func _update_label() -> void:
	if _label == null: return
	var phase_names := ["Null Shards", "Gravity Rift", "Dimensional Collapse", "Sovereign Core"]
	var p_title: String = phase_names[clampi(phase - 1, 0, 3)]
	_label.text = "✦ VORATH · THE NULL SOVEREIGN ✦\nPhase %d: %s · %d / %d" % [phase, p_title, int(hp), int(max_hp)]


func _physics_process(delta: float) -> void:
	if _dead or Game.is_paused:
		return

	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return

	if _staggered:
		_stagger_timer -= delta
		if _stagger_timer <= 0.0:
			_staggered = false
			poise = max_poise
			_update_label()
		return

	_timer -= delta
	match _state:
		"rest":
			if _visual != null:
				var to_player := (_player.global_position - global_position)
				to_player.y = 0.0
				if to_player.length_squared() > 0.1:
					var target_yaw := atan2(to_player.x, to_player.z)
					_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, delta * 4.0)

			# Gravity vortex pull during Phase 2 & 4
			if (phase == 2 or phase == 4) and global_position.distance_to(_player.global_position) < 22.0:
				var pull_dir := (global_position - _player.global_position).normalized()
				if _player.has_method("apply_impulse"):
					_player.call("apply_impulse", pull_dir * 4.0 * delta)

			if _timer <= 0.0:
				_pick_next_attack()

		"telegraph":
			if _timer <= 0.0:
				_execute_attack()

		"attack":
			if _timer <= 0.0:
				_state = "rest"
				_timer = randf_range(1.2, 2.0) if phase >= 3 else randf_range(1.8, 2.6)
				if is_instance_valid(_warning):
					_warning.visible = false


func _pick_next_attack() -> void:
	_attack_count += 1
	_state = "telegraph"
	_timer = 1.2 if phase >= 3 else 1.6
	if is_instance_valid(_warning):
		_warning.visible = true

	var attacks_for_phase := [
		["void_spike", "claw_sweep"],
		["void_spike", "gravity_vortex", "orb_barrage"],
		["beam_sweep", "orb_barrage", "dimensional_fracture"],
		["core_overload", "beam_sweep", "dimensional_fracture"]
	]
	var pool: Array = attacks_for_phase[clampi(phase - 1, 0, 3)]
	_target = pool[randi() % pool.size()]


func _execute_attack() -> void:
	_state = "attack"
	_timer = 1.0
	if is_instance_valid(_warning):
		_warning.visible = false

	var ppos: Vector3 = _player.global_position
	var to_p: Vector3 = (ppos - global_position).normalized()

	match _target:
		"void_spike":
			Game.toast.emit("Vorath summons Void Spikes!")
			Game.play_audio("play_hit")
			FX.shockwave(get_parent(), global_position + to_p * 4.0, Color(0.7, 0.2, 0.95))
			if global_position.distance_to(ppos) < 7.5:
				if _player.has_method("take_damage"):
					_player.call("take_damage", 42.0 * Game.attack_power() / 20.0, global_position)

		"claw_sweep":
			Game.play_audio("play_hit")
			FX.slash(get_parent(), global_position + to_p * 3.0, to_p, Color(0.9, 0.1, 0.8), 2)
			if global_position.distance_to(ppos) < 6.0:
				if _player.has_method("take_damage"):
					_player.call("take_damage", 55.0, global_position)

		"gravity_vortex":
			Game.toast.emit("✦ GRAVITY VORTEX ✦")
			FX.ring_burst(get_parent(), global_position, Color(0.5, 0.1, 0.9), 12.0)
			for i in range(6):
				FX.sparkle(get_parent(), global_position + Vector3(randf_range(-4, 4), 1.0, randf_range(-4, 4)), Color(0.7, 0.2, 1.0), 2.5)

		"orb_barrage":
			Game.toast.emit("✦ NULL BARRAGE ✦")
			for i in range(8):
				var ang := TAU * float(i) / 8.0
				var dir := Vector3(cos(ang), 0.2, sin(ang))
				FX.element_burst(get_parent(), global_position + dir * 3.0, Color(0.8, 0.1, 0.8), 2)

		"beam_sweep":
			Game.toast.emit("✦ DIMENSIONAL BEAM SWEEP ✦")
			FX.ring_burst(get_parent(), global_position, Color(0.9, 0.2, 0.4), 15.0)
			if global_position.distance_to(ppos) < 14.0:
				if _player.has_method("take_damage"):
					_player.call("take_damage", 70.0, global_position)

		"dimensional_fracture", "core_overload":
			Game.toast.emit("✦ NULL CORE OVERLOAD ✦")
			FX.ultimate(get_parent(), global_position + Vector3(0, 2.0, 0), Color(0.95, 0.1, 0.95), 2)
			if global_position.distance_to(ppos) < 12.0:
				if _player.has_method("take_damage"):
					_player.call("take_damage", 85.0, global_position)


func take_hit(power: float, element: int, _direction: Vector3) -> void:
	if _dead: return
	var dmg := maxf(1.0, power)
	# Check elemental reactions
	if _last_hit_element != -1 and element != _last_hit_element:
		dmg *= 1.8
		Game.toast.emit("✦ NULL DISRUPTION! ✦")
		Game.play_audio("play_reaction")
		FX.ring_burst(get_parent(), global_position + Vector3(0, 2.0, 0), Color(0.9, 0.5, 1.0), 5.0)
	_last_hit_element = element

	hp = maxf(0.0, hp - dmg)
	poise = maxf(0.0, poise - dmg * 0.4)
	if poise <= 0.0 and not _staggered:
		_staggered = true
		_stagger_timer = 3.5
		Game.toast.emit("✦ VORATH STAGGERED! ✦")

	# Check phase transitions
	var next_phase := 1
	if hp <= max_hp * 0.25: next_phase = 4
	elif hp <= max_hp * 0.50: next_phase = 3
	elif hp <= max_hp * 0.75: next_phase = 2

	if next_phase > phase:
		phase = next_phase
		var phase_quotes := [
			"",
			"Vorath: The sky weeps. Your light is but a fading spark!",
			"Vorath: Dimensional gates tear open! You cannot fathom the dark!",
			"Vorath: The Core lays bare! Let all of Astra shatter!"
		]
		Game.toast.emit(str(phase_quotes[phase - 1]))
		FX.ring_burst(get_parent(), global_position, Color(0.85, 0.1, 0.85), 18.0)
		_timer = 2.0

	_update_label()
	if hp <= 0.0:
		_die()


func _die() -> void:
	_dead = true
	_state = "dead"
	_label.text = "✦ VORATH DEFEATED ✦"
	Game.toast.emit("Vorath: 'Fools... I was not your destroyer... I was the boundary holding back Elyndor...'")
	FX.ultimate(get_parent(), global_position + Vector3(0, 2.0, 0), Color(0.9, 0.2, 0.9), 2)
	Game.roll_echo_drop("Vorath, the Null Sovereign", 2, 5)
	defeated.emit()
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ZERO, 1.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)
