extends Node3D
## A streamed piece of evidence for one resident quest. Guarded evidence keeps
## its scout transient so death, retreat and unloading all permit a clean retry.
const SCOUT := preload("res://scripts/hollow_sentry.gd")
static var _mesh: BoxMesh
static var _material: StandardMaterial3D
var source_id := ""
var resident_index := 0
var guarded := false
var _active := false
var _remaining := 0
var _label: Label3D


func _ready() -> void:
	add_to_group("story_interaction")
	Game.respawned.connect(_reset_encounter)
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(0.8, 0.55, 0.6)
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.47, 0.33, 0.22)
		_material.roughness = 0.9
	var prop := MeshInstance3D.new()
	prop.mesh = _mesh
	prop.material_override = _material
	prop.position.y = 0.275
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(prop)
	_label = Label3D.new()
	_label.text = "F / Talk · " + str(Game.RESIDENT_SIDE_STORIES.get_story(source_id, resident_index).get("title", "Evidence"))
	_label.position.y = 1.3
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.pixel_size = 0.004
	_label.outline_size = 6
	add_child(_label)


func interaction_for(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor) or not Game.resident_investigation_pending(source_id, resident_index): return {}
	var distance := actor.global_position.distance_to(global_position)
	if distance > 3.5: return {}
	return {"name": "Investigate " + str(Game.RESIDENT_SIDE_STORIES.get_story(source_id, resident_index).get("title", "evidence")), "distance": distance}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty(): return false
	if not guarded:
		_finish()
		return true
	if _active:
		Game.toast.emit("The evidence is guarded. %d attacker(s) remain; retreat allows a retry." % _remaining)
		return true
	_active = true
	var profile: Array = Game.RESIDENT_EXPEDITIONS.guard_profile(source_id, resident_index)
	_remaining = profile.size()
	_label.text = "Defeat %d attacker(s) to examine the evidence" % _remaining
	# Spawn towards the center, away from the shop and on the flat footprint.
	var toward_center: Vector2 = -Game.RESIDENT_EXPEDITIONS.marker_offset(resident_index).normalized() * 5.0
	var sideways := Vector2(-toward_center.y, toward_center.x).normalized()
	for enemy_index in range(profile.size()):
		var scout := SCOUT.new()
		scout.name = "EvidenceGuard%d" % enemy_index
		scout.is_orc = bool(profile[enemy_index])
		var offset: Vector2 = toward_center + sideways * (float(enemy_index) - float(profile.size() - 1) * 0.5) * 3.0
		scout.position = Vector3(offset.x, 0.2, offset.y)
		add_child(scout)
		scout.defeated.connect(_guard_defeated)
	Game.toast.emit("%d attacker(s) guard the evidence. Defeat them to investigate." % _remaining)
	return true


func _guard_defeated() -> void:
	if not _active: return
	_remaining -= 1
	if _remaining > 0:
		_label.text = "Defeat %d attacker(s) to examine the evidence" % _remaining
		return
	_finish()


func _finish() -> void:
	_active = false
	# Completing the objective may synchronously remove this streamed node.
	var account: String = str(Game.RESIDENT_SIDE_STORIES.get_story(source_id, resident_index).get("found", ""))
	var settlement: String = str(Game.SETTLEMENT_DATA.by_id(source_id).get("name", "the settlement"))
	if Game.complete_resident_investigation(source_id, resident_index):
		Game.toast.emit(account + " Find the labelled item near " + settlement + ".")


func _reset_encounter() -> void:
	if not _active: return
	_active = false
	_remaining = 0
	for child in get_children():
		if child is CharacterBody3D:
			child.remove_from_group("enemy")
			child.queue_free()
	_label.text = "F / Talk · " + str(Game.RESIDENT_SIDE_STORIES.get_story(source_id, resident_index).get("title", "Evidence"))
	Game.toast.emit("The guards remain near the evidence. Return to try again.")
