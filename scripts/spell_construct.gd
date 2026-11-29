extends Node3D
## Runtime brain for temporary Wander Construct spells.

var behavior := ""
var player_ref: CharacterBody3D
var power := 10.0
var element := 0
var radius := 6.0
var evolved := false
var life := 10.0
var tick := 0.2


func _process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		var host := get_parent()
		if is_instance_valid(host):
			host.queue_free()
		return
	if behavior == "construct_pad" and is_instance_valid(player_ref):
		if player_ref.global_position.distance_to(global_position) < 2.0 and player_ref.velocity.y < 14.0:
			player_ref.velocity.y = 20.0 if evolved else 15.5
			if evolved:
				Game.add_stamina(20.0)
	tick -= delta
	if tick > 0.0:
		return
	tick = 0.9 if evolved else 1.25
	match behavior:
		"construct_heal":
			if is_instance_valid(player_ref) and player_ref.global_position.distance_to(global_position) <= radius:
				Game.heal(Game.max_hp() * (0.06 if evolved else 0.035))
		"construct_light":
			if is_instance_valid(player_ref) and player_ref.global_position.distance_to(global_position) <= radius:
				Game.add_energy(9.0 if evolved else 5.0)
		"construct_monolith":
			if is_instance_valid(player_ref) and player_ref.global_position.distance_to(global_position) <= radius:
				Game.shield_points = maxf(Game.shield_points, 75.0 if evolved else 40.0)
			_pulse_damage(true)
		"construct_turret", "construct_thorns", "construct_aura_slow":
			_pulse_damage(behavior == "construct_aura_slow" or behavior == "construct_thorns")


func _pulse_damage(slow: bool) -> void:
	var hits := 0
	for foe in get_tree().get_nodes_in_group("enemy"):
		var f := foe as Node3D
		if f != null and is_instance_valid(f) and not f.is_queued_for_deletion():
			if f.global_position.distance_to(global_position) <= radius:
				if f.has_method("take_hit"):
					f.call("take_hit", power * (0.55 if evolved else 0.38), element, Vector3.ZERO)
				if slow and is_instance_valid(f) and f.has_method("apply_slow"):
					f.call("apply_slow", 1.8)
				hits += 1
				if behavior == "construct_turret" and hits >= (4 if evolved else 2):
					break
