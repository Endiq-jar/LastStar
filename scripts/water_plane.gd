extends Node3D
## The world's water: one surface at sea level, covering everything below it.
## Uses a single 48x48 mesh with analytical anime depth shading, shoreline foam,
## caustic webs, and smooth specular glints (zero per-frame Tween sparkles).

@export var size: float = 10000.0


func _ready() -> void:
	var level := Game.water_level
	var span := size
	if Game.world_size > 0.0:
		span = maxf(size, Game.world_size)

	var mi := MeshInstance3D.new()
	mi.name = "WaterSurface"
	var plane := PlaneMesh.new()
	plane.size = Vector2(span, span)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	mi.mesh = plane
	mi.position = Vector3(0.0, level + 0.35, 0.0)

	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water/water_anime.gdshader")
	mat.set_shader_parameter("shallow_color", Color(0.28, 0.85, 0.86))
	mat.set_shader_parameter("mid_color", Color(0.08, 0.48, 0.78))
	mat.set_shader_parameter("deep_color", Color(0.02, 0.16, 0.42))
	mat.set_shader_parameter("sky_reflect_color", Color(0.62, 0.86, 0.99))
	mat.set_shader_parameter("foam_color", Color(0.95, 0.99, 1.0))
	mat.set_shader_parameter("wave_scale", 0.11)
	mat.set_shader_parameter("wave_speed", 0.55)
	mat.set_shader_parameter("wave_height", 0.05)
	mat.set_shader_parameter("opacity", 0.86)
	mat.set_shader_parameter("lake_center", Game.lake_center)
	mat.set_shader_parameter("lake_radius", Game.lake_radius)
	mat.set_shader_parameter("river_reach", 26.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
