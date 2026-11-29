extends RefCounted
## Runtime executor for all 8 Wander spell categories (Construct, Decoy,
## Spatial, Defensive, Enhancement, Arcane, Forbidden, Elemental) including
## Lv 30 Evolved forms. Called by player._on_spell_cast().

const FX := preload("res://scripts/fx.gd")
const ConstructUnit := preload("res://scripts/spell_construct.gd")
const DecoyUnit := preload("res://scripts/spell_decoy.gd")
const OrbitSigils := preload("res://scripts/spell_orbit.gd")


static func execute(player: CharacterBody3D, id: String, data: Dictionary) -> void:
	var world := player.get_parent()
	if world == null:
		return
	var forward: Vector3 = player.call("get_forward")
	var origin: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	var wander_book = player.get("wander")
	var lvl := 1
	var evolved := false
	if wander_book != null:
		lvl = maxi(1, int(wander_book.call("level_of", id)))
		evolved = bool(wander_book.call("is_evolved", id))
	var mastery := 1.0 + float(lvl - 1) * 0.06
	if evolved:
		mastery *= 1.35

	var raw_power := float(data.get("power", 1.0)) * float(Game.character()["attack"])
	var spell_mult: float = float(Game.get("spell_power_buff_mult")) if Game.get("spell_power_buff_mult") != null else 1.0
	var resonance_bonus: float = float(Game.get("resonance_bonus_mult")) if Game.get("resonance_bonus_mult") != null else 1.0
	var power := raw_power * mastery * spell_mult * Game.hollow_resonance * resonance_bonus

	var element := int(data.get("element", 0))
	var color: Color = data.get("color", Game.character()["color"])
	var radius := float(data.get("radius", 0.0)) * (1.25 if evolved else 1.0)
	var reach := float(data.get("range", 0.0)) * (1.15 if evolved else 1.0)
	var category := str(data.get("category", "Elemental"))
	var behavior := str(data.get("behavior", ""))

	FX.element_burst(world, origin + forward * 1.4, color, element)
	FX.ring_burst(world, origin, color, 1.4)

	# --- Preserve exact backward-compatible specials tested by render_probe ---
	if _handle_legacy_exact(player, world, id, data, forward, origin, power, mastery, element, color, radius, reach, lvl, evolved):
		return

	match category:
		"Construct":
			_cast_construct(player, world, id, behavior, forward, origin, power, element, color, radius, reach, evolved)
		"Decoy":
			_cast_decoy(player, world, behavior, forward, origin, power, element, color, radius, reach, evolved)
		"Spatial":
			_cast_spatial(player, world, wander_book, id, behavior, forward, origin, power, element, color, radius, reach, evolved)
		"Defensive":
			_cast_defensive(player, world, behavior, power, mastery, element, color, radius, evolved)
		"Enhancement":
			_cast_enhancement(player, behavior, color, evolved)
		"Arcane":
			_cast_arcane(player, world, behavior, forward, origin, power, element, color, radius, reach, evolved)
		"Forbidden":
			_cast_forbidden(player, world, wander_book, id, behavior, forward, origin, power, element, color, radius, reach, evolved)
		_:
			_cast_elemental(player, world, id, behavior, forward, origin, power, element, color, radius, reach, lvl, evolved, data)

	var arm := player.call("_rig_part", "arm_l") as Node3D
	if arm != null:
		arm.rotation.x = -2.2
		var tw := player.create_tween()
		tw.tween_property(arm, "rotation:x", 0.2, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _handle_legacy_exact(
	player: CharacterBody3D,
	world: Node,
	id: String,
	data: Dictionary,
	forward: Vector3,
	origin: Vector3,
	power: float,
	mastery: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	lvl: int,
	evolved: bool
) -> bool:
	match id:
		"stone_bulwark":
			Game.shield_points = maxf(Game.shield_points, 120.0 * mastery)
			if evolved:
				Game.set_combat_buff("reflect", 0.35, 8.0)
			Game.toast.emit("Stone Bulwark: %.0f shield" % Game.shield_points)
			return true
		"lantern_pulse":
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and not f.is_queued_for_deletion() and f.global_position.distance_to(player.global_position) < radius and _los(player, origin, f):
					if f.has_method("take_hit"): f.call("take_hit", power, element, forward)
					if is_instance_valid(f) and not f.is_queued_for_deletion() and f.has_method("interrupt_attack"):
						f.call("interrupt_attack", 2.0 if evolved else 1.0)
			Game.toast.emit("Lantern Pulse: nearby foes struck and scouts interrupted")
			return true
		"concord_ward":
			Game.shield_points = maxf(Game.shield_points, 85.0 * mastery)
			Game.stats_changed.emit()
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and not f.is_queued_for_deletion() and f.global_position.distance_to(player.global_position) < radius and f.has_method("apply_slow") and _los(player, origin, f):
					f.call("apply_slow", 4.5 if evolved else 3.0)
			Game.toast.emit("Concord Ward: shield raised and nearby scouts slowed")
			return true
		"rootward":
			Game.shield_points = maxf(Game.shield_points, 50.0 * mastery)
			Game.stats_changed.emit()
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and not f.is_queued_for_deletion() and f.global_position.distance_to(player.global_position) < radius and f.has_method("apply_slow") and _los(player, origin, f):
					f.call("apply_slow", 3.5 if evolved else 2.0)
			Game.toast.emit("Rootward: shield raised and nearby scouts slowed")
			return true
		"watchfire":
			Game.heal(Game.max_hp() * 0.08 * mastery)
			Game.shield_points = maxf(Game.shield_points, 60.0 * mastery)
			Game.stats_changed.emit()
			Game.toast.emit("Watchfire: health and shield restored")
			return true
		"echo_resonance":
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and not f.is_queued_for_deletion() and f.global_position.distance_to(player.global_position) < radius and _los(player, origin, f):
					if f.has_method("take_hit"): f.call("take_hit", power, element, forward)
					if is_instance_valid(f) and not f.is_queued_for_deletion() and f.has_method("apply_slow"):
						f.call("apply_slow", 2.0 + minf(2.0, (mastery - 1.0) * 1.333333))
			Game.toast.emit("Echo Resonance: nearby foes slowed")
			return true
		"harbor_light":
			Game.shield_points = maxf(Game.shield_points, 65.0 * mastery)
			Game.stamina = minf(Game.MAX_STAMINA, Game.stamina + 20.0 * mastery)
			Game.stats_changed.emit()
			Game.toast.emit("Harbor Light: shield and stamina restored")
			return true
		"tide_remedy":
			var healed := Game.max_hp() * 0.18 * mastery
			Game.heal(healed)
			Game.toast.emit("Tide Remedy: +%.0f health" % healed)
			return true
		"winter_resolve":
			Game.stamina = minf(Game.MAX_STAMINA, Game.stamina + 35.0 * mastery)
			Game.stats_changed.emit()
			Game.toast.emit("Winter Resolve: stamina restored")
			return true
		"dusk_seal":
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and f.global_position.distance_to(player.global_position) < radius and f.has_method("interrupt_attack") and _los(player, origin, f):
					f.call("interrupt_attack", 3.0 if evolved else 2.0)
					f.call("take_hit", power, element, forward)
			Game.toast.emit("Dusk Seal interrupts nearby scouts")
			return true
		"tide_step":
			var dest: Vector3 = player.call("_safe_spatial_destination", forward, minf(reach, 18.0 if evolved else 14.0))
			player.global_position = dest
			player.velocity = Vector3.ZERO
			FX.sparkle(world, dest + Vector3(0, 1.0, 0), color)
			if evolved:
				_aoe_damage(player, origin, dest, 4.0, power * 1.6, element, forward)
			return true
		_:
			if id.begins_with("research_"):
				_cast_elemental(player, world, id, "research", forward, origin, power, element, color, radius, reach, lvl, evolved, data)
				return true
			return false


static func _cast_construct(
	player: CharacterBody3D,
	world: Node,
	id: String,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	evolved: bool
) -> void:
	var place: Vector3 = player.call("_safe_spatial_destination", forward, clampf(reach, 1.8, 7.0))
	var duration := 14.0 if evolved else 10.0
	var node: Node3D
	if behavior in ["construct_pillar", "construct_wall", "construct_bridge", "construct_monolith"]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		node = body
	else:
		node = Node3D.new()
	node.name = "Construct_" + id
	node.position = place

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.25

	var mi := MeshInstance3D.new()
	match behavior:
		"construct_pillar", "construct_monolith":
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.9 if behavior == "construct_monolith" else 0.75
			cyl.bottom_radius = 1.15
			cyl.height = 3.8
			mi.mesh = cyl
			mi.position.y = 1.9
			if node is StaticBody3D:
				var col := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = Vector3(1.8, 3.8, 1.8)
				col.shape = shape
				col.position.y = 1.9
				node.add_child(col)
		"construct_wall":
			var box := BoxMesh.new()
			box.size = Vector3(4.6, 2.8, 0.85)
			mi.mesh = box
			mi.position.y = 1.4
			node.rotation.y = atan2(-forward.x, -forward.z)
			if node is StaticBody3D:
				var col := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = Vector3(4.6, 2.8, 0.85)
				col.shape = shape
				col.position.y = 1.4
				node.add_child(col)
		"construct_bridge":
			var slab := BoxMesh.new()
			slab.size = Vector3(2.8, 0.35, 8.0 if evolved else 6.0)
			mi.mesh = slab
			mi.position = Vector3(0.0, 0.15, -(4.0 if evolved else 3.0))
			node.rotation.y = atan2(-forward.x, -forward.z)
			if node is StaticBody3D:
				var col := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = Vector3(2.8, 0.35, 8.0 if evolved else 6.0)
				col.shape = shape
				col.position = mi.position
				node.add_child(col)
		"construct_pad":
			var disc := CylinderMesh.new()
			disc.top_radius = 1.6
			disc.bottom_radius = 1.8
			disc.height = 0.22
			mi.mesh = disc
			mi.position.y = 0.11
		_:
			var spire := CylinderMesh.new()
			spire.top_radius = 0.25
			spire.bottom_radius = 0.65
			spire.height = 2.0
			mi.mesh = spire
			mi.position.y = 1.0
	mi.material_override = mat
	node.add_child(mi)

	var runner := ConstructUnit.new()
	runner.behavior = behavior
	runner.player_ref = player
	runner.power = power
	runner.element = element
	runner.radius = maxf(radius, 4.5)
	runner.evolved = evolved
	runner.life = duration
	node.add_child(runner)
	world.add_child(node)
	_aoe_damage(player, origin, place, maxf(2.5, radius * 0.5), power * 0.65, element, forward)
	Game.toast.emit("%s placed" % str(behavior.replace("construct_", "").capitalize()))


static func _cast_decoy(
	player: CharacterBody3D,
	world: Node,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	evolved: bool
) -> void:
	var place: Vector3 = player.call("_safe_spatial_destination", forward, clampf(reach, 2.0, 5.5))
	var decoy := Node3D.new()
	decoy.name = "WanderDecoy"
	decoy.add_to_group("decoy")
	decoy.position = place
	decoy.set_meta("taunt_radius", maxf(9.0, radius))
	decoy.set_meta("hp", 350.0 if behavior == "decoy_tank" else 160.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.42
	cap.height = 1.45
	body.mesh = cap
	body.position.y = 0.9
	body.material_override = mat
	decoy.add_child(body)

	var brain := DecoyUnit.new()
	brain.behavior = behavior
	brain.power = power
	brain.element = element
	brain.life = 11.0 if evolved else 8.0
	brain.evolved = evolved
	decoy.add_child(brain)
	world.add_child(decoy)
	Game.toast.emit("Decoy deployed — scouts distracted")


static func _cast_spatial(
	player: CharacterBody3D,
	world: Node,
	wander_book: Variant,
	id: String,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	evolved: bool
) -> void:
	match behavior:
		"spatial_launch", "spatial_launch_aoe":
			player.velocity.y = 21.0 if evolved else 17.0
			FX.ring_burst(world, player.global_position + Vector3(0, 0.4, 0), color, 2.2)
			if behavior == "spatial_launch_aoe":
				_aoe_damage(player, origin, player.global_position, maxf(4.5, radius), power, element, forward)
		"spatial_pull":
			var focus: Vector3 = player.call("_safe_spatial_destination", forward, clampf(reach * 0.7, 3.0, 10.0))
			FX.ring_burst(world, focus + Vector3(0, 0.6, 0), color, 2.5)
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and f.global_position.distance_to(focus) <= maxf(6.0, radius):
					if f is CharacterBody3D and not bool(f.get("is_keeper")) and not bool(f.get("is_dragon")):
						var pull := (focus - f.global_position)
						pull.y = 0.0
						f.global_position += pull * 0.55
					if f.has_method("take_hit"):
						f.call("take_hit", power, element, forward)
		"spatial_repel":
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and f.global_position.distance_to(player.global_position) <= maxf(6.0, radius):
					var push := (f.global_position - player.global_position)
					push.y = 0.0
					if push.length() > 0.1 and f is CharacterBody3D and not bool(f.get("is_keeper")):
						f.global_position += push.normalized() * 4.5
					if f.has_method("take_hit"):
						f.call("take_hit", power, element, forward)
		"spatial_anchor":
			if player.has_meta("spatial_anchor_pos") and float(Time.get_ticks_msec()) * 0.001 - float(player.get_meta("spatial_anchor_time", 0.0)) <= 10.0:
				var anchor: Vector3 = player.get_meta("spatial_anchor_pos")
				player.remove_meta("spatial_anchor_pos")
				player.global_position = anchor
				player.velocity = Vector3.ZERO
				if evolved:
					Game.heal(Game.max_hp() * 0.15)
				_aoe_damage(player, origin, anchor, 4.5, power * 1.4, element, forward)
				Game.toast.emit("Anchor Recall triggered")
			else:
				player.set_meta("spatial_anchor_pos", player.global_position)
				player.set_meta("spatial_anchor_time", float(Time.get_ticks_msec()) * 0.001)
				Game.toast.emit("Anchor set — cast again within 10s to recall")
		"spatial_backstab":
			var target: Node3D = _nearest_front_enemy(player, origin, forward, reach)
			if target != null:
				var back := target.global_position + forward * 1.8
				player.global_position = Vector3(back.x, target.global_position.y + 0.15, back.z)
				if target.has_method("take_hit"):
					target.call("take_hit", power * (1.5 if evolved else 1.2), element, forward)
			else:
				player.global_position = player.call("_safe_spatial_destination", forward, reach * 0.7)
		_:
			var start_pos := player.global_position
			var dest: Vector3 = player.call("_safe_spatial_destination", forward, reach)
			player.global_position = dest
			player.velocity = Vector3.ZERO
			FX.sparkle(world, dest + Vector3(0, 1.0, 0), color)
			if behavior in ["spatial_blink_burst", "spatial_dash_damage", "spatial_slam", "spatial_haste_blink"]:
				_aoe_damage(player, origin, start_pos.lerp(dest, 0.5), maxf(3.8, radius), power, element, forward)
				_aoe_damage(player, origin, dest, maxf(3.5, radius), power * 0.75, element, forward)
			if behavior == "spatial_haste_blink" and wander_book != null:
				wander_book.call("reduce_cooldowns", 4.0 if evolved else 2.0, id)
				Game.add_stamina(25.0 if evolved else 12.0)


static func _cast_defensive(
	player: CharacterBody3D,
	world: Node,
	behavior: String,
	power: float,
	mastery: float,
	element: int,
	color: Color,
	radius: float,
	evolved: bool
) -> void:
	match behavior:
		"def_dr_chill", "def_dr_heavy":
			var mult := 0.45 if evolved else (0.50 if behavior == "def_dr_heavy" else 0.65)
			Game.set_combat_buff("defense", mult, 8.0)
			Game.shield_points = maxf(Game.shield_points, 55.0 * mastery)
			_aoe_slow(player, maxf(4.5, radius), 3.0 if evolved else 2.0)
			if power > 0.0:
				_aoe_damage(player, player.global_position + Vector3(0, 1.0, 0), player.global_position, maxf(4.5, radius), power, element, Vector3.ZERO)
		"def_reflect":
			Game.set_combat_buff("reflect", 0.90 if evolved else 0.45, 9.0)
			Game.shield_points = maxf(Game.shield_points, 70.0 * mastery)
		"def_cleanse":
			Game.heal(Game.max_hp() * (0.22 if evolved else 0.14) * mastery)
			Game.add_stamina(35.0)
			if evolved:
				Game.shield_points = maxf(Game.shield_points, 65.0 * mastery)
		"def_regen":
			Game.set_combat_buff("regen", Game.max_hp() * (0.06 if evolved else 0.035), 8.0)
			Game.shield_points = maxf(Game.shield_points, 50.0 * mastery)
		"def_evasion":
			Game.set_combat_buff("speed", 1.28 if evolved else 1.18, 9.0)
			Game.set_combat_buff("stamina_cost", 0.5, 9.0)
			Game.shield_points = maxf(Game.shield_points, 40.0 * mastery)
		"def_covenant":
			Game.heal(Game.max_hp() * (0.35 if evolved else 0.20))
			Game.shield_points = maxf(Game.shield_points, 150.0 * mastery)
			Game.set_combat_buff("defense", 0.60, 8.0)
		_:
			Game.shield_points = maxf(Game.shield_points, 80.0 * mastery)
	FX.ring_burst(world, player.global_position + Vector3(0, 0.8, 0), color, 2.4)
	Game.stats_changed.emit()


static func _cast_enhancement(player: CharacterBody3D, behavior: String, _color: Color, evolved: bool) -> void:
	var dur := 13.0 if evolved else 10.0
	match behavior:
		"enh_atk":
			Game.set_combat_buff("atk", 1.50 if evolved else 1.32, dur)
		"enh_atk_slow":
			Game.set_combat_buff("atk", 1.35 if evolved else 1.22, dur)
		"enh_haste":
			Game.set_combat_buff("haste", 1.55 if evolved else 1.35, dur)
			Game.set_combat_buff("speed", 1.18, dur)
		"enh_speed":
			Game.set_combat_buff("speed", 1.30 if evolved else 1.20, dur)
			Game.set_combat_buff("stamina_cost", 0.0 if evolved else 0.4, dur)
		"enh_light_regen":
			Game.set_combat_buff("light_regen", 4.0 if evolved else 3.0, dur)
			if evolved:
				Game.add_energy(20.0)
		"enh_stagger":
			Game.set_combat_buff("stagger", 1.65 if evolved else 1.40, dur)
			Game.set_combat_buff("atk", 1.20, dur)
		"enh_spell_power":
			Game.set_combat_buff("spell_power", 1.45 if evolved else 1.28, dur)
		"enh_overdrive":
			Game.set_combat_buff("atk", 1.42 if evolved else 1.28, dur)
			Game.set_combat_buff("haste", 1.45 if evolved else 1.30, dur)
			Game.set_combat_buff("light_regen", 3.0, dur)
			Game.set_combat_buff("speed", 1.22, dur)
		_:
			Game.add_stamina(40.0)
	Game.toast.emit("Enhancement active (%.0fs)" % dur)


static func _cast_arcane(
	player: CharacterBody3D,
	world: Node,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	evolved: bool
) -> void:
	match behavior:
		"arcane_seekers":
			var targets: Array[Node3D] = []
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and f.global_position.distance_to(origin) <= maxf(18.0, reach) and _los(player, origin, f):
					targets.append(f)
			var max_hits := 6 if evolved else 4
			for i in range(mini(max_hits, targets.size())):
				var t := targets[i]
				if is_instance_valid(t) and t.has_method("take_hit"):
					t.call("take_hit", power * 0.72, element, forward)
					FX.hit_flash(world, t.global_position + Vector3(0, 0.9, 0), color)
		"arcane_orbit":
			var orbs := OrbitSigils.new()
			orbs.player_ref = player
			orbs.power = power
			orbs.element = element
			orbs.color = color
			orbs.life = 13.0 if evolved else 10.0
			orbs.orb_count = 5 if evolved else 3
			world.add_child(orbs)
		"arcane_echo":
			_aoe_damage(player, origin, origin + forward * 5.0, maxf(4.5, radius), power * 0.7, element, forward)
			var echo_pos := origin + forward * 5.0
			var timer := player.get_tree().create_timer(1.2)
			timer.timeout.connect(func():
				if is_instance_valid(player):
					_aoe_damage(player, player.global_position + Vector3(0, 1.0, 0), echo_pos, maxf(5.0, radius), power * (1.1 if evolved else 0.75), element, forward)
			)
		"arcane_dispel":
			var count := _aoe_damage(player, origin, player.global_position, maxf(6.0, radius), power, element, forward, true)
			if count > 0:
				Game.add_energy(float(count) * (8.0 if evolved else 4.0))
		"arcane_interrupt":
			_aoe_damage(player, origin, player.global_position, maxf(6.5, radius), power, element, forward, true)
		"arcane_slow":
			_aoe_damage(player, origin, player.global_position, maxf(6.0, radius), power, element, forward)
			_aoe_slow(player, maxf(6.0, radius), 4.5 if evolved else 3.5)
		_:
			_cast_elemental(player, world, "arcane", "arcane_beam", forward, origin, power, element, color, maxf(2.4, radius), maxf(18.0, reach), 1, evolved, {})


static func _cast_forbidden(
	player: CharacterBody3D,
	world: Node,
	wander_book: Variant,
	id: String,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	evolved: bool
) -> void:
	# Safe HP sacrifice: never drops current HP below 1.0.
	var sac := Game.max_hp() * (0.08 if evolved else 0.12)
	Game.set_hp(maxf(1.0, Game.current_hp() - sac))
	FX.ring_burst(world, origin, color, 2.6)
	match behavior:
		"forb_pact":
			Game.set_combat_buff("atk", 1.80 if evolved else 1.55, 10.0)
			Game.set_combat_buff("defense", 1.20, 10.0)
			if evolved:
				Game.shield_points = maxf(Game.shield_points, 90.0)
		"forb_cinder_oath":
			Game.set_combat_buff("spell_power", 1.85 if evolved else 1.60, 8.0)
		"forb_reset_cd":
			if wander_book != null:
				wander_book.call("reset_cooldowns", id)
			if evolved:
				Game.add_energy(20.0)
			Game.toast.emit("Shattered Hourglass: Wander cooldowns reset")
		"forb_shield_blast":
			var s_bonus := Game.shield_points * 1.8
			Game.shield_points = 0.0
			_aoe_damage(player, origin, player.global_position, maxf(7.0, radius), power + s_bonus, element, forward, true)
		"forb_implosion":
			var focus: Vector3 = player.call("_safe_spatial_destination", forward, 7.0)
			for foe in player.get_tree().get_nodes_in_group("enemy"):
				var f := foe as Node3D
				if f != null and is_instance_valid(f) and f.global_position.distance_to(focus) <= maxf(7.0, radius):
					if f is CharacterBody3D and not bool(f.get("is_keeper")):
						f.global_position = f.global_position.lerp(focus, 0.55)
					if f.has_method("take_hit"):
						f.call("take_hit", power, element, forward)
		"forb_lifesteal":
			var hit_count := _aoe_damage(player, origin, origin + forward * 3.0, maxf(6.0, radius), power, element, forward)
			if hit_count > 0:
				Game.heal(Game.max_hp() * minf(0.35, float(hit_count) * (0.10 if evolved else 0.06)))
				Game.add_energy(float(hit_count) * 4.0)
		"forb_execute":
			var foe := _nearest_front_enemy(player, origin, forward, maxf(18.0, reach))
			if foe != null and foe.has_method("take_hit"):
				var fhp := float(foe.get("hp"))
				var fmax := maxf(1.0, float(foe.get("max_hp")) if foe.get("max_hp") != null else fhp * 2.0)
				var bonus := 1.65 if fhp < fmax * 0.5 else 1.0
				foe.call("take_hit", power * bonus, element, forward)
		_:
			var hits := _aoe_damage(player, origin, origin + forward * (3.0 if reach > 0.0 else 0.0), maxf(6.0, radius), power, element, forward, true)
			if evolved and hits > 0:
				Game.heal(sac * 0.5)


static func _cast_elemental(
	player: CharacterBody3D,
	world: Node,
	id: String,
	behavior: String,
	forward: Vector3,
	origin: Vector3,
	power: float,
	element: int,
	color: Color,
	radius: float,
	reach: float,
	lvl: int,
	evolved: bool,
	data: Dictionary
) -> void:
	var hit_point: Vector3 = origin + forward * maxf(reach, 2.5)
	var hit_any := false
	for enemy in player.get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		var target := enemy as Node3D
		if target == null:
			continue
		var to_enemy: Vector3 = target.global_position - origin
		var dist := to_enemy.length()
		var aim := to_enemy.normalized().dot(forward)
		var in_cone := aim > 0.45
		if id.begins_with("research_") and radius > 0.0:
			in_cone = false
		var in_area := radius > 0.0 and dist < radius
		var along := dist < maxf(reach, radius)
		if (in_cone and along) or in_area or behavior in ["elem_quake", "elem_tempest"]:
			if behavior in ["elem_quake", "elem_tempest"] and dist > maxf(6.5, radius):
				continue
			if not _los(player, origin, target):
				continue
			if behavior == "elem_tempest" and enemy.has_method("take_combined_hit"):
				enemy.call("take_combined_hit", power, 0, 1, forward)
				hit_any = true
				hit_point = target.global_position
			elif data.has("secondary_element") and enemy.has_method("take_combined_hit"):
				enemy.call("take_combined_hit", power, element, int(data["secondary_element"]), forward)
				hit_any = true
				hit_point = target.global_position
			elif enemy.has_method("take_hit"):
				enemy.call("take_hit", power, element, forward)
				hit_any = true
				hit_point = target.global_position
			if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
				if (id == "frost_shard" and lvl >= 10 or element == 4) and enemy.has_method("apply_slow"):
					enemy.call("apply_slow", 4.5 if (lvl >= 20 or evolved) else 2.5)
				elif ((id == "gale_palm" and lvl >= 15) or behavior in ["elem_quake", "elem_strike", "elem_tempest"]) and enemy.has_method("interrupt_attack"):
					enemy.call("interrupt_attack", 1.8 if evolved else 1.5)
	FX.hit_flash(world, hit_point, color)
	if hit_any:
		Game.add_energy(3.0)


static func _aoe_damage(
	player: CharacterBody3D,
	origin: Vector3,
	center: Vector3,
	radius: float,
	power: float,
	element: int,
	forward: Vector3,
	interrupt: bool = false
) -> int:
	var hits := 0
	for foe in player.get_tree().get_nodes_in_group("enemy"):
		var f := foe as Node3D
		if f != null and is_instance_valid(f) and not f.is_queued_for_deletion():
			if f.global_position.distance_to(center) <= radius and _los(player, origin, f):
				if f.has_method("take_hit"):
					f.call("take_hit", power, element, forward)
					hits += 1
				if interrupt and is_instance_valid(f) and not f.is_queued_for_deletion() and f.has_method("interrupt_attack"):
					f.call("interrupt_attack", 1.5)
	return hits


static func _aoe_slow(player: CharacterBody3D, radius: float, duration: float) -> void:
	var origin: Vector3 = player.global_position + Vector3(0.0, 1.1, 0.0)
	for foe in player.get_tree().get_nodes_in_group("enemy"):
		var f := foe as Node3D
		if f != null and is_instance_valid(f) and f.global_position.distance_to(player.global_position) <= radius and _los(player, origin, f):
			if f.has_method("apply_slow"):
				f.call("apply_slow", duration)


static func _nearest_front_enemy(player: CharacterBody3D, origin: Vector3, forward: Vector3, max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for foe in player.get_tree().get_nodes_in_group("enemy"):
		var f := foe as Node3D
		if f != null and is_instance_valid(f):
			var to_f: Vector3 = f.global_position - origin
			var d := to_f.length()
			if d <= best_d and to_f.normalized().dot(forward) > 0.25 and _los(player, origin, f):
				best_d = d
				best = f
	return best


static func _los(player: CharacterBody3D, origin: Vector3, target: Node3D) -> bool:
	return bool(player.call("_spell_has_line_of_sight", origin, target))
