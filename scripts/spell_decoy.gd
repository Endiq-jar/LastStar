extends Node3D
## Runtime brain for Wander Decoy hologram spells.

var behavior := ""
var power := 10.0
var element := 0
var life := 8.5
var tick := 0.8
var evolved := false


func _process(delta: float) -> void:
	life -= delta
	tick -= delta
	if tick <= 0.0:
		tick = 1.1
		if behavior in ["decoy_shock", "decoy_slash", "decoy_astral"]:
			for foe in get_tree().get_nodes_in_group("enemy"):
				if foe is Node3D and is_instance_valid(foe) and foe.global_position.distance_to(global_position) <= 4.5:
					if foe.has_method("take_hit"):
						foe.call("take_hit", power * 0.42, element, Vector3.ZERO)
		elif behavior in ["decoy_slow", "decoy_weaken"]:
			for foe in get_tree().get_nodes_in_group("enemy"):
				if foe is Node3D and is_instance_valid(foe) and foe.global_position.distance_to(global_position) <= 5.5 and foe.has_method("apply_slow"):
					foe.call("apply_slow", 2.0)
	if life <= 0.0:
		_detonate()
		var host := get_parent()
		if is_instance_valid(host):
			host.queue_free()


func _detonate() -> void:
	var mult := 1.1 if evolved else 0.75
	if behavior in ["decoy_explode", "decoy_slow", "decoy_astral", "decoy_shock"]:
		for foe in get_tree().get_nodes_in_group("enemy"):
			if foe is Node3D and is_instance_valid(foe) and foe.global_position.distance_to(global_position) <= 5.5:
				if foe.has_method("take_hit"):
					foe.call("take_hit", power * mult, element, Vector3.ZERO)
				if behavior == "decoy_slow" and is_instance_valid(foe) and foe.has_method("apply_slow"):
					foe.call("apply_slow", 3.5)
	if behavior == "decoy_astral" or evolved:
		Game.add_energy(12.0)
