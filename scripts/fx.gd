extends RefCounted
## Lightweight, allocation-friendly combat/VFX helpers.
## Shares geometry caches and caps particle bursts on low-memory devices so
## repeated skill casts never churn GPU buffers or GC.

const MAX_ACTIVE_FX := 48
static var _active_fx := 0

static var _sparkle_mesh: SphereMesh
static var _dust_mesh: CylinderMesh
static var _slash_mesh: TorusMesh
static var _orb_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _pillar_mesh: CylinderMesh
static var _hit_quad: QuadMesh
static var _mat_template: StandardMaterial3D


static func _add(parent: Node, node: Node3D) -> void:
	parent.add_child(node)


static func _begin_fx(node: Node) -> void:
	_active_fx += 1
	node.tree_exiting.connect(func() -> void: _active_fx = maxi(0, _active_fx - 1), CONNECT_ONE_SHOT)


static func _unshaded(color: Color, energy: float = 3.0, additive: bool = false) -> StandardMaterial3D:
	if _mat_template == null:
		_mat_template = StandardMaterial3D.new()
		_mat_template.emission_enabled = true
		_mat_template.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_template.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_template.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_template.no_depth_test = false
	var m := _mat_template.duplicate() as StandardMaterial3D
	m.albedo_color = color
	m.emission = Color(minf(color.r, 0.85), minf(color.g, 0.85), minf(color.b, 0.85))
	m.emission_energy_multiplier = energy
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	return m


static func sparkle(parent: Node, pos: Vector3, color: Color, scale: float = 1.0) -> void:
	if parent == null or _active_fx >= MAX_ACTIVE_FX:
		return
	if _sparkle_mesh == null:
		_sparkle_mesh = SphereMesh.new()
		_sparkle_mesh.radius = 0.05
		_sparkle_mesh.height = 0.1
		_sparkle_mesh.radial_segments = 4
		_sparkle_mesh.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = _sparkle_mesh
	var mat := _unshaded(Color(color.r, color.g, color.b, 0.95), 3.5, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.4), randf_range(-0.3, 0.3))
	mi.scale = Vector3.ONE * scale
	_add(parent, mi)
	_begin_fx(mi)

	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "position", mi.position + Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.4), randf_range(-0.6, 0.6)), 0.85)
	tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.85)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.85)
	tw.chain().tween_callback(mi.queue_free)


static func dust_puff(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null or _active_fx >= MAX_ACTIVE_FX:
		return
	if _dust_mesh == null:
		_dust_mesh = CylinderMesh.new()
		_dust_mesh.top_radius = 0.55
		_dust_mesh.bottom_radius = 0.75
		_dust_mesh.height = 0.18
		_dust_mesh.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = _dust_mesh
	var mat := _unshaded(color, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0, 0.08, 0)
	_add(parent, mi)
	_begin_fx(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(2.4, 1.0, 2.4), 0.45)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)


static func slash(parent: Node, pos: Vector3, forward: Vector3, color: Color, combo: int) -> void:
	if parent == null:
		return
	if _slash_mesh == null:
		_slash_mesh = TorusMesh.new()
		_slash_mesh.inner_radius = 0.55
		_slash_mesh.outer_radius = 1.15
		_slash_mesh.rings = 14
		_slash_mesh.ring_segments = 4
	var root := Node3D.new()
	root.position = pos
	if forward.length() > 0.01:
		root.look_at(pos + forward, Vector3.UP)
	_add(parent, root)
	_begin_fx(root)

	var mi := MeshInstance3D.new()
	mi.mesh = _slash_mesh
	var mat := _unshaded(Color(color.r, color.g, color.b, 0.9), 2.6, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(90, 0, 0)
	if combo == 1:
		mi.rotation_degrees = Vector3(90, 0, 70)
	elif combo == 2:
		mi.rotation_degrees = Vector3(90, 0, -45)
	root.add_child(mi)
	root.scale = Vector3(0.35, 0.35, 0.35)

	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "scale", Vector3.ONE, 0.12)
	tw.tween_property(root, "scale:x", 3.2, 0.22).set_delay(0.1)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.32).set_delay(0.06)
	tw.chain().tween_callback(root.queue_free)


static func element_burst(parent: Node, pos: Vector3, color: Color, _element: int) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, color, 2.4)
	if _orb_mesh == null:
		_orb_mesh = SphereMesh.new()
		_orb_mesh.radius = 0.13
		_orb_mesh.height = 0.26
		_orb_mesh.radial_segments = 6
		_orb_mesh.rings = 3
	var orbs := 5 if Game.quality_tier <= 1 else 8
	for i in range(orbs):
		if _active_fx >= MAX_ACTIVE_FX:
			break
		var a := TAU * float(i) / float(orbs)
		var orb := MeshInstance3D.new()
		orb.mesh = _orb_mesh
		var mat := _unshaded(Color(color.r, color.g, color.b, 0.95), 4.0, true)
		orb.material_override = mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.position = pos
		_add(parent, orb)
		_begin_fx(orb)
		var target := pos + Vector3(cos(a), 0.2 + sin(a * 2.0) * 0.2, sin(a)) * 3.6
		var tw := orb.create_tween()
		tw.set_parallel(true)
		tw.tween_property(orb, "position", target, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
		tw.chain().tween_callback(orb.queue_free)


static func ring_burst(parent: Node, pos: Vector3, color: Color, radius: float) -> void:
	if parent == null or _active_fx >= MAX_ACTIVE_FX + 8:
		return
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.35
		_ring_mesh.outer_radius = 0.5
		_ring_mesh.rings = 16
		_ring_mesh.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh
	var mat := _unshaded(Color(color.r, color.g, color.b, 0.95), 3.0, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	_add(parent, mi)
	_begin_fx(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * (radius / 0.5), 0.42)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)


static func shockwave(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, color, 7.0)
	dust_puff(parent, pos, Color(0.9, 0.92, 0.95, 0.5))
	if Game.quality_tier >= 2:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 5.0
		light.omni_range = 9.0
		light.shadow_enabled = false
		light.position = pos + Vector3(0, 0.6, 0)
		_add(parent, light)
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", 0.0, 0.4)
		tw.tween_callback(light.queue_free)


static func ultimate(parent: Node, pos: Vector3, color: Color, _element: int) -> void:
	if parent == null:
		return
	if _orb_mesh == null:
		_orb_mesh = SphereMesh.new()
		_orb_mesh.radius = 0.13
		_orb_mesh.height = 0.26
		_orb_mesh.radial_segments = 6
		_orb_mesh.rings = 3
	if _pillar_mesh == null:
		_pillar_mesh = CylinderMesh.new()
		_pillar_mesh.top_radius = 1.0
		_pillar_mesh.bottom_radius = 2.8
		_pillar_mesh.height = 18.0
		_pillar_mesh.radial_segments = 12
	if Game.quality_tier >= 2:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 10.0
		light.omni_range = 18.0
		light.shadow_enabled = false
		light.position = pos + Vector3(0, 1.5, 0)
		_add(parent, light)
		var tw := light.create_tween()
		tw.tween_property(light, "light_energy", 0.0, 1.2)
		tw.tween_callback(light.queue_free)

	var orb_count := 10 if Game.quality_tier <= 1 else 20
	for i in range(orb_count):
		var a := TAU * float(i) / float(orb_count)
		var orb := MeshInstance3D.new()
		orb.mesh = _orb_mesh
		var s := 1.2 + randf() * 0.7
		orb.scale = Vector3.ONE * s
		var mat := _unshaded(Color(color.r, color.g, color.b, 1.0), 5.0, true)
		orb.material_override = mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.position = pos + Vector3(cos(a) * 0.6, 0.2 + randf() * 2.0, sin(a) * 0.6)
		_add(parent, orb)
		_begin_fx(orb)
		var radius := 5.0 + randf() * 6.0
		var target := pos + Vector3(cos(a) * radius, randf_range(-0.5, 3.0), sin(a) * radius)
		var ot := orb.create_tween()
		ot.set_parallel(true)
		ot.tween_property(orb, "position", target, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ot.tween_property(mat, "albedo_color:a", 0.0, 1.1)
		ot.chain().tween_callback(orb.queue_free)

	var pillar := MeshInstance3D.new()
	pillar.mesh = _pillar_mesh
	var pmat := _unshaded(Color(color.r, color.g, color.b, 0.55), 2.5, true)
	pillar.material_override = pmat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.position = pos + Vector3(0, 9.0, 0)
	_add(parent, pillar)
	_begin_fx(pillar)
	var pt := pillar.create_tween()
	pt.set_parallel(true)
	pt.tween_property(pillar, "scale", Vector3(0.2, 1.0, 0.2), 0.9)
	pt.tween_property(pmat, "albedo_color:a", 0.0, 1.0)
	pt.chain().tween_callback(pillar.queue_free)


static func hit_flash(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	var count := 2 if Game.quality_tier <= 1 else 4
	for i in range(count):
		sparkle(parent, pos, color, 1.4)
	if _hit_quad == null:
		_hit_quad = QuadMesh.new()
		_hit_quad.size = Vector2(0.6, 0.6)
	var mi := MeshInstance3D.new()
	mi.mesh = _hit_quad
	var mat := _unshaded(color, 4.0, true)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	_add(parent, mi)
	_begin_fx(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(2.5, 2.5, 1.0), 0.2)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.chain().tween_callback(mi.queue_free)


static func heal_burst(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, color, 3.4)
	var count := 3 if Game.quality_tier <= 1 else 5
	for i in range(count):
		sparkle(parent, pos + Vector3(randf_range(-0.8, 0.8), randf_range(0.2, 1.6), randf_range(-0.8, 0.8)), color, 1.6)


static func seed_sparkle(parent: Node, pos: Vector3, color: Color) -> void:
	sparkle(parent, pos, color, 0.7)


static func elemental_damage_number(parent: Node, pos: Vector3, amount: float, color: Color) -> void:
	if parent == null or _active_fx >= MAX_ACTIVE_FX + 8:
		return
	var label := Label3D.new()
	label.text = str(int(round(amount)))
	label.modulate = color
	label.outline_modulate = Color(0.05, 0.05, 0.1, 0.9)
	label.outline_size = 12
	label.font_size = 96
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = pos
	_add(parent, label)
	_begin_fx(label)
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position", pos + Vector3(randf_range(-0.4, 0.4), 1.6, 0), 0.7)
	tw.tween_property(label, "modulate:a", 0.0, 0.8)
	tw.chain().tween_callback(label.queue_free)
