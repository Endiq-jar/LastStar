extends Node3D
## Ilyra remains the same talkable character when recruited. Her Gift provides
## a small defensive healing pulse during combat; the story choice strengthens it.
var _home := Vector3.ZERO
var _support_cooldown := 8.0
var _scan_clock := 0.0
var _label: Label3D
var _player_ref: Node3D
var _terrain_ref: Node
const RESIDENT := preload("res://scripts/settler.gd")
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")


func _ready() -> void:
	add_to_group("story_npc")
	_home = global_position
	Game.collection_changed.connect(_sync_following)
	var coat := BATCHER.shared_standard_material("guard_coat", Color(0.19, 0.29, 0.45), 0.82)
	var skin := BATCHER.shared_standard_material("resident_skin", Color(0.76, 0.59, 0.49), 0.72)
	var gold := BATCHER.shared_standard_material("guard_gold", Color(0.80, 0.62, 0.28), 0.35, 0.5)
	for level in range(4):
		var visual := MeshInstance3D.new()
		visual.name = "GuardLOD%d" % level
		visual.mesh = RESIDENT.shared_lod(level)
		visual.set_surface_override_material(0, coat)
		visual.set_surface_override_material(1, skin)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_begin = RESIDENT.LOD_START[level]
		visual.visibility_range_end = RESIDENT.LOD_END[level]
		add_child(visual)
	var badge := BATCHER.shared_sphere("guard_badge", 0.065, 0.13, 8, 4)
	var badge_visual := _piece(badge, gold, Vector3(0, 1.27, -0.24))
	badge_visual.visibility_range_end = 25.0

	var label := Label3D.new()
	_label = label
	label.text = "✦  Star Guard Ilyra  ✦\n[F] Talk"
	label.position.y = 2.25
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.005
	label.outline_size = 8
	label.modulate = Color(1.0, 0.92, 0.65)
	label.visibility_range_end = 22.0
	label.visibility_range_end_margin = 3.0
	add_child(label)
	_sync_following()


func _sync_following() -> void:
	_scan_clock = 0.0
	if _label == null: return
	var following := bool(Game.guard_story.get("ilyra_following", false))
	_label.text = "✦  Ilyra · Travelling Companion  ✦\n[F] Talk" if following else "✦  Star Guard Ilyra  ✦\n[F] Talk"
	set_process(following)
	if not following:
		global_position = _home


func _process(delta: float) -> void:
	if Game.is_paused or not bool(Game.guard_story.get("ilyra_following", false)):
		return
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if _player_ref == null: return
	if _terrain_ref == null or not is_instance_valid(_terrain_ref):
		_terrain_ref = get_parent().get_node_or_null("Terrain")
	var desired := _player_ref.global_position + Vector3(1.7, 0, 1.7)
	if _terrain_ref != null and _player_ref.global_position.y < 400.0 and not Game.in_final_dungeon:
		desired.y = float(_terrain_ref.call("surface_height_at", desired.x, desired.z)) if _terrain_ref.has_method("surface_height_at") else float(_terrain_ref.call("get_height_at", desired.x, desired.z))
	else:
		desired.y = _player_ref.global_position.y
	var dsq := global_position.distance_squared_to(desired)
	if dsq > 400.0:
		global_position = desired
	elif dsq > 4.0:
		global_position = global_position.move_toward(desired, 4.5 * delta)
	_support_cooldown = maxf(0.0, _support_cooldown - delta)
	if _support_cooldown > 0.0 or Game.current_hp() >= Game.max_hp() * 0.8:
		return
	_scan_clock -= delta
	if _scan_clock > 0.0:
		return
	_scan_clock = 0.25
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node3D and is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and (enemy as Node3D).global_position.distance_squared_to(_player_ref.global_position) < 256.0:
			_support_cooldown = 18.0
			_scan_clock = 0.0
			var bond := Game.companion_bond("ilyra")
			var amount := 145.0 if int(Game.guard_story.get("concord_stage", 0)) == 4 else (125.0 if bond >= 3 else (105.0 if bond >= 2 else 75.0))
			Game.heal(amount)
			if bond >= 4:
				Game.grant_shield(45.0, 8.0)
			Game.toast.emit("Ilyra's Gift: +%d health" % int(amount))
			break


func _piece(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(part)
	return part
