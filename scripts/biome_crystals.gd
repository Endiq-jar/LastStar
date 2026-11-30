extends Node3D
## Streamed fantasy-region crystal landmarks: one MultiMesh + one StaticBody3D
## per chunk, pooled across chunk transitions, with LOD mesh swapping.
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")
const CHUNK := 48.0
const RADIUS := 3
var terrain: Node
var player: Node3D
var _center := Vector2i(99999, 99999)
var _chunks: Dictionary = {}
var _pool: Array[MultiMeshInstance3D] = []
var _pending: Array[Vector2i] = []
var _mesh: CylinderMesh
var _lod_mesh: CylinderMesh
var _material: StandardMaterial3D


func setup(ground: Node, actor: Node3D) -> void:
	terrain = ground
	player = actor
	_mesh = CylinderMesh.new()
	_mesh.top_radius = 0.0
	_mesh.bottom_radius = 0.7
	_mesh.height = 3.0
	_mesh.radial_segments = 5
	_lod_mesh = CylinderMesh.new()
	_lod_mesh.top_radius = 0.0
	_lod_mesh.bottom_radius = 0.7
	_lod_mesh.height = 3.0
	_lod_mesh.radial_segments = 3
	_material = BATCHER.shared_standard_material("biome_crystal", Color(0.48, 0.34, 0.74), 0.45)
	_material.emission_enabled = true
	_material.emission = Color(0.12, 0.07, 0.21)


func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(terrain):
		return
	var p := player.global_position
	var center := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if center != _center:
		_center = center
		_pending.clear()
		for key in _chunks.keys():
			if abs(key.x - center.x) > RADIUS or abs(key.y - center.y) > RADIUS:
				var old_node: MultiMeshInstance3D = _chunks[key]
				_chunks.erase(key)
				if is_instance_valid(old_node):
					for child in old_node.get_children():
						old_node.remove_child(child)
						child.queue_free()
					old_node.remove_from_group("block_entity")
					if old_node.get_parent() == self:
						remove_child(old_node)
					if _pool.size() < 12:
						_pool.append(old_node)
					else:
						old_node.queue_free()
			else:
				var keep: MultiMeshInstance3D = _chunks[key]
				if is_instance_valid(keep) and keep.multimesh != null:
					var want: Mesh = _mesh if (key - center).length_squared() <= 2 else _lod_mesh
					if keep.multimesh.mesh != want:
						keep.multimesh.mesh = want
		for z in range(-RADIUS, RADIUS + 1):
			for x in range(-RADIUS, RADIUS + 1):
				var key := center + Vector2i(x, z)
				if not _chunks.has(key):
					_pending.append(key)
	if not _pending.is_empty():
		_build(_pending.pop_front())


func _build(key: Vector2i) -> void:
	var origin := Vector2(key.x * CHUNK, key.y * CHUNK)
	if terrain.biome_at(origin.x + CHUNK * 0.5, origin.y + CHUNK * 0.5) != "fantasy":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var transforms: Array[Transform3D] = []
	var scales: Array[float] = []
	for i in range(5):
		var x := origin.x + rng.randf_range(0, CHUNK)
		var z := origin.y + rng.randf_range(0, CHUNK)
		if terrain.is_underwater(x, z) or terrain.get_slope_at(x, z) > 0.55 or terrain.is_path(x, z) or (terrain.has_method("is_village_ground") and terrain.is_village_ground(x, z)):
			continue
		var h: float = terrain.surface_height_at(x, z)
		var s := rng.randf_range(0.55, 1.7)
		var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(s, s, s))
		transforms.append(Transform3D(basis, Vector3(x, h + 1.5 * s, z)))
		scales.append(s)
	if transforms.is_empty():
		return
	var node: MultiMeshInstance3D
	var mesh: MultiMesh
	if not _pool.is_empty():
		node = _pool.pop_back()
		mesh = node.multimesh
	else:
		mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		node = MultiMeshInstance3D.new()
		node.multimesh = mesh
	mesh.mesh = _mesh if (key - _center).length_squared() <= 2 else _lod_mesh
	mesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		mesh.set_instance_transform(i, transforms[i])
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.visibility_range_end = 160.0
	var body := StaticBody3D.new()
	body.name = "CrystalChunkBody"
	body.collision_layer = 1
	body.collision_mask = 0
	for i in range(transforms.size()):
		var col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		var sc := scales[i]
		cyl.radius = 0.52 * sc
		cyl.height = 3.0 * sc
		col.shape = cyl
		col.position = transforms[i].origin
		body.add_child(col)
	node.add_child(body)
	node.add_to_group("block_entity")
	add_child(node)
	_chunks[key] = node
