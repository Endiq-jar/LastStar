extends Node3D
## Runtime brain for Orbiting Sigils Arcane spell.

var player_ref: CharacterBody3D
var power := 10.0
var element := 2
var color := Color(0.8, 0.7, 1.0)
var life := 10.0
var angle := 0.0
var tick := 0.0
var orb_count := 3


func _ready() -> void:
	for i in range(orb_count):
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.22
		sp.height = 0.44
		mi.mesh = sp
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.2
		mi.material_override = m
		add_child(mi)


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0 or not is_instance_valid(player_ref):
		queue_free()
		return
	global_position = player_ref.global_position + Vector3(0, 1.1, 0)
	angle += delta * 3.4
	var children := get_children()
	var n := maxi(1, children.size())
	for i in range(children.size()):
		var a := angle + float(i) * TAU / float(n)
		(children[i] as Node3D).position = Vector3(cos(a) * 2.4, 0.0, sin(a) * 2.4)
	tick -= delta
	if tick <= 0.0:
		tick = 0.75
		for foe in get_tree().get_nodes_in_group("enemy"):
			var f := foe as Node3D
			if f != null and is_instance_valid(f) and f.global_position.distance_to(global_position) <= 3.6:
				if f.has_method("take_hit"):
					f.call("take_hit", power * 0.5, element, Vector3.ZERO)
