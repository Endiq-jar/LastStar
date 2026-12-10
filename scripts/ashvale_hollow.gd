extends Node3D
## Two compact optional Hollows, each streamed only while inside.
const TRAP := preload("res://scripts/story_hollow_trap.gd")
const HORROR_DRESSING := preload("res://scripts/hollow_dressing.gd")
const BELLWARDEN_SHRINE := preload("res://scripts/bellwarden_shrine.gd")
const OPTIONAL_DESIGNS := preload("res://scripts/optional_hollow_designs.gd")
const DESIGNS := preload("res://scripts/story_hollow_designs.gd")
const OPTIONAL := preload("res://scripts/optional_dungeons.gd")
const COLUMN := preload("res://assets/dungeon/column.gltf.glb")
const STORY_DUNGEONS := preload("res://scripts/story_dungeons.gd")
const HOLLOW_STONE_SHADER := preload("res://shaders/hollow_stone.gdshader")
const HOLLOW_STONE_TEXTURE := preload("res://assets/dungeon/hollow_stone.png")
static var _stone_material: ShaderMaterial
const WALL := preload("res://assets/dungeon/wall.gltf.glb")
const DOOR := preload("res://assets/dungeon/wall_doorway.glb")
const TORCH := preload("res://assets/dungeon/torch_lit.gltf.glb")
const CHEST := preload("res://assets/dungeon/chest.glb")
const WARDEN := preload("res://scripts/hollow_warden.gd")
const SENTRY := preload("res://scripts/hollow_sentry.gd")
const ALTITUDE := 500.0
var dungeon_id := "ashvale"
var _story_entry: Dictionary = {}
var _optional_entry: Dictionary = {}
var _sentries_left := 0
var _design: Dictionary = {}
var _runes_found := [false, false]
var _rune_nodes: Array[Node3D] = []
var player: CharacterBody3D
var entrance := Vector3.ZERO
var return_point := Vector3.ZERO
var inside := false
var chamber: Node3D
var boss: Node3D
var _exit_point := Vector3.ZERO


func setup(world: Node3D, actor: CharacterBody3D, center: Vector2, which: String = "ashvale") -> void:
	dungeon_id = which
	_story_entry = STORY_DUNGEONS.by_id(which)
	_design = DESIGNS.get_design(which)
	_optional_entry = OPTIONAL.by_id(which)
	if _design.is_empty(): _design = OPTIONAL_DESIGNS.get_design(which)
	player = actor
	var p := center + Vector2(0, -22)
	entrance = Vector3(p.x, float(world.call("_height", p.x, p.y)), p.y)
	position = entrance
	var door := DOOR.instantiate() as Node3D
	door.add_to_group("block_entity")
	add_child(door)
	var door_body := StaticBody3D.new()
	door_body.name = "EntranceJambs"
	door_body.collision_layer = 1
	door_body.collision_mask = 0
	for sx in [-1.55, 1.55]:
		var jamb := CollisionShape3D.new()
		var jbox := BoxShape3D.new()
		jbox.size = Vector3(1.1, 3.6, 1.0)
		jamb.shape = jbox
		jamb.position = Vector3(sx, 1.8, 0.0)
		door_body.add_child(jamb)
	var top_col := CollisionShape3D.new()
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(4.2, 0.9, 1.0)
	top_col.shape = tbox
	top_col.position = Vector3(0.0, 3.55, 0.0)
	door_body.add_child(top_col)
	add_child(door_body)
	var label := Label3D.new()
	var title := str(_optional_entry["name"]) if not _optional_entry.is_empty() else (str(_story_entry.get("name", "")) if not _story_entry.is_empty() else ("SUNCREST ROOST" if dungeon_id == "roost" else ("MEMORY VAULT" if dungeon_id == "vault" else "ASHVALE HOLLOW")))
	var tier: int = Game.hollow_tier(which)
	var difficulty := "Tier %d · %d× strength" % [tier, int(Game.hollow_power_multiplier(which))] if tier > 1 else "Challenging"
	label.text = "✦  %s  ✦\n[F] Enter Domain · %s" % [title.to_upper(), difficulty]
	label.position = Vector3(0, 4.5, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = Color(1.0, 0.88, 0.45)
	label.visibility_range_end = 22.0
	label.visibility_range_end_margin = 3.0
	add_child(label)
	Game.respawned.connect(_on_respawn)


func try_interact(actor: Node3D) -> bool:
	if inside:
		if _try_rune(actor): return true
		if _is_cleared() and is_instance_valid(chamber):
			var chest := chamber.get_node_or_null("VictoryChest") as Node3D
			if chest != null and actor.global_position.distance_to(chest.global_position) < 3.5:
				if dungeon_id == "ashvale":
					if not Game.collect_hollow_memory():
						Game.toast.emit("The memory fragment has already been recovered.")
					elif Game.should_play_cutscene_automatically():
						Game.play_cutscene("ashvale_memory")
				else:
					Game.toast.emit("This dungeon's reward has already been claimed.")
				return true
		if actor.global_position.distance_to(_exit_point) < 4.0:
			_leave()
			return true
	elif actor.global_position.distance_to(entrance) < 5.0:
		var site_index := 0
		if dungeon_id == "vault": site_index = 2
		elif dungeon_id == "roost": site_index = 6
		elif not _story_entry.is_empty(): site_index = int(_story_entry["site"])
		elif not _optional_entry.is_empty(): site_index = int(_optional_entry["site"])
		var site: Dictionary = Game.SETTLEMENT_DATA.SITES[site_index]
		if not Game.can_enter_hollow(dungeon_id, str(site["id"]), _is_cleared()):
			if dungeon_id == "ashvale":
				Game.toast.emit("Speak to Ilyra, complete A Light Remembered and accept A Memory in the Hollow.")
			elif not bool(Game.guard_story.get("memory_done", false)):
				Game.toast.emit("First resolve A Memory in the Hollow with Ilyra in Ashvale.")
			elif Game.hollow_tier(dungeon_id) >= 2 and Game.first_tier_clear_count() < 20:
				Game.toast.emit("First clear the 20 named memory Hollows (%d / 20)." % Game.first_tier_clear_count())
			elif Game.hollow_tier(dungeon_id) >= 3 and Game.second_tier_clear_count() < 20:
				Game.toast.emit("Tier 3: first clear the 20 stronger regional Hollows (%d / 20)." % Game.second_tier_clear_count())
			elif Game.hollow_tier(dungeon_id) >= 4 and Game.third_tier_clear_count() < 20:
				Game.toast.emit("Tier 4: first clear the previous 20 regional Hollows (%d / 20)." % Game.third_tier_clear_count())
			elif Game.hollow_tier(dungeon_id) >= 5 and Game.fourth_tier_clear_count() < 20:
				Game.toast.emit("Tier 5: first clear the previous 20 regional Hollows (%d / 20)." % Game.fourth_tier_clear_count())
			else:
				Game.toast.emit("Complete %s's main quest in %s to receive the regional dungeon guide." % [site["npc"], site["name"]])
			return true
		_enter()
		return true
	return false


func _enter() -> void:
	if inside or not is_instance_valid(player): return
	return_point = player.global_position
	inside = true
	var atmosphere_world := player.get_parent()
	if atmosphere_world != null and atmosphere_world.has_method("begin_dungeon_atmosphere"): atmosphere_world.call("begin_dungeon_atmosphere", self, player)
	Game.enter_hollow_resonance(dungeon_id)
	_runes_found = [false, false]
	_rune_nodes.clear()
	chamber = Node3D.new()
	chamber.name = "HollowChamber"
	get_parent().add_child(chamber)
	chamber.global_position = Vector3(entrance.x, ALTITUDE, entrance.z)
	HORROR_DRESSING.add_to(chamber, [Vector3(-7, 0, -7), Vector3(7, 0, -7), Vector3(-7, 0, 6), Vector3(7, 0, 5)])
	_stone_slab(chamber, Vector3(0, -0.20, 0), Vector3(20, 0.4, 20))
	_stone_slab(chamber, Vector3(0, 5.2, 0), Vector3(20, 0.4, 20))
	for i in range(-2, 3):
		for side in [-1, 1]:
			var wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
			wall.position = Vector3(i * 4, 0, side * 10)
			chamber.add_child(wall)
			if not (_design.size() > 0 and int(_design["side"]) == side and i == 0):
				var side_wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
				side_wall.position = Vector3(side * 10, 0, i * 4)
				side_wall.rotation.y = PI / 2.0
				chamber.add_child(side_wall)
	_box(chamber, Vector3(0, 2, -10), Vector3(20, 4, 0.5))
	_box(chamber, Vector3(0, 2, 10), Vector3(20, 4, 0.5))
	for side in [-1, 1]:
		if not _design.is_empty() and int(_design["side"]) == side:
			_box(chamber, Vector3(side * 10, 2, -6), Vector3(0.5, 4, 8))
			_box(chamber, Vector3(side * 10, 2, 6), Vector3(0.5, 4, 8))
		else:
			_box(chamber, Vector3(side * 10, 2, 0), Vector3(0.5, 4, 20))
	if not _design.is_empty(): _build_story_annex()
	for x in [-8.0, 8.0]:
		for z in [-8.0, 8.0]:
			var torch := TORCH.instantiate() as Node3D
			torch.position = Vector3(x, 1.2, z)
			chamber.add_child(torch)
	if not _optional_entry.is_empty():
		var decoration_count := 2 + int(_optional_entry["slot"]) % 3
		var column_points := [Vector3(-7, 0, -5), Vector3(7, 0, -5), Vector3(-7, 0, 4), Vector3(7, 0, 4)]
		for index in range(decoration_count):
			var column := _apply_hollow_stone(COLUMN.instantiate() as Node3D)
			column.position = column_points[index]
			chamber.add_child(column)
	var exit_label := Label3D.new()
	exit_label.text = "[F] Exit Domain"
	exit_label.position = Vector3(7, 2.2, 8)
	exit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	exit_label.font_size = 48
	exit_label.pixel_size = 0.0025
	exit_label.modulate = Color(0.4, 0.85, 1.0)
	chamber.add_child(exit_label)
	var exit_marker := TORCH.instantiate() as Node3D
	exit_marker.position = Vector3(7, 1.2, 8)
	chamber.add_child(exit_marker)
	_exit_point = chamber.global_position + Vector3(7, 0, 8)
	player.global_position = chamber.global_position + Vector3(0, 0.2, 7.0)
	player.velocity = Vector3.ZERO
	if not _is_cleared():
		var encounter_rank := int(_optional_entry.get("rank", 0)) if not _optional_entry.is_empty() else int(dungeon_id.trim_prefix("memory_"))
		_sentries_left = 2 + encounter_rank % 3 if not _story_entry.is_empty() or not _optional_entry.is_empty() else 2
		var positions := [Vector3(-4, 0.15, -2), Vector3(4, 0.15, -2), Vector3(-5, 0.15, 2), Vector3(5, 0.15, 2)]
		for index in range(_sentries_left):
			var scout := SENTRY.new()
			scout.set("_power_multiplier", Game.hollow_power_multiplier(dungeon_id))
			scout.is_orc = dungeon_id == "vault" or ((not _story_entry.is_empty() or not _optional_entry.is_empty()) and (index + encounter_rank) % 2 == 0)
			scout.position = positions[index]
			chamber.add_child(scout)
			scout.defeated.connect(_on_sentry_defeated)
		if _design.is_empty():
			Game.toast.emit("Defeat the guardians. Dodge the red circles! Exit is at the rear right.")
		else:
			Game.toast.emit("%s: defeat guards, recall both echoes and avoid %s in the deeper chamber." % [_design["theme"], _design["hazard"]])
	else:
		_add_chest()
		_add_bellwarden_shrine()
		Game.toast.emit("This Hollow is cleared. Leave when ready.")


func _build_story_annex() -> void:
	var side: int = int(_design["side"])
	# Open a doorway into a small separately furnished side chamber.
	_stone_slab(chamber, Vector3(side * 14, -0.2, 0), Vector3(8, 0.4, 12))
	_stone_slab(chamber, Vector3(side * 14, 5.2, 0), Vector3(8, 0.4, 12))
	# The annex opens into a deeper room. The two wall segments leave a 4 m doorway.
	_box(chamber, Vector3(side * 18, 2, -4), Vector3(0.5, 4, 4))
	_box(chamber, Vector3(side * 18, 2, 4), Vector3(0.5, 4, 4))
	_build_inner_story_room(side)
	for z in [-6, 6]:
		_box(chamber, Vector3(side * 14, 2, z), Vector3(8, 4, 0.5))
		for x in [12, 16]:
			var wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
			wall.position = Vector3(side * x, 0, z)
			chamber.add_child(wall)
	for z in [-4, 4]:
		var end_wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
		end_wall.position = Vector3(side * 18, 0, z)
		end_wall.rotation.y = PI / 2.0
		chamber.add_child(end_wall)
	for point in _design["columns"]:
		var column := _apply_hollow_stone(COLUMN.instantiate() as Node3D)
		column.position = point
		chamber.add_child(column)
	for index in range(2):
		var rune := Node3D.new()
		rune.name = "StoryEcho%d" % index
		rune.position = _design["runes"][index]
		if index == 1:
			rune.position.x = side * (18.0 + float(_design["depth"]) - 3.0)
		chamber.add_child(rune)
		var marker := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.36
		sphere.height = 0.72
		marker.mesh = sphere
		marker.position.y = 1.1
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = _design["color"]
		marker.material_override = material
		rune.add_child(marker)
		var label := Label3D.new()
		label.text = "F / Talk · Recall echo %d / 2" % (index + 1)
		label.position.y = 2.0
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 36
		label.pixel_size = 0.003
		label.outline_size = 6
		rune.add_child(label)
		_rune_nodes.append(rune)


func _build_inner_story_room(side: int) -> void:
	var depth: int = int(_design["depth"])
	var middle := side * (18.0 + depth * 0.5)
	_stone_slab(chamber, Vector3(middle, -0.2, 0), Vector3(depth, 0.4, 12))
	_stone_slab(chamber, Vector3(middle, 5.2, 0), Vector3(depth, 0.4, 12))
	for step in range(0, depth, 4):
		var x := side * (20.0 + step)
		for z in [-6, 6]:
			var wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
			wall.position = Vector3(x, 0, z)
			chamber.add_child(wall)
	_box(chamber, Vector3(side * (18 + depth), 2, 0), Vector3(0.5, 4, 12))
	for z in [-6, 6]: _box(chamber, Vector3(middle, 2, z), Vector3(depth, 4, 0.5))
	for z in [-4, 0, 4]:
		var wall := _apply_hollow_stone(WALL.instantiate() as Node3D)
		wall.position = Vector3(side * (18 + depth), 0, z)
		wall.rotation.y = PI / 2.0
		chamber.add_child(wall)
	var inner_torch := TORCH.instantiate() as Node3D
	inner_torch.position = Vector3(side * (18 + depth - 2), 1.2, -5)
	chamber.add_child(inner_torch)
	if not _is_cleared():
		var trial_count := 5 if Game.hollow_tier(dungeon_id) >= 5 else (4 if Game.hollow_tier(dungeon_id) >= 4 else (3 if Game.hollow_tier(dungeon_id) >= 3 else 2))
		for index in range(trial_count):
			var trap := TRAP.new()
			trap.set("_power_multiplier", Game.hollow_power_multiplier(dungeon_id))
			trap.name = "StoryTrial" if index == 0 else "StoryTrial%d" % (index + 1)
			trap.trial_name = str(_design["hazard"])
			var fraction := float(index + 1) / float(trial_count + 1)
			trap.position = Vector3(side * (18.0 + depth * fraction), 0.05, -2.0 if index % 2 == 0 else 2.0)
			trap.player = player
			chamber.add_child(trap)
	var sign := Label3D.new()
	sign.text = "%s\n%s" % [_design["theme"], "Recall the first echo before the second" if _design["rule"] == "ordered" else "Defeat the guards before recalling the second echo"]
	sign.position = Vector3(side * 15, 2.3, -4.8)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = 0.003
	sign.outline_size = 6
	chamber.add_child(sign)


func _try_rune(actor: Node3D) -> bool:
	if _design.is_empty(): return false
	for index in range(_rune_nodes.size()):
		var rune := _rune_nodes[index]
		if is_instance_valid(rune) and actor.global_position.distance_to(rune.global_position) < 3.0:
			if _runes_found[index]:
				Game.toast.emit("This echo has already been recalled.")
				return true
			if index == 1 and not _is_cleared():
				if _design["rule"] == "ordered" and not _runes_found[0]:
					Game.toast.emit("Recall the first echo in the main chamber before this one.")
					return true
				if _design["rule"] == "guarded" and _sentries_left > 0:
					Game.toast.emit("This echo is warded. Defeat the guardians first.")
					return true
			_runes_found[index] = true
			var label := rune.get_child(1) as Label3D
			label.text = "Echo recalled"
			Game.toast.emit(str(_design["first" if index == 0 else "second"]))
			if not _is_cleared() and _runes_found[0] and _runes_found[1] and _sentries_left == 0: _spawn_warden()
			return true
	return false


static func _hollow_stone_material() -> ShaderMaterial:
	if _stone_material == null:
		_stone_material = ShaderMaterial.new()
		_stone_material.shader = HOLLOW_STONE_SHADER
		_stone_material.set_shader_parameter("stone_texture", HOLLOW_STONE_TEXTURE)
		_stone_material.set_shader_parameter("tint", Color(0.36, 0.32, 0.42, 1.0))
	return _stone_material


static func _apply_hollow_stone(root: Node3D) -> Node3D:
	var mat := _hollow_stone_material()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.material_override = mat
		m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if root is MeshInstance3D:
		var rm := root as MeshInstance3D
		rm.material_override = mat
		rm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return root


func _stone_slab(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _hollow_stone_material()
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = 180.0
	mi.visibility_range_end_margin = 15.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	body.add_child(mi)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	if size.length() > 6.0 and Game.opt_suite != null:
		Game.opt_suite.call("register_box_occluder", body, Vector3.ZERO, size)


func _box(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)


func _is_cleared() -> bool:
	if dungeon_id == "ashvale": return Game.ashvale_hollow_cleared
	if not _story_entry.is_empty() or not _optional_entry.is_empty(): return bool(Game.dungeon_clears.get(dungeon_id, false))
	return bool(Game.dungeon_clears.get("memory_vault" if dungeon_id == "vault" else "suncrest_roost", false))


func _on_sentry_defeated() -> void:
	if not inside or _sentries_left <= 0: return
	_sentries_left -= 1
	if _sentries_left == 0:
		if _design.is_empty() or (_runes_found[0] and _runes_found[1]):
			_spawn_warden()
		else:
			Game.toast.emit("Guardians defeated. Recover both glowing echoes, including the one in the side chamber.")
	else:
		Game.toast.emit("%d guardian(s) remain." % _sentries_left)


func _spawn_warden() -> void:
	if not inside or not is_instance_valid(chamber) or is_instance_valid(boss): return
	boss = WARDEN.new()
	boss.set("_power_multiplier", Game.hollow_power_multiplier(dungeon_id))
	boss.set("is_vault", dungeon_id == "vault")
	boss.set("is_dragon", dungeon_id == "roost")
	if not _story_entry.is_empty() or not _optional_entry.is_empty():
		var rank := int(_optional_entry.get("rank", 0)) if not _optional_entry.is_empty() else int(dungeon_id.trim_prefix("memory_"))
		var encounter_name := str(_optional_entry.get("name", "")) if not _optional_entry.is_empty() else str(_story_entry["name"])
		boss.set("is_dragon", rank % 3 == 0)
		boss.set("is_vault", rank % 3 == 1)
		boss.set("custom_name", str(_design.get("boss", "Guardian of " + encounter_name)))
		boss.set("difficulty_scale", 1.0 + float(rank % 26) * 0.02)
		if not _design.is_empty(): boss.set("attack_profile", str(_design["attack"]))
	boss.position = Vector3(0, 0.15, -4)
	chamber.add_child(boss)
	boss.connect("defeated", _on_defeated)
	Game.toast.emit("A guardian awakened! Watch its attacks.")
	if Game.should_play_cutscene_automatically():
		if (dungeon_id == "vault" or dungeon_id == "memory_vault") and not bool(Game.guard_story.get("cutscene_memory_vault_seen", false)):
			Game.play_cutscene("memory_vault")
		elif (dungeon_id == "roost" or dungeon_id == "suncrest_roost") and not bool(Game.guard_story.get("cutscene_suncrest_roost_seen", false)):
			Game.play_cutscene("suncrest_roost")


func _on_defeated() -> void:
	if is_instance_valid(chamber):
		for trial_name in ["StoryTrial", "StoryTrial2", "StoryTrial3", "StoryTrial4", "StoryTrial5"]:
			var trap := chamber.get_node_or_null(trial_name)
			if trap != null: trap.queue_free()
	if not _is_cleared():
		if not _optional_entry.is_empty():
			var rank := int(_optional_entry["rank"])
			Game.dungeon_clears[dungeon_id] = true
			var coin_reward := 60 + (rank % 10) * 5
			var light_reward := 15 + (rank % 6) * 3
			Game.coins += coin_reward
			Game.starlight += light_reward
			Game.toast.emit("%s cleared: +%d Ane, +%d starlight." % [_optional_entry["name"], coin_reward, light_reward])
		elif not _story_entry.is_empty():
			var rank := int(dungeon_id.trim_prefix("memory_"))
			Game.dungeon_clears[dungeon_id] = true
			Game.coins += 100 + rank * 2
			Game.starlight += 25 + rank
			var reward_spell: String = Game.grant_memory_spell(dungeon_id)
			var spell_message := " · new spell: " + str(Game.wander.spell(reward_spell).get("name", reward_spell)) if not reward_spell.is_empty() and Game.wander != null else ""
			Game.toast.emit("Memory recovered: %s (%d / 25)%s." % [_story_entry["name"], Game.story_memory_count(), spell_message])
		elif dungeon_id == "roost":
			Game.dungeon_clears["suncrest_roost"] = true
			Game.starlight += 60
			Game.coins += 200
			Game.toast.emit("Suncrest Roost cleared: a memory, 60 starlight, 200 Ane!")
		elif dungeon_id == "vault":
			Game.dungeon_clears["memory_vault"] = true
			Game.starlight += 50
			Game.coins += 150
			# Mark complete before learn() can emit the autosave signal.
			Game.wander_levels["verdant_bloom"] = 1
			if Game.wander != null:
				Game.wander.learn("verdant_bloom")
				Game.save_wander()
			Game.toast.emit("Memory Vault cleared: Verdant Bloom, 50 starlight, 150 Ane!")
		else:
			Game.ashvale_hollow_cleared = true
			Game.starlight += 30
			Game.coins += 100
			Game.toast.emit("Hollow cleared! +30 starlight, +100 Ane. Search the chest.")
		Game.save_collection()
		Game.collection_changed.emit()
	_add_chest()
	_add_bellwarden_shrine()


func _add_bellwarden_shrine() -> void:
	if dungeon_id != "memory_20" or not _is_cleared() or not is_instance_valid(chamber) or chamber.has_node("CrackedBell"): return
	var shrine := BELLWARDEN_SHRINE.new()
	shrine.name = "CrackedBell"
	shrine.position = Vector3(float(_design["side"]) * (18.0 + float(_design["depth"]) - 4.0), 0, 0)
	chamber.add_child(shrine)


func _add_chest() -> void:
	if chamber == null or chamber.has_node("VictoryChest"): return
	var chest := CHEST.instantiate() as Node3D
	chest.name = "VictoryChest"
	chest.position = Vector3(0, 0.05, -6)
	chamber.add_child(chest)
	var label := Label3D.new()
	label.text = "✦  [F] Claim Domain Rewards  ✦"
	label.position = Vector3(0, 1.6, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.003
	label.outline_size = 6
	label.modulate = Color(1.0, 0.88, 0.45)
	chest.add_child(label)


func _leave() -> void:
	if not inside: return
	var atmosphere_world := player.get_parent() if is_instance_valid(player) else null
	if atmosphere_world != null and atmosphere_world.has_method("end_dungeon_atmosphere"): atmosphere_world.call("end_dungeon_atmosphere", self)
	inside = false
	Game.leave_hollow_resonance(dungeon_id)
	player.global_position = return_point + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	if is_instance_valid(chamber): chamber.queue_free()
	chamber = null
	boss = null
	Game.toast.emit("Left the dungeon. You can return and try again.")


func _on_respawn() -> void:
	if inside:
		var atmosphere_world := player.get_parent() if is_instance_valid(player) else null
		if atmosphere_world != null and atmosphere_world.has_method("end_dungeon_atmosphere"): atmosphere_world.call("end_dungeon_atmosphere", self)
		inside = false
		Game.leave_hollow_resonance(dungeon_id)
		if is_instance_valid(chamber): chamber.queue_free()
		chamber = null
		boss = null
		Game.toast.emit("You escaped the Hollow. Prepare and try again.")


func _exit_tree() -> void:
	if inside:
		var atmosphere_world := player.get_parent() if is_instance_valid(player) else null
		if atmosphere_world != null and atmosphere_world.has_method("end_dungeon_atmosphere"): atmosphere_world.call("end_dungeon_atmosphere", self)
		Game.leave_hollow_resonance(dungeon_id)
