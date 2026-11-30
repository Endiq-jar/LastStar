extends Node3D
## Persistent environmental consequences of completed story choices. This node
## is streamed with its settlement and is derived entirely from old save flags.
const DEFINITIONS := {
	"ashvale": {
		"stage_key": "ilyra_arc_stage", "stage": 4, "choice_key": "ilyra_arc_choice", "offset": preload("res://scripts/settlement_data.gd").ASHVALE_MEMORIAL_OFFSET,
		"names": {"label": "Patrol memorial", "message": "The patrol's names are inscribed here. Blank lines invite their families to add or correct the record.", "shape": "stone"},
		"letters": {"label": "Family letter box", "message": "Mira keeps a box for families' replies. Each letter remains private unless its family chooses to share it.", "shape": "box"},
	},
	"tidefall": {
		"stage_key": "harbor_stage", "stage": 3, "choice_key": "harbor_choice", "offset": Vector2(-42, 30),
		"shared": {"label": "Crew warning bell", "message": "A practice bell hangs where crews learn the boat-to-boat warning. Any vessel can raise the alarm.", "shape": "bell"},
		"station": {"label": "Harbour warning log", "message": "The station's open log records each warning and both watches' checks. Crews can read and challenge it.", "shape": "board"},
	},
	"frostmere": {
		"stage_key": "watch_stage", "stage": 3, "choice_key": "watch_choice", "offset": Vector2(-42, -30),
		"patrol": {"label": "Paired patrol roster", "message": "The pass roster assigns two guides to every patrol and records their return together.", "shape": "board"},
		"evacuation": {"label": "Evacuation meeting point", "message": "A marked meeting point lists a guide for every family and a place to gather before leaving the pass.", "shape": "banner"},
	},
	"duskhaven": {
		"stage_key": "dusk_lantern_stage", "stage": 3, "choice_key": "dusk_lantern_choice", "offset": Vector2(-48, -25),
		"road": {"label": "Road-light keeper's log", "message": "Nox's keepers record when the road light is tended and leave spare glass for the next shift.", "shape": "board"},
		"door": {"label": "Open-door guide roster", "message": "The open door has a light, and a guide roster records who will meet travellers from the road.", "shape": "board"},
	},
	"ravenhold": {
		"stage_key": "raven_signal_stage", "stage": 3, "choice_key": "raven_signal_choice", "offset": Vector2(-48, -25),
		"rotating": {"label": "Rotating warning roster", "message": "Every sentry takes a turn leading the warning and listening for a reply. The roster leaves room to trade shifts.", "shape": "board"},
		"open": {"label": "Open drill notice", "message": "Families and travellers are invited to practise the road, gate and shelter signals with the sentries.", "shape": "board"},
	},
	"suncrest": {
		"stage_key": "caravan_stage", "stage": 4, "choice_key": "caravan_choice", "offset": Vector2(40, -40),
		"shelters": {"label": "Shelter supply chest", "message": "The caravan council keeps supplies here for free roadside shelters. The list is open to every traveller.", "shape": "box"},
		"guides": {"label": "Caravan guide roster", "message": "The roster pairs guides and reserves space for travellers who cannot pay a fare.", "shape": "board"},
	},
}
var site_id := ""
var choice := ""
var _message := ""
var _label_text := ""


static func current(site: String) -> Dictionary:
	var entry: Dictionary = DEFINITIONS.get(site, {})
	if entry.is_empty() or int(Game.guard_story.get(entry["stage_key"], 0)) != int(entry["stage"]): return {}
	var selected := str(Game.guard_story.get(entry["choice_key"], ""))
	if selected.is_empty() or not entry.has(selected) or not entry[selected] is Dictionary: return {}
	return {"choice": selected, "details": entry[selected], "offset": entry["offset"]}


func _ready() -> void:
	var data := current(site_id)
	if data.is_empty() or str(data["choice"]) != choice: return
	add_to_group("story_interaction")
	var details: Dictionary = data["details"]
	_message = str(details["message"])
	_label_text = str(details["label"])
	var shape := str(details["shape"])
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.9, 1.1 if shape == "stone" else 0.75, 0.5)
	base.mesh = base_mesh
	base.position.y = base_mesh.size.y * 0.5
	var base_material := StandardMaterial3D.new()
	base_material.albedo_color = Color(0.36, 0.39, 0.43) if shape == "stone" else Color(0.43, 0.28, 0.17)
	base_material.roughness = 0.9
	base.material_override = base_material
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = base_mesh.size
	col.shape = cbox
	col.position.y = base_mesh.size.y * 0.5
	body.add_child(col)
	add_child(body)
	if shape in ["bell", "board", "banner"]:
		var top := MeshInstance3D.new()
		if shape == "bell":
			var bell := CylinderMesh.new()
			bell.top_radius = 0.18
			bell.bottom_radius = 0.35
			bell.height = 0.55
			bell.radial_segments = 8
			top.mesh = bell
		else:
			var board := BoxMesh.new()
			board.size = Vector3(1.0, 0.7, 0.10) if shape == "board" else Vector3(0.7, 0.8, 0.08)
			top.mesh = board
		top.position.y = 1.35
		var top_material := StandardMaterial3D.new()
		top_material.albedo_color = Color(0.65, 0.48, 0.21) if shape == "bell" else (Color(0.69, 0.58, 0.38) if shape == "board" else Color(0.55, 0.24, 0.22))
		top.material_override = top_material
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(top)
	var label := Label3D.new()
	label.text = "F / Talk · " + _label_text
	label.position.y = 2.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.004
	label.outline_size = 6
	add_child(label)


func interaction_for(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor) or str(current(site_id).get("choice", "")) != choice: return {}
	var distance := actor.global_position.distance_to(global_position)
	if distance > 3.5: return {}
	return {"name": "Inspect " + _label_text, "distance": distance}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty(): return false
	Game.toast.emit(_message)
	return true
