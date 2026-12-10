extends Node3D
## Travelling field companion for Ember, Volt, Prism, Nox, Delve, and Aster.
## Shares the efficient LOD mesh builder from settler.gd, spawns only when active,
## follows in a left/right formation slot, and fires awakened Gifts + Pair Synergies.

const RESIDENT := preload("res://scripts/settler.gd")
const CATALOG := preload("res://scripts/companion_catalog.gd")
const FX := preload("res://scripts/fx.gd")
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")

@export var companion_id: String = "ember"

var _support_cooldown := 8.0
var _scan_clock := 0.0
var _label: Label3D
var _slot := 0
var _player_ref: Node3D
var _terrain_ref: Node


func _ready() -> void:
	add_to_group("story_npc")
	Game.collection_changed.connect(_sync_following)
	var meta: Dictionary = CATALOG.info(companion_id)
	var coat := BATCHER.shared_standard_material("comp_coat_" + companion_id, meta.get("coat", Color(0.3, 0.3, 0.45)), 0.82)
	var skin := BATCHER.shared_standard_material("comp_skin_" + companion_id, meta.get("skin", Color(0.76, 0.6, 0.5)), 0.72)
	var accent_col: Color = meta.get("accent", Color(0.95, 0.8, 0.4))
	var accent := BATCHER.shared_unshaded_material("comp_accent_" + companion_id, accent_col, 0.55)

	for level in range(4):
		var visual := MeshInstance3D.new()
		visual.name = "CompanionLOD%d" % level
		visual.mesh = RESIDENT.shared_lod(level)
		visual.set_surface_override_material(0, coat)
		visual.set_surface_override_material(1, skin)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_begin = RESIDENT.LOD_START[level]
		visual.visibility_range_end = RESIDENT.LOD_END[level]
		add_child(visual)

	var crest := BATCHER.shared_sphere("comp_crest", 0.08, 0.16, 8, 4)
	var badge := MeshInstance3D.new()
	badge.mesh = crest
	badge.material_override = accent
	badge.position = Vector3(0, 1.32, -0.22)
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	badge.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	badge.visibility_range_end = 28.0
	add_child(badge)

	_label = Label3D.new()
	_label.position.y = 2.25
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 46
	_label.pixel_size = 0.005
	_label.outline_size = 8
	_label.visibility_range_end = 22.0
	_label.visibility_range_end_margin = 3.0
	add_child(_label)
	_sync_following()


func _sync_following() -> void:
	_scan_clock = 0.0
	var active := Game.active_companions()
	var idx := active.find(companion_id)
	var following := idx >= 0
	visible = following
	set_process(following)
	_slot = maxi(0, idx)
	if following:
		add_to_group("story_npc")
	else:
		remove_from_group("story_npc")
	if _label != null:
		var meta: Dictionary = CATALOG.info(companion_id)
		var bond := Game.companion_bond(companion_id)
		_label.text = "✦  %s · Resonance %d  ✦\n%s" % [str(meta.get("name", companion_id)), bond, str(meta.get("title", "Companion"))]
		_label.modulate = Color(0.4, 0.9, 1.0)


func _process(delta: float) -> void:
	if Game.is_paused or not visible:
		return
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if _player_ref == null:
		return
	if _terrain_ref == null or not is_instance_valid(_terrain_ref):
		_terrain_ref = get_parent().get_node_or_null("Terrain")
	var offset := Vector3(-1.85, 0.0, 1.45) if _slot % 2 == 0 else Vector3(1.85, 0.0, -1.45)
	var desired := _player_ref.global_position + offset
	if _terrain_ref != null and _player_ref.global_position.y < 400.0 and not Game.in_final_dungeon:
		desired.y = float(_terrain_ref.call("surface_height_at", desired.x, desired.z)) if _terrain_ref.has_method("surface_height_at") else float(_terrain_ref.call("get_height_at", desired.x, desired.z))
	else:
		desired.y = _player_ref.global_position.y
	var dsq := global_position.distance_squared_to(desired)
	if dsq > 400.0:
		global_position = desired
	elif dsq > 4.0:
		global_position = global_position.move_toward(desired, 4.8 * delta)

	_support_cooldown = maxf(0.0, _support_cooldown - delta)
	if _support_cooldown > 0.0:
		return
	_scan_clock -= delta
	if _scan_clock > 0.0:
		return
	_scan_clock = 0.25

	var nearest := _nearest_foe(_player_ref.global_position, 14.0)
	if nearest == null:
		return
	_scan_clock = 0.0
	var bond := Game.companion_bond(companion_id)
	var awakened := bond >= 4
	var active := Game.active_companions()
	_support_cooldown = 12.0 if awakened else 15.0
	var base_atk := Game.attack_power() * Game.hollow_resonance
	var syns := CATALOG.synergy_for(active)
	var syn_mult := 1.25 if not syns.is_empty() else 1.0

	match companion_id:
		"ember":
			var dmg := base_atk * (1.85 if awakened else 1.35) * syn_mult
			if nearest.has_method("take_hit"):
				nearest.call("take_hit", dmg, 0, (nearest.global_position - global_position).normalized())
			FX.element_burst(get_parent(), nearest.global_position + Vector3(0, 0.9, 0), Color(1.0, 0.45, 0.18), 0)
			Game.toast.emit("Ember's Emberflare ignites the threat!")
		"volt":
			var dmg := base_atk * (1.55 if awakened else 1.15) * syn_mult
			if nearest.has_method("take_stagger"):
				nearest.call("take_stagger", 50.0 if awakened else 30.0)
			if nearest.has_method("take_hit"):
				nearest.call("take_hit", dmg, 3, (nearest.global_position - global_position).normalized())
			FX.slash(get_parent(), nearest.global_position + Vector3(0, 0.9, 0), Vector3.FORWARD, Color(0.4, 0.92, 1.0), 1)
			Game.toast.emit("Volt's Tempest Arc breaks enemy guard!")
		"prism":
			var sh := 75.0 if awakened else 40.0
			if active.has("nox"):
				sh += 30.0
			Game.grant_shield(sh, 10.0)
			Game.add_energy(6.0)
			FX.ring_burst(get_parent(), _player_ref.global_position + Vector3(0, 1.0, 0), Color(0.72, 0.92, 1.0), 1.35)
			Game.toast.emit("Prism's Refracted Aegis: +%d Shield" % int(sh))
		"nox":
			var poise_dmg := 65.0 if awakened else 40.0
			if active.has("veya"):
				poise_dmg += 20.0
			if nearest.has_method("take_stagger"):
				nearest.call("take_stagger", poise_dmg)
			if awakened and nearest.has_method("interrupt_attack"):
				nearest.call("interrupt_attack", 1.5)
			if nearest.has_method("take_hit"):
				nearest.call("take_hit", base_atk * 1.25 * syn_mult, 5, (nearest.global_position - global_position).normalized())
			FX.hit_flash(get_parent(), nearest.global_position + Vector3(0, 0.9, 0), Color(0.66, 0.52, 0.95))
			Game.toast.emit("Nox's Nightbreak Mark exposes weak points!")
		"delve":
			var heal_amt := 115.0 if awakened else 75.0
			Game.heal(heal_amt)
			if active.has("ilyra"):
				Game.grant_shield(25.0, 8.0)
			if nearest.has_method("take_stagger"):
				nearest.call("take_stagger", 45.0 if awakened else 25.0)
			FX.shockwave(get_parent(), _player_ref.global_position, Color(0.84, 0.72, 0.44))
			Game.toast.emit("Delve's Keystone Ward: +%d HP" % int(heal_amt))
		"aster":
			var mult := (1.85 if active.has("prism") else 1.4) * (1.25 if awakened else 1.0)
			if nearest.has_method("take_hit"):
				nearest.call("take_hit", base_atk * mult, 2, (nearest.global_position - global_position).normalized())
			Game.add_energy(10.0 if awakened else 8.0)
			FX.element_burst(get_parent(), nearest.global_position + Vector3(0, 1.1, 0), Color(1.0, 0.88, 0.52), 2)
			Game.toast.emit("Aster's Meteor Cadence strikes from above!")


func _nearest_foe(center: Vector3, max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_sq := max_dist * max_dist
	for foe in get_tree().get_nodes_in_group("enemy"):
		if foe is Node3D and is_instance_valid(foe) and not foe.is_queued_for_deletion():
			var dsq := (foe as Node3D).global_position.distance_squared_to(center)
			if dsq < best_sq:
				best_sq = dsq
				best = foe as Node3D
	return best
