extends Node3D
## Visible community projects following the fourteen carpenter side quests.
## Nodes are derived from saved quest choices and streamed with the village.
const DATA := preload("res://scripts/settlement_data.gd")
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")
const SHAPES := {
	"ashvale": ["bench", "bench"], "capital": ["rack", "stakes"],
	"lunareth": ["stand", "stakes"], "tidefall": ["bench", "stakes"],
	"glassheaven": ["display", "display"], "frostmere": ["bench", "stakes"],
	"suncrest": ["bench", "bench"], "orchard": ["bench", "stakes"],
	"ravenhold": ["bench", "stakes"], "duskhaven": ["bench", "stakes"],
	"deep": ["bench", "stakes"], "starfall": ["bench", "bench"],
	"evergloom": ["bench", "stakes"], "aetheris": ["table", "table"],
}
static var _meshes: Dictionary = {}
static var _material: StandardMaterial3D
var site_id := ""
var choice := ""
var shape := ""


static func current(site: String) -> Dictionary:
	if not SHAPES.has(site) or Game.settlement_quest_status(site, "side", 11) != "done": return {}
	var selected: String = Game.resident_story_choice(site, 11)
	if selected not in ["a", "b"]: return {}
	var at: Vector2 = DATA.quest_offset(11, "side")
	# The second Ashvale choice explicitly moves the bench near the hearth.
	if site == "ashvale" and selected == "b": at = Vector2(8, 0)
	return {"choice": selected, "shape": SHAPES[site][0 if selected == "a" else 1], "offset": at}


static func _mesh_for(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var buf := BATCHER.ImmediateBuffer.new()
	buf.begin(true, true, false, 144, 216)
	match kind:
		"bench":
			buf.add_box(Vector3(0, 0.5, 0), Vector3(1.8, 0.12, 0.58))
			buf.add_box(Vector3(0, 0.83, 0.25), Vector3(1.8, 0.55, 0.10))
			for x in [-0.68, 0.68]:
				buf.add_box(Vector3(x, 0.24, 0), Vector3(0.14, 0.48, 0.46))
		"stakes":
			for x in [-0.8, 0.8]:
				buf.add_box(Vector3(x, 0.325, 0), Vector3(0.08, 0.65, 0.08))
			buf.add_box(Vector3(0, 0.56, 0), Vector3(1.68, 0.05, 0.05))
		"rack":
			for x in [-0.7, 0.7]:
				buf.add_box(Vector3(x, 0.6, 0), Vector3(0.12, 1.2, 0.12))
			for y in [0.3, 0.65, 1.0]:
				buf.add_box(Vector3(0, y, 0), Vector3(1.5, 0.08, 0.12))
		"stand":
			buf.add_box(Vector3(0, 0.45, 0), Vector3(0.14, 0.9, 0.14))
			buf.add_box(Vector3(0, 0.95, 0), Vector3(0.9, 0.08, 0.6))
			buf.add_box(Vector3(0, 0.04, 0), Vector3(0.6, 0.08, 0.5))
		"display":
			buf.add_box(Vector3(0, 0.4, 0), Vector3(0.65, 0.8, 0.65))
			buf.add_box(Vector3(0, 1.0, 0), Vector3(0.3, 0.4, 0.3))
		"table":
			buf.add_box(Vector3(0, 0.8, 0), Vector3(1.7, 0.1, 0.8))
			for x in [-0.65, 0.65]:
				for z in [-0.27, 0.27]:
					buf.add_box(Vector3(x, 0.375, z), Vector3(0.1, 0.75, 0.1))
	var mesh := buf.commit()
	_meshes[kind] = mesh
	return mesh


func _ready() -> void:
	var state := current(site_id)
	if state.is_empty() or str(state["choice"]) != choice:
		return
	shape = str(state["shape"])
	add_to_group("story_interaction")
	add_to_group("block_entity")
	if _material == null:
		_material = BATCHER.shared_standard_material("resident_project_wood", Color(0.48, 0.31, 0.19), 0.9)
	var visual := MeshInstance3D.new()
	visual.mesh = _mesh_for(shape)
	visual.material_override = _material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	visual.visibility_range_end = 70.0
	add_child(visual)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.65, 1.0, 0.72)
	col.shape = box
	col.position.y = 0.5
	body.add_child(col)
	add_child(body)
	var label := Label3D.new()
	label.text = "F / Talk · " + str(Game.RESIDENT_SIDE_STORIES.get_story(site_id, 11)["title"])
	label.position.y = 1.6
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.004
	label.outline_size = 6
	label.visibility_range_end = 22.0
	label.visibility_range_end_margin = 3.0
	add_child(label)


func interaction_for(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor) or str(current(site_id).get("choice", "")) != choice:
		return {}
	var dsq := actor.global_position.distance_squared_to(global_position)
	if dsq > 12.25:
		return {}
	return {"name": ("Rest · " if shape == "bench" else "Inspect · ") + str(Game.RESIDENT_SIDE_STORIES.get_story(site_id, 11)["title"]), "distance": sqrt(dsq)}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty():
		return false
	var account: String = str(Game.RESIDENT_SIDE_STORIES.get_story(site_id, 11)["after_" + choice])
	if shape == "bench":
		Game.heal(Game.max_hp() * 0.25)
		Game.toast.emit(account + " You rest and recover health.")
	else:
		Game.toast.emit(account)
	return true
