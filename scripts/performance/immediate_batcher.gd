extends Node
## Unified immediate-mode GPU render buffer & resource cache (`ImmediateBatcher`).
##
## Batches immediate-mode rendering across:
##   1. Mesh geometry (`ImmediateBuffer`) -> preallocated Packed*Arrays uploaded in
##      one ArrayMesh surface commit instead of per-vertex SurfaceTool heap churn.
##   2. Particles & combat VFX (`FxLayer`) -> preallocated MultiMesh ring buffers
##      uploaded via a single RenderingServer.multimesh_set_buffer() call/frame.
##   3. Floating 3D text / damage numbers -> dynamic batched billboard glyph quad
##      vertex/UV/color buffer uploaded as one draw call.
##   4. 2D GUI/HUD immediate shapes -> batched triangle arrays submitted via
##      RenderingServer.canvas_item_add_triangle_array().
##   5. Shared textures, meshes, and Shader/Standard materials to cut RAM & VRAM.

const TOON_SHADER := preload("res://shaders/character/anime_toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/character/outline.gdshader")

const FX_MAX_ORBS := 160
const FX_MAX_RINGS := 48
const FX_MAX_DUST := 48
const FX_MAX_HITS := 48
const MAX_FLOATING_NUMBERS := 48
const MAX_POOLED_LIGHTS := 2

static var _instance: Node
static var _tex_cache := {}
static var _mat_cache := {}
static var _mesh_cache := {}
static var _glyph_tex: ImageTexture


static func instance() -> Node:
	return _instance


static func clear_caches() -> void:
	_tex_cache.clear()
	_mat_cache.clear()
	_mesh_cache.clear()
	_glyph_tex = null


func _ready() -> void:
	name = "ImmediateBatcher"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instance = self


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


## Reusable preallocated immediate-mode geometry buffer (replaces SurfaceTool churn).
class ImmediateBuffer extends RefCounted:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	var v_count := 0
	var i_count := 0
	var _use_uv := true
	var _use_norm := true
	var _use_col := false
	var _norm_accum := {}

	func begin(with_uv: bool = true, with_norm: bool = true, with_col: bool = false, reserve_verts: int = 0, reserve_indices: int = 0) -> void:
		_use_uv = with_uv
		_use_norm = with_norm
		_use_col = with_col
		v_count = 0
		i_count = 0
		_norm_accum.clear()
		if reserve_verts > verts.size():
			verts.resize(reserve_verts)
			if _use_norm:
				norms.resize(reserve_verts)
			if _use_uv:
				uvs.resize(reserve_verts)
			if _use_col:
				cols.resize(reserve_verts)
		if reserve_indices > indices.size():
			indices.resize(reserve_indices)

	func _ensure_v(needed: int) -> void:
		if v_count + needed > verts.size():
			var cap := maxi(v_count + needed, maxi(64, verts.size() * 2))
			verts.resize(cap)
			if _use_norm:
				norms.resize(cap)
			if _use_uv:
				uvs.resize(cap)
			if _use_col:
				cols.resize(cap)

	func _ensure_i(needed: int) -> void:
		if i_count + needed > indices.size():
			var cap := maxi(i_count + needed, maxi(128, indices.size() * 2))
			indices.resize(cap)

	func push_vertex(p: Vector3, n: Vector3 = Vector3.UP, uv: Vector2 = Vector2.ZERO, col: Color = Color.WHITE) -> int:
		_ensure_v(1)
		var idx := v_count
		verts[idx] = p
		if _use_norm:
			norms[idx] = n
		if _use_uv:
			uvs[idx] = uv
		if _use_col:
			cols[idx] = col
		v_count += 1
		return idx

	func add_tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2 = Vector2.ZERO, ub: Vector2 = Vector2.ZERO, uc: Vector2 = Vector2.ZERO, col: Color = Color.WHITE) -> void:
		_ensure_v(3)
		_ensure_i(3)
		var base := v_count
		verts[base] = a
		verts[base + 1] = b
		verts[base + 2] = c
		if _use_norm:
			norms[base] = n
			norms[base + 1] = n
			norms[base + 2] = n
		if _use_uv:
			uvs[base] = ua
			uvs[base + 1] = ub
			uvs[base + 2] = uc
		if _use_col:
			cols[base] = col
			cols[base + 1] = col
			cols[base + 2] = col
		indices[i_count] = base
		indices[i_count + 1] = base + 1
		indices[i_count + 2] = base + 2
		v_count += 3
		i_count += 3

	func add_quad_indexed(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, col: Color = Color.WHITE) -> void:
		_ensure_v(4)
		_ensure_i(6)
		var base := v_count
		verts[base] = a
		verts[base + 1] = b
		verts[base + 2] = c
		verts[base + 3] = d
		if _use_norm:
			norms[base] = n
			norms[base + 1] = n
			norms[base + 2] = n
			norms[base + 3] = n
		if _use_uv:
			uvs[base] = ua
			uvs[base + 1] = ub
			uvs[base + 2] = uc
			uvs[base + 3] = ud
		if _use_col:
			cols[base] = col
			cols[base + 1] = col
			cols[base + 2] = col
			cols[base + 3] = col
		indices[i_count] = base
		indices[i_count + 1] = base + 1
		indices[i_count + 2] = base + 2
		indices[i_count + 3] = base
		indices[i_count + 4] = base + 2
		indices[i_count + 5] = base + 3
		v_count += 4
		i_count += 6

	func add_quad_indices(i00: int, i10: int, i01: int, i11: int) -> void:
		_ensure_i(6)
		indices[i_count] = i00
		indices[i_count + 1] = i10
		indices[i_count + 2] = i01
		indices[i_count + 3] = i10
		indices[i_count + 4] = i11
		indices[i_count + 5] = i01
		i_count += 6

	func add_box(center: Vector3, size: Vector3, col: Color = Color.WHITE) -> void:
		var h := size * 0.5
		var p000 := center + Vector3(-h.x, -h.y, -h.z)
		var p100 := center + Vector3(h.x, -h.y, -h.z)
		var p110 := center + Vector3(h.x, h.y, -h.z)
		var p010 := center + Vector3(-h.x, h.y, -h.z)
		var p001 := center + Vector3(-h.x, -h.y, h.z)
		var p101 := center + Vector3(h.x, -h.y, h.z)
		var p111 := center + Vector3(h.x, h.y, h.z)
		var p011 := center + Vector3(-h.x, h.y, h.z)
		var uv0 := Vector2(0.0, 0.0)
		var uv1 := Vector2(1.0, 0.0)
		var uv2 := Vector2(1.0, 1.0)
		var uv3 := Vector2(0.0, 1.0)
		add_quad_indexed(p001, p101, p111, p011, Vector3.BACK, uv0, uv1, uv2, uv3, col)
		add_quad_indexed(p100, p000, p010, p110, Vector3.FORWARD, uv0, uv1, uv2, uv3, col)
		add_quad_indexed(p000, p001, p011, p010, Vector3.LEFT, uv0, uv1, uv2, uv3, col)
		add_quad_indexed(p101, p100, p110, p111, Vector3.RIGHT, uv0, uv1, uv2, uv3, col)
		add_quad_indexed(p011, p111, p110, p010, Vector3.UP, uv0, uv1, uv2, uv3, col)
		add_quad_indexed(p000, p100, p101, p001, Vector3.DOWN, uv0, uv1, uv2, uv3, col)

	func append_mesh(src: Mesh, xf: Transform3D, surface: int = 0) -> void:
		if src == null or surface < 0 or surface >= src.get_surface_count():
			return
		var arrays := src.surface_get_arrays(surface)
		if arrays.is_empty():
			return
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if src_v.is_empty():
			return
		var has_src_n: bool = arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array and (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == src_v.size()
		var has_src_uv: bool = arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array and (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() == src_v.size()
		var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if has_src_n else PackedVector3Array()
		var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if has_src_uv else PackedVector2Array()
		var src_idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array()
		var n_basis := xf.basis.inverse().transposed()
		var base := v_count
		_ensure_v(src_v.size())
		for i in range(src_v.size()):
			verts[base + i] = xf * src_v[i]
			if _use_norm:
				norms[base + i] = (n_basis * src_n[i]).normalized() if has_src_n else Vector3.UP
			if _use_uv:
				uvs[base + i] = src_uv[i] if has_src_uv else Vector2.ZERO
			if _use_col:
				cols[base + i] = Color.WHITE
		v_count += src_v.size()
		if src_idx.is_empty():
			_ensure_i(src_v.size())
			for i in range(src_v.size()):
				indices[i_count + i] = base + i
			i_count += src_v.size()
		else:
			_ensure_i(src_idx.size())
			for i in range(src_idx.size()):
				indices[i_count + i] = base + src_idx[i]
			i_count += src_idx.size()

	func generate_smooth_normals(keep_skirt_vertical: bool = false) -> void:
		if not _use_norm or v_count < 3 or i_count < 3:
			return
		_norm_accum.clear()
		var tri_count := i_count / 3
		for t in range(tri_count):
			var i0 := indices[t * 3]
			var i1 := indices[t * 3 + 1]
			var i2 := indices[t * 3 + 2]
			var a := verts[i0]
			var b := verts[i1]
			var c := verts[i2]
			var fn := (a - c).cross(a - b)
			var lsq := fn.length_squared()
			if lsq > 1e-10:
				fn /= sqrt(lsq)
			else:
				fn = Vector3.UP
			var skirt := keep_skirt_vertical and absf(fn.y) < 0.05
			if skirt:
				norms[i0] = fn
				norms[i1] = fn
				norms[i2] = fn
				continue
			for idx in [i0, i1, i2]:
				var p := verts[idx]
				var k := Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0))
				var acc: Vector3 = _norm_accum.get(k, Vector3.ZERO)
				_norm_accum[k] = acc + fn
		for idx in range(v_count):
			var p := verts[idx]
			var k := Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0))
			if _norm_accum.has(k):
				var s: Vector3 = _norm_accum[k]
				var lsq := s.length_squared()
				if lsq > 1e-10:
					norms[idx] = s / sqrt(lsq)

	func commit(existing: ArrayMesh = null, clear_existing: bool = false) -> ArrayMesh:
		var mesh := existing if existing != null else ArrayMesh.new()
		if clear_existing:
			mesh.clear_surfaces()
		if v_count <= 0:
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts.slice(0, v_count)
		if _use_norm:
			arrays[Mesh.ARRAY_NORMAL] = norms.slice(0, v_count)
		if _use_uv:
			arrays[Mesh.ARRAY_TEX_UV] = uvs.slice(0, v_count)
		if _use_col:
			arrays[Mesh.ARRAY_COLOR] = cols.slice(0, v_count)
		if i_count > 0:
			arrays[Mesh.ARRAY_INDEX] = indices.slice(0, i_count)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


## Preallocated MultiMesh particle/FX batch layer uploaded via one bulk float buffer.
class FxLayer extends RefCounted:
	var host: MultiMeshInstance3D
	var mm: MultiMesh
	var max_count := 64
	var active_count := 0
	var buffer := PackedFloat32Array()
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var scale0 := PackedVector3Array()
	var scale1 := PackedVector3Array()
	var rot_xyz := PackedVector3Array()
	var col := PackedColorArray()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var delay := PackedFloat32Array()
	var ease_out := PackedByteArray()

	func init_layer(layer_name: String, mesh: Mesh, mat: Material, capacity: int) -> void:
		max_count = capacity
		active_count = 0
		buffer.resize(capacity * 16)
		pos.resize(capacity)
		vel.resize(capacity)
		scale0.resize(capacity)
		scale1.resize(capacity)
		rot_xyz.resize(capacity)
		col.resize(capacity)
		age.resize(capacity)
		life.resize(capacity)
		delay.resize(capacity)
		ease_out.resize(capacity)

		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = false
		mm.mesh = mesh
		mm.instance_count = capacity
		mm.visible_instance_count = 0

		host = MultiMeshInstance3D.new()
		host.name = layer_name
		host.multimesh = mm
		host.material_override = mat
		host.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		host.extra_cull_margin = 64.0
		host.visible = false

	func spawn(p: Vector3, v: Vector3, s0: Vector3, s1: Vector3, r: Vector3, c: Color, duration: float, start_delay: float = 0.0, quad_ease: bool = false) -> void:
		var idx := active_count
		if idx >= max_count:
			# Overwrite oldest slot cleanly when saturated.
			idx = 0
		else:
			active_count += 1
		pos[idx] = p
		vel[idx] = v
		scale0[idx] = s0
		scale1[idx] = s1
		rot_xyz[idx] = r
		col[idx] = c
		age[idx] = 0.0
		life[idx] = maxf(0.05, duration)
		delay[idx] = maxf(0.0, start_delay)
		ease_out[idx] = 1 if quad_ease else 0

	func step_and_upload(delta: float) -> void:
		if not is_instance_valid(host) or mm == null:
			return
		if active_count == 0:
			if host.visible:
				mm.visible_instance_count = 0
				host.visible = false
			return
		var i := 0
		while i < active_count:
			if delay[i] > 0.0:
				delay[i] -= delta
				i += 1
				continue
			age[i] += delta
			if age[i] >= life[i]:
				active_count -= 1
				if i < active_count:
					pos[i] = pos[active_count]
					vel[i] = vel[active_count]
					scale0[i] = scale0[active_count]
					scale1[i] = scale1[active_count]
					rot_xyz[i] = rot_xyz[active_count]
					col[i] = col[active_count]
					age[i] = age[active_count]
					life[i] = life[active_count]
					delay[i] = delay[active_count]
					ease_out[i] = ease_out[active_count]
				continue
			i += 1
		if active_count == 0:
			mm.visible_instance_count = 0
			host.visible = false
			return
		var visible_n := 0
		for k in range(active_count):
			if delay[k] > 0.0:
				continue
			var t := clampf(age[k] / life[k], 0.0, 1.0)
			var move_t := (1.0 - (1.0 - t) * (1.0 - t)) if ease_out[k] != 0 else t
			var p := pos[k] + vel[k] * move_t
			var sc := scale0[k].lerp(scale1[k], move_t)
			var rot := rot_xyz[k]
			var b := Basis.from_euler(rot).scaled(sc)
			var o := visible_n * 16
			buffer[o + 0] = b.x.x
			buffer[o + 1] = b.y.x
			buffer[o + 2] = b.z.x
			buffer[o + 3] = p.x
			buffer[o + 4] = b.x.y
			buffer[o + 5] = b.y.y
			buffer[o + 6] = b.z.y
			buffer[o + 7] = p.y
			buffer[o + 8] = b.x.z
			buffer[o + 9] = b.y.z
			buffer[o + 10] = b.z.z
			buffer[o + 11] = p.z
			var c := col[k]
			buffer[o + 12] = c.r
			buffer[o + 13] = c.g
			buffer[o + 14] = c.b
			buffer[o + 15] = c.a * (1.0 - t)
			visible_n += 1
		if visible_n == 0:
			mm.visible_instance_count = 0
			host.visible = false
			return
		host.visible = true
		mm.visible_instance_count = visible_n
		RenderingServer.multimesh_set_buffer(mm.get_rid(), buffer)


var _scene_host: Node
var _fx_layers: Dictionary = {}
var _fx_lights: Array[OmniLight3D] = []
var _fx_light_times: Array[float] = []
var _fx_light_durations: Array[float] = []
var _fx_light_energies: Array[float] = []

# Batched 3D floating text / damage numbers.
var _text_host: MeshInstance3D
var _text_mesh: ArrayMesh
var _text_buf := ImmediateBuffer.new()
var _text_entries: Array[Dictionary] = []


func _ready() -> void:
	name = "ImmediateBatcher"
	_instance = self


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


static func ensure() -> Node:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var node := tree.root.get_node_or_null("Game/ImmediateBatcher")
	if node != null:
		_instance = node
		return node
	return null


func _ensure_scene_layers() -> bool:
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return false
	var target := tree.current_scene
	if not (target is Node3D):
		return false
	if _scene_host != target:
		_clear_scene_hosts()
		_scene_host = target
		_build_scene_hosts(target)
	return _scene_host != null and is_instance_valid(_scene_host)


func _clear_scene_hosts() -> void:
	_fx_layers.clear()
	_fx_lights.clear()
	_fx_light_times.clear()
	_fx_light_durations.clear()
	_fx_light_energies.clear()
	_text_entries.clear()
	_text_host = null
	_text_mesh = null


func _build_scene_hosts(parent: Node) -> void:
	var add_mat := shared_unshaded_material("fx_batch_add", Color.WHITE, 2.2, true, true)
	var mix_mat := shared_unshaded_material("fx_batch_mix", Color.WHITE, 0.0, false, true)

	var orb_mesh := shared_sphere("fx_orb", 0.08, 0.16, 6, 3)
	var ring_mesh := shared_torus("fx_ring", 0.35, 0.50, 14, 4)
	var dust_mesh := shared_cylinder("fx_dust", 0.55, 0.75, 0.18, 10)
	var quad_mesh := shared_quad("fx_hit", Vector2(0.6, 0.6))

	var specs := [
		["orb", orb_mesh, add_mat, FX_MAX_ORBS],
		["ring", ring_mesh, add_mat, FX_MAX_RINGS],
		["dust", dust_mesh, mix_mat, FX_MAX_DUST],
		["hit", quad_mesh, add_mat, FX_MAX_HITS],
	]
	for spec in specs:
		var layer := FxLayer.new()
		layer.init_layer("FxBatch_" + str(spec[0]), spec[1], spec[2], int(spec[3]))
		parent.add_child(layer.host)
		_fx_layers[str(spec[0])] = layer

	for i in range(MAX_POOLED_LIGHTS):
		var light := OmniLight3D.new()
		light.name = "FxPooledLight_%d" % i
		light.shadow_enabled = false
		light.light_bake_mode = Light3D.BAKE_DISABLED
		light.visible = false
		parent.add_child(light)
		_fx_lights.append(light)
		_fx_light_times.append(0.0)
		_fx_light_durations.append(0.0)
		_fx_light_energies.append(0.0)

	_text_mesh = ArrayMesh.new()
	_text_host = MeshInstance3D.new()
	_text_host.name = "BatchedDamageText"
	_text_host.mesh = _text_mesh
	var text_mat := StandardMaterial3D.new()
	text_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	text_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	text_mat.vertex_color_use_as_albedo = true
	text_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	text_mat.no_depth_test = true
	text_mat.albedo_texture = shared_glyph_texture()
	text_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_text_host.material_override = text_mat
	_text_host.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_text_host.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_text_host.extra_cull_margin = 64.0
	_text_host.visible = false
	parent.add_child(_text_host)


func spawn_fx(kind: String, pos: Vector3, vel: Vector3, s0: Vector3, s1: Vector3, rot: Vector3, col: Color, duration: float, delay: float = 0.0, quad_ease: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _ensure_scene_layers():
		return
	var layer: FxLayer = _fx_layers.get(kind)
	if layer != null:
		layer.spawn(pos, vel, s0, s1, rot, col, duration, delay, quad_ease)


func flash_light(pos: Vector3, col: Color, energy: float, light_range: float, duration: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _ensure_scene_layers() or _fx_lights.is_empty():
		return
	var pick := 0
	var best_rem := 1e9
	for i in range(_fx_lights.size()):
		if not _fx_lights[i].visible:
			pick = i
			break
		var rem := _fx_light_durations[i] - _fx_light_times[i]
		if rem < best_rem:
			best_rem = rem
			pick = i
	var l := _fx_lights[pick]
	l.global_position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = light_range
	l.visible = true
	_fx_light_times[pick] = 0.0
	_fx_light_durations[pick] = maxf(0.05, duration)
	_fx_light_energies[pick] = energy


func spawn_damage_text(pos: Vector3, text: String, col: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _ensure_scene_layers():
		return
	if _text_entries.size() >= MAX_FLOATING_NUMBERS:
		_text_entries.remove_at(0)
	_text_entries.append({
		"pos": pos,
		"vel": Vector3(randf_range(-0.4, 0.4), 1.9, randf_range(-0.2, 0.2)),
		"text": text,
		"col": col,
		"age": 0.0,
		"life": 0.8,
	})


func _process(delta: float) -> void:
	if _scene_host == null or not is_instance_valid(_scene_host):
		return
	if Game.is_paused:
		return
	for key in _fx_layers.keys():
		(_fx_layers[key] as FxLayer).step_and_upload(delta)
	for i in range(_fx_lights.size()):
		var l := _fx_lights[i]
		if not is_instance_valid(l) or not l.visible:
			continue
		_fx_light_times[i] += delta
		var dur := _fx_light_durations[i]
		if _fx_light_times[i] >= dur:
			l.visible = false
		else:
			l.light_energy = _fx_light_energies[i] * (1.0 - _fx_light_times[i] / dur)
	_step_and_upload_text(delta)


func _step_and_upload_text(delta: float) -> void:
	if _text_host == null or not is_instance_valid(_text_host) or _text_mesh == null:
		return
	var i := _text_entries.size() - 1
	while i >= 0:
		var e: Dictionary = _text_entries[i]
		var age := float(e["age"]) + delta
		if age >= float(e["life"]):
			_text_entries.remove_at(i)
		else:
			e["age"] = age
		i -= 1
	if _text_entries.is_empty():
		_text_host.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		_text_host.visible = false
		return
	var right := cam.global_basis.x * 0.28
	var up := cam.global_basis.y * 0.42
	_text_buf.begin(true, false, true, 256, 384)
	for entry in _text_entries:
		var t := clampf(float(entry["age"]) / float(entry["life"]), 0.0, 1.0)
		var base_pos: Vector3 = (entry["pos"] as Vector3) + (entry["vel"] as Vector3) * t
		var txt := str(entry["text"])
		var col: Color = entry["col"]
		col.a *= (1.0 - t)
		var count := txt.length()
		var offset_x := -0.5 * float(count)
		for ci in range(count):
			var gi := _glyph_index(txt[ci])
			if gi < 0:
				continue
			var center := base_pos + right * (offset_x + float(ci) + 0.5)
			var u0 := float(gi) / 16.0
			var u1 := float(gi + 1) / 16.0
			var a := center - right * 0.5 - up * 0.5
			var b := center + right * 0.5 - up * 0.5
			var c := center + right * 0.5 + up * 0.5
			var d := center - right * 0.5 + up * 0.5
			_text_buf.add_quad_indexed(a, b, c, d, Vector3.UP, Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0), Vector2(u0, 0.0), col)
	if _text_buf.v_count == 0:
		_text_host.visible = false
		return
	_text_buf.commit(_text_mesh, true)
	_text_host.visible = true


static func _glyph_index(ch: String) -> int:
	const ORDER := "0123456789+-!%. "
	return ORDER.find(ch)


## Batched 2D radial sector / triangle array upload for GUI/HUD overlays.
static func draw_radial_sectors(canvas: CanvasItem, sectors: Array[Dictionary]) -> void:
	if canvas == null or sectors.is_empty():
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var vbase := 0
	for sec in sectors:
		var center: Vector2 = sec["center"]
		var radius: float = float(sec["radius"])
		var ratio: float = clampf(float(sec["ratio"]), 0.0, 1.0)
		var color: Color = sec["color"]
		var segs := clampi(int(ceil(ratio * 24.0)), 3, 24)
		pts.append(center)
		cols.append(color)
		for s in range(segs + 1):
			var a := -PI * 0.5 + TAU * ratio * (float(s) / float(segs))
			pts.append(center + Vector2(cos(a), sin(a)) * radius)
			cols.append(color)
		for s in range(segs):
			idx.append(vbase)
			idx.append(vbase + 1 + s)
			idx.append(vbase + 2 + s)
		vbase += segs + 2
	if not idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), idx, pts, cols)


static func shared_texture(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is Texture2D:
		_tex_cache[path] = res
		return res as Texture2D
	return null


static func shared_toon_material(key: String, color: Color, rim: float = 0.30, shadow_tint: Variant = null, rim_color: Variant = null) -> ShaderMaterial:
	var st: Color = shadow_tint if shadow_tint is Color else Color(0.46, 0.48, 0.70)
	var rc: Color = rim_color if rim_color is Color else Color(0.66, 0.75, 1.0)
	var full_key := "toon:%s:%.3f:%.3f:%.3f:%.2f" % [key, color.r, color.g, color.b, rim]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("shadow_tint", st)
	m.set_shader_parameter("rim_color", rc)
	m.set_shader_parameter("rim_strength", minf(rim, 0.30))
	m.set_shader_parameter("diffuse_energy", 1.0)
	_mat_cache[full_key] = m
	return m


static func shared_outline_material(width: float = 0.012, color: Variant = null) -> ShaderMaterial:
	var oc: Color = color if color is Color else Color(0.13, 0.11, 0.18, 1.0)
	var full_key := "outline:%.4f:%.2f:%.2f:%.2f" % [width, oc.r, oc.g, oc.b]
	if _mat_cache.has(full_key):
		return _mat_cache[full_key]
	var om := ShaderMaterial.new()
	om.shader = OUTLINE_SHADER
	om.set_shader_parameter("outline_width", width)
	om.set_shader_parameter("outline_color", oc)
	_mat_cache[full_key] = om
	return om


static func shared_unshaded_material(key: String, color: Color, energy: float = 2.0, additive: bool = false, vertex_colors: bool = false) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = vertex_colors
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	_mat_cache[key] = m
	return m


static func shared_standard_material(key: String, color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_mat_cache[key] = m
	return m


static func shared_sphere(key: String, radius: float, height: float, segments: int, rings: int) -> SphereMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var s := SphereMesh.new()
	s.radius = radius
	s.height = height
	s.radial_segments = segments
	s.rings = rings
	_mesh_cache[key] = s
	return s


static func shared_torus(key: String, inner_r: float, outer_r: float, rings: int, ring_segs: int) -> TorusMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = ring_segs
	_mesh_cache[key] = t
	return t


static func shared_cylinder(key: String, top_r: float, bottom_r: float, height: float, segs: int) -> CylinderMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bottom_r
	c.height = height
	c.radial_segments = segs
	_mesh_cache[key] = c
	return c


static func shared_quad(key: String, size: Vector2) -> QuadMesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var q := QuadMesh.new()
	q.size = size
	_mesh_cache[key] = q
	return q


static func shared_glyph_texture() -> ImageTexture:
	if _glyph_tex != null:
		return _glyph_tex
	# Compact 16-cell (5x7 bitmap) font atlas for 0..9 + - ! % . space -> 256x16 px.
	const PATTERNS := {
		0: [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E], # 0
		1: [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E], # 1
		2: [0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F], # 2
		3: [0x1F, 0x02, 0x04, 0x02, 0x01, 0x11, 0x0E], # 3
		4: [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02], # 4
		5: [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E], # 5
		6: [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E], # 6
		7: [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08], # 7
		8: [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E], # 8
		9: [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C], # 9
		10: [0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00], # +
		11: [0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00], # -
		12: [0x04, 0x04, 0x04, 0x04, 0x04, 0x00, 0x04], # !
		13: [0x19, 0x19, 0x02, 0x04, 0x08, 0x13, 0x13], # %
		14: [0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x06], # .
	}
	var img := Image.create(256, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for gi in PATTERNS.keys():
		var rows: Array = PATTERNS[gi]
		var x_off := int(gi) * 16 + 3
		for ry in range(7):
			var mask := int(rows[ry])
			for rx in range(5):
				if (mask & (1 << (4 - rx))) != 0:
					for py in range(2):
						for px in range(2):
							var x := x_off + rx * 2 + px
							var y := 1 + ry * 2 + py
							if x < 256 and y < 16:
								img.set_pixel(x, y, Color.WHITE)
	_glyph_tex = ImageTexture.create_from_image(img)
	return _glyph_tex
