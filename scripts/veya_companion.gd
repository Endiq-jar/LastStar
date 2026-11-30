extends "res://scripts/settler.gd"
## Veya travels with her existing Lunareth identity after her personal quest.
## Her Gift slows one nearby scout; with Neri present it also interrupts it.
var _support_cooldown := 12.0
var _scan_clock := 0.0
var _player_ref: CharacterBody3D
var _terrain_ref: Node


func _ready() -> void:
	set("site_id", "lunareth")
	set("resident_index", 0)
	set("solid_body", false)
	super._ready()
	Game.collection_changed.connect(_sync_following)
	_sync_following()


func _sync_following() -> void:
	_scan_clock = 0.0
	var following := bool(Game.guard_story.get("veya_following", false)) and int(Game.guard_story.get("wander_story_stage", 0)) == 4
	visible = following
	set_process(following)
	if following: add_to_group("story_npc")
	else: remove_from_group("story_npc")


func _process(delta: float) -> void:
	if Game.is_paused or not visible: return
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if _player_ref == null: return
	if _terrain_ref == null or not is_instance_valid(_terrain_ref):
		_terrain_ref = get_parent().get_node_or_null("Terrain")
	var desired := _player_ref.global_position + Vector3(-1.7, 0, -1.7)
	if _terrain_ref != null and _player_ref.global_position.y < 400.0 and not Game.in_final_dungeon:
		desired.y = float(_terrain_ref.call("surface_height_at", desired.x, desired.z)) if _terrain_ref.has_method("surface_height_at") else float(_terrain_ref.call("get_height_at", desired.x, desired.z))
	else:
		desired.y = _player_ref.global_position.y
	var dsq := global_position.distance_squared_to(desired)
	if dsq > 400.0: global_position = desired
	elif dsq > 4.0: global_position = global_position.move_toward(desired, 4.5 * delta)
	_support_cooldown = maxf(0.0, _support_cooldown - delta)
	if _support_cooldown > 0.0: return
	_scan_clock -= delta
	if _scan_clock > 0.0: return
	_scan_clock = 0.25
	for foe in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(foe) or foe.is_queued_for_deletion() or not foe is Node3D or not foe.has_method("apply_slow"): continue
		if (foe as Node3D).global_position.distance_squared_to(_player_ref.global_position) >= 144.0: continue
		var ray := PhysicsRayQueryParameters3D.create(_player_ref.global_position + Vector3(0, 1, 0), foe.global_position + Vector3(0, 0.8, 0), 1)
		ray.exclude = [_player_ref.get_rid()]
		if not _player_ref.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		_support_cooldown = 22.0
		_scan_clock = 0.0
		var bond := Game.companion_bond("veya")
		foe.call("apply_slow", 6.0 if int(Game.guard_story.get("concord_stage", 0)) == 4 else (5.0 if bond >= 4 else 4.0))
		if bond >= 4 and foe.has_method("take_stagger"):
			foe.call("take_stagger", 35.0)
		if bool(Game.guard_story.get("neri_following", false)) and int(Game.guard_story.get("harbor_stage", 0)) == 3 and foe.has_method("interrupt_attack"):
			foe.call("interrupt_attack", 1.2)
			Game.toast.emit("Veya and Neri: a warning breaks the scout's attack")
		else:
			Game.toast.emit("Veya's Gift: a nearby scout is slowed")
		break
