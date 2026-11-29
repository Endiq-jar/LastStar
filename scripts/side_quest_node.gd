extends Node3D
## Interactive field node for a regional side quest across all 8 archetypes
## (hunt, escort, collect, puzzle, rescue, delivery, recon, clear), plus a
## persistent Starlight monument displaying the resolved world consequence.

const SENTRY := preload("res://scripts/hollow_sentry.gd")
const FX := preload("res://scripts/fx.gd")

var quest_id := ""
var quest_data: Dictionary = {}
var home_center := Vector3.ZERO
var _label: Label3D
var _beacon: MeshInstance3D
var _pillars: Array[MeshInstance3D] = []
var _escort_body: MeshInstance3D
var _escort_active := false
var _spawned_scouts: Array[Node3D] = []
var _defeated_scouts := 0
var _needed_scouts := 2
var _puzzle_step := 0


func setup(data: Dictionary, town_center: Vector3) -> void:
	quest_data = data
	quest_id = str(data.get("id", ""))
	home_center = town_center


func _ready() -> void:
	add_to_group("story_interaction")
	Game.collection_changed.connect(_sync_visual)
	var arch := str(quest_data.get("archetype", "hunt"))
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.72
	cyl.height = 0.9
	cyl.radial_segments = 12
	base.mesh = cyl
	base.position.y = 0.45
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.28, 0.38)
	base.material_override = mat
	add_child(base)

	_beacon = MeshInstance3D.new()
	var crystal := SphereMesh.new()
	crystal.radius = 0.34
	crystal.height = 0.68
	crystal.radial_segments = 10
	crystal.rings = 6
	_beacon.mesh = crystal
	_beacon.position.y = 1.45
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)

	if arch == "puzzle" or arch == "recon":
		for i in range(3):
			var p := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.4, 1.35, 0.4)
			p.mesh = b
			p.position = Vector3(cos(TAU * float(i) / 3.0) * 2.2, 0.68, sin(TAU * float(i) / 3.0) * 2.2)
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(0.28, 0.32, 0.45)
			p.material_override = pm
			add_child(p)
			_pillars.append(p)

	if arch == "escort" or arch == "rescue":
		_escort_body = MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.30
		cap.height = 1.25
		cap.radial_segments = 8
		_escort_body.mesh = cap
		_escort_body.position = Vector3(1.1, 0.85, 0.0)
		_escort_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var em := StandardMaterial3D.new()
		em.albedo_color = Color(0.75, 0.62, 0.42)
		_escort_body.material_override = em
		add_child(_escort_body)

	_label = Label3D.new()
	_label.position.y = 2.45
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 42
	_label.pixel_size = 0.0045
	_label.outline_size = 6
	add_child(_label)
	_sync_visual()


func _sync_visual() -> void:
	if _label == null or _beacon == null:
		return
	var st := Game.regional_quest_status(quest_id)
	var arch := str(quest_data.get("archetype", "hunt")).capitalize()
	var title := str(quest_data.get("title", "Side Quest"))
	var bm := StandardMaterial3D.new()
	bm.emission_enabled = true
	match st:
		"done":
			bm.albedo_color = Color(0.95, 0.86, 0.52)
			bm.emission = Color(0.95, 0.84, 0.46) * 0.85
			_label.text = "[Restored] %s\n%s" % [title, str(quest_data.get("consequence", ""))]
			if _escort_body != null:
				_escort_body.visible = false
		"ready":
			bm.albedo_color = Color(0.45, 0.96, 0.62)
			bm.emission = Color(0.45, 0.96, 0.62) * 0.95
			_label.text = "[%s] %s — Ready!\nF / Claim: %s" % [arch, title, str(quest_data.get("reward_text", ""))]
		"active":
			bm.albedo_color = Color(0.55, 0.78, 1.0)
			bm.emission = Color(0.52, 0.78, 1.0) * 0.75
			_label.text = "[%s] %s\nF / Interact" % [arch, title]
		_:
			var unlocked := Game.regional_quest_unlocked(quest_id)
			bm.albedo_color = Color(0.65, 0.68, 0.80) if unlocked else Color(0.28, 0.28, 0.34)
			bm.emission = bm.albedo_color * 0.25
			_label.text = "[%s] %s\n%s" % [arch, title, "F / Accept Quest" if unlocked else "Locked (complete prerequisite)"]
	_beacon.material_override = bm
	visible = st in ["active", "ready", "done"] or Game.regional_quest_unlocked(quest_id)


func _process(delta: float) -> void:
	if Game.is_paused or not _escort_active or _escort_body == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var escort_world := _escort_body.global_position
	if escort_world.distance_to(player.global_position) > 18.0:
		return
	var step := home_center - escort_world
	step.y = 0.0
	if step.length() <= 6.0:
		_escort_active = false
		Game.advance_regional_quest(quest_id, 1, 1)
		FX.ring_burst(get_parent(), escort_world, Color(0.5, 0.95, 0.65), 1.6)
		Game.toast.emit("%s reached %s safely!" % [str(quest_data.get("title", "Crew")), str(quest_data.get("site_name", "town"))])
		return
	_escort_body.global_position += step.normalized() * 3.8 * delta


func interaction_for(actor: Node3D) -> Dictionary:
	if not visible or actor == null or not is_instance_valid(actor):
		return {}
	var d := actor.global_position.distance_to(global_position)
	if d > 4.6:
		return {}
	var st := Game.regional_quest_status(quest_id)
	if st == "done":
		return {}
	if st == "ready":
		return {"name": "Claim %s" % str(quest_data.get("title", "Quest")), "distance": d}
	if st == "active":
		return {"name": "Progress %s" % str(quest_data.get("title", "Quest")), "distance": d}
	if Game.regional_quest_unlocked(quest_id):
		return {"name": "Accept %s" % str(quest_data.get("title", "Quest")), "distance": d}
	return {}


func try_interact(actor: Node3D) -> bool:
	if interaction_for(actor).is_empty():
		return false
	var st := Game.regional_quest_status(quest_id)
	if st == "available":
		return Game.accept_regional_quest(quest_id)
	if st == "ready":
		return Game.complete_regional_quest(quest_id)
	if st != "active":
		return false

	var arch := str(quest_data.get("archetype", "hunt"))
	match arch:
		"collect", "delivery":
			Game.advance_regional_quest(quest_id, 1, 1)
			FX.sparkle(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.6, 0.95, 0.72))
		"puzzle", "recon":
			_puzzle_step += 1
			if _puzzle_step - 1 < _pillars.size():
				var pm := StandardMaterial3D.new()
				pm.albedo_color = Color(0.95, 0.85, 0.45)
				pm.emission_enabled = true
				pm.emission = Color(0.95, 0.85, 0.45) * 0.8
				_pillars[_puzzle_step - 1].material_override = pm
			FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.7, 0.9, 1.0), 1.1)
			Game.advance_regional_quest(quest_id, 1, 3)
			if _puzzle_step < 3:
				Game.toast.emit("%s (%d/3)" % [str(quest_data.get("title", "Step")), _puzzle_step])
		"escort":
			if not _escort_active:
				_escort_active = true
				_spawn_ambush(1)
				Game.toast.emit("Escort started — walk with the crew back to town!")
		"hunt", "clear", "rescue":
			if _spawned_scouts.is_empty():
				_defeated_scouts = 0
				_needed_scouts = 2 if arch in ["hunt", "clear"] else 1
				_spawn_ambush(_needed_scouts)
				Game.toast.emit("Defeat the Hollow threat to proceed!")
	return true


func _spawn_ambush(count: int) -> void:
	for s in _spawned_scouts:
		if is_instance_valid(s):
			s.queue_free()
	_spawned_scouts.clear()
	for i in range(count):
		var scout := SENTRY.new()
		scout.is_orc = (i % 2 == 1)
		scout.position = global_position + Vector3(cos(float(i) * 2.2) * 3.8, 0.2, sin(float(i) * 2.2) * 3.8)
		scout.defeated.connect(_on_ambush_defeated)
		get_parent().add_child(scout)
		_spawned_scouts.append(scout)


func _on_ambush_defeated() -> void:
	_defeated_scouts += 1
	if _defeated_scouts >= _needed_scouts:
		_spawned_scouts.clear()
		var arch := str(quest_data.get("archetype", "hunt"))
		if arch != "escort":
			Game.advance_regional_quest(quest_id, 1, 1)
			FX.shockwave(get_parent(), global_position, Color(0.55, 0.95, 0.65))
