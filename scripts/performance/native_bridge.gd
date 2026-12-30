extends RefCounted
## Optional Rust GDExtension bridge (`LastStarNative`).
## Uses native Rust kernels for occlusion batching, terrain mesh geometry, and
## grass candidate filtering when the platform binary is loaded, and falls back
## transparently to GDScript when running without native binaries.

static var _checked := false
static var _native: Object = null
static var _info_cache := ""
static var _lock := Mutex.new()


static func is_available() -> bool:
	_lock.lock()
	if not _checked:
		_checked = true
		if ClassDB.class_exists(&"LastStarNative") and ClassDB.can_instantiate(&"LastStarNative"):
			_native = ClassDB.instantiate(&"LastStarNative")
			if _native != null and _native.has_method(&"native_info"):
				_info_cache = str(_native.call(&"native_info"))
	var ok := _native != null
	_lock.unlock()
	return ok


static func backend_info() -> String:
	if is_available() and _info_cache != "":
		return _info_cache
	return "GDScript fallback"


static func eval_visibility_batch(
	viewer: Vector3,
	forward: Vector3,
	near_hold: float,
	far_cull: float,
	behind_cull: float,
	grid_n: int,
	grid_step: float,
	grid_center: Vector2,
	heights: PackedFloat32Array,
	boxes: PackedFloat32Array,
	samples: PackedVector3Array,
	ranges: PackedInt32Array
) -> PackedInt32Array:
	if not is_available():
		return PackedInt32Array()
	var center_v3 := Vector3(grid_center.x, 0.0, grid_center.y)
	var out: Variant = _native.call(
		&"eval_visibility_batch",
		viewer,
		forward,
		near_hold,
		far_cull,
		behind_cull,
		grid_n,
		grid_step,
		center_v3,
		heights,
		boxes,
		samples,
		ranges
	)
	if out is PackedInt32Array:
		return out
	return PackedInt32Array()


static func build_terrain_array_mesh(pts: PackedVector3Array, quads: int, skirt_drop: float) -> ArrayMesh:
	if not is_available():
		return null
	var verts_v: Variant = _native.call(&"build_terrain_verts", pts, quads, skirt_drop)
	if not (verts_v is PackedVector3Array):
		return null
	var verts: PackedVector3Array = verts_v
	if verts.is_empty():
		return null
	var uvs_v: Variant = _native.call(&"build_terrain_uvs", verts)
	var norms_v: Variant = _native.call(&"build_terrain_normals", verts)
	if not (uvs_v is PackedVector2Array) or not (norms_v is PackedVector3Array):
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs_v
	arrays[Mesh.ARRAY_NORMAL] = norms_v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func filter_grass_candidates(
	xs: PackedFloat32Array,
	zs: PackedFloat32Array,
	heights: PackedFloat32Array,
	slopes: PackedFloat32Array,
	blocked: PackedInt32Array,
	sea_margin: float
) -> PackedInt32Array:
	if not is_available():
		return PackedInt32Array()
	var res: Variant = _native.call(&"filter_grass_candidates", xs, zs, heights, slopes, blocked, sea_margin)
	if res is PackedInt32Array:
		return res
	return PackedInt32Array()


static func _utf8_to_i32_array(text: String) -> PackedInt32Array:
	var raw := text.to_utf8_buffer()
	var out := PackedInt32Array()
	out.resize(raw.size())
	for i in range(raw.size()):
		out[i] = int(raw[i])
	return out


static func discord_rpc_start(client_id: String, activity_json: String) -> bool:
	if not is_available() or not _native.has_method(&"discord_rpc_start"):
		return false
	var ok := int(_native.call(&"discord_rpc_start", _utf8_to_i32_array(client_id), _utf8_to_i32_array(activity_json)))
	return ok != 0


static func discord_rpc_update(activity_json: String) -> bool:
	if not is_available() or not _native.has_method(&"discord_rpc_update"):
		return false
	return int(_native.call(&"discord_rpc_update", _utf8_to_i32_array(activity_json))) != 0


static func discord_rpc_stop() -> void:
	if is_available() and _native.has_method(&"discord_rpc_stop"):
		_native.call(&"discord_rpc_stop")


static func discord_rpc_status() -> String:
	if not is_available() or not _native.has_method(&"discord_rpc_status"):
		return "fallback"
	return str(_native.call(&"discord_rpc_status"))


static func pack_multimesh_transforms(
	positions: PackedVector3Array,
	yaw_rotations: PackedFloat32Array = [],
	scales: PackedFloat32Array = []
) -> PackedFloat32Array:
	if is_available() and _native.has_method(&"pack_multimesh_transforms"):
		var res: Variant = _native.call(&"pack_multimesh_transforms", positions, yaw_rotations, scales)
		if res is PackedFloat32Array:
			return res
	var n := positions.size()
	var out := PackedFloat32Array()
	out.resize(n * 12)
	var ptr := 0
	for i in range(n):
		var p := positions[i]
		var yaw := yaw_rotations[i] if i < yaw_rotations.size() else 0.0
		var s := scales[i] if i < scales.size() else 1.0
		var sin_y := sin(yaw)
		var cos_y := cos(yaw)
		out[ptr] = cos_y * s; ptr += 1
		out[ptr] = 0.0; ptr += 1
		out[ptr] = -sin_y * s; ptr += 1
		out[ptr] = p.x; ptr += 1

		out[ptr] = 0.0; ptr += 1
		out[ptr] = s; ptr += 1
		out[ptr] = 0.0; ptr += 1
		out[ptr] = p.y; ptr += 1

		out[ptr] = sin_y * s; ptr += 1
		out[ptr] = 0.0; ptr += 1
		out[ptr] = cos_y * s; ptr += 1
		out[ptr] = p.z; ptr += 1
	return out


static func frustum_cull_spheres(
	planes: PackedFloat32Array,
	spheres: PackedFloat32Array
) -> PackedInt32Array:
	if is_available() and _native.has_method(&"frustum_cull_spheres"):
		var res: Variant = _native.call(&"frustum_cull_spheres", planes, spheres)
		if res is PackedInt32Array:
			return res
	var count := spheres.size() / 4
	var out := PackedInt32Array()
	if planes.size() < 24:
		out.resize(count)
		for i in range(count):
			out[i] = i
		return out
	for i in range(count):
		var base := i * 4
		var sx := spheres[base]
		var sy := spheres[base + 1]
		var sz := spheres[base + 2]
		var sr := spheres[base + 3]
		var inside := true
		for p_idx in range(6):
			var p_base := p_idx * 4
			var dist := planes[p_base] * sx + planes[p_base + 1] * sy + planes[p_base + 2] * sz + planes[p_base + 3]
			if dist < -sr:
				inside = false
				break
		if inside:
			out.append(i)
	return out


static func eval_fbm_noise_batch(
	xs: PackedFloat32Array,
	zs: PackedFloat32Array,
	octaves: int = 4,
	lacunarity: float = 2.0,
	gain: float = 0.5,
	freq: float = 0.02
) -> PackedFloat32Array:
	if is_available() and _native.has_method(&"eval_fbm_noise_batch"):
		var res: Variant = _native.call(&"eval_fbm_noise_batch", xs, zs, octaves, lacunarity, gain, freq)
		if res is PackedFloat32Array:
			return res
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = lacunarity
	noise.fractal_gain = gain
	noise.frequency = freq
	var n := mini(xs.size(), zs.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = noise.get_noise_2d(xs[i], zs[i])
	return out


static func query_nearby_entities(
	center: Vector3,
	max_dist: float,
	positions: PackedVector3Array
) -> PackedInt32Array:
	if is_available() and _native.has_method(&"query_nearby_entities"):
		var res: Variant = _native.call(&"query_nearby_entities", center, max_dist, positions)
		if res is PackedInt32Array:
			return res
	var max_sq := max_dist * max_dist
	var out := PackedInt32Array()
	for i in range(positions.size()):
		if positions[i].distance_squared_to(center) <= max_sq:
			out.append(i)
	return out


