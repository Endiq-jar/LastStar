extends CanvasLayer
## BetterGI-inspired Graphics, Tech & Automation Engine for LastStar
## Implements core features inspired by babalae/better-genshin-impact:
## 1. Auto-Pick / Proximity Vacuum Looting (F-Fire continuous pickup)
## 2. Auto-Dialogue / Fast-Forward Story Progression
## 3. Streamer Privacy / UID Obfuscation Shield
## 4. 360° Panoramic Spin Assist Macro (Neuvillette Spin)
## 5. HDR-to-SDR Linear-to-sRGB Color Grading Post-Process Shader
## 6. Dynamic Resolution & FSR 1.0 FidelityFX Upscaling
## 7. Frame Rate Uncapper (30, 60, 120, 144, 240, Uncapped)
## 8. Real-Time Hardware & Engine Telemetry Diagnostics Overlay

const TONEMAP_SHADER := preload("res://shaders/post_process/hdr_sdr_tonemap.gdshader")

var _post_process_rect: ColorRect
var _tonemap_material: ShaderMaterial
var _metric_panel: PanelContainer
var _metric_label: Label
var _uid_badge: PanelContainer
var _uid_label: Label
var _auto_pick_timer := 0.0
var _spin_active := false
var _spin_speed := 16.0 # Radians per second

func _ready() -> void:
	self.layer = 90
	_build_post_process()
	_build_uid_privacy_badge()
	_build_metric_overlay()
	_apply_initial_settings()


func _build_post_process() -> void:
	_tonemap_material = ShaderMaterial.new()
	_tonemap_material.shader = TONEMAP_SHADER
	_tonemap_material.set_shader_parameter("exposure", 1.06)
	_tonemap_material.set_shader_parameter("vibrance", 1.15)
	_tonemap_material.set_shader_parameter("contrast", 1.08)
	_tonemap_material.set_shader_parameter("enabled", Game.bettergi_hdr_sdr_tonemap)

	_post_process_rect = ColorRect.new()
	_post_process_rect.name = "HdrSdrPostProcess"
	_post_process_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_process_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_process_rect.material = _tonemap_material
	_post_process_rect.visible = Game.bettergi_hdr_sdr_tonemap
	add_child(_post_process_rect)


func _build_uid_privacy_badge() -> void:
	_uid_badge = PanelContainer.new()
	_uid_badge.name = "UidPrivacyBadge"
	_uid_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_uid_badge.offset_left = -280
	_uid_badge.offset_top = -32
	_uid_badge.offset_right = -12
	_uid_badge.offset_bottom = -8
	_uid_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.85)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.35, 0.55, 0.95, 0.6)
	_uid_badge.add_theme_stylebox_override("panel", sb)

	_uid_label = Label.new()
	_uid_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_uid_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_uid_label.add_theme_font_size_override("font_size", 11)
	_uid_badge.add_child(_uid_label)
	add_child(_uid_badge)
	_update_uid_display()


func _build_metric_overlay() -> void:
	_metric_panel = PanelContainer.new()
	_metric_panel.name = "BetterGIMetricOverlay"
	_metric_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_metric_panel.offset_left = -310
	_metric_panel.offset_top = 64
	_metric_panel.offset_right = -16
	_metric_panel.offset_bottom = 220
	_metric_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.12, 0.92)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.2, 0.75, 0.95, 0.8)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	_metric_panel.add_theme_stylebox_override("panel", sb)

	_metric_label = Label.new()
	_metric_label.add_theme_font_size_override("font_size", 11)
	_metric_label.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	_metric_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metric_panel.add_child(_metric_label)
	add_child(_metric_panel)
	_metric_panel.visible = Game.bettergi_metric_overlay


func _apply_initial_settings() -> void:
	if Game.bettergi_fps_cap > 0:
		Engine.max_fps = Game.bettergi_fps_cap
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = Game.bettergi_fsr_scale
		if Game.bettergi_fsr_scale != 1.0:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


func _input(event: InputEvent) -> void:
	# Key T triggers 360 Spin Macro
	if event is InputEventKey and event.keycode == KEY_T and not event.echo:
		if Game.bettergi_spin_assist:
			_spin_active = event.pressed
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_update_uid_display()
	_handle_spin(delta)
	_handle_auto_pick(delta)
	if _metric_panel.visible:
		_update_telemetry()


func _handle_spin(delta: float) -> void:
	if not _spin_active:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and is_instance_valid(player):
		var cur_yaw: float = float(player.get("_target_yaw"))
		player.set("_target_yaw", cur_yaw + _spin_speed * delta)


func _handle_auto_pick(delta: float) -> void:
	if not Game.bettergi_auto_pick:
		return
	_auto_pick_timer += delta
	if _auto_pick_timer < 0.12:
		return
	_auto_pick_timer = 0.0

	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not is_instance_valid(player):
		return

	var p_pos := player.global_position
	# Auto-pickup dropped items within 6.0m
	if not Game.dropped_items.is_empty():
		var to_collect: Array[String] = []
		for drop_id in Game.dropped_items.keys():
			var item: Dictionary = Game.dropped_items[drop_id]
			var d_pos = item.get("pos")
			if d_pos is Vector3 and p_pos.distance_to(d_pos) <= 6.0:
				to_collect.append(str(drop_id))
		for did in to_collect:
			Game.collect_dropped_item(did)

	# Auto-pickup sigils within 4.5m
	for sigil in get_tree().get_nodes_in_group("sigil"):
		if is_instance_valid(sigil) and not sigil.is_queued_for_deletion():
			if p_pos.distance_to(sigil.global_position) <= 4.5:
				sigil.call("collect", player)


func _update_uid_display() -> void:
	if _uid_label == null:
		return
	if Game.bettergi_streamer_uid_cover:
		_uid_label.text = "✦ PRIVACY SHIELD: UID HIDDEN [STREAMER MODE]"
		_uid_label.add_theme_color_override("font_color", Color(0.4, 0.95, 0.7))
	else:
		_uid_label.text = "UID: 700412895 · Astra Frontier"
		_uid_label.add_theme_color_override("font_color", Color(0.7, 0.75, 0.88))


func _update_telemetry() -> void:
	if _metric_label == null:
		return
	var fps := Engine.get_frames_per_second()
	var frame_ms := 1000.0 / maxf(float(fps), 1.0)
	var draw_calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objects := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	var fsr_txt := "%d%% (FSR 1.0)" % int(Game.bettergi_fsr_scale * 100.0) if Game.bettergi_fsr_scale != 1.0 else "100% Native"

	_metric_label.text = (
		"✦ BETTER-GI PERFORMANCE METRICS ✦\n" +
		"FPS: %d  (%.2f ms)\n" % [fps, frame_ms] +
		"Draw Calls: %d  |  Objects: %d\n" % [draw_calls, objects] +
		"VRAM: %.1f MB  |  Scale: %s\n" % [vram_mb, fsr_txt] +
		"Auto-Pick: %s  |  Spin (T): %s\n" % ["ON" if Game.bettergi_auto_pick else "OFF", "READY" if Game.bettergi_spin_assist else "OFF"] +
		"HDR-SDR: %s  |  FPS Cap: %s" % ["ON" if Game.bettergi_hdr_sdr_tonemap else "OFF", "UNCAPPED" if Game.bettergi_fps_cap == 0 else str(Game.bettergi_fps_cap)]
	)


func set_post_process_enabled(enabled: bool) -> void:
	if _post_process_rect != null:
		_post_process_rect.visible = enabled
	if _tonemap_material != null:
		_tonemap_material.set_shader_parameter("enabled", enabled)


func set_metric_overlay_visible(val: bool) -> void:
	if _metric_panel != null:
		_metric_panel.visible = val
