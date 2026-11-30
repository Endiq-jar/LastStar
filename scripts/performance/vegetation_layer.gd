extends Node3D
## A single batched vegetation layer: one MultiMeshInstance3D, one material.
##
## This is the machinery behind everything the brief asks for - grass, border
## grass, flowers, bushes, pebbles, rocks, leaves. Rather than one script per
## species, each species is a `VegetationLayer` configured with a mesh, a
## material, a density and a set of placement rules.
##
## Why MultiMesh and not nodes
## ---------------------------
## A MultiMesh is one draw call regardless of instance count. Ten thousand
## individual Node3D + MeshInstance3D pairs cost ten thousand draw submissions
## plus ten thousand nodes in the SceneTree, and the scene-tree half of that is
## what actually shows up as stutter, because it is rebuilt and traversed on the
## main thread every frame. This project already paid for that lesson: the
## scatter was ~1,600 MeshInstance3D and batching it took the valley's vegetation
## from ~1,600 draw calls to ~15.
##
## Chunking
## --------
## One MultiMesh spanning the whole map would never be frustum-culled, because
## its AABB always overlaps the view. So the layer is split into square chunks,
## each its own MultiMesh. Off-screen chunks are rejected by the renderer's
## frustum test before anything is submitted, and chunks far away can be dropped
## entirely with visibility_range.
##
## Density variation
## -----------------
## Placement is clustered, not uniform: a low-frequency noise field biases where
## instances land, so the meadow has thick and thin patches. Uniform random
## placement is the single most reliable way to make a field look synthetic.

const Nature := preload("res://scripts/nature_pack.gd")

## World size of one chunk, in metres.
@export var chunk_size: float = 26.0
## How many chunks out from the anchor stay alive.
@export var chunk_radius: int = 5
## Instances per square metre inside a fully-dense chunk.
@export var density: float = 1.6
## Height range in metres for the placed card.
@export var min_height: float = 0.38
@export var max_height: float = 0.78
## Extra spacing kept clear around the character, so nothing clips the camera.
@export var player_clear: float = 0.55
## Reject if the ground is steeper than this (rise over run).
@export var max_slope: float = 0.55
@export var material: ShaderMaterial
## Which model of the nature pack to instance, by NaturePack kind - "grass_2",
## "bush_1", "rock_4" and so on.
@export var model_kind: String = ""
## An empty list means a regular meadow species, not a special biome layer.
@export var allowed_biomes: Array[String] = []
## Whether this species casts shadows. Off by default: these are small props
## instanced in the thousands, and each one that casts is geometry the shadow
## pass has to draw again. The trees and boulders that shape the light are the
## spawner's job; a pebble's shadow is not worth a second submission.
@export var casts_shadow: bool = false
@export var has_collision: bool = false

var _terrain: Node
var _player: Node3D
var _chunks: Dictionary = {}
var _chunk_pool: Array[MultiMeshInstance3D] = []
var _queued: Array[Vector2i] = []
var _center := Vector2i(999999, 999999)
## Per-frame budget for chunk construction. Building a whole ring in one frame is
## the classic cause of a multi-hundred-millisecond hitch when the player walks.
@export var chunks_per_frame: int = 1

var _mesh: Mesh = null
var _lod_mesh: Mesh = null
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _instances_built := 0
var _chunks_built := 0


func setup(terrain: Node, player: Node3D, seed_value: int = 1) -> void:
	_terrain = terrain
	_player = player
	_rng.seed = seed_value
	_mesh = _resolve_mesh()
	_lod_mesh = Nature.lod_mesh_of(model_kind) if _mesh != null else null
	if OS.is_debug_build():
		print("VEG_LAYER %s model=%s mesh=%s" % [name, model_kind, _mesh.resource_name if _mesh else "null"])
	_noise.seed = seed_value
	# Low frequency: patches roughly 40 m across, which is the scale at which a
	# real meadow varies as the ground changes.
	_noise.frequency = 0.022
	_noise.fractal_octaves = 2
	if _mesh == null:
		if OS.is_debug_build():
			push_warning("VegetationLayer '%s': no mesh for model '%s' - layer disabled" % [name, model_kind])
		return
	_refresh_center()


## Resolves the species' model. One path, no fallthrough: the pack either has
## the kind or it does not, and a missing kind disables the layer loudly instead
## of drawing something else in its place.
func _resolve_mesh() -> Mesh:
	if model_kind == "":
		if OS.is_debug_build():
			push_warning("VegetationLayer '%s': model_kind is empty" % name)
		return null
	if not Nature.has(model_kind):
		if OS.is_debug_build():
			push_warning("VegetationLayer '%s': unknown nature model '%s'" % [name, model_kind])
		return null
	return Nature.mesh_of(model_kind)


func _process(_delta: float) -> void:
	if _player == null or _terrain == null:
		return
	_refresh_center()
	# Streaming budget: build up to chunks_per_frame non-empty chunks per frame,
	# while skipping up to 8 empty/wrong-biome chunks without stalling.
	var built := 0
	var checked := 0
	while built < chunks_per_frame and checked < 8 and not _queued.is_empty():
		var key: Vector2i = _queued.pop_front()
		if not _chunks.has(key):
			checked += 1
			if _build_chunk(key):
				built += 1


func _refresh_center() -> void:
	var p := _player.global_position
	var c := Vector2i(floori(p.x / chunk_size), floori(p.z / chunk_size))
	if c == _center:
		return
	_center = c
	_queued.clear()
	# Queue nearest-first so the ground under the player fills in first.
	var wanted: Array[Vector2i] = []
	for dz in range(-chunk_radius, chunk_radius + 1):
		for dx in range(-chunk_radius, chunk_radius + 1):
			if Vector2(dx, dz).length() > float(chunk_radius) + 0.25:
				continue
			wanted.append(c + Vector2i(dx, dz))
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - c).length_squared() < (b - c).length_squared())
	_queued = wanted
	# Drop chunks that left the radius into the node pool for reuse.
	for key in _chunks.keys():
		if abs(key.x - c.x) > chunk_radius + 1 or abs(key.y - c.y) > chunk_radius + 1:
			var node: MultiMeshInstance3D = _chunks[key]
			if is_instance_valid(node):
				_instances_built -= int(node.get_meta("count", 0))
				for child in node.get_children():
					node.remove_child(child)
					child.queue_free()
				if node.get_parent() == self:
					remove_child(node)
				if _chunk_pool.size() < 24:
					_chunk_pool.append(node)
				else:
					node.queue_free()
			_chunks.erase(key)
		else:
			var existing: MultiMeshInstance3D = _chunks[key]
			if is_instance_valid(existing) and existing.multimesh != null and _lod_mesh != null and _lod_mesh != _mesh:
				var near_lod: bool = (key - c).length_squared() <= 4
				var want_mesh: Mesh = _mesh if near_lod else _lod_mesh
				if existing.multimesh.mesh != want_mesh:
					existing.multimesh.mesh = want_mesh
	if not _chunks.has(c) and not _queued.is_empty():
		_queued.erase(c)
		_build_chunk(c)


func _build_chunk(key: Vector2i) -> bool:
	if _mesh == null:
		return false
	var origin_x := float(key.x) * chunk_size
	var origin_z := float(key.y) * chunk_size
	if _terrain.has_method("biome_at"):
		var biome: String = _terrain.biome_at(origin_x + chunk_size * 0.5, origin_z + chunk_size * 0.5)
		if not allowed_biomes.is_empty() and not allowed_biomes.has(biome):
			return false
		# Meadow-only undergrowth is out of place on ice or tidal flats; rocks remain.
		if allowed_biomes.is_empty() and (biome == "snow" or biome == "tidal") and not model_kind.begins_with("rock"):
			return false

	var area := chunk_size * chunk_size
	var wanted := int(area * density)
	var transforms: Array[Transform3D] = []
	var scales: Array[float] = []
	var need_solid := has_collision or model_kind == "rock_4" or model_kind.begins_with("tree_")

	for i in range(wanted):
		var x := origin_x + _rng.randf() * chunk_size
		var z := origin_z + _rng.randf() * chunk_size
		if (_terrain.has_method("is_path") and _terrain.is_path(x, z)) or (_terrain.has_method("is_village_ground") and _terrain.is_village_ground(x, z)):
			continue

		# Density variation: a noise field thins the field in patches. Below the
		# threshold, skip - which is what produces natural clearings instead of
		# a uniform carpet.
		var field := _noise.get_noise_2d(x, z) * 0.5 + 0.5
		if _rng.randf() > field * 1.15:
			continue

		# Keep a small radius clear around the character. Done per instance at
		# build time rather than in the shader, so nothing is submitted at all.
		if _player != null:
			var dx := x - _player.global_position.x
			var dz := z - _player.global_position.z
			if dx * dx + dz * dz < player_clear * player_clear:
				continue

		var h: float = _terrain.surface_height_at(x, z) if _terrain.has_method("surface_height_at") \
			else _terrain.get_height_at(x, z)
		if _terrain.has_method("is_underwater") and _terrain.is_underwater(x, z):
			continue
		if _terrain.get_slope_at(x, z) > max_slope:
			continue

		var s := _rng.randf_range(min_height, max_height)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU)
		basis = basis.scaled(Vector3(s * _rng.randf_range(0.85, 1.15), s, s))
		transforms.append(Transform3D(basis, Vector3(x, h, z)))
		if need_solid:
			scales.append(s)

	if transforms.is_empty():
		return false

	var mmi: MultiMeshInstance3D
	var mm: MultiMesh
	if not _chunk_pool.is_empty():
		mmi = _chunk_pool.pop_back()
		mm = mmi.multimesh
	else:
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mmi = MultiMeshInstance3D.new()
		mmi.multimesh = mm

	var near_lod: bool = (key - _center).length_squared() <= 4
	mm.mesh = _mesh if (near_lod or _lod_mesh == null) else _lod_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	mmi.name = "Chunk_%d_%d" % [key.x, key.y]
	if material != null:
		mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.set_meta("count", transforms.size())
	if need_solid:
		var body := StaticBody3D.new()
		body.name = "VegChunkBody"
		body.collision_layer = 1
		body.collision_mask = 0
		var is_rock := model_kind.begins_with("rock")
		for idx in range(transforms.size()):
			var xf: Transform3D = transforms[idx]
			var s_val := scales[idx]
			var col := CollisionShape3D.new()
			if is_rock:
				var sp := SphereShape3D.new()
				sp.radius = maxf(0.42 * s_val, 0.36)
				col.shape = sp
				col.position = xf.origin + Vector3(0.0, 0.28 * s_val, 0.0)
			else:
				var cyl := CylinderShape3D.new()
				cyl.radius = maxf(0.20 * s_val, 0.24)
				cyl.height = 2.2 * s_val
				col.shape = cyl
				col.position = xf.origin + Vector3(0.0, 1.1 * s_val, 0.0)
			body.add_child(col)
		mmi.add_child(body)
	add_child(mmi)
	_chunks[key] = mmi
	_instances_built += transforms.size()
	_chunks_built += 1
	return true


## Vertices in the instanced mesh. A layer drawing 40 vertices per patch where its
## kind promises a flower cluster is a fallthrough, and this is where a probe can
## see it.
func _mesh_vert_count() -> int:
	if _mesh == null:
		return 0
	if _mesh is ArrayMesh:
		var total := 0
		var am := _mesh as ArrayMesh
		for i in range(am.get_surface_count()):
			total += (am.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		return total
	if _mesh is PrimitiveMesh:
		return ((_mesh as PrimitiveMesh).get_mesh_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return 0


## Census for the performance probe and the on-screen debug readout.
func census() -> Dictionary:
	return {
		"chunks": _chunks.size(),
		"instances": _instances_built,
		"built": _chunks_built,
		"pending": _queued.size(),
		"model_kind": model_kind,
		"mesh_verts": _mesh_vert_count(),
		"mesh_class": _mesh.get_class() if _mesh else "null",
	}
