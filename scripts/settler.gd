extends Node3D
## Every resident keeps the same quest identity regardless of visual LOD.
## Shared meshes reduce draw calls; each resident draws just one two-surface LOD.
const DATA := preload("res://scripts/settlement_data.gd")
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")
const LOD_START := [0.0, 10.0, 25.0, 50.0]
const LOD_END := [10.0, 25.0, 50.0, 100.0]
var site_id := ""
var resident_index := 0
var solid_body := true
static var _lod_meshes: Array[ArrayMesh] = []
static var _skin: StandardMaterial3D
static var _clothes: Dictionary = {}
static var _npc_capsule: CapsuleShape3D


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _round_body(segments: int, rings: int) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.26
	mesh.height = 0.95
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


static func _round_head(segments: int, rings: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.19
	mesh.height = 0.38
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


static func _shawl(top_r: float, bottom_r: float, h: float, segments: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = h
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func shared_lod(level: int) -> ArrayMesh:
	if _lod_meshes.is_empty():
		for l in range(4):
			_lod_meshes.append(_make_lod(l))
	return _lod_meshes[clampi(level, 0, _lod_meshes.size() - 1)]


static func _make_lod(level: int) -> ArrayMesh:
	var cloth := BATCHER.ImmediateBuffer.new()
	cloth.begin(true, true, false, 96, 256)
	var skin := BATCHER.ImmediateBuffer.new()
	skin.begin(true, true, false, 64, 192)
	if level == 3:
		cloth.add_box(Vector3(0, 0.73, 0), Vector3(0.48, 1.45, 0.32))
		skin.add_box(Vector3(0, 1.75, 0), Vector3(0.36, 0.38, 0.36))
	else:
		var segments: int = [12, 8, 6][level]
		var rings: int = [6, 4, 3][level]
		cloth.append_mesh(_round_body(segments, rings), Transform3D(Basis.IDENTITY, Vector3(0, 1.04, 0)))
		cloth.append_mesh(_shawl(0.18, 0.33, 0.24, segments), Transform3D(Basis.IDENTITY, Vector3(0, 1.38, 0)))
		cloth.append_mesh(_shawl(0.22, 0.34, 0.36, segments), Transform3D(Basis.IDENTITY, Vector3(0, 0.72, 0)))
		skin.append_mesh(_round_head(segments, rings), Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 0)))
		for side in [-1.0, 1.0]:
			cloth.add_box(Vector3(side * 0.13, 0.27, 0), Vector3(0.18, 0.55, 0.21))
			if level < 2:
				cloth.add_box(Vector3(side * 0.35, 1.05, 0), Vector3(0.18, 0.55, 0.21))
	var result := cloth.commit()
	return skin.commit(result)


func _ready() -> void:
	add_to_group("story_npc")
	add_to_group("block_entity")
	var site := DATA.by_id(site_id)
	var person := DATA.resident(site_id, resident_index)
	if _skin == null:
		_skin = BATCHER.shared_standard_material("resident_skin", Color(0.76, 0.59, 0.49), 0.72)
	var color_index: int = abs((site_id + str(resident_index)).hash()) % 12
	if not _clothes.has(color_index):
		_clothes[color_index] = BATCHER.shared_standard_material(
			"resident_cloth_%d" % color_index,
			Color.from_hsv(float(color_index) / 12.0, 0.38, 0.62),
			0.82
		)
	for level in range(4):
		var visual := MeshInstance3D.new()
		visual.name = "ResidentLOD%d" % level
		visual.mesh = shared_lod(level)
		visual.set_surface_override_material(0, _clothes[color_index])
		visual.set_surface_override_material(1, _skin)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		visual.visibility_range_begin = LOD_START[level]
		visual.visibility_range_end = LOD_END[level]
		add_child(visual)
	var label := Label3D.new()
	label.text = "✦  %s · %s  ✦\n[F] Talk" % [person.get("name", "Resident"), person.get("role", "")]
	label.position.y = 2.3
	label.visibility_range_end = 22.0
	label.visibility_range_end_margin = 3.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 8
	label.modulate = Color(1.0, 0.95, 0.85)
	add_child(label)
	if solid_body:
		if _npc_capsule == null:
			_npc_capsule = CapsuleShape3D.new()
			_npc_capsule.radius = 0.28
			_npc_capsule.height = 1.75
		var body := StaticBody3D.new()
		body.name = "ResidentBody"
		body.collision_layer = 1
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = _npc_capsule
		col.position.y = 0.88
		body.add_child(col)
		add_child(body)
