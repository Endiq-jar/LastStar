extends Node3D
## Each damaged lantern has an account. One is guarded; an interrupted fight
## resets locally while completed lanterns persist in the collection save.
const SCOUT := preload("res://scripts/hollow_sentry.gd")
const ACCOUNTS := [
	"The keeper's note: A lantern on the road helped strangers find the village, but the glass shattered in the storm.",
	"The family's note: Our door stayed open while the road was dark. We left a light here so no one would mistake it for an empty house.",
	"The sentry's note: The last lamp drew a Hollow scout. The keeper escaped, but could not return to mend it."
]
var lantern_index := 0
var _active := false
var _label: Label3D


func _ready() -> void:
	add_to_group("story_interaction")
	Game.respawned.connect(_reset_encounter)
	var stem := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.12
	mesh.bottom_radius = 0.18
	mesh.height = 1.2
	mesh.radial_segments = 8
	stem.mesh = mesh
	stem.position.y = 0.6
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.26, 0.32)
	stem.material_override = material
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stem)
	var lamp := MeshInstance3D.new()
	var glass := SphereMesh.new()
	glass.radius = 0.24
	glass.height = 0.48
	glass.radial_segments = 8
	glass.rings = 4
	lamp.mesh = glass
	lamp.position.y = 1.4
	var light := StandardMaterial3D.new()
	light.albedo_color = Color(0.82, 0.66, 0.38)
	light.emission_enabled = true
	light.emission = Color(0.25, 0.17, 0.05)
	lamp.material_override = light
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lamp)
	_label = Label3D.new()
	_label.text = "F / Talk · Inspect damaged lantern %d" % (lantern_index + 1)
	_label.position.y = 2.0
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 36
	_label.pixel_size = 0.004
	_label.outline_size = 6
	add_child(_label)


func interaction_for(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor) or lantern_index < 0 or lantern_index > 2: return {}
	if int(Game.guard_story.get("dusk_lantern_stage", 0)) != 1 or (int(Game.guard_story.get("dusk_lantern_mask", 0)) & (1 << lantern_index)) != 0: return {}
	var distance := actor.global_position.distance_to(global_position)
	if distance > 3.5: return {}
	return {"name": "Inspect damaged lantern %d" % (lantern_index + 1), "distance": distance}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty(): return false
	if lantern_index != 2:
		var account: String = ACCOUNTS[lantern_index]
		if Game.repair_dusk_lantern(lantern_index): Game.toast.emit(account)
		return true
	if _active:
		Game.toast.emit("The scout is still near the lantern. Defeat it to repair the light.")
		return true
	_active = true
	_label.text = "Defeat the scout to mend the lantern"
	var scout := SCOUT.new()
	scout.name = "LanternScout"
	scout.position = Vector3(5, 0.2, 0)
	add_child(scout)
	scout.defeated.connect(_scout_defeated)
	Game.toast.emit(ACCOUNTS[2] + " Defeat the scout before repairing the lantern.")
	return true


func _scout_defeated() -> void:
	if not _active: return
	_active = false
	if Game.repair_dusk_lantern(lantern_index):
		Game.toast.emit("The sentry's lantern is repaired. " + ("Tell Nox what the three lights revealed." if int(Game.guard_story.get("dusk_lantern_stage", 0)) == 2 else "Find the remaining damaged lanterns."))


func _reset_encounter() -> void:
	if not _active: return
	_active = false
	for child in get_children():
		if child is CharacterBody3D:
			child.remove_from_group("enemy")
			child.queue_free()
	_label.text = "F / Talk · Inspect damaged lantern %d" % (lantern_index + 1)
	Game.toast.emit("The scout remains near the lantern. Return to try again.")
