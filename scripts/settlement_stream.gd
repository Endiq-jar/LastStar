extends Node3D
## Stream compact settlement outposts around the player; only nearby structures
## and NPCs exist in the scene tree. Position resolution is deterministic.
const DATA := preload("res://scripts/settlement_data.gd")
const WALL := preload("res://assets/village/Wall_Plaster_Straight.gltf")
const DOOR_WALL := preload("res://assets/village/Wall_Plaster_Door_Round.gltf")
const WINDOW_WALL := preload("res://assets/village/Wall_Plaster_Window_Wide_Flat.gltf")
const ROOF := preload("res://assets/village/Roof_RoundTiles_4x4.gltf")
const ROOF_MID := preload("res://assets/village/Roof_RoundTiles_4x4_Mid.glb")
const ROOF_FAR := preload("res://assets/village/Roof_RoundTiles_4x4_Far.glb")
const GABLE := preload("res://assets/village/Roof_Front_Brick4.gltf")
const WINDOW := preload("res://assets/village/Window_Wide_Flat1.gltf")
const BED := preload("res://assets/furniture/bed_single_A.gltf")
const COUCH := preload("res://assets/furniture/couch.gltf")
const TABLE := preload("res://assets/furniture/table_small.gltf")
const CHAIR := preload("res://assets/furniture/chair_A_wood.gltf")
const SHELF := preload("res://assets/furniture/shelf_B_small_decorated.gltf")
const RUG := preload("res://assets/furniture/rug_rectangle_A.gltf")
const BED_MID := preload("res://assets/furniture/bed_single_A_Mid.glb")
const COUCH_MID := preload("res://assets/furniture/couch_Mid.glb")
const CHAIR_MID := preload("res://assets/furniture/chair_A_wood_Mid.glb")
const SHELF_MID := preload("res://assets/furniture/shelf_B_small_decorated_Mid.glb")
const NPC := preload("res://scripts/settler.gd")
const ITEM := preload("res://scripts/settlement_item.gd")
const HOUSE := preload("res://scripts/village_house.gd")
const PROPS := preload("res://scripts/interior_props.gd")
const PATROL_MEMORIAL := preload("res://scripts/patrol_memorial.gd")
const RAVEN_SIGNAL := preload("res://scripts/ravenhold_signal.gd")
const DUSK_LANTERN := preload("res://scripts/dusk_lantern.gd")
const RESIDENT_CLUE := preload("res://scripts/resident_clue.gd")
const RESIDENT_PROJECT := preload("res://scripts/resident_project.gd")
const STORY_OUTCOME := preload("res://scripts/story_outcome.gd")
const LOST_WANDER := preload("res://scripts/lost_wander.gd")
const VILLAGE_DEFENSE := preload("res://scripts/village_defense.gd")
const STRANDED_CARAVAN := preload("res://scripts/stranded_caravan.gd")
const SHOP := preload("res://scripts/settlement_shop.gd")
const ORCHARD_ECHO := preload("res://scripts/orchard_echo.gd")
const ORCHARD_LEGACY := preload("res://scripts/orchard_legacy.gd")
const CARAVAN_SURVIVOR := preload("res://scripts/caravan_survivor.gd")
const STONE_SHADER := preload("res://shaders/village_stone.gdshader")
const STONE_TEXTURE := preload("res://assets/village/stone_paving.png")
const VILLAGE_GROUND_SIZE := DATA.PAVING_HALF_SIZE * 2.0
static var _ground_mesh: PlaneMesh
static var _ground_material: ShaderMaterial
const LOAD_DISTANCE := 230.0
const UNLOAD_DISTANCE := 290.0

var _world: Node3D
var _player: Node3D
var _sites: Array[Dictionary] = []
var _loaded: Dictionary = {}
var _timer := 0.0


func setup(world: Node3D, player: Node3D) -> void:
	_world = world
	_player = player
	for site in DATA.SITES:
		var entry: Dictionary = site.duplicate(true)
		entry["resolved"] = _resolve(site["pos"])
		_sites.append(entry)
	Game.collection_changed.connect(_sync_items)
	_update_stream()


func _resolve(origin: Vector2) -> Vector2:
	# Terrain resolves these once against the original landscape before building
	# meshes, so placement and the flattened collision always agree.
	var terrain := _world.get_node_or_null("Terrain")
	if terrain != null and terrain.has_method("village_site_position"):
		return terrain.call("village_site_position", origin)
	return DATA.resolve_site(origin, Callable(_world, "_height"), Callable(_world, "_is_wet"))

func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 1.0
		_update_stream()


func _update_stream() -> void:
	if not is_instance_valid(_player):
		return
	var p := Vector2(_player.global_position.x, _player.global_position.z)
	for site in _sites:
		var id: String = site["id"]
		var distance: float = p.distance_to(site["resolved"])
		if distance < LOAD_DISTANCE and not _loaded.has(id):
			_loaded[id] = _build_site(site)
			_sync_items_for_site(site, _loaded[id])
		elif distance > UNLOAD_DISTANCE and _loaded.has(id):
			var old: Node = _loaded[id]
			_loaded.erase(id)
			old.queue_free()


func _build_site(site: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Settlement_" + str(site["id"])
	add_child(root)
	var center: Vector2 = site["resolved"]
	_add_village_ground(root, center)
	var site_index := 0
	for index in range(DATA.SITES.size()):
		if str(DATA.SITES[index]["id"]) == str(site["id"]): site_index = index
	_add_courtyard_lanterns(root, center, site_index)
	# A paved, accessible corner keeps the stall away from houses, residents,
	# quest objects and village entrances; no steps or ramps are introduced.
	var shop_pos := center + Vector2(40, 40)
	var shop := SHOP.new()
	shop.name = "SettlementShop"
	shop.site_id = str(site["id"])
	shop.position = Vector3(shop_pos.x, float(_world.call("_height", shop_pos.x, shop_pos.y)), shop_pos.y)
	root.add_child(shop)
	var house_slot := 0
	for offset in [Vector2(-12, -6), Vector2(12, -6), Vector2(0, 14)]:
		var p: Vector2 = center + offset
		var house := _house(site_index, house_slot)
		house_slot += 1
		house.position = Vector3(p.x, float(_world.call("_height", p.x, p.y)), p.y)
		house.scale = Vector3(1.5, 1.0, 1.5)
		root.add_child(house)
	for index in range(DATA.RESIDENT_COUNT):
		if index == 0 and _leader_travelling(str(site["id"])): continue
		var pos := _resident_position(center, index)
		var npc := NPC.new()
		npc.name = "Resident_%02d" % index
		npc.site_id = str(site["id"])
		npc.resident_index = index
		npc.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
		root.add_child(npc)
	return root


func _resident_position(center: Vector2, index: int) -> Vector2:
	if index == 0:
		return center
	var slot := index - 1
	var radius := 17.0 if slot < 10 else 25.0
	var angle := TAU * float(slot % 10) / 10.0 + (0.18 if slot >= 10 else 0.0)
	for attempt in range(12):
		var a := angle + float(attempt) * 0.18
		var pos := center + Vector2(cos(a), sin(a)) * radius
		var near_house := false
		for h in [Vector2(-12, -6), Vector2(12, -6), Vector2(0, 14)]:
			if pos.distance_to(center + h) < 6.5:
				near_house = true
			if pos.distance_to(center + h + Vector2(-1.5, -7.5)) < 2.5:
				near_house = true
		if not near_house and not bool(_world.call("_is_wet", pos.x, pos.y)):
			return pos
	return center + Vector2(cos(angle), sin(angle)) * radius


func _sync_items() -> void:
	for site in _sites:
		var id: String = site["id"]
		if _loaded.has(id):
			_sync_items_for_site(site, _loaded[id])


func _leader_travelling(id: String) -> bool:
	if id == "tidefall": return bool(Game.guard_story.get("neri_following", false)) and int(Game.guard_story.get("harbor_stage", 0)) == 3
	if id == "lunareth": return bool(Game.guard_story.get("veya_following", false)) and int(Game.guard_story.get("wander_story_stage", 0)) == 4
	if id == "glassheaven": return Game.companion_following("prism")
	if id == "duskhaven": return Game.companion_following("nox")
	if id == "deep": return Game.companion_following("delve")
	if id == "starfall": return Game.companion_following("aster")
	return false


func _sync_items_for_site(site: Dictionary, root: Node3D) -> void:
	var id: String = site["id"]
	var center: Vector2 = site["resolved"]
	_sync_story_outcome(id, center, root)
	_sync_resident_project(id, center, root)
	if id in ["tidefall", "lunareth", "glassheaven", "duskhaven", "deep", "starfall"]:
		var leader := root.get_node_or_null("Resident_00")
		if _leader_travelling(id) and leader != null:
			root.remove_child(leader)
			leader.queue_free()
		elif not _leader_travelling(id) and leader == null:
			var resident := NPC.new()
			resident.name = "Resident_00"
			resident.site_id = id
			resident.resident_index = 0
			resident.position = Vector3(center.x, float(_world.call("_height", center.x, center.y)), center.y)
			root.add_child(resident)
	for index in range(DATA.RESIDENT_COUNT):
		for kind in ["main", "side"]:
			var node_name := "QuestItem_%02d_%s" % [index, kind]
			var node := root.get_node_or_null(node_name)
			var active: bool = Game.resident_item_available(id, kind, index)
			if active and node == null:
				var p: Vector2 = center + DATA.quest_offset(index, kind)
				# Choose nearby dry ground if the ideal placement falls in water.
				for turn in range(8):
					if not bool(_world.call("_is_wet", p.x, p.y)):
						break
					p = center + DATA.quest_offset(index, kind).rotated(float(turn + 1) * 0.15)
				var item := ITEM.new()
				item.name = node_name
				item.site_id = id
				item.resident_index = index
				item.quest_kind = kind
				item.position = Vector3(p.x, float(_world.call("_height", p.x, p.y)) + 1.0, p.y)
				root.add_child(item)
			elif not active and node != null:
				root.remove_child(node)
				node.queue_free()
	# Evidence streams with the destination settlement, not the quest giver.
	# Thus travelling away discards a live encounter but never its saved result.
	for evidence in Game.RESIDENT_EXPEDITIONS.markers_for(id):
		var source_id := str(evidence["source"])
		var evidence_index := int(evidence["index"])
		var evidence_name := "Evidence_%s_%02d" % [source_id, evidence_index]
		var evidence_node := root.get_node_or_null(evidence_name)
		var evidence_needed: bool = Game.resident_investigation_pending(source_id, evidence_index)
		if evidence_needed and evidence_node == null:
			var point: Vector2 = center + Game.RESIDENT_EXPEDITIONS.marker_offset(evidence_index)
			var marker := RESIDENT_CLUE.new()
			marker.name = evidence_name
			marker.source_id = source_id
			marker.resident_index = evidence_index
			marker.guarded = str(evidence["kind"]) == "guarded"
			marker.position = Vector3(point.x, float(_world.call("_height", point.x, point.y)), point.y)
			root.add_child(marker)
		elif not evidence_needed and evidence_node != null:
			root.remove_child(evidence_node)
			evidence_node.queue_free()
	if id == "duskhaven":
		var lantern_offsets := [Vector2(-48, 25), Vector2(0, 50), Vector2(48, -25)]
		for lantern_index in range(3):
			var lantern_name := "DuskLantern%d" % lantern_index
			var lantern_node := root.get_node_or_null(lantern_name)
			var lantern_needed := int(Game.guard_story.get("dusk_lantern_stage", 0)) == 1 and (int(Game.guard_story.get("dusk_lantern_mask", 0)) & (1 << lantern_index)) == 0
			if lantern_needed and lantern_node == null:
				var point: Vector2 = center + lantern_offsets[lantern_index]
				var marker := DUSK_LANTERN.new()
				marker.name = lantern_name
				marker.lantern_index = lantern_index
				marker.position = Vector3(point.x, float(_world.call("_height", point.x, point.y)), point.y)
				root.add_child(marker)
			elif not lantern_needed and lantern_node != null:
				root.remove_child(lantern_node)
				lantern_node.queue_free()
	if id == "ravenhold":
		var signal_offsets := [Vector2(-48, 25), Vector2(0, 50), Vector2(48, -25)]
		for signal_index in range(3):
			var signal_name := "RavenSignal%d" % signal_index
			var signal_node := root.get_node_or_null(signal_name)
			var signal_needed := int(Game.guard_story.get("raven_signal_stage", 0)) == 1
			if signal_needed and signal_node == null:
				var point: Vector2 = center + signal_offsets[signal_index]
				var marker := RAVEN_SIGNAL.new()
				marker.name = signal_name
				marker.signal_index = signal_index
				marker.position = Vector3(point.x, float(_world.call("_height", point.x, point.y)), point.y)
				root.add_child(marker)
			elif not signal_needed and signal_node != null:
				root.remove_child(signal_node)
				signal_node.queue_free()
	if id == "ashvale":
		var memorial := root.get_node_or_null("PatrolMemorial")
		var needed := int(Game.guard_story.get("ilyra_arc_stage", 0)) in [1, 5]
		if needed and memorial == null:
			var pos: Vector2 = center + DATA.ASHVALE_MEMORIAL_OFFSET
			var marker := PATROL_MEMORIAL.new()
			marker.name = "PatrolMemorial"
			marker.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
			root.add_child(marker)
		elif not needed and memorial != null:
			root.remove_child(memorial)
			memorial.queue_free()

	if id == "evergloom":
		var wander := root.get_node_or_null("LostWander")
		var needed := int(Game.guard_story.get("wander_story_stage", 0)) == 2
		if needed and wander == null:
			var pos: Vector2 = center + Vector2(34, -9)
			var marker := LOST_WANDER.new()
			marker.name = "LostWander"
			marker.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
			root.add_child(marker)
		elif not needed and wander != null:
			root.remove_child(wander)
			wander.queue_free()

	if id == "orchard":
		var root_offsets := [Vector2(-38, -4), Vector2(35, -20), Vector2(-24, 38)]
		for echo_index in range(3):
			var echo_name := "OrchardEcho%d" % echo_index
			var echo := root.get_node_or_null(echo_name)
			var needed := int(Game.guard_story.get("orchard_story_stage", 0)) == 1 and (int(Game.guard_story.get("orchard_echoes", 0)) & (1 << echo_index)) == 0
			if needed and echo == null:
				var pos: Vector2 = center + root_offsets[echo_index]
				var marker := ORCHARD_ECHO.new()
				marker.name = echo_name
				marker.echo_index = echo_index
				marker.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
				root.add_child(marker)
			elif not needed and echo != null:
				root.remove_child(echo)
				echo.queue_free()
	if id in ["orchard", "glassheaven"]:
		var legacy := root.get_node_or_null("OrchardLegacy")
		var expected_site := "glassheaven" if str(Game.guard_story.get("orchard_story_choice", "")) == "share" else "orchard"
		var legacy_needed := int(Game.guard_story.get("orchard_story_stage", 0)) == 4 and id == expected_site
		if legacy_needed and legacy == null:
			var pos: Vector2 = center + Vector2(34, 12)
			var marker := ORCHARD_LEGACY.new()
			marker.name = "OrchardLegacy"
			marker.shared = id == "glassheaven"
			marker.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
			root.add_child(marker)
		elif not legacy_needed and legacy != null:
			root.remove_child(legacy)
			legacy.queue_free()

	if id == "frostmere":
		var caravan := root.get_node_or_null("StrandedCaravan")
		var caravan_needed := int(Game.guard_story.get("caravan_stage", 0)) == 2
		if caravan_needed and caravan == null:
			var caravan_pos: Vector2 = center + Vector2(40, 5)
			var caravan_marker := STRANDED_CARAVAN.new()
			caravan_marker.name = "StrandedCaravan"
			caravan_marker.position = Vector3(caravan_pos.x, float(_world.call("_height", caravan_pos.x, caravan_pos.y)), caravan_pos.y)
			root.add_child(caravan_marker)
		elif not caravan_needed and caravan != null:
			root.remove_child(caravan)
			caravan.queue_free()
		# Survivors stay where they took shelter until the player reports to Zara.
		# Loading an old stage-3 save also restores them without migrating it.
		for survivor_index in range(2):
			var survivor_name := "CaravanSurvivor%d" % survivor_index
			var survivor := root.get_node_or_null(survivor_name)
			var survivors_needed := int(Game.guard_story.get("caravan_stage", 0)) == 3
			if survivors_needed and survivor == null:
				var survivor_pos: Vector2 = center + Vector2(38.0 + float(survivor_index) * 3.0, 8.0)
				var person := CARAVAN_SURVIVOR.new()
				person.name = survivor_name
				person.survivor_index = survivor_index
				person.position = Vector3(survivor_pos.x, float(_world.call("_height", survivor_pos.x, survivor_pos.y)), survivor_pos.y)
				root.add_child(person)
			elif not survivors_needed and survivor != null:
				root.remove_child(survivor)
				survivor.queue_free()
		var watch := root.get_node_or_null("VillageWatch")
		var needed := int(Game.guard_story.get("watch_stage", 0)) == 1
		if needed and watch == null:
			var pos: Vector2 = center + Vector2(0, -40)
			var marker := VILLAGE_DEFENSE.new()
			marker.name = "VillageWatch"
			marker.position = Vector3(pos.x, float(_world.call("_height", pos.x, pos.y)), pos.y)
			root.add_child(marker)
		elif not needed and watch != null:
			root.remove_child(watch)
			watch.queue_free()


func _sync_resident_project(id: String, center: Vector2, root: Node3D) -> void:
	var data: Dictionary = RESIDENT_PROJECT.current(id)
	var project := root.get_node_or_null("ResidentProject11")
	if project != null and (data.is_empty() or str(project.get("choice")) != str(data["choice"])):
		root.remove_child(project)
		project.queue_free()
		project = null
	if not data.is_empty() and project == null:
		var point: Vector2 = center + data["offset"]
		var marker := RESIDENT_PROJECT.new()
		marker.name = "ResidentProject11"
		marker.site_id = id
		marker.choice = str(data["choice"])
		marker.position = Vector3(point.x, float(_world.call("_height", point.x, point.y)), point.y)
		root.add_child(marker)


func _sync_story_outcome(id: String, center: Vector2, root: Node3D) -> void:
	var data: Dictionary = STORY_OUTCOME.current(id)
	var marker := root.get_node_or_null("StoryOutcome")
	# Replace the model if a save is loaded with a different valid decision.
	if marker != null and (data.is_empty() or str(marker.get("choice")) != str(data["choice"])):
		root.remove_child(marker)
		marker.queue_free()
		marker = null
	if not data.is_empty() and marker == null:
		var point: Vector2 = center + data["offset"]
		var outcome := STORY_OUTCOME.new()
		outcome.name = "StoryOutcome"
		outcome.site_id = id
		outcome.choice = str(data["choice"])
		outcome.position = Vector3(point.x, float(_world.call("_height", point.x, point.y)), point.y)
		root.add_child(outcome)


func _add_village_ground(root: Node3D, center: Vector2) -> void:
	# One shared, two-triangle surface per loaded settlement: the flat terrain
	# supplies collision, while this material supplies stone paving.
	if _ground_mesh == null:
		_ground_mesh = PlaneMesh.new()
		_ground_mesh.size = Vector2(VILLAGE_GROUND_SIZE, VILLAGE_GROUND_SIZE)
	if _ground_material == null:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = STONE_SHADER
		_ground_material.set_shader_parameter("paving_texture", STONE_TEXTURE)
	var ground := MeshInstance3D.new()
	ground.name = "StonePaving"
	ground.mesh = _ground_mesh
	ground.material_override = _ground_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ground.position = Vector3(center.x, float(_world.call("_height", center.x, center.y)) + 0.025, center.y)
	root.add_child(ground)


static var _lantern_post_mesh: CylinderMesh
static var _lantern_orb_mesh: SphereMesh
static var _lantern_post_col: CylinderShape3D
static var _house_floor_mesh: BoxMesh
static var _house_trim_mesh: BoxMesh

func _add_courtyard_lanterns(root: Node3D, center: Vector2, site_index: int) -> void:
	if _lantern_post_mesh == null:
		_lantern_post_mesh = CylinderMesh.new()
		_lantern_post_mesh.top_radius = 0.08
		_lantern_post_mesh.bottom_radius = 0.12
		_lantern_post_mesh.height = 2.6
		_lantern_post_mesh.radial_segments = 6
		_lantern_orb_mesh = SphereMesh.new()
		_lantern_orb_mesh.radius = 0.18
		_lantern_orb_mesh.height = 0.36
		_lantern_orb_mesh.radial_segments = 8
		_lantern_orb_mesh.rings = 4
		_lantern_post_col = CylinderShape3D.new()
		_lantern_post_col.radius = 0.15
		_lantern_post_col.height = 2.65
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color.from_hsv(0.08 + float(site_index % 7) * 0.05, 0.35, 0.38)
	var lamp_mat := StandardMaterial3D.new()
	var lamp_col := Color.from_hsv(0.11 + float(site_index % 5) * 0.12, 0.55, 0.95)
	lamp_mat.albedo_color = lamp_col
	lamp_mat.emission_enabled = true
	lamp_mat.emission = lamp_col * 1.15
	var corners := [Vector2(-16, -16), Vector2(16, -16), Vector2(-16, 16), Vector2(16, 16)]
	for i in range(corners.size()):
		var pt: Vector2 = center + corners[i]
		var holder := Node3D.new()
		holder.name = "PlazaLantern_%d" % i
		holder.add_to_group("block_entity")
		holder.position = Vector3(pt.x, float(_world.call("_height", pt.x, pt.y)), pt.y)
		var lbody := StaticBody3D.new()
		lbody.collision_layer = 1
		lbody.collision_mask = 0
		var lcol := CollisionShape3D.new()
		lcol.shape = _lantern_post_col
		lcol.position.y = 1.32
		lbody.add_child(lcol)
		holder.add_child(lbody)
		var post := MeshInstance3D.new()
		post.mesh = _lantern_post_mesh
		post.position.y = 1.3
		post.material_override = post_mat
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		post.visibility_range_end = 55.0
		holder.add_child(post)
		var globe := MeshInstance3D.new()
		globe.mesh = _lantern_orb_mesh
		globe.position.y = 2.68
		globe.material_override = lamp_mat
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		globe.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		globe.visibility_range_end = 55.0
		holder.add_child(globe)
		root.add_child(holder)

func _part(parent: Node3D, scene: PackedScene, position: Vector3, yaw: float = 0.0) -> void:
	var part := scene.instantiate() as Node3D
	part.position = position
	part.rotation.y = yaw
	_set_mesh_range(part, 0.0, 180.0)
	parent.add_child(part)


func _roof_lod(parent: Node3D, model: PackedScene, start: float, end: float, node_name: String) -> void:
	var variant := model.instantiate() as Node3D
	variant.name = node_name
	variant.position = Vector3(0, 3.1, 0)
	parent.add_child(variant)
	_set_mesh_range(variant, start, end)


func _set_mesh_range(root: Node, start: float, end: float) -> void:
	if root is GeometryInstance3D:
		var visual := root as GeometryInstance3D
		visual.visibility_range_begin = start
		visual.visibility_range_end = end
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in root.get_children(): _set_mesh_range(child, start, end)


func _house(site_index: int, house_slot: int) -> Node3D:
	var house := HOUSE.new()
	house.set_meta("interior_variant", site_index * 3 + house_slot)
	house.name = "VillageHouse"
	house.add_to_group("block_entity")
	house.add_to_group("village_house")
	if Game.opt_suite != null:
		Game.opt_suite.call("register_box_occluder", house, Vector3(0.0, 1.8, 0.0), Vector3(4.2, 3.6, 4.2))
	# The door fills the opening and swings around its left-hand hinge.
	_part(house, DOOR_WALL, Vector3(-1, 0, -2), PI)
	_part(house, WINDOW_WALL, Vector3(1, 0, -2), PI)
	_part(house, WINDOW, Vector3(1, 0, -2), PI)
	for x in [-1.0, 1.0]:
		_part(house, WALL, Vector3(x, 0, 2))
	for z in [-1.0, 1.0]:
		_part(house, WALL, Vector3(-2, 0, z), -PI / 2)
		_part(house, WALL, Vector3(2, 0, z), PI / 2)
	var roof := Node3D.new()
	roof.name = "RoofParts"
	house.add_child(roof)
	# Roof is the heaviest house component. Preserve the source close-up and
	# switch to independently simplified versions as its screen coverage falls.
	_roof_lod(roof, ROOF, 0.0, 25.0, "RoofNear")
	_roof_lod(roof, ROOF_MID, 25.0, 50.0, "RoofMid")
	_roof_lod(roof, ROOF_FAR, 50.0, 100.0, "RoofFar")
	_part(roof, GABLE, Vector3(0, 3.05, 2))
	_part(roof, GABLE, Vector3(0, 3.05, -2), PI)
	var collider := StaticBody3D.new()
	collider.name = "HouseCollision"
	collider.collision_layer = 1
	collider.collision_mask = 0
	house.add_child(collider)
	_box_collision(collider, Vector3(4, 3, 0.25), Vector3(0, 1.5, 2))
	_box_collision(collider, Vector3(0.25, 3, 4), Vector3(-2, 1.5, 0))
	_box_collision(collider, Vector3(0.25, 3, 4), Vector3(2, 1.5, 0))
	_box_collision(collider, Vector3(0.5, 3, 0.25), Vector3(-1.75, 1.5, -2))
	_box_collision(collider, Vector3(2.5, 3, 0.25), Vector3(0.75, 1.5, -2))
	_box_collision(collider, Vector3(1, 0.6, 0.25), Vector3(-1, 2.7, -2))
	_box_collision(collider, Vector3(4, 0.2, 4), Vector3(0, -0.1, 0))
	if _house_floor_mesh == null:
		_house_floor_mesh = BoxMesh.new()
		_house_floor_mesh.size = Vector3(3.9, 0.08, 3.9)
		_house_trim_mesh = BoxMesh.new()
		_house_trim_mesh.size = Vector3(4.15, 0.18, 4.15)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = _house_floor_mesh
	floor_mesh.position.y = 0.02
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color.from_hsv(0.055 + float(site_index) * 0.003, 0.48 + float(house_slot) * 0.05, 0.36 + float(site_index) * 0.008)
	floor_mesh.material_override = floor_mat
	floor_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	house.add_child(floor_mesh)
	var trim := MeshInstance3D.new()
	trim.name = "RegionalFacadeTrim"
	trim.mesh = _house_trim_mesh
	trim.position = Vector3(0, 2.95, 0)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color.from_hsv(float(site_index % 14) / 14.0, 0.48, 0.62)
	trim.material_override = trim_mat
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trim.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	trim.visibility_range_end = 65.0
	house.add_child(trim)
	# A few combinations keep the footprint clear. The original bedroom is the
	# first house; living rooms swap in a couch rather than placing every prop.
	var variation := (site_index + house_slot) % 3
	if variation == 1:
		_furnish(house, COUCH, "couch", "Inspect couch", Vector3(1.0, 0.08, 0.35), 0.0, COUCH_MID)
	else:
		_furnish(house, BED, "bed", "Rest at bed", Vector3(1.0, 0.08, 0.35), 0.0, BED_MID)
	if variation != 2:
		_furnish(house, TABLE, "table", "Inspect table", Vector3(-1.0, 0.08, 0.65))
	if variation != 0:
		_furnish(house, CHAIR, "chair", "Inspect chair", Vector3(-1.0, 0.08, 1.5), PI, CHAIR_MID)
	if (site_index + house_slot) % 2 == 0:
		_furnish(house, SHELF, "shelf", "Read shelf", Vector3(0.0, 0.18, 1.85), PI, SHELF_MID)
	if (site_index + house_slot) % 4 != 3:
		_furnish(house, RUG, "rug", "Inspect rug", Vector3(0.05, 0.08, 0.0))
	# Two small props per house, selected deterministically, never all 20 at once.
	for prop_slot in range(2):
		var prop_index := (site_index * 6 + house_slot * 2 + prop_slot) % PROPS.ITEMS.size()
		var definition: Array = PROPS.ITEMS[prop_index]
		var prop := PROPS.make(prop_index)
		var id := "prop_" + str(definition[0])
		prop.name = "Furniture_" + id
		prop.position = Vector3(1.55 if prop_slot == 0 else -1.55, 0.08, -0.55 if prop_slot == 0 else -0.35)
		house.add_child(prop)
		house.register_furniture(id, "Inspect " + str(definition[0]).replace("_", " "), prop.position, "You examine " + str(definition[1]) + ".")
	return house


func _furnish(house: Node3D, model: PackedScene, id: String, label: String, at: Vector3, yaw: float = 0.0, middle_model: PackedScene = null) -> void:
	var furnishing := Node3D.new()
	furnishing.name = "Furniture_" + id
	furnishing.position = at
	furnishing.rotation.y = yaw
	var near := model.instantiate() as Node3D
	near.name = "Near"
	furnishing.add_child(near)
	_set_mesh_range(near, 0.0, 15.0 if middle_model != null else 50.0)
	if middle_model != null:
		var middle := middle_model.instantiate() as Node3D
		middle.name = "Middle"
		furnishing.add_child(middle)
		_set_mesh_range(middle, 15.0, 50.0)
	house.add_child(furnishing)
	house.call("register_furniture", id, label, at)


func _box_collision(body: StaticBody3D, size: Vector3, position: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = position
	body.add_child(shape)
	return shape
