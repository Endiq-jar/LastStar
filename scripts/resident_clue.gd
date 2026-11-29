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
		Game.toast.emit("The evidence is guarded. Defeat the scout, or return to retry after retreat.")
		return true
	_active = true
	_label.text = "Defeat the scout to examine the evidence"
	var scout := SCOUT.new()
	scout.name = "EvidenceScout"
	# Spawn towards the village center, away from the market stall at its
	# outer corner; this also keeps the scout on the flat, walkable footprint.
	var toward_center: Vector2 = -Game.RESIDENT_EXPEDITIONS.marker_offset(resident_index).normalized() * 5.0
	scout.position = Vector3(toward_center.x, 0.2, toward_center.y)
	add_child(scout)
	scout.defeated.connect(_finish)
	Game.toast.emit("A Hollow scout guards the evidence. Defeat it to investigate.")
	return true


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
	for child in get_children():
		if child is CharacterBody3D:
			child.remove_from_group("enemy")
			child.queue_free()
	_label.text = "F / Talk · " + str(Game.RESIDENT_SIDE_STORIES.get_story(source_id, resident_index).get("title", "Evidence"))
	Game.toast.emit("The scout remains near the evidence. Return to try again.")
