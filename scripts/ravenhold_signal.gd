extends Node3D
## Three distinct, retryable signal posts. The order and progress live in the
## existing collection save; streamed nodes are only views of that state.
const NAMES := ["Gate", "Road", "Shelter"]
const ACCOUNTS := [
	"Gate post: When the road has been warned, open the gate so people can come in.",
	"Road post: The first bell must reach travellers before the gate is opened.",
	"Shelter post: Ring here last, after the road is warned and the gate is open."
]
var signal_index := 0


func _ready() -> void:
	add_to_group("story_interaction")
	var post := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.14
	mesh.bottom_radius = 0.18
	mesh.height = 1.3
	mesh.radial_segments = 8
	post.mesh = mesh
	post.position.y = 0.65
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.37, 0.25, 0.16)
	post.material_override = wood
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(post)
	var bell := MeshInstance3D.new()
	var bell_mesh := CylinderMesh.new()
	bell_mesh.top_radius = 0.18
	bell_mesh.bottom_radius = 0.3
	bell_mesh.height = 0.35
	bell_mesh.radial_segments = 8
	bell.mesh = bell_mesh
	bell.position.y = 1.45
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.68, 0.49, 0.23)
	bell.material_override = brass
	bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bell)
	var label := Label3D.new()
	label.text = "F / Talk · " + NAMES[signal_index] + " signal"
	label.position.y = 2.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.004
	label.outline_size = 6
	add_child(label)


func interaction_for(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor) or signal_index < 0 or signal_index >= NAMES.size(): return {}
	if int(Game.guard_story.get("raven_signal_stage", 0)) != 1: return {}
	var distance := actor.global_position.distance_to(global_position)
	if distance > 3.5: return {}
	return {"name": "Read and ring " + NAMES[signal_index] + " signal", "distance": distance}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty(): return false
	var account: String = ACCOUNTS[signal_index]
	var result: int = Game.ring_raven_signal(signal_index)
	if result < 0: return false
	if result == 0: Game.toast.emit(account + " The drill resets; try again.")
	elif result == 3: Game.toast.emit(account + " The drill is complete. Return to Tamsin.")
	else: Game.toast.emit(account + " Signal %d of 3 is correct." % result)
	return true
