extends Node
## Comprehensive Game Engine & Render Optimization Suite for LastStar
##
## Implements:
## 1. Draw Call Reduction via MultiMeshInstance3D batching
## 2. Occlusion Culling with OccluderInstance3D & BoxOccluder3D
## 3. Level of Detail (LOD) & Hierarchical Visibility Ranges (HLOD)
## 4. Material & Shader State Deduplication & Overdraw Reduction
## 5. Global Illumination Management (SDFGI, VoxelGI, LightmapGI, Off)
## 6. Typed GDScript & Native Acceleration Bridge
## 7. Physics Engine Tuning, Tick Decoupling & Collision Mask Optimization
## 8. Dynamic Light & Shadow Budgeting
## 9. Anti-Aliasing (MSAA, FXAA, TAA) & Post-Processing (SSAO, SSR, Glow)
## 10. Mesh Merging for static props to minimize draw calls

enum GIMode { OFF, SDFGI, VOXEL_GI, LIGHTMAP }
enum AAMode { DISABLED, FXAA, TAA, MSAA_2X, MSAA_4X, MSAA_8X }

static var instance: Node

# Cached configuration parameters
var current_gi_mode: int = GIMode.OFF
var current_aa_mode: int = AAMode.FXAA
var physics_tick_rate: int = 60
var max_shadow_lights: int = 2
var occlusion_culling_active: bool = true
var lod_enabled: bool = true

# Shared material cache to minimize pipeline state switches
var _shared_materials: Dictionary = {}
var _merged_mesh_parents: Dictionary = {}

func _init() -> void:
	instance = self


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_physics_tuning()
	_apply_occlusion_culling()
	_apply_anti_aliasing()


## -----------------------------------------------------------------------------
## 1. DRAW CALL REDUCTION VIA MULTIMESH BATCHING
## -----------------------------------------------------------------------------

func batch_meshes_to_multimesh(parent: Node3D, mesh: Mesh, material: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	if transforms.is_empty() or mesh == null:
		return null

	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = mesh

	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	mmi.multimesh = mm
	if material != null:
		mmi.material_override = material

	# Setup LOD visibility range on the batched multimesh
	if lod_enabled:
		mmi.visibility_range_end = 240.0
		mmi.visibility_range_end_margin = 25.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	parent.add_child(mmi)
	return mmi


## -----------------------------------------------------------------------------
## 2. OCCLUSION CULLING VIA OCCLUDERINSTANCE3D
## -----------------------------------------------------------------------------

func _apply_occlusion_culling() -> void:
	var vp := get_viewport()
	if vp != null:
		# Enable engine hardware/software occlusion culling rasterizer
		RenderingServer.viewport_set_occlusion_culling_enabled(vp.get_viewport_rid(), occlusion_culling_active)


func register_box_occluder(parent: Node3D, center: Vector3, size: Vector3) -> OccluderInstance3D:
	if not occlusion_culling_active:
		return null

	var occ_inst := OccluderInstance3D.new()
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ_inst.occluder = box_occ
	occ_inst.position = center
	parent.add_child(occ_inst)
	return occ_inst


func generate_settlement_occluders(settlements_node: Node) -> void:
	if settlements_node == null or not is_instance_valid(settlements_node):
		return

	for house in settlements_node.get_tree().get_nodes_in_group("village_house"):
		if is_instance_valid(house) and house is Node3D:
			# Place an occlusion box matching typical village house footprint
			register_box_occluder(house as Node3D, Vector3(0.0, 3.0, 0.0), Vector3(7.0, 6.0, 7.0))


## -----------------------------------------------------------------------------
## 3. LEVEL OF DETAIL (LOD) & VISIBILITY RANGES (HLOD)
## -----------------------------------------------------------------------------

func apply_lod_to_geometry(node: GeometryInstance3D, near_dist: float = 0.0, far_dist: float = 180.0, fade_margin: float = 20.0) -> void:
	if not lod_enabled or node == null:
		return

	if near_dist > 0.0:
		node.visibility_range_begin = near_dist
		node.visibility_range_begin_margin = fade_margin
	if far_dist > 0.0:
		node.visibility_range_end = far_dist
		node.visibility_range_end_margin = fade_margin
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## -----------------------------------------------------------------------------
## 4. MATERIAL & SHADER MANAGEMENT (OVERDRAW REDUCTION)
## -----------------------------------------------------------------------------

func get_shared_material(key: String, create_callback: Callable) -> Material:
	if _shared_materials.has(key):
		return _shared_materials[key] as Material
	var mat: Material = create_callback.call() as Material
	_shared_materials[key] = mat
	return mat


func optimize_material_surface(mat: StandardMaterial3D, is_cutout: bool = false, scissor_threshold: float = 0.5) -> void:
	if mat == null:
		return
	if is_cutout:
		# Use alpha scissor instead of alpha blend to avoid transparent queue overdraw
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = scissor_threshold
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS


## -----------------------------------------------------------------------------
## 5. GLOBAL ILLUMINATION (SDFGI, VOXEL_GI, LIGHTMAP, OFF)
## -----------------------------------------------------------------------------

func set_global_illumination_mode(env: Environment, mode: int) -> void:
	current_gi_mode = mode
	if env == null:
		return

	match mode:
		GIMode.OFF:
			env.sdfgi_enabled = false
		GIMode.SDFGI:
			env.sdfgi_enabled = true
			env.sdfgi_use_occlusion = true
			env.sdfgi_bounce_feedback = 0.45
			env.sdfgi_cascades = 4
			env.sdfgi_min_cell_size = 0.4
			env.sdfgi_energy = 0.95
		GIMode.VOXEL_GI:
			env.sdfgi_enabled = false
			# VoxelGI utilizes local VoxelGI nodes and probe volumes
		GIMode.LIGHTMAP:
			env.sdfgi_enabled = false
			# Fallback to high efficiency baked ambient lighting


## -----------------------------------------------------------------------------
## 6. PHYSICS TUNING & COLLISION MASK OPTIMIZATION
## -----------------------------------------------------------------------------

func _setup_physics_tuning() -> void:
	Engine.physics_ticks_per_second = physics_tick_rate
	Engine.max_physics_steps_per_frame = 4


func set_physics_tick_rate(rate: int) -> void:
	physics_tick_rate = clampi(rate, 30, 120)
	Engine.physics_ticks_per_second = physics_tick_rate


func optimize_collision_layers(body: CollisionObject3D, is_player: bool, is_enemy: bool, is_trigger: bool) -> void:
	if body == null:
		return
	# Layer bitmask:
	# 1: World Static / Terrain
	# 2: Player
	# 3: Enemy
	# 4: Pickups / Collectibles
	# 5: Triggers / Areas
	if is_player:
		body.collision_layer = 1 << 1 # Layer 2
		body.collision_mask = (1 << 0) | (1 << 2) | (1 << 3) | (1 << 4) # Collide with world, enemy, pickups, triggers
	elif is_enemy:
		body.collision_layer = 1 << 2 # Layer 3
		body.collision_mask = (1 << 0) | (1 << 1) # Collide with world and player only
	elif is_trigger:
		body.collision_layer = 1 << 4 # Layer 5
		body.collision_mask = 1 << 1 # Detect player only
	else:
		body.collision_layer = 1 << 0 # Layer 1 (World)
		body.collision_mask = 0


## -----------------------------------------------------------------------------
## 7. DYNAMIC LIGHT & SHADOW BUDGETING
## -----------------------------------------------------------------------------

func enforce_light_budget(world: Node) -> void:
	var shadow_count := 0
	for light in world.get_tree().get_nodes_in_group("dynamic_light"):
		if light is Light3D and is_instance_valid(light):
			var l := light as Light3D
			if l.shadow_enabled:
				shadow_count += 1
				if shadow_count > max_shadow_lights:
					l.shadow_enabled = false


## -----------------------------------------------------------------------------
## 8. ANTI-ALIASING & POST-PROCESSING
## -----------------------------------------------------------------------------

func set_anti_aliasing_mode(mode: int) -> void:
	current_aa_mode = mode
	_apply_anti_aliasing()


func _apply_anti_aliasing() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var v_rid := vp.get_viewport_rid()

	match current_aa_mode:
		AAMode.DISABLED:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_DISABLED)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_DISABLED)
			RenderingServer.viewport_set_use_taa(v_rid, false)
		AAMode.FXAA:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_DISABLED)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_FXAA)
			RenderingServer.viewport_set_use_taa(v_rid, false)
		AAMode.TAA:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_DISABLED)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_DISABLED)
			RenderingServer.viewport_set_use_taa(v_rid, true)
		AAMode.MSAA_2X:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_2X)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_DISABLED)
			RenderingServer.viewport_set_use_taa(v_rid, false)
		AAMode.MSAA_4X:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_4X)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_DISABLED)
			RenderingServer.viewport_set_use_taa(v_rid, false)
		AAMode.MSAA_8X:
			RenderingServer.viewport_set_msaa_3d(v_rid, RenderingServer.VIEWPORT_MSAA_8X)
			RenderingServer.viewport_set_screen_space_aa(v_rid, RenderingServer.VIEWPORT_SCREEN_SPACE_AA_DISABLED)
			RenderingServer.viewport_set_use_taa(v_rid, false)


## -----------------------------------------------------------------------------
## 9. MESH COMBINING & MERGING UTILITY
## -----------------------------------------------------------------------------

func merge_static_meshes(parent: Node3D, instances: Array[MeshInstance3D], shared_mat: Material = null) -> MeshInstance3D:
	if instances.is_empty():
		return null

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for inst in instances:
		if inst == null or not is_instance_valid(inst) or inst.mesh == null:
			continue
		var xform := inst.transform
		var m := inst.mesh
		for s in range(m.get_surface_count()):
			var arrays: Array = m.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays.size() > Mesh.ARRAY_NORMAL else PackedVector3Array()
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays.size() > Mesh.ARRAY_TEX_UV else PackedVector2Array()

			for v_idx in range(verts.size()):
				if not uvs.is_empty() and v_idx < uvs.size():
					st.set_uv(uvs[v_idx])
				if not normals.is_empty() and v_idx < normals.size():
					st.set_normal(xform.basis * normals[v_idx])
				st.add_vertex(xform * verts[v_idx])

		inst.queue_free()

	var combined_mesh: ArrayMesh = st.commit()
	var merged_instance := MeshInstance3D.new()
	merged_instance.mesh = combined_mesh
	if shared_mat != null:
		merged_instance.material_override = shared_mat

	parent.add_child(merged_instance)
	return merged_instance
