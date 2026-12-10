extends Node
## Seven Seals Expansion Campaign Manager
## Orchestrates post-Keeper dungeon collapse, crimson sky, Wander Chronicles,
## Vorath world boss manifestation, dimensional portals, and campaign progression.

const VORATH_SCRIPT := preload("res://scripts/vorath_boss.gd")
const CATALOG := preload("res://scripts/seven_seals_catalog.gd")

static var _instance: Node = null


static func get_instance() -> Node:
	return _instance


func _ready() -> void:
	name = "SevenSealsCampaign"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instance = self


static func start_crimson_awakening(world: Node, player: Node3D) -> void:
	if world == null or player == null:
		return

	# 1. Change sky to crimson red
	if world.has_method("apply_crimson_sky"):
		world.call("apply_crimson_sky", true)

	Game.guard_story["seven_seals_active"] = true
	Game.guard_story["crimson_sky"] = true
	Game.save_collection()

	# 2. Stop peaceful audio & play ominous tone
	Game.play_audio("play_sensor_ping")
	Game.toast.emit("✦ THE SEVEN SEALS HAVE SHATTERED · THE CRIMSON AWAKENING ✦")

	# 3. Spawn the floating Wander Chronicles above the seal
	var book_pos: Vector3 = player.global_position + player.get_forward() * 5.0 + Vector3(0, 1.8, 0)
	var book := _spawn_wander_chronicles_tome(world, book_pos)

	# 4. Camera shake and ambient particles
	FX.ring_burst(world, book_pos, Color(1.0, 0.85, 0.25), 8.0)
	for i in range(8):
		FX.sparkle(world, book_pos + Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)), Color(1.0, 0.9, 0.3), 3.0)


static func _spawn_wander_chronicles_tome(parent: Node, at: Vector3) -> Node3D:
	var host := Node3D.new()
	host.name = "FloatingWanderChronicles"
	host.position = at
	host.add_to_group("interactive")
	host.add_to_group("wander_chronicles")
	parent.add_child(host)

	# Visual Tome mesh
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.22, 1.2)
	mesh_inst.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.08, 0.18)
	mat.metallic = 0.8
	mat.roughness = 0.2
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.84, 0.35)
	mat.emission_energy_multiplier = 2.5
	mesh_inst.material_override = mat
	host.add_child(mesh_inst)

	# Floating Runic Halo
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 1.1
	ring.outer_radius = 1.4
	halo.mesh = ring
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.albedo_color = Color(1.0, 0.85, 0.25, 0.8)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.material_override = halo_mat
	halo.rotation.x = 0.4
	host.add_child(halo)

	# Omnilight glow
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.88, 0.45)
	light.light_energy = 5.0
	light.omni_range = 10.0
	host.add_child(light)

	# Label 3D prompt
	var lbl := Label3D.new()
	lbl.text = "✦ F / Talk · The Wander Chronicles ✦\n[Ancient Testament of the Seven Protectors]"
	lbl.position.y = 1.6
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.pixel_size = 0.003
	lbl.outline_size = 6
	lbl.modulate = Color(1.0, 0.9, 0.4)
	host.add_child(lbl)

	# Interactive script / interaction callback
	host.set_meta("interact_type", "wander_chronicles")
	return host


static func inspect_wander_chronicles(world: Node, player: Node3D, tome: Node3D) -> void:
	if tome == null or not is_instance_valid(tome):
		return

	if Game.should_play_cutscene_automatically():
		Game.play_cutscene("vorath_awakening")

	# Revelation Toast
	Game.toast.emit("THE WANDER CHRONICLES: 'The Dungeons were anchors, raised by the Seven Protectors to shield Astra from the Null!'")
	Game.play_audio("play_reaction")

	# Animate Tome opening
	var tw := tome.create_tween()
	tw.tween_property(tome, "position:y", tome.position.y + 1.5, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tome, "rotation:y", tome.rotation.y + TAU * 2.0, 0.8)

	# Spawn Vorath, the Null Sovereign after revelation!
	var spawn_pos: Vector3 = player.global_position + player.get_forward() * 16.0
	var terrain: Node = world.get_node_or_null("Terrain")
	if terrain != null and terrain.has_method("surface_height_at"):
		spawn_pos.y = float(terrain.call("surface_height_at", spawn_pos.x, spawn_pos.z))

	# Rift explosion
	FX.ultimate(world, spawn_pos, Color(0.65, 0.15, 0.95), 2)
	FX.shockwave(world, spawn_pos, Color(0.85, 0.25, 0.95))

	var vorath := CharacterBody3D.new()
	vorath.name = "VorathBoss"
	vorath.set_script(VORATH_SCRIPT)
	vorath.position = spawn_pos
	world.add_child(vorath)

	# Connect Vorath defeat to dimensional portal openings & campaign launch
	vorath.defeated.connect(func():
		_on_vorath_defeated(world, player, spawn_pos)
	)

	Game.toast.emit("✦ VORATH, THE NULL SOVEREIGN AWAKENS! ✦")
	if is_instance_valid(tome):
		tome.queue_free()


static func _on_vorath_defeated(world: Node, player: Node3D, at: Vector3) -> void:
	if Game.should_play_cutscene_automatically():
		Game.play_cutscene("seven_seals_shattered")
	Game.toast.emit("✦ DIMENSIONAL PORTALS HAVE OPENED ACROSS ASTRA! ✦")
	Game.guard_story["vorath_defeated"] = true
	Game.guard_story["seven_seals_arc"] = 1
	Game.guard_story["seven_seals_quest"] = "main_04"
	Game.save_collection()

	# Spawn Dimensional Portal to Aurelion
	_spawn_dimensional_portal(world, at + Vector3(0, 0.5, 0), "Aurelion Gateway", "Portal to Aurelion, the Floating Academy")

	# Spawn Lyra Valestine NPC emissary
	_spawn_lyra_emissary(world, at + Vector3(4.0, 0, 2.0))


static func _spawn_dimensional_portal(parent: Node, at: Vector3, title: String, hint: String) -> Node3D:
	var portal := Node3D.new()
	portal.name = "DimensionalPortal_Aurelion"
	portal.position = at
	portal.add_to_group("interactive")
	portal.add_to_group("portal")
	parent.add_child(portal)

	# Vertical glowing portal disc
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.5, 7.5)
	quad.mesh = qm
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.albedo_color = Color(0.45, 0.75, 1.0, 0.85)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material_override = qmat
	quad.position.y = 3.8
	portal.add_child(quad)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.4
	tm.outer_radius = 3.8
	ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.85, 0.35)
	ring.material_override = rmat
	ring.position.y = 3.8
	ring.rotation.x = PI * 0.5
	portal.add_child(ring)

	var p_light := OmniLight3D.new()
	p_light.light_color = Color(0.45, 0.85, 1.0)
	p_light.light_energy = 5.0
	p_light.omni_range = 14.0
	p_light.position.y = 3.8
	portal.add_child(p_light)

	var plbl := Label3D.new()
	plbl.text = "✦ %s ✦\n%s" % [title, hint]
	plbl.position.y = 8.2
	plbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plbl.font_size = 28
	plbl.pixel_size = 0.003
	plbl.outline_size = 6
	plbl.modulate = Color(0.5, 0.9, 1.0)
	portal.add_child(plbl)

	portal.set_meta("interact_type", "portal_aurelion")
	return portal


static func _spawn_lyra_emissary(parent: Node, at: Vector3) -> Node3D:
	var npc := Node3D.new()
	npc.name = "LyraValestine_NPC"
	npc.position = at
	npc.add_to_group("interactive")
	npc.add_to_group("npc")
	parent.add_child(npc)

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.45
	cyl.height = 1.8
	body.mesh = cyl
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.45, 0.65, 0.95)
	body.material_override = b_mat
	body.position.y = 0.9
	npc.add_child(body)

	var lbl := Label3D.new()
	lbl.text = "✦ F / Talk · Lyra Valestine ✦\n[Archon of Starlight · Aurelion Envoy]"
	lbl.position.y = 2.4
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.pixel_size = 0.003
	lbl.outline_size = 6
	lbl.modulate = Color(0.45, 0.85, 1.0)
	npc.add_child(lbl)

	npc.set_meta("interact_type", "npc_lyra")
	return npc
