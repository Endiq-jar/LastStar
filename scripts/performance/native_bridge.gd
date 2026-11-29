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
