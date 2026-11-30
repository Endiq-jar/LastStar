extends "res://scripts/settler.gd"
## Neri keeps her settlement dialogue identity while travelling. Her defensive
## support and position are independent of the streamed Tidefall settlement.
var _support_cooldown := 10.0
var _scan_clock := 0.0
var _player_ref: Node3D
var _terrain_ref: Node


func _ready() -> void:
	set("site_id", "tidefall")
	set("resident_index", 0)
	set("solid_body", false)
	super._ready()
	Game.collection_changed.connect(_sync_following)
	_sync_following()


func _sync_following() -> void:
	_scan_clock = 0.0
	var following := bool(Game.guard_story.get("neri_following", false)) and int(Game.guard_story.get("harbor_stage", 0)) == 3
	visible = following
	set_process(following)
	if following:
		add_to_group("story_npc")
	else:
		remove_from_group("story_npc")


func _process(delta: float) -> void:
	if Game.is_paused or not visible: return
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if _player_ref == null: return
	if _terrain_ref == null or not is_instance_valid(_terrain_ref):
		_terrain_ref = get_parent().get_node_or_null("Terrain")
	var desired := _player_ref.global_position + Vector3(-1.7, 0, 1.7)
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
	if _support_cooldown > 0.0 or Game.energy >= Game.max_energy() * 0.8:
		return
	_scan_clock -= delta
	if _scan_clock > 0.0:
		return
	_scan_clock = 0.25
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node3D and is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and (enemy as Node3D).global_position.distance_squared_to(_player_ref.global_position) < 256.0:
			_support_cooldown = 20.0
			_scan_clock = 0.0
			var gift := 20.0 if int(Game.guard_story.get("concord_stage", 0)) == 4 else 14.0
			Game.add_energy(gift)
			if Game.companion_bond("neri") >= 4:
				Game.set_combat_buff("haste", 1.15, 6.0)
			if bool(Game.guard_story.get("ilyra_following", false)):
				Game.shield_points = maxf(Game.shield_points, 35.0)
				Game.stats_changed.emit()
				Game.toast.emit("Neri and Ilyra: +%d Light and a shared ward" % int(gift))
			else:
				Game.toast.emit("Neri's Gift: +%d Light" % int(gift))
			break
