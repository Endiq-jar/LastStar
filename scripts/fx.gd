extends RefCounted
## Batched, allocation-free combat/VFX helpers.
## Routes sparkles, dust, slash arcs, bursts, shockwaves, pooled flash lights,
## and floating damage numbers through ImmediateBatcher's MultiMesh & dynamic
## GPU vertex buffers (zero per-particle MeshInstance3D / Label3D / material churn).

const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")

static var _pillar_mesh: CylinderMesh


static func _batcher() -> Node:
	return BATCHER.ensure()


static func sparkle(parent: Node, pos: Vector3, color: Color, scale: float = 1.0) -> void:
	if parent == null:
		return
	var b := _batcher()
	if b == null:
		return
	var p := pos + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.4), randf_range(-0.3, 0.3))
	var vel := Vector3(randf_range(-0.6, 0.6), randf_range(0.6, 1.4), randf_range(-0.6, 0.6))
	var c := Color(color.r, color.g, color.b, 0.95)
	b.call("spawn_fx", "orb", p, vel, Vector3.ONE * (0.65 * scale), Vector3.ONE * 0.05, Vector3.ZERO, c, 0.85, 0.0, false)


static func dust_puff(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	var b := _batcher()
	if b == null:
		return
	b.call("spawn_fx", "dust", pos + Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, Vector3(2.4, 1.0, 2.4), Vector3.ZERO, color, 0.45, 0.0, false)


static func slash(parent: Node, pos: Vector3, forward: Vector3, color: Color, combo: int) -> void:
	if parent == null:
		return
	var b := _batcher()
	if b == null:
		return
	var yaw := atan2(-forward.x, -forward.z) if forward.length_squared() > 0.0004 else 0.0
	var tilt := 0.0
	if combo == 1:
		tilt = deg_to_rad(70.0)
	elif combo == 2:
		tilt = deg_to_rad(-45.0)
	var rot := Vector3(PI * 0.5, yaw, tilt)
	var c := Color(color.r, color.g, color.b, 0.9)
	b.call("spawn_fx", "ring", pos, Vector3.ZERO, Vector3(0.45, 0.45, 0.45), Vector3(3.0, 1.2, 1.3), rot, c, 0.34, 0.0, false)


static func element_burst(parent: Node, pos: Vector3, color: Color, _element: int) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, color, 2.4)
	var b := _batcher()
	if b == null:
		return
	var orbs := 5 if Game.quality_tier <= 1 else 8
	var c := Color(color.r, color.g, color.b, 0.95)
	for i in range(orbs):
		var a := TAU * float(i) / float(orbs)
		var vel := Vector3(cos(a), 0.2 + sin(a * 2.0) * 0.2, sin(a)) * 3.6
		b.call("spawn_fx", "orb", pos, vel, Vector3.ONE * 1.4, Vector3.ONE * 0.45, Vector3.ZERO, c, 0.55, 0.0, true)


static func ring_burst(parent: Node, pos: Vector3, color: Color, radius: float) -> void:
	if parent == null:
		return
	var b := _batcher()
	if b == null:
		return
	var c := Color(color.r, color.g, color.b, 0.95)
	b.call("spawn_fx", "ring", pos, Vector3.ZERO, Vector3.ONE * 0.35, Vector3.ONE * (radius / 0.5), Vector3.ZERO, c, 0.46, 0.0, false)


static func sensor_pulse(parent: Node, pos: Vector3) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, Color(0.35, 0.85, 1.0, 0.95), 24.0)
	sparkle(parent, pos + Vector3(0, 1.2, 0), Color(0.4, 0.9, 1.0), 3.0)


static func shockwave(parent: Node, pos: Vector3, color: Color) -> void:
	if parent == null:
		return
	ring_burst(parent, pos, color, 7.0)
	dust_puff(parent, pos, Color(0.9, 0.92, 0.95, 0.5))
	if Game.quality_tier >= 2:
		var b := _batcher()
		if b != null:
			b.call("flash_light", pos + Vector3(0, 0.6, 0), color, 5.0, 9.0, 0.4)


static func ultimate(parent: Node, pos: Vector3, color: Color, _element: int) -> void:
	if parent == null:
		return
	var b := _batcher()
	if Game.quality_tier >= 2 and b != null:
		b.call("flash_light", pos + Vector3(0, 1.5, 0), color, 10.0, 18.0, 1.2)
	if b != null:
		var orb_count := 10 if Game.quality_tier <= 1 else 20
		var c := Color(color.r, color.g, color.b, 1.0)
		for i in range(orb_count):
			var a := TAU * float(i) / float(orb_count)
			var start := pos + Vector3(cos(a) * 0.6, 0.2 + randf() * 2.0, sin(a) * 0.6)
			var radius := 5.0 + randf() * 6.0
			var target := pos + Vector3(cos(a) * radius, randf_range(-0.5, 3.0), sin(a) * radius)
			var s := (1.2 + randf() * 0.7) * 1.4
			b.call("spawn_fx", "orb", start, target - start, Vector3.ONE * s, Vector3.ONE * (s * 0.4), Vector3.ZERO, c, 1.0, 0.0, true)

	if DisplayServer.get_name() == "headless":
		return
	if _pillar_mesh == null:
		_pillar_mesh = CylinderMesh.new()
		_pillar_mesh.top_radius = 1.0
		_pillar_mesh.bottom_radius = 2.8
		_pillar_mesh.height = 18.0
		_pillar_mesh.radial_segments = 12
	var pillar := MeshInstance3D.new()
	pillar.mesh = _pillar_mesh
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	pmat.emission_enabled = true
	pmat.emission = Color(minf(color.r, 0.85), minf(color.g, 0.85), minf(color.b, 0.85))
	pmat.emission_energy_multiplier = 2.5
	pillar.material_override = pmat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pillar.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pillar.position = pos + Vector3(0, 9.0, 0)
	parent.add_child(pillar)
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
	var b := _batcher()
	if b != null:
		b.call("spawn_fx", "hit", pos, Vector3.ZERO, Vector3.ONE, Vector3(2.5, 2.5, 1.0), Vector3.ZERO, color, 0.22, 0.0, false)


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
	if parent == null:
		return
	var b := _batcher()
	if b != null:
		b.call("spawn_damage_text", pos, str(int(round(amount))), color)
