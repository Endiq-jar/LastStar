extends Control
## Interactive World Map dialog for Elaris.
## Displays the entire realm with distinct regional biome coloring (including snow,
## savanna, taiga, tidal, and fantasy), waterbodies (central lake, river, ponds),
## all 14 settlements, waypoints, hollows/seals, and live player tracking.

signal closed

const UI := preload("res://scripts/ui_style.gd")
const SETTLEMENT_DATA := preload("res://scripts/settlement_data.gd")
const RPGAudioScript := preload("res://scripts/rpg_audio.gd")

# Region definitions with distinctive colors (Snow, Desert, Valley, etc.)
const REGION_ZONES := [
	{
		"id": "frostmere",
		"name": "Frostmere Peaks",
		"biome": "Snow & Ice Tundra",
		"pos": Vector2(-800.0, -930.0),
		"radius": 460.0,
		"color": Color(0.88, 0.94, 1.0, 0.82),
		"border_color": Color(0.72, 0.86, 0.98),
		"lore": "Snowbound mountain trails where winter guides navigate blizzards and glacial hollows.",
		"chime": "snow_chime"
	},
	{
		"id": "suncrest",
		"name": "Suncrest Highland",
		"biome": "Savanna & Sunlit Crags",
		"pos": Vector2(1020.0, -740.0),
		"radius": 480.0,
		"color": Color(0.92, 0.78, 0.46, 0.78),
		"border_color": Color(0.96, 0.84, 0.55),
		"lore": "Golden plateaus and ancient trade routes guarded by caravan scouts and soaring sentinels.",
		"chime": "savanna_chime"
	},
	{
		"id": "ashvale",
		"name": "Ashvale Valley",
		"biome": "Verdant Glade & Meadow",
		"pos": Vector2(36.0, 40.0),
		"radius": 340.0,
		"color": Color(0.38, 0.72, 0.46, 0.75),
		"border_color": Color(0.55, 0.88, 0.60),
		"lore": "The tranquil founding hearth where the first lamps are kept lit for weary travellers.",
		"chime": "valley_chime"
	},
	{
		"id": "tidefall",
		"name": "Tidefall Coast",
		"biome": "Coastal Shallows & Reefs",
		"pos": Vector2(610.0, 390.0),
		"radius": 380.0,
		"color": Color(0.28, 0.62, 0.86, 0.78),
		"border_color": Color(0.45, 0.78, 0.98),
		"lore": "Waves carrying ancient remnants, bells beneath the waterline, and seafarer docks.",
		"chime": "coastal_chime"
	},
	{
		"id": "glassheaven",
		"name": "Glassheaven Spire",
		"biome": "Prismatic Crystal Glade",
		"pos": Vector2(-720.0, 280.0),
		"radius": 390.0,
		"color": Color(0.75, 0.58, 0.92, 0.76),
		"border_color": Color(0.88, 0.75, 0.98),
		"lore": "Shimmering quartz and crystal ateliers that refract starlight into living melodies.",
		"chime": "crystal_chime"
	},
	{
		"id": "orchard",
		"name": "Whispering Orchard",
		"biome": "Ancient Lush Woodlands",
		"pos": Vector2(-1110.0, 620.0),
		"radius": 400.0,
		"color": Color(0.26, 0.58, 0.32, 0.80),
		"border_color": Color(0.42, 0.75, 0.46),
		"lore": "Towering primeval trees sheltering old roots and secret refuges from the Silence.",
		"chime": "forest_chime"
	},
	{
		"id": "capital",
		"name": "Elaris Capital",
		"biome": "Imperial Plains & Bastions",
		"pos": Vector2(390.0, -440.0),
		"radius": 420.0,
		"color": Color(0.42, 0.50, 0.78, 0.80),
		"border_color": Color(0.60, 0.70, 0.95),
		"lore": "The high fortress and headquarters of the Star Guard, overseeing the realm's seals.",
		"chime": "capital_chime"
	},
	{
		"id": "ravenhold",
		"name": "Ravenhold Fortress",
		"biome": "Granite Citadel & Pass",
		"pos": Vector2(1300.0, 450.0),
		"radius": 420.0,
		"color": Color(0.42, 0.44, 0.52, 0.80),
		"border_color": Color(0.62, 0.65, 0.75),
		"lore": "Formidable battlements and bells that stood as the rear guard against the Silence.",
		"chime": "fortress_chime"
	},
	{
		"id": "duskhaven",
		"name": "Duskhaven March",
		"biome": "Twilight Pines & Heath",
		"pos": Vector2(-1400.0, -300.0),
		"radius": 420.0,
		"color": Color(0.55, 0.38, 0.58, 0.78),
		"border_color": Color(0.75, 0.55, 0.78),
		"lore": "Perpetual twilight where lanterns line the mist to guide travellers from the dark.",
		"chime": "twilight_chime"
	},
	{
		"id": "deep",
		"name": "The Deep Quarry",
		"biome": "Subterranean Descent",
		"pos": Vector2(1500.0, -1150.0),
		"radius": 440.0,
		"color": Color(0.58, 0.38, 0.28, 0.80),
		"border_color": Color(0.82, 0.55, 0.42),
		"lore": "Colossal builder passages descending toward the ancient bedrock maintenance roads.",
		"chime": "deep_chime"
	},
	{
		"id": "starfall",
		"name": "Starfall Haven",
		"biome": "Cosmic Meteor Basin",
		"pos": Vector2(450.0, 1400.0),
		"radius": 420.0,
		"color": Color(0.48, 0.38, 0.75, 0.80),
		"border_color": Color(0.70, 0.58, 0.95),
		"lore": "A tranquil haven centered around a fallen celestial star whose radiance never fades.",
		"chime": "starfall_chime"
	},
	{
		"id": "evergloom",
		"name": "Evergloom Marshes",
		"biome": "Misty Wetland & Mire",
		"pos": Vector2(-1450.0, 1200.0),
		"radius": 440.0,
		"color": Color(0.26, 0.45, 0.46, 0.80),
		"border_color": Color(0.45, 0.65, 0.65),
		"lore": "Abandoned streets, winding waters and hollow tracks preserved under perpetual fog.",
		"chime": "evergloom_chime"
	},
	{
		"id": "aetheris",
		"name": "Aetheris Plateau",
		"biome": "Celestial Sky Terrace",
		"pos": Vector2(1450.0, 1300.0),
		"radius": 440.0,
		"color": Color(0.88, 0.80, 0.52, 0.80),
		"border_color": Color(0.98, 0.92, 0.72),
		"lore": "High archive spires keeping the eternal records and the gate to the Last Seal.",
		"chime": "aetheris_chime"
	},
	{
		"id": "lunareth",
		"name": "Lunareth Archives",
		"biome": "Scholar Hills & Grove",
		"pos": Vector2(-390.0, -560.0),
		"radius": 360.0,
		"color": Color(0.45, 0.40, 0.70, 0.78),
		"border_color": Color(0.68, 0.62, 0.92),
		"lore": "Historic library where scholars study Wander tomes and the memory echoes of Elaris.",
		"chime": "crystal_chime"
	}
]

const WATER_PONDS := [
	{"name": "Whispering Pool", "pos": Vector2(-360.0, 300.0), "radius": 34.0},
	{"name": "Suncrest Oasis", "pos": Vector2(520.0, -260.0), "radius": 26.0},
	{"name": "Lunareth Spring", "pos": Vector2(-150.0, -520.0), "radius": 30.0},
	{"name": "Tidefall Inlet", "pos": Vector2(760.0, 480.0), "radius": 40.0},
	{"name": "Glass Basin", "pos": Vector2(-640.0, -140.0), "radius": 22.0},
	{"name": "High Glade Mere", "pos": Vector2(240.0, 640.0), "radius": 30.0}
]

const WAYPOINTS := [
	{"name": "Starlit Shore", "pos": Vector2(0.0, 0.0), "lore": "Ancient stone statue honoring travellers arriving at the valley."},
	{"name": "Windrise Lookout", "pos": Vector2(-620.0, -380.0), "lore": "High overlook overlooking the pass toward Lunareth."},
	{"name": "Jadewater Glade", "pos": Vector2(250.0, 300.0), "lore": "Tranquil grove beside the central lake channel."}
]

const STORY_HOLlOWS := [
	{"id": "ashvale", "name": "Ashvale Hollow", "pos": Vector2(36.0, 18.0), "lore": "The breach where the lost patrol made their final stand."},
	{"id": "vault", "name": "Memory Vault", "pos": Vector2(-390.0, -582.0), "lore": "The oldest archive describing seven shields, not seven prisons."},
	{"id": "roost", "name": "Suncrest Roost", "pos": Vector2(1020.0, -762.0), "lore": "Mountain roost where the dragon sentinel watches the caravan routes."},
	{"id": "finale", "name": "The Last Seal", "pos": Vector2(1450.0, 1278.0), "lore": "The subterranean abyss where the Keeper tends the foundation of Elaris."}
]

var _pan_offset := Vector2.ZERO
var _zoom := 1.0
const ZOOM_MIN := 0.55
const ZOOM_MAX := 2.60
const WORLD_RADIUS := 2050.0

var _is_dragging := false
var _drag_start_mouse := Vector2.ZERO
var _drag_start_pan := Vector2.ZERO

var _show_settlements := true
var _show_waters := true
var _show_waypoints := true
var _show_hollows := true
var _show_regions := true

var _map_viewport: Control
var _info_card: PanelContainer
var _info_title: Label
var _info_desc: Label
var _info_extra: Label
var _subtitle_label: Label
var _hovered_target: Dictionary = {}
var _selected_target: Dictionary = {}


func _ready() -> void:
	name = "WorldMapDialog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func open_map() -> void:
	visible = true
	_selected_target = {}
	_hovered_target = {}
	_center_on_player()
	_update_subtitle()
	if _map_viewport != null:
		_map_viewport.queue_redraw()
	RPGAudioScript.play("map_open")


func close_map() -> void:
	if not visible:
		return
	visible = false
	RPGAudioScript.play("map_close")
	closed.emit()


func _build_ui() -> void:
	# Fullscreen dimmer backdrop
	var dimmer := ColorRect.new()
	dimmer.color = Color(0.02, 0.02, 0.05, 0.82)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dimmer)

	# Main medium-sized dialog container (centered)
	var panel := PanelContainer.new()
	panel.name = "MapDialogPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -440.0
	panel.offset_top = -300.0
	panel.offset_right = 440.0
	panel.offset_bottom = 300.0
	panel.custom_minimum_size = Vector2(880, 600)
	panel.add_theme_stylebox_override("panel", UI.panel(16.0, 0.96))
	add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	# Top Bar: Title, coordinates, zoom buttons, close
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	layout.add_child(top_bar)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = "✦  WORLD MAP · ELARIS  ✦"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", UI.ACCENT)
	title_box.add_child(title_lbl)

	_subtitle_label = Label.new()
	_subtitle_label.text = "Drag to pan · Scroll to zoom · Click locations for details"
	_subtitle_label.add_theme_font_size_override("font_size", 12)
	_subtitle_label.add_theme_color_override("font_color", Color(0.72, 0.74, 0.86, 0.85))
	title_box.add_child(_subtitle_label)

	var center_btn := Button.new()
	center_btn.text = "⌖ Focus Player"
	center_btn.tooltip_text = "Center map on current player location"
	UI.button(center_btn, false, true)
	center_btn.pressed.connect(_on_center_pressed)
	top_bar.add_child(center_btn)

	var zoom_in_btn := Button.new()
	zoom_in_btn.text = "＋"
	zoom_in_btn.tooltip_text = "Zoom in"
	zoom_in_btn.custom_minimum_size = Vector2(36, 36)
	UI.button(zoom_in_btn, false, true)
	zoom_in_btn.pressed.connect(_zoom_in)
	top_bar.add_child(zoom_in_btn)

	var zoom_out_btn := Button.new()
	zoom_out_btn.text = "－"
	zoom_out_btn.tooltip_text = "Zoom out"
	zoom_out_btn.custom_minimum_size = Vector2(36, 36)
	UI.button(zoom_out_btn, false, true)
	zoom_out_btn.pressed.connect(_zoom_out)
	top_bar.add_child(zoom_out_btn)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.tooltip_text = "Close Map (ESC)"
	close_btn.custom_minimum_size = Vector2(38, 36)
	UI.button(close_btn, false, true)
	close_btn.pressed.connect(close_map)
	top_bar.add_child(close_btn)

	# Interactive Map Canvas Viewport
	var map_container := PanelContainer.new()
	map_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_container.clip_contents = true
	var map_bg := StyleBoxFlat.new()
	map_bg.bg_color = Color(0.06, 0.07, 0.12, 1.0)
	map_bg.border_color = Color(0.24, 0.28, 0.44, 0.8)
	map_bg.set_border_width_all(1)
	map_bg.set_corner_radius_all(6)
	map_container.add_theme_stylebox_override("panel", map_bg)
	layout.add_child(map_container)

	_map_viewport = Control.new()
	_map_viewport.name = "MapCanvas"
	_map_viewport.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_viewport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_viewport.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_viewport.draw.connect(_draw_map_contents)
	_map_viewport.gui_input.connect(_on_map_gui_input)
	map_container.add_child(_map_viewport)

	# Floating Detail Info Card (shows selected or hovered item)
	_info_card = PanelContainer.new()
	_info_card.name = "InfoCard"
	_info_card.visible = false
	_info_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_card.add_theme_stylebox_override("panel", UI.panel(12.0, 0.94))
	_info_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_info_card.offset_left = 16.0
	_info_card.offset_top = 16.0
	_info_card.offset_right = 320.0
	_info_card.offset_bottom = 140.0
	map_container.add_child(_info_card)

	var ic_layout := VBoxContainer.new()
	ic_layout.add_theme_constant_override("separation", 4)
	_info_card.add_child(ic_layout)

	_info_title = Label.new()
	_info_title.add_theme_font_size_override("font_size", 15)
	_info_title.add_theme_color_override("font_color", UI.ACCENT)
	ic_layout.add_child(_info_title)

	_info_desc = Label.new()
	_info_desc.add_theme_font_size_override("font_size", 12)
	_info_desc.add_theme_color_override("font_color", UI.TEXT)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ic_layout.add_child(_info_desc)

	_info_extra = Label.new()
	_info_extra.add_theme_font_size_override("font_size", 11)
	_info_extra.add_theme_color_override("font_color", Color(0.65, 0.72, 0.88))
	ic_layout.add_child(_info_extra)

	# Bottom Filter / Legend Bar
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 8)
	layout.add_child(bottom_bar)

	var leg_lbl := Label.new()
	leg_lbl.text = "Layers:"
	leg_lbl.add_theme_font_size_override("font_size", 12)
	leg_lbl.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
	bottom_bar.add_child(leg_lbl)

	_add_filter_check(bottom_bar, "Regions", _show_regions, _on_toggle_regions)
	_add_filter_check(bottom_bar, "Settlements", _show_settlements, _on_toggle_settlements)
	_add_filter_check(bottom_bar, "Waters", _show_waters, _on_toggle_waters)
	_add_filter_check(bottom_bar, "Waypoints", _show_waypoints, _on_toggle_waypoints)
	_add_filter_check(bottom_bar, "Hollows", _show_hollows, _on_toggle_hollows)


func _on_toggle_regions(pressed: bool) -> void:
	_show_regions = pressed
	_map_viewport.queue_redraw()


func _on_toggle_settlements(pressed: bool) -> void:
	_show_settlements = pressed
	_map_viewport.queue_redraw()


func _on_toggle_waters(pressed: bool) -> void:
	_show_waters = pressed
	_map_viewport.queue_redraw()


func _on_toggle_waypoints(pressed: bool) -> void:
	_show_waypoints = pressed
	_map_viewport.queue_redraw()


func _on_toggle_hollows(pressed: bool) -> void:
	_show_hollows = pressed
	_map_viewport.queue_redraw()


func _add_filter_check(parent: Node, label: String, initial_val: bool, callback: Callable) -> void:
	var btn := CheckBox.new()
	btn.text = label
	btn.button_pressed = initial_val
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.9, 0.92, 0.98))
	btn.toggled.connect(_on_filter_toggled.bind(callback))
	parent.add_child(btn)


func _on_filter_toggled(pressed_val: bool, callback: Callable) -> void:
	RPGAudioScript.play("filter_toggle")
	callback.call(pressed_val)


func _on_center_pressed() -> void:
	_center_on_player()
	RPGAudioScript.play("player_focus")


func _center_on_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
	if player != null and is_instance_valid(player):
		_pan_offset = -Vector2(player.global_position.x, player.global_position.z)
	else:
		_pan_offset = Vector2.ZERO
	if _map_viewport != null:
		_map_viewport.queue_redraw()


func _zoom_in() -> void:
	_zoom = clampf(_zoom * 1.25, ZOOM_MIN, ZOOM_MAX)
	RPGAudioScript.play("zoom_in")
	if _map_viewport != null:
		_map_viewport.queue_redraw()


func _zoom_out() -> void:
	_zoom = clampf(_zoom / 1.25, ZOOM_MIN, ZOOM_MAX)
	RPGAudioScript.play("zoom_out")
	if _map_viewport != null:
		_map_viewport.queue_redraw()


func _update_subtitle() -> void:
	if _subtitle_label == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
	if player != null and is_instance_valid(player):
		var p2 := Vector2(player.global_position.x, player.global_position.z)
		var region_name := _get_region_at(p2)
		_subtitle_label.text = "Player Location: %s (X: %dm, Z: %dm) · Zoom: %.1f×" % [region_name, int(p2.x), int(p2.y), _zoom]
	else:
		_subtitle_label.text = "Realm of Elaris · Zoom: %.1f×" % _zoom


func _get_region_at(world_pos: Vector2) -> String:
	for r in REGION_ZONES:
		var center: Vector2 = r["pos"]
		var radius: float = float(r["radius"])
		if world_pos.distance_to(center) <= radius:
			return str(r["name"])
	return "Open Meadow"


# Coordinate translation
func _world_to_canvas(world_pos: Vector2) -> Vector2:
	if _map_viewport == null:
		return Vector2.ZERO
	var center := _map_viewport.size * 0.5
	var scale_factor: float = (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
	var shifted := world_pos + _pan_offset
	return center + shifted * scale_factor


func _canvas_to_world(canvas_pos: Vector2) -> Vector2:
	if _map_viewport == null:
		return Vector2.ZERO
	var center := _map_viewport.size * 0.5
	var scale_factor: float = (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
	if is_zero_approx(scale_factor):
		return Vector2.ZERO
	return ((canvas_pos - center) / scale_factor) - _pan_offset


# Rendering
func _draw_map_contents() -> void:
	if _map_viewport == null:
		return
	var size := _map_viewport.size
	var center := size * 0.5

	# Subtle grid lines
	var step := 500.0
	for gx in range(-2000, 2001, int(step)):
		var start := _world_to_canvas(Vector2(float(gx), -2000.0))
		var end := _world_to_canvas(Vector2(float(gx), 2000.0))
		_map_viewport.draw_line(start, end, Color(0.14, 0.18, 0.28, 0.35), 1.0)
	for gz in range(-2000, 2001, int(step)):
		var start := _world_to_canvas(Vector2(-2000.0, float(gz)))
		var end := _world_to_canvas(Vector2(2000.0, float(gz)))
		_map_viewport.draw_line(start, end, Color(0.14, 0.18, 0.28, 0.35), 1.0)

	# 1. Regions: Colored territories covering the whole realm
	if _show_regions:
		for r in REGION_ZONES:
			var r_center := _world_to_canvas(r["pos"])
			var r_radius: float = float(r["radius"]) * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
			var col: Color = r["color"]
			var border_col: Color = r["border_color"]
			_map_viewport.draw_circle(r_center, r_radius, col)
			_map_viewport.draw_arc(r_center, r_radius, 0.0, TAU, 32, border_col, 1.5)
			# Region title badge
			var text_str := str(r["name"]).to_upper()
			_map_viewport.draw_string(ThemeDB.fallback_font, r_center + Vector2(-text_str.length() * 4.2, -r_radius * 0.65), text_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(0.98, 0.98, 1.0, 0.90))

	# 2. Waterbodies: Central Lake, Rivers, Ponds
	if _show_waters:
		# River line flowing from north through lake to southeast bay
		var river_pts := [
			Vector2(-120.0, -820.0),
			Vector2(-60.0, -450.0),
			Vector2(40.0, -100.0),
			Vector2(190.0, 210.0), # Jadewater Lake
			Vector2(480.0, 420.0),
			Vector2(780.0, 620.0)  # Southeast bay
		]
		var canvas_river := PackedVector2Array()
		for pt in river_pts:
			canvas_river.append(_world_to_canvas(pt))
		for i in range(canvas_river.size() - 1):
			_map_viewport.draw_line(canvas_river[i], canvas_river[i + 1], Color(0.20, 0.55, 0.88, 0.92), 7.0 * _zoom)
			_map_viewport.draw_line(canvas_river[i], canvas_river[i + 1], Color(0.55, 0.85, 1.0, 0.70), 3.0 * _zoom)

		# Central Lake
		var lake_pos := _world_to_canvas(Game.lake_center)
		var lake_rad: float = Game.lake_radius * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
		_map_viewport.draw_circle(lake_pos, lake_rad, Color(0.18, 0.50, 0.86, 0.95))
		_map_viewport.draw_arc(lake_pos, lake_rad, 0.0, TAU, 32, Color(0.60, 0.88, 1.0, 0.9), 2.0)
		_map_viewport.draw_arc(lake_pos, lake_rad * 0.5, 0.0, TAU, 24, Color(0.35, 0.68, 0.95, 0.5), 1.0)
		_map_viewport.draw_string(ThemeDB.fallback_font, lake_pos + Vector2(-42, 4), "JADEWATER LAKE", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(0.9, 0.96, 1.0))

		# Standing Ponds
		for pond in WATER_PONDS:
			var p_pos := _world_to_canvas(pond["pos"])
			var p_rad: float = float(pond["radius"]) * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
			_map_viewport.draw_circle(p_pos, p_rad, Color(0.22, 0.58, 0.90, 0.92))
			_map_viewport.draw_arc(p_pos, p_rad, 0.0, TAU, 16, Color(0.55, 0.88, 1.0, 0.8), 1.5)

	# 3. Hollows & Seals
	if _show_hollows:
		for hollow in STORY_HOLlOWS:
			var h_pos := _world_to_canvas(hollow["pos"])
			var is_cleared := bool(Game.dungeon_clears.get(str(hollow["id"]), false))
			if str(hollow["id"]) == "ashvale":
				is_cleared = Game.ashvale_hollow_cleared
			elif str(hollow["id"]) == "finale":
				is_cleared = bool(Game.guard_story.get("keeper_defeated", false))
			var col := Color(0.95, 0.82, 0.35) if is_cleared else Color(0.78, 0.45, 0.90)
			_map_viewport.draw_circle(h_pos, 7.0, Color(0.1, 0.08, 0.18, 0.95))
			_map_viewport.draw_arc(h_pos, 8.0, 0.0, TAU, 16, col, 2.0)
			var mark := "✓" if is_cleared else "◈"
			_map_viewport.draw_string(ThemeDB.fallback_font, h_pos + Vector2(-4, 4), mark, HORIZONTAL_ALIGNMENT_CENTER, -1, 11, col)
			_map_viewport.draw_string(ThemeDB.fallback_font, h_pos + Vector2(-30, 18), str(hollow["name"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(0.9, 0.9, 0.95))

	# 4. Waypoints
	if _show_waypoints:
		for wp in WAYPOINTS:
			var wp_pos := _world_to_canvas(wp["pos"])
			var active := Game.waypoints_seen.has(str(wp["name"]))
			var col := Color(0.35, 0.88, 1.0) if active else Color(0.55, 0.58, 0.68)
			_map_viewport.draw_circle(wp_pos, 6.0, Color(0.08, 0.12, 0.22, 0.95))
			_map_viewport.draw_arc(wp_pos, 7.5, 0.0, TAU, 16, col, 2.0)
			_map_viewport.draw_string(ThemeDB.fallback_font, wp_pos + Vector2(-4, 4), "⚲", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, col)
			_map_viewport.draw_string(ThemeDB.fallback_font, wp_pos + Vector2(-36, -12), str(wp["name"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(0.85, 0.92, 1.0))

	# 5. Settlements (all 14)
	if _show_settlements:
		for site in SETTLEMENT_DATA.SITES:
			var s_pos := _world_to_canvas(site["pos"])
			_map_viewport.draw_circle(s_pos, 9.0, Color(0.12, 0.10, 0.22, 0.95))
			_map_viewport.draw_arc(s_pos, 10.0, 0.0, TAU, 20, Color(0.96, 0.84, 0.44), 2.0)
			_map_viewport.draw_string(ThemeDB.fallback_font, s_pos + Vector2(-5, 5), "⌂", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, Color(1.0, 0.92, 0.65))
			_map_viewport.draw_string(ThemeDB.fallback_font, s_pos + Vector2(-35, 22), str(site["name"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 11, UI.TEXT)

	# 6. Player Position & Orientation Blip
	var player := get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
	if player != null and is_instance_valid(player):
		var p_pos := _world_to_canvas(Vector2(player.global_position.x, player.global_position.z))
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
		_map_viewport.draw_arc(p_pos, 12.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.42, 0.65), 1.5)
		_map_viewport.draw_circle(p_pos, 7.0, Color(0.98, 0.86, 0.38, 1.0))
		_map_viewport.draw_circle(p_pos, 4.0, Color(0.15, 0.12, 0.05, 1.0))

		# Direction pointer
		var yaw := float(player.call("get_camera_yaw")) if player.has_method("get_camera_yaw") else 0.0
		var dir := Vector2(-sin(yaw), -cos(yaw))
		var tip := p_pos + dir * 14.0
		_map_viewport.draw_line(p_pos, tip, Color(1.0, 0.95, 0.6), 2.5)
		_map_viewport.draw_string(ThemeDB.fallback_font, p_pos + Vector2(-12, -16), "YOU", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(1.0, 0.88, 0.45))


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_is_dragging = true
				_drag_start_mouse = mb.position
				_drag_start_pan = _pan_offset
				_check_click_target(mb.position)
			else:
				_is_dragging = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at_point(mb.position, 1.15)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at_point(mb.position, 1.0 / 1.15)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging:
			var scale_factor: float = (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
			if scale_factor > 0.001:
				var delta_world := (mm.position - _drag_start_mouse) / scale_factor
				_pan_offset = _drag_start_pan + delta_world
				_map_viewport.queue_redraw()
		else:
			_check_hover_target(mm.position)


func _zoom_at_point(canvas_pt: Vector2, factor: float) -> void:
	var world_before := _canvas_to_world(canvas_pt)
	_zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	var world_after := _canvas_to_world(canvas_pt)
	_pan_offset += (world_after - world_before)
	_update_subtitle()
	_map_viewport.queue_redraw()


func _check_click_target(canvas_pos: Vector2) -> void:
	var target := _find_target_at(canvas_pos)
	if not target.is_empty():
		_selected_target = target
		_show_info_card(target)
		var chime: String = str(target.get("chime", "marker_click"))
		RPGAudioScript.play(chime)
	else:
		_selected_target = {}
		_info_card.visible = false


func _check_hover_target(canvas_pos: Vector2) -> void:
	if not _selected_target.is_empty():
		return
	var target := _find_target_at(canvas_pos)
	if not target.is_empty():
		if str(target.get("name", "")) != str(_hovered_target.get("name", "")):
			_hovered_target = target
			_show_info_card(target)
			var chime: String = str(target.get("chime", "pin_drop"))
			RPGAudioScript.play(chime)
	else:
		if not _hovered_target.is_empty():
			_hovered_target = {}
			_info_card.visible = false


func _find_target_at(canvas_pos: Vector2) -> Dictionary:
	# Check Settlements first
	if _show_settlements:
		for site in SETTLEMENT_DATA.SITES:
			var pt := _world_to_canvas(site["pos"])
			if canvas_pos.distance_to(pt) < 18.0:
				return {
					"type": "Settlement",
					"name": str(site["name"]),
					"desc": str(site["lore"]),
					"extra": "Leader: %s · Role: %s" % [str(site["npc"]), str(site["role"])],
					"chime": "marker_click",
					"pos": site["pos"]
				}
	# Check Waypoints
	if _show_waypoints:
		for wp in WAYPOINTS:
			var pt := _world_to_canvas(wp["pos"])
			if canvas_pos.distance_to(pt) < 16.0:
				var active := Game.waypoints_seen.has(str(wp["name"]))
				return {
					"type": "Waypoint Statue",
					"name": str(wp["name"]),
					"desc": str(wp["lore"]),
					"extra": "Status: " + ("Activated (Fast Travel Anchor)" if active else "Undiscovered"),
					"chime": "waypoint_travel",
					"pos": wp["pos"]
				}
	# Check Hollows
	if _show_hollows:
		for hollow in STORY_HOLlOWS:
			var pt := _world_to_canvas(hollow["pos"])
			if canvas_pos.distance_to(pt) < 16.0:
				var is_cleared := bool(Game.dungeon_clears.get(str(hollow["id"]), false))
				if str(hollow["id"]) == "ashvale": is_cleared = Game.ashvale_hollow_cleared
				elif str(hollow["id"]) == "finale": is_cleared = bool(Game.guard_story.get("keeper_defeated", false))
				return {
					"type": "Story Hollow & Seal",
					"name": str(hollow["name"]),
					"desc": str(hollow["lore"]),
					"extra": "Status: " + ("Cleared ✓" if is_cleared else "Active Challenge ◈"),
					"chime": "hollow_rune",
					"pos": hollow["pos"]
				}
	# Check Waterbodies
	if _show_waters:
		var lake_pt := _world_to_canvas(Game.lake_center)
		var lake_rad: float = Game.lake_radius * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
		if canvas_pos.distance_to(lake_pt) <= lake_rad:
			return {
				"type": "Waterbody · Major Lake",
				"name": "Jadewater Lake",
				"desc": "The central crystal reservoir of Elaris, feeding the streams across the valley.",
				"extra": "Clear water basin · Depth: 9.8m",
				"chime": "lake_splash",
				"pos": Game.lake_center
			}
		for pond in WATER_PONDS:
			var p_pt := _world_to_canvas(pond["pos"])
			var p_rad: float = float(pond["radius"]) * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
			if canvas_pos.distance_to(p_pt) <= p_rad + 6.0:
				return {
					"type": "Waterbody · Freshwater Pond",
					"name": str(pond["name"]),
					"desc": "Natural mountain spring waters providing refuge along travel roads.",
					"extra": "Freshwater pool · Depth: 5.6m",
					"chime": "lake_splash",
					"pos": pond["pos"]
				}
	# Check Regions
	if _show_regions:
		for r in REGION_ZONES:
			var r_pt := _world_to_canvas(r["pos"])
			var r_rad: float = float(r["radius"]) * (_map_viewport.size.y * 0.48 / WORLD_RADIUS) * _zoom
			if canvas_pos.distance_to(r_pt) <= r_rad * 0.85:
				return {
					"type": "Regional Biome · " + str(r["biome"]),
					"name": str(r["name"]),
					"desc": str(r["lore"]),
					"extra": "Climate: " + str(r["biome"]),
					"chime": str(r["chime"]),
					"pos": r["pos"]
				}
	return {}


func _show_info_card(data: Dictionary) -> void:
	if _info_card == null:
		return
	_info_title.text = "✦  %s  ·  %s" % [str(data.get("name", "")), str(data.get("type", ""))]
	_info_desc.text = str(data.get("desc", ""))

	var player := get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
	var extra_text := str(data.get("extra", ""))
	if player != null and is_instance_valid(player) and data.has("pos"):
		var dist := Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(data["pos"]))
		extra_text += "  ·  Distance: %dm" % int(dist)
	_info_extra.text = extra_text
	_info_card.visible = true


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		close_map()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map") or (event is InputEventKey and event.pressed and event.keycode == KEY_M):
		close_map()
		get_viewport().set_input_as_handled()
		return
