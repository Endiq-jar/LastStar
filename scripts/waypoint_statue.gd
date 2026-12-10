extends Area3D
## Waypoint statue ("Teleport Statue" stand-in). Touch to heal the party, set
## the respawn checkpoint and open its wings with a light burst.

@export var statue_name: String = "Starlit Waypoint"

const FX := preload("res://scripts/fx.gd")

var _activated := false
var _time := 0.0
var _wings: Array[Node3D] = []
var _crystal: MeshInstance3D
## Set by the entity culler while the player cannot see this statue.
var _view_culled := false

static var _stone_mat: ShaderMaterial
static var _glow_mat: StandardMaterial3D
static var _wing_mat: StandardMaterial3D
static var _plinth_mesh: CylinderMesh
static var _spire_mesh: CylinderMesh
static var _octa_mesh: SphereMesh
static var _wing_mesh: QuadMesh
static var _plinth_col: CylinderShape3D
static var _spire_col: CylinderShape3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = false
	add_to_group("waypoint")

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 3.4
	shape.shape = sphere
	shape.position.y = 1.0
	add_child(shape)

	if _stone_mat == null:
		_stone_mat = ShaderMaterial.new()
		_stone_mat.shader = load("res://shaders/character/anime_toon.gdshader")
		_stone_mat.set_shader_parameter("albedo_color", Color(0.52, 0.55, 0.62))
		_stone_mat.set_shader_parameter("shadow_tint", Color(0.6, 0.66, 0.95))
		_stone_mat.set_shader_parameter("rim_strength", 0.4)
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_mat.emission_enabled = true
		_glow_mat.emission = Color(0.38, 0.72, 0.95)
		_glow_mat.emission_energy_multiplier = 1.4
		_glow_mat.albedo_color = Color(0.50, 0.76, 0.95)
		_wing_mat = StandardMaterial3D.new()
		_wing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wing_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wing_mat.albedo_color = Color(0.45, 0.72, 0.90, 0.38)
		_wing_mat.emission_enabled = true
		_wing_mat.emission = Color(0.34, 0.62, 0.85)
		_wing_mat.emission_energy_multiplier = 1.6
		_wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_plinth_mesh = CylinderMesh.new()
		_plinth_mesh.top_radius = 1.5
		_plinth_mesh.bottom_radius = 1.9
		_plinth_mesh.height = 0.6
		_plinth_mesh.radial_segments = 6
		_spire_mesh = CylinderMesh.new()
		_spire_mesh.top_radius = 0.28
		_spire_mesh.bottom_radius = 0.75
		_spire_mesh.height = 4.2
		_spire_mesh.radial_segments = 6
		_octa_mesh = SphereMesh.new()
		_octa_mesh.radius = 0.42
		_octa_mesh.height = 0.9
		_octa_mesh.radial_segments = 4
		_octa_mesh.rings = 2
		_wing_mesh = QuadMesh.new()
		_wing_mesh.size = Vector2(2.6, 1.5)
		_plinth_col = CylinderShape3D.new()
		_plinth_col.radius = 1.75
		_plinth_col.height = 0.6
		_spire_col = CylinderShape3D.new()
		_spire_col.radius = 0.68
		_spire_col.height = 4.2

	# Solid stone statue body inside the 3.4 m healing trigger.
	var solid := StaticBody3D.new()
	solid.name = "StatueSolidBody"
	solid.collision_layer = 1
	solid.collision_mask = 0
	var pcol := CollisionShape3D.new()
	pcol.shape = _plinth_col
	pcol.position.y = 0.3
	solid.add_child(pcol)
	var scol := CollisionShape3D.new()
	scol.shape = _spire_col
	scol.position.y = 2.4
	solid.add_child(scol)
	add_child(solid)

	# Plinth
	var base := MeshInstance3D.new()
	base.mesh = _plinth_mesh
	base.material_override = _stone_mat
	base.position.y = 0.3
	base.visibility_range_end = 280.0
	base.visibility_range_end_margin = 25.0
	base.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(base)

	# Tapered spire
	var spire := MeshInstance3D.new()
	spire.mesh = _spire_mesh
	spire.material_override = _stone_mat
	spire.position.y = 2.4
	spire.visibility_range_end = 280.0
	spire.visibility_range_end_margin = 25.0
	spire.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(spire)

	if Game.opt_suite != null:
		Game.opt_suite.call("register_box_occluder", self, Vector3(0.0, 2.5, 0.0), Vector3(2.5, 5.0, 2.5))

	# Floating element crystal
	_crystal = MeshInstance3D.new()
	_crystal.mesh = _octa_mesh
	_crystal.material_override = _glow_mat
	_crystal.position.y = 5.0
	_crystal.visibility_range_end = 150.0
	_crystal.visibility_range_end_margin = 15.0
	_crystal.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crystal)

	# Folded wings that open on activation.
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.3 * side, 3.2, 0)
		pivot.rotation_degrees = Vector3(0, 0, -70.0 * side)
		add_child(pivot)
		var wing := MeshInstance3D.new()
		wing.mesh = _wing_mesh
		wing.material_override = _wing_mat
		wing.visibility_range_end = 120.0
		wing.visibility_range_end_margin = 15.0
		wing.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing.position = Vector3(1.3 * side, 0.0, 0.0)
		pivot.add_child(wing)
		_wings.append(pivot)

	# No point light. Same reasoning as the sigils, slimes and campfires: this
	# renderer has no clustered lighting, so a 9 m OmniLight on every waypoint is
	# charged per pixel across everything it overlaps. The activated crystal below
	# is emissive and unshaded, which is what actually reads as "lit".

	var label := Label3D.new()
	label.text = "✦  %s  ✦\n[Teleport Waypoint]" % statue_name
	label.font_size = 80
	label.pixel_size = 0.0055
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.outline_size = 14
	label.position.y = 6.2
	label.modulate = Color(0.38, 0.88, 1.0, 0.95)
	add_child(label)

	if Game.waypoints_seen.has(statue_name):
		_activated = true
		for wing in _wings:
			wing.rotation.z = deg_to_rad(-22.0 * signf(wing.rotation.z))
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if _crystal:
		_crystal.rotation.y += delta * 0.9
		_crystal.position.y = 5.0 + sin(_time * 1.6) * 0.16



## Called by the entity culler when the statue is behind geometry. Hiding the
## whole Area3D removes the plinth, spire, wings and label from the renderer;
## collision and the body_entered pickup are untouched because visibility is a
## drawing property, not a physics one.
func set_view_culled(hidden: bool) -> void:
	if _view_culled == hidden:
		return
	_view_culled = hidden
	visible = not hidden
	set_process(not hidden)


func is_view_culled() -> bool:
	return _view_culled


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	if not _activated:
		_activated = true
		for w in _wings:
			var tw := w.create_tween()
			tw.tween_property(w, "rotation:z", deg_to_rad(-22.0 * signf(w.rotation.z)), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Game.activate_waypoint(statue_name, global_position + Vector3(0, 1.0, 0))
	var amb := get_tree().get_first_node_in_group("ambience")
	if amb and amb.has_method("play_waypoint"):
		amb.play_waypoint()
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(body):
		FX.heal_burst(get_parent(), global_position + Vector3(0, 1.2, 0), Color(0.55, 0.9, 1.0))
