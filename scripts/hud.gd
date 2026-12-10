extends CanvasLayer
## LastStar HUD: party portraits with HP + element colour, burst energy,
## stamina, quest tracker, compass, touch controls (Android/iOS), pause menu
## and the victory banner.

const TOUCH := preload("res://scripts/touch_controls.gd")
const UI := preload("res://scripts/ui_style.gd")
const AdventureMenu := preload("res://scripts/adventure_menu.gd")
const WorldMapDialog := preload("res://scripts/world_map_dialog.gd")
const SETTLEMENTS := preload("res://scripts/settlement_data.gd")
const PerformanceMonitor := preload("res://scripts/performance/performance_monitor.gd")
const FX := preload("res://scripts/fx.gd")
## Loaded at runtime rather than preloaded: a preload that fails to resolve
## reports only "could not resolve script" against *this* file, which hides the
## real error inside the wheel. load() keeps the failure local and survivable -
## the HUD still works if the spell wheel is broken.
const SPELL_WHEEL_PATH := "res://scripts/spell_wheel.gd"

var _spell_wheel: Control
var _quest_label: Label
var _quest_box: PanelContainer
var _quest_list: Label
var _compass: Label
var _time_label: Label
var _time_icon: Label
var _stamina: ProgressBar
var _energy: ProgressBar
var _sigil_label: Label
var _toast: Label
var _win_panel: PanelContainer
var _win_label: Label
var _skill_button: Button
var _burst_button: Button
var _pause_panel: PanelContainer
var _pause_dimmer: ColorRect
var _quality_btn: Button
var _perf_monitor: Control
var _adventure_menu: Control
var _world_map: Control
var _hp_bar: ProgressBar
var _hp_label: Label
var _char_info_label: Label
var _party_roster: VBoxContainer
var _party_buttons: Array = []
var _party_hp_bars: Array = []
var _party_burst_orbs: Array = []
var _toast_tween: Tween
var _context_button: Button
var _context_clock := 0.0
var _compass_clock := 0.0
var _last_compass := ""
var _last_energy := -1.0
var _last_stamina := -1.0
var _last_skill_alpha := -1.0
var _last_burst_alpha := -1.0
var _cached_player: Node3D = null
var _sigils_cache: Array = []
var _sigils_cache_timer: float = 0.0
var _enemies_cache: Array = []
var _enemies_cache_timer: float = 0.0
var _minimap: Control
var _sensor_overlay: Control
var _sensor_btn: Button


func _get_player() -> Node3D:
	if _cached_player == null or not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node3D
	return _cached_player


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_perf_monitor = PerformanceMonitor.new()
	add_child(_perf_monitor)
	Game.sigils_changed.connect(_on_sigils_changed)
	Game.stats_changed.connect(_refresh_stats)
	Game.character_changed.connect(_on_character_changed)
	Game.quest_changed.connect(_on_quest_changed)
	Game.collection_changed.connect(_refresh_quest_box)
	Game.toast.connect(_on_toast)
	Game.game_won.connect(_on_game_won)
	Game.cutscene_started.connect(_on_cutscene_started)
	Game.cutscene_ended.connect(_on_cutscene_ended)
	_refresh_stats()
	_on_sigils_changed(Game.sigils_collected, Game.TOTAL_SIGILS)
	_on_quest_changed(Game.quest_text)
	_update_quality_label()
	_attach_wander.call_deferred()
	if Game.is_mobile():
		var touch = TOUCH.new()
		touch.name = "TouchControls"
		add_child(touch)


func _attach_wander() -> void:
	## The HUD is built before the player, so the spellbook does not exist yet.
	## Poll a few frames for it rather than depending on scene-tree ordering.
	for i in range(180):
		if Game.wander != null:
			if _spell_wheel != null:
				_spell_wheel.call("setup", Game.wander)
			return
		await get_tree().process_frame
	if OS.is_debug_build():
		push_warning("LastStar: no Wander spellbook appeared - the spell wheel is inert")


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_sensor_overlay = Control.new()
	_sensor_overlay.name = "SensorVisionOverlay"
	_sensor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sensor_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sensor_overlay.draw.connect(_on_sensor_overlay_draw)
	root.add_child(_sensor_overlay)

	# ---- top-left: Minimap Radar + Terminal + Rank + Sigils + Quest Tracker -----
	var top_left_layout := HBoxContainer.new()
	top_left_layout.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	top_left_layout.offset_left = 18
	top_left_layout.offset_top = 14
	top_left_layout.offset_right = 620
	top_left_layout.offset_bottom = 240
	top_left_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_layout.add_theme_constant_override("separation", 12)
	root.add_child(top_left_layout)

	var minimap_col := VBoxContainer.new()
	minimap_col.add_theme_constant_override("separation", 4)
	top_left_layout.add_child(minimap_col)

	_minimap = Control.new()
	_minimap.name = "CircularMinimap"
	_minimap.custom_minimum_size = Vector2(96, 96)
	_minimap.tooltip_text = "World Radar [Click to open World Map]"
	_minimap.draw.connect(_on_minimap_draw)
	_minimap.gui_input.connect(_on_minimap_gui_input)
	minimap_col.add_child(_minimap)

	_sensor_btn = Button.new()
	_sensor_btn.name = "SensorVisionHUDButton"
	_sensor_btn.text = "✦ Vision [V]"
	_sensor_btn.custom_minimum_size = Vector2(96, 28)
	_sensor_btn.tooltip_text = "Resonance Elemental Sight / Sensor Vision [V / MMB]"
	_sensor_btn.add_theme_font_size_override("font_size", 11)
	UI.button(_sensor_btn, false, true)
	_sensor_btn.pressed.connect(Game.activate_sensor_vision)
	minimap_col.add_child(_sensor_btn)

	var top_left_container := VBoxContainer.new()
	top_left_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_container.add_theme_constant_override("separation", 6)
	top_left_layout.add_child(top_left_container)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	top_left_container.add_child(header_row)

	# Paimon / Terminal Crest button
	var terminal_btn := Button.new()
	terminal_btn.name = "TerminalButton"
	terminal_btn.custom_minimum_size = Vector2(46, 46)
	terminal_btn.tooltip_text = "Paimon / Terminal Menu [Esc]"
	UI.button(terminal_btn, true, true)
	if UI.ICONS.has("Terminal"):
		terminal_btn.icon = UI.ICONS["Terminal"]
		terminal_btn.expand_icon = true
		terminal_btn.add_theme_constant_override("icon_max_width", 30)
	terminal_btn.pressed.connect(func(): _open_adventure("Character"))
	header_row.add_child(terminal_btn)

	var rank_box := VBoxContainer.new()
	rank_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_box.add_theme_constant_override("separation", 2)
	header_row.add_child(rank_box)

	var rank_row := HBoxContainer.new()
	rank_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_row.add_theme_constant_override("separation", 8)
	rank_box.add_child(rank_row)

	var ar_badge := Label.new()
	ar_badge.text = "✦ Union Lv. 45  ·  World Lv. 6"
	ar_badge.add_theme_font_size_override("font_size", 13)
	ar_badge.add_theme_color_override("font_color", UI.GOLD)
	ar_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	ar_badge.add_theme_constant_override("shadow_offset_x", 1)
	ar_badge.add_theme_constant_override("shadow_offset_y", 1)
	rank_row.add_child(ar_badge)

	var meta_row := HBoxContainer.new()
	meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_row.add_theme_constant_override("separation", 10)
	rank_box.add_child(meta_row)

	var sigil_row := HBoxContainer.new()
	sigil_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sigil_row.add_theme_constant_override("separation", 4)
	meta_row.add_child(sigil_row)

	var s_icon := Label.new()
	s_icon.text = "★"
	s_icon.add_theme_font_size_override("font_size", 14)
	s_icon.add_theme_color_override("font_color", UI.GOLD)
	sigil_row.add_child(s_icon)

	_sigil_label = Label.new()
	_sigil_label.text = "0 / 12 star sigils"
	_sigil_label.add_theme_font_size_override("font_size", 13)
	_sigil_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	sigil_row.add_child(_sigil_label)

	var time_row := HBoxContainer.new()
	time_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_row.add_theme_constant_override("separation", 4)
	meta_row.add_child(time_row)

	_time_icon = Label.new()
	_time_icon.text = "☀"
	_time_icon.add_theme_font_size_override("font_size", 13)
	_time_icon.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	time_row.add_child(_time_icon)

	_time_label = Label.new()
	_time_label.text = "07:40 AM · Day"
	_time_label.add_theme_font_size_override("font_size", 13)
	_time_label.add_theme_color_override("font_color", Color(0.85, 0.90, 0.98))
	time_row.add_child(_time_label)

	# Quest Tracker Panel (Genshin waypoint card)
	var quest_panel := PanelContainer.new()
	quest_panel.name = "QuestPanel"
	quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_panel.add_theme_stylebox_override("panel", UI.panel(10.0, 0.65))
	top_left_container.add_child(quest_panel)

	var qbox := HBoxContainer.new()
	qbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qbox.add_theme_constant_override("separation", 8)
	quest_panel.add_child(qbox)

	var qpin := Label.new()
	qpin.text = "✦"
	qpin.add_theme_font_size_override("font_size", 18)
	qpin.add_theme_color_override("font_color", UI.GOLD)
	qbox.add_child(qpin)

	_quest_label = Label.new()
	_quest_label.text = ""
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_label.add_theme_font_size_override("font_size", 13)
	_quest_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 0.95))
	qbox.add_child(_quest_label)

	# ---- top-right: Genshin/WuWa style action bar ------------------------
	var top_right := HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -780
	top_right.offset_top = 16
	top_right.offset_right = -20
	top_right.offset_bottom = 66
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	root.add_child(top_right)

	_compass = Label.new()
	_compass.text = "✦ —"
	_compass.add_theme_font_size_override("font_size", 16)
	_compass.add_theme_color_override("font_color", UI.ACCENT)
	_compass.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_compass.add_theme_constant_override("shadow_offset_x", 1)
	_compass.add_theme_constant_override("shadow_offset_y", 1)
	top_right.add_child(_compass)

	var map_button := _top_bar_btn("Map", "Map", "M", _toggle_map)
	map_button.name = "MapButton"
	top_right.add_child(map_button)

	var vision_button := _top_bar_btn("Vision", "Vision", "V", Game.activate_sensor_vision)
	vision_button.name = "VisionButton"
	top_right.add_child(vision_button)

	var quest_button := _top_bar_btn("Quests", "Quests", "J", _toggle_quest_box)
	quest_button.name = "QuestsButton"
	top_right.add_child(quest_button)

	var bag_button := _top_bar_btn("Bag", "Inventory", "B", func(): _open_adventure("Inventory"))
	bag_button.name = "BagButton"
	top_right.add_child(bag_button)

	var char_button := _top_bar_btn("Hero", "Character", "C", func(): _open_adventure("Character"))
	char_button.name = "CharacterButton"
	top_right.add_child(char_button)

	var wish_button := _top_bar_btn("Wish", "Wish", "F3", func(): _open_adventure("Wish"))
	wish_button.name = "WishButton"
	top_right.add_child(wish_button)

	var pause_btn := _top_bar_btn("Menu", "Settings", "Esc", _pause)
	pause_btn.name = "PauseButton"
	top_right.add_child(pause_btn)

	# Compact, scrollable quest list; the game continues while it is open.
	_quest_box = PanelContainer.new()
	_quest_box.name = "QuestBox"
	_quest_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_quest_box.offset_left = -380
	_quest_box.offset_right = -20
	_quest_box.offset_top = 76
	_quest_box.offset_bottom = 390
	_quest_box.add_theme_stylebox_override("panel", UI.panel(12.0, 0.96))
	_quest_box.visible = false
	root.add_child(_quest_box)
	var box_contents := VBoxContainer.new()
	_quest_box.add_child(box_contents)
	var box_heading := Label.new()
	box_heading.text = "❖  QUESTS  ❖"
	box_heading.add_theme_color_override("font_color", UI.GOLD)
	box_heading.add_theme_font_size_override("font_size", 17)
	box_contents.add_child(box_heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box_contents.add_child(scroll)
	_quest_list = Label.new()
	_quest_list.name = "QuestList"
	_quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_list.add_theme_font_size_override("font_size", 14)
	scroll.add_child(_quest_list)

	# ---- bottom-left: the Wander spell wheel ---------------------------
	var wheel_script := load(SPELL_WHEEL_PATH)
	if wheel_script != null:
		_spell_wheel = wheel_script.new()
	else:
		push_error("LastStar: could not load " + SPELL_WHEEL_PATH)
	if _spell_wheel != null:
		_spell_wheel.name = "SpellWheel"
		root.add_child(_spell_wheel)

	# ---- right-side: Genshin/WuWa party roster -------------------------
	_build_party_roster(root)

	# ---- bottom-center: active character HP + stamina + navigation -----
	var bottom_center := VBoxContainer.new()
	bottom_center.name = "BottomCenter"
	bottom_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_center.offset_left = -280
	bottom_center.offset_right = 280
	bottom_center.offset_top = -180
	bottom_center.offset_bottom = -16
	bottom_center.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_center.add_theme_constant_override("separation", 6)
	root.add_child(bottom_center)

	# Active character info (Lv. 1  Sora · Anemo)
	_char_info_label = Label.new()
	_char_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_char_info_label.add_theme_font_size_override("font_size", 14)
	_char_info_label.add_theme_color_override("font_color", UI.GOLD)
	_char_info_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_char_info_label.add_theme_constant_override("shadow_offset_x", 1)
	_char_info_label.add_theme_constant_override("shadow_offset_y", 1)
	bottom_center.add_child(_char_info_label)

	# Health bar container with centered text
	var hp_box := PanelContainer.new()
	hp_box.custom_minimum_size = Vector2(380, 20)
	hp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bottom_center.add_child(hp_box)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(380, 20)
	_hp_bar.max_value = Game.max_hp()
	_hp_bar.value = Game.current_hp()
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.add_theme_stylebox_override("background", _bar_bg())
	_hp_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.24, 0.84, 0.52)))
	hp_box.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_hp_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_hp_label.add_theme_constant_override("shadow_offset_x", 1)
	_hp_label.add_theme_constant_override("shadow_offset_y", 1)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_box.add_child(_hp_label)

	# Stamina Bar
	_stamina = ProgressBar.new()
	_stamina.max_value = Game.MAX_STAMINA
	_stamina.custom_minimum_size = Vector2(320, 8)
	_stamina.show_percentage = false
	_stamina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina.add_theme_stylebox_override("background", _bar_bg())
	_stamina.add_theme_stylebox_override("fill", _bar_fill(Color(1.0, 0.84, 0.38)))
	bottom_center.add_child(_stamina)

	# Context button (F to Interact)
	_context_button = Button.new()
	_context_button.name = "NearbyObjectButton"
	_context_button.custom_minimum_size = Vector2(130, 36)
	_context_button.visible = false
	UI.button(_context_button, true, true)
	_context_button.pressed.connect(_use_nearby_house_object)
	bottom_center.add_child(_context_button)

	# Navigation ribbon
	var navigation := HBoxContainer.new()
	navigation.name = "GameplayNavigation"
	navigation.alignment = BoxContainer.ALIGNMENT_CENTER
	navigation.add_theme_constant_override("separation", 6)
	bottom_center.add_child(navigation)

	for entry in [["Inventory", "Bag [B]", "Inventory"], ["Journal", "Quests [J]", "Quests"], ["Hero", "Hero [C]", "Character"]]:
		var button := Button.new()
		button.name = entry[0] + "Button"
		button.text = entry[1]
		button.custom_minimum_size = Vector2(0, 32)
		button.add_theme_font_size_override("font_size", 11)
		UI.button(button, false, true)
		UI.icon(button, "Quests" if entry[0] == "Journal" else str(entry[0]))
		button.pressed.connect(_open_adventure.bind(entry[2]))
		navigation.add_child(button)

	var talk := Button.new()
	talk.name = "TalkButton"
	talk.text = "Talk [F]"
	talk.custom_minimum_size = Vector2(0, 32)
	talk.add_theme_font_size_override("font_size", 11)
	UI.button(talk, false, true)
	talk.pressed.connect(_talk_to_guard)
	navigation.add_child(talk)

	var dodge := Button.new()
	dodge.name = "DodgeButton"
	dodge.text = "Dash [Shift]"
	dodge.custom_minimum_size = Vector2(0, 32)
	dodge.add_theme_font_size_override("font_size", 11)
	UI.button(dodge, false, true)
	dodge.pressed.connect(func(): _emit_action("dodge"))
	navigation.add_child(dodge)

	var heavy := Button.new()
	heavy.name = "HeavyButton"
	heavy.text = "Heavy [R]"
	heavy.custom_minimum_size = Vector2(0, 32)
	heavy.add_theme_font_size_override("font_size", 11)
	UI.button(heavy, false, true)
	heavy.pressed.connect(func(): _emit_action("heavy_attack"))
	navigation.add_child(heavy)

	var parry := Button.new()
	parry.name = "ParryButton"
	parry.text = "Parry [V]"
	parry.custom_minimum_size = Vector2(0, 32)
	parry.add_theme_font_size_override("font_size", 11)
	UI.button(parry, false, true)
	parry.pressed.connect(func(): _emit_action("parry"))
	navigation.add_child(parry)

	var energy_row := HBoxContainer.new()
	energy_row.add_theme_constant_override("separation", 6)
	energy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_center.add_child(energy_row)
	var e_label := Label.new()
	e_label.text = "Burst"
	e_label.add_theme_font_size_override("font_size", 11)
	e_label.add_theme_color_override("font_color", UI.GOLD)
	energy_row.add_child(e_label)
	_energy = ProgressBar.new()
	_energy.max_value = Game.MAX_ENERGY
	_energy.custom_minimum_size = Vector2(180, 8)
	_energy.show_percentage = false
	_energy.add_theme_stylebox_override("background", _bar_bg())
	_energy.add_theme_stylebox_override("fill", _bar_fill(Color(0.76, 0.62, 0.98)))
	energy_row.add_child(_energy)

	# ---- bottom-right: actions ------------------------------------------
	var actions := HBoxContainer.new()
	actions.name = "ActionCluster"
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -440
	actions.offset_top = -140
	actions.offset_right = -20
	actions.offset_bottom = -20
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 10)
	root.add_child(actions)

	var jump_btn := _action_button("Jump", Color(0.55, 0.9, 1.0), Vector2(74, 74), "jump", "Space")
	actions.add_child(jump_btn)
	HoldButton.bind(jump_btn, _press_jump)

	_skill_button = _action_button("Skill", Color(0.5, 0.95, 0.75), Vector2(88, 88), "skill", "E")
	actions.add_child(_skill_button)
	HoldButton.bind(_skill_button, func(): _emit_action("skill"))

	var attack_btn := _action_button("Attack", Color(1.0, 0.85, 0.5), Vector2(104, 104), "attack", "LMB")
	actions.add_child(attack_btn)
	HoldButton.bind(attack_btn, func(): _emit_action("attack"))

	_burst_button = _action_button("Burst", Color(1.0, 0.75, 0.4), Vector2(92, 92), "burst", "Q")
	actions.add_child(_burst_button)
	HoldButton.bind(_burst_button, func(): _emit_action("burst"))

	# ---- toast ----------------------------------------------------------
	_toast = Label.new()
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -340
	_toast.offset_right = 340
	_toast.offset_top = 92
	_toast.offset_bottom = 132
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 19)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_toast.add_theme_constant_override("shadow_offset_x", 2)
	_toast.add_theme_constant_override("shadow_offset_y", 2)
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# ---- pause menu -----------------------------------------------------
	_pause_dimmer = ColorRect.new()
	_pause_dimmer.name = "PauseDimmer"
	_pause_dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_dimmer.color = Color(0.035, 0.025, 0.12, 0.72)
	_pause_dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_dimmer.visible = false
	root.add_child(_pause_dimmer)
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -230
	_pause_panel.offset_right = 230
	_pause_panel.offset_top = -235
	_pause_panel.offset_bottom = 235
	_pause_panel.add_theme_stylebox_override("panel", UI.panel(20.0, 0.95))
	_pause_panel.visible = false
	root.add_child(_pause_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(pv)
	var ptitle := Label.new()
	ptitle.text = "✦  JOURNEY PAUSED  ✦"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 22)
	ptitle.add_theme_color_override("font_color", UI.GOLD)
	pv.add_child(ptitle)
	var resume := _round_button("Resume [Esc]", Vector2(300, 46))
	UI.button(resume, true, true)
	resume.pressed.connect(_resume)
	pv.add_child(resume)
	_quality_btn = _round_button("Quality: Balanced", Vector2(300, 42))
	UI.button(_quality_btn, false, true)
	_quality_btn.pressed.connect(_cycle_quality)
	pv.add_child(_quality_btn)
	var monitor_btn := _round_button("Performance monitor (F3)", Vector2(300, 42))
	UI.button(monitor_btn, false, true)
	monitor_btn.pressed.connect(_toggle_perf_monitor)
	pv.add_child(monitor_btn)
	var repair := _round_button("Repair view (if the world is black)", Vector2(300, 42))
	UI.button(repair, false, true)
	repair.pressed.connect(_repair_view)
	pv.add_child(repair)
	var to_menu := _round_button("Return to the menu", Vector2(300, 42))
	UI.button(to_menu, false, true)
	to_menu.pressed.connect(func(): Game.quit_to_menu())
	pv.add_child(to_menu)
	var hint := Label.new()
	hint.text = "WASD · Shift dash · Space jump/glide · LMB attack · R heavy · E skill · Q burst · 1–5 spells"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.78, 0.84, 0.94, 0.85))
	pv.add_child(hint)

	# ---- win / 100% victory banner -------------------------------------
	_win_panel = PanelContainer.new()
	_win_panel.name = "WinPanel"
	_win_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_win_panel.offset_left = -320
	_win_panel.offset_right = 320
	_win_panel.offset_top = -200
	_win_panel.offset_bottom = 200
	_win_panel.add_theme_stylebox_override("panel", UI.panel(20.0, 0.96))
	_win_panel.visible = false
	root.add_child(_win_panel)

	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 12)
	_win_panel.add_child(wv)
	var wstars := Label.new()
	wstars.text = "★★★★★"
	wstars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wstars.add_theme_font_size_override("font_size", 22)
	wstars.add_theme_color_override("font_color", UI.GOLD)
	wv.add_child(wstars)
	var wtitle := Label.new()
	wtitle.text = "✦  CELESTIAL HARMONY RESTORED  ✦"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_font_size_override("font_size", 22)
	wtitle.add_theme_color_override("font_color", UI.GOLD)
	wv.add_child(wtitle)
	var wsub := Label.new()
	wsub.text = "100% REALM VICTORY & RECOVERY"
	wsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wsub.add_theme_font_size_override("font_size", 13)
	wsub.add_theme_color_override("font_color", UI.CYAN)
	wv.add_child(wsub)
	_win_label = Label.new()
	_win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_win_label.add_theme_font_size_override("font_size", 14)
	_win_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	wv.add_child(_win_label)
	var back := Button.new()
	back.text = "✦  Return to Menu  ✦"
	back.custom_minimum_size = Vector2(240, 46)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UI.button(back, true, true)
	back.pressed.connect(func(): Game.quit_to_menu())
	wv.add_child(back)

	_adventure_menu = AdventureMenu.new()
	root.add_child(_adventure_menu)
	_world_map = WorldMapDialog.new()
	root.add_child(_world_map)
	_update_time_display()


func _panel_style() -> StyleBoxFlat:
	return UI.panel(24.0)


func _bar_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.17, 0.82)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	return sb


func _bar_fill(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 5
	sb.corner_radius_bottom_right = 5
	return sb


func _round_button(text: String, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.25, 0.88)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.75, 0.74, 0.98, 0.75)
	var r := int(min(size.x, size.y) * 0.5)
	sb.corner_radius_top_left = r
	sb.corner_radius_top_right = r
	sb.corner_radius_bottom_left = r
	sb.corner_radius_bottom_right = r
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.31, 0.27, 0.50, 0.96)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	return b


func _icon_texture(icon_name: String) -> Texture2D:
	if icon_name == "":
		return null
	var path := "res://icons/actions/%s.webp" % icon_name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _mini_bar_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.10, 0.85)
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	return sb


func _top_bar_btn(label: String, icon_key: String, hotkey: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = "%s [%s]" % [label, hotkey]
	btn.custom_minimum_size = Vector2(88, 42)
	btn.add_theme_font_size_override("font_size", 12)
	UI.button(btn, false, true)
	UI.icon(btn, icon_key)
	btn.pressed.connect(callback)
	return btn


func _build_party_roster(parent: Control) -> void:
	_party_roster = VBoxContainer.new()
	_party_roster.name = "PartyRoster"
	_party_roster.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_party_roster.offset_left = -176
	_party_roster.offset_right = -16
	_party_roster.offset_top = -120
	_party_roster.offset_bottom = 120
	_party_roster.add_theme_constant_override("separation", 10)
	parent.add_child(_party_roster)

	_party_buttons.clear()
	_party_hp_bars.clear()
	_party_burst_orbs.clear()

	for i in range(Game.PARTY.size()):
		var char_data: Dictionary = Game.PARTY[i]
		var c_name: String = str(char_data.get("name", "Hero"))
		var c_elem: String = str(char_data.get("element", "Anemo"))
		var elem_col: Color = UI.element_color(c_elem)

		var card := Button.new()
		card.name = "PartyCard_%d" % i
		card.custom_minimum_size = Vector2(156, 54)
		UI.button(card, i == Game.party_index, true)
		card.pressed.connect(_on_party_card_clicked.bind(i))
		_party_roster.add_child(card)
		_party_buttons.append(card)

		var card_layout := HBoxContainer.new()
		card_layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_layout.offset_left = 6
		card_layout.offset_right = -6
		card_layout.offset_top = 4
		card_layout.offset_bottom = -4
		card_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_layout.add_theme_constant_override("separation", 8)
		card.add_child(card_layout)

		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(40, 40)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if UI.ICONS.has(c_name):
			port.texture = UI.ICONS[c_name]
		card_layout.add_child(port)

		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_box.add_theme_constant_override("separation", 3)
		card_layout.add_child(info_box)

		var name_row := HBoxContainer.new()
		name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_box.add_child(name_row)

		var name_lbl := Label.new()
		name_lbl.text = c_name
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(name_lbl)

		var num_badge := Label.new()
		num_badge.text = "[%d]" % (i + 1)
		num_badge.add_theme_font_size_override("font_size", 11)
		num_badge.add_theme_color_override("font_color", UI.GOLD)
		name_row.add_child(num_badge)

		var hp_bar := ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(0, 6)
		hp_bar.max_value = float(char_data.get("max_hp", 1000.0))
		hp_bar.value = hp_bar.max_value
		hp_bar.show_percentage = false
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_bar.add_theme_stylebox_override("background", _mini_bar_bg())
		hp_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.26, 0.86, 0.52)))
		info_box.add_child(hp_bar)
		_party_hp_bars.append(hp_bar)

		var orb := Label.new()
		orb.text = "✦"
		orb.add_theme_font_size_override("font_size", 16)
		orb.add_theme_color_override("font_color", elem_col)
		orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_layout.add_child(orb)
		_party_burst_orbs.append(orb)


func _on_party_card_clicked(index: int) -> void:
	if index != Game.party_index:
		Game.switch_character(index)


## A round action button with a drawn icon plus a small caption underneath.
func _action_button(text: String, _color: Color, size: Vector2, icon_name: String = "", hotkey: String = "") -> Button:
	var b := _round_button("", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.15, 0.88)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = UI.EDGE
	var r := int(min(size.x, size.y) * 0.5)
	sb.corner_radius_top_left = r
	sb.corner_radius_top_right = r
	sb.corner_radius_bottom_left = r
	sb.corner_radius_bottom_right = r
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.20, 0.22, 0.34, 0.95)
	hov.border_color = UI.CYAN
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_font_size_override("font_size", 16)

	var tex := _icon_texture(icon_name)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pad := size.x * 0.18
		pic.offset_left = pad
		pic.offset_top = pad * 0.75
		pic.offset_right = -pad
		pic.offset_bottom = -pad
		b.add_child(pic)

	if hotkey != "":
		var hk := Label.new()
		hk.text = "[%s]" % hotkey
		hk.add_theme_font_size_override("font_size", 10)
		hk.add_theme_color_override("font_color", UI.GOLD)
		hk.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		hk.offset_left = -32
		hk.offset_top = 4
		hk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hk)

	if text != "":
		var cap := Label.new()
		cap.text = text
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		cap.add_theme_font_size_override("font_size", maxi(11, int(size.x * 0.14)))
		cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
		cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		cap.add_theme_constant_override("shadow_offset_x", 1)
		cap.add_theme_constant_override("shadow_offset_y", 1)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		cap.offset_top = -maxi(16, int(size.y * 0.24))
		b.add_child(cap)
	return b


func _press_jump() -> void:
	# A one-frame pulse. The player reads Input.is_action_just_pressed("jump"),
	# so a longer hold would be consumed on the next frame anyway; holding the
	# button repeats this through HoldButton.
	Input.action_press("jump")
	Input.action_release.call_deferred("jump")


func _emit_action(action: String) -> void:
	# action_press changes polling state but does not dispatch an input event.
	# Send HUD actions directly so the explicit attack button still works.
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("combat_action"):
		player.call("combat_action", action)


func _pause() -> void:
	if Game.has_won:
		return
	if _world_map != null and _world_map.visible:
		_world_map.call("close_map")
	_pause_dimmer.visible = true
	_pause_panel.visible = true
	Game.set_paused(true)
	_update_quality_label()


func _resume() -> void:
	_pause_dimmer.visible = false
	_pause_panel.visible = false
	Game.set_paused(false)


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_cutscene_playing:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit and not event.is_action_pressed("pause"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_B:
				if not Game.is_paused and not Game.has_won:
					_open_adventure("Inventory")
					get_viewport().set_input_as_handled()
					return
			KEY_C:
				if not Game.is_paused and not Game.has_won:
					_open_adventure("Character")
					get_viewport().set_input_as_handled()
					return
			KEY_J:
				if not Game.is_paused and not Game.has_won:
					_toggle_quest_box()
					get_viewport().set_input_as_handled()
					return
			KEY_V:
				if not Game.is_paused and not Game.has_won:
					Game.activate_sensor_vision()
					get_viewport().set_input_as_handled()
					return
			KEY_1:
				if not Game.is_paused and not Game.has_won and Game.PARTY.size() > 0:
					Game.switch_character(0)
					get_viewport().set_input_as_handled()
					return
			KEY_2:
				if not Game.is_paused and not Game.has_won and Game.PARTY.size() > 1:
					Game.switch_character(1)
					get_viewport().set_input_as_handled()
					return
			KEY_3:
				if not Game.is_paused and not Game.has_won and Game.PARTY.size() > 2:
					Game.switch_character(2)
					get_viewport().set_input_as_handled()
					return
	if event is InputEventMouseButton and event.pressed and not event.echo:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			if not Game.is_paused and not Game.has_won:
				Game.activate_sensor_vision()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("interact") and not Game.is_paused:
		_talk_to_guard()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("journal"):
		if _adventure_menu != null and _adventure_menu.visible:
			_adventure_menu.call("close_menu")
		elif not Game.is_paused:
			_open_adventure()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		if not Game.is_paused and not Game.has_won:
			_toggle_map()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause") and _adventure_menu != null and _adventure_menu.visible:
		_adventure_menu.call("close_menu")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and _world_map != null and _world_map.visible:
		_world_map.call("close_map")
		get_viewport().set_input_as_handled()
		return
	if not Game.is_paused and not Game.has_won and _spell_wheel != null:
		for i in range(5):
			if event.is_action_pressed("spell_%d" % (i + 1)):
				_spell_wheel.call("_cast_slot", i)
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_toggle_perf_monitor()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not Game.has_won:
		if _pause_panel.visible:
			_resume()
		else:
			_pause()
		get_viewport().set_input_as_handled()


func _nearest_house_interaction(actor: Node3D) -> Dictionary:
	var best := INF
	var result: Dictionary = {}
	for house in get_tree().get_nodes_in_group("village_house"):
		if not is_instance_valid(house) or house.is_queued_for_deletion(): continue
		var choice: Dictionary = house.call("interaction_for", actor)
		if not choice.is_empty() and float(choice["distance"]) < best:
			best = float(choice["distance"])
			result = {"house": house, "name": choice["name"]}
	return result


func _nearest_story_interaction(actor: Node3D) -> Dictionary:
	var best := INF
	var result: Dictionary = {}
	for object in get_tree().get_nodes_in_group("story_interaction"):
		if not is_instance_valid(object) or object.is_queued_for_deletion(): continue
		var choice: Dictionary = object.call("interaction_for", actor)
		if not choice.is_empty() and float(choice["distance"]) < best:
			best = float(choice["distance"])
			result = {"object": object, "name": choice["name"]}
	return result


func _nearest_story_npc(actor: Node3D) -> Node3D:
	var nearest: Node3D = null
	var distance := 8.0
	for npc in get_tree().get_nodes_in_group("story_npc"):
		if not is_instance_valid(npc) or npc.is_queued_for_deletion() or not npc is Node3D: continue
		var d: float = actor.global_position.distance_to(npc.global_position)
		if d < distance:
			distance = d
			nearest = npc
	return nearest


func _npc_name(npc: Node3D) -> String:
	var npc_script := npc.get_script() as Script
	if npc_script != null:
		var sp := npc_script.resource_path
		if sp in ["res://scripts/settler.gd", "res://scripts/neri_companion.gd", "res://scripts/veya_companion.gd"]:
			var resident: Dictionary = SETTLEMENTS.resident(str(npc.get("site_id")), int(npc.get("resident_index")))
			return str(resident.get("name", "resident"))
		if sp == "res://scripts/companion_unit.gd":
			return str(Game.COMPANIONS.info(str(npc.get("companion_id"))).get("name", "Companion"))
	return "Ilyra"


func _open_npc_dialogue(npc: Node3D) -> void:
	if npc == null or not is_instance_valid(npc) or npc.is_queued_for_deletion(): return
	var npc_script := npc.get_script() as Script
	if npc_script != null and npc_script.resource_path == "res://scripts/companion_unit.gd":
		var cid := str(npc.get("companion_id"))
		var home := str(Game.COMPANIONS.info(cid).get("home", ""))
		if cid in ["prism", "nox", "delve", "aster"] and home != "":
			_adventure_menu.set("dialogue_companion_id", "")
			_adventure_menu.set("dialogue_site_id", home)
			_adventure_menu.set("dialogue_resident_index", 0)
			_open_adventure("Dialogue")
		else:
			_adventure_menu.set("dialogue_site_id", "")
			_adventure_menu.set("dialogue_companion_id", cid)
			_open_adventure("Dialogue")
		return
	var id := ""
	var index := 0
	if npc.get_script() != null and npc.get_script().resource_path in ["res://scripts/settler.gd", "res://scripts/neri_companion.gd", "res://scripts/veya_companion.gd"]:
		id = str(npc.get("site_id"))
		index = int(npc.get("resident_index"))
	_adventure_menu.set("dialogue_companion_id", "")
	_adventure_menu.set("dialogue_site_id", id)
	_adventure_menu.set("dialogue_resident_index", index)
	_open_adventure("Dialogue")


func _use_nearby_house_object() -> void:
	if Game.is_paused or Game.has_won: return
	var actor := get_tree().get_first_node_in_group("player") as Node3D
	if actor == null: return
	# Re-evaluate at click time so a stale button cannot act at a distance.
	var story_target := _nearest_story_interaction(actor)
	if not story_target.is_empty():
		story_target["object"].call("try_interact", actor)
		return
	var target := _nearest_house_interaction(actor)
	if not target.is_empty():
		target["house"].call("try_interact", actor)
	else:
		_open_npc_dialogue(_nearest_story_npc(actor))


func _update_nearby_object_button() -> void:
	if _context_button == null: return
	var actor := _get_player()
	var target: Dictionary = {}
	if actor != null and not Game.is_paused and not Game.has_won:
		for book in get_tree().get_nodes_in_group("wander_chronicles"):
			if is_instance_valid(book) and actor.global_position.distance_to(book.global_position) < 5.0:
				target = {"name": "Read The Wander Chronicles"}
				break
		if target.is_empty():
			for portal in get_tree().get_nodes_in_group("portal"):
				if is_instance_valid(portal) and actor.global_position.distance_to(portal.global_position) < 5.0:
					target = {"name": "Enter Dimensional Portal"}
					break
		if target.is_empty():
			for npc in get_tree().get_nodes_in_group("npc"):
				if is_instance_valid(npc) and npc.name == "LyraValestine_NPC" and actor.global_position.distance_to(npc.global_position) < 5.0:
					target = {"name": "Talk to Lyra Valestine"}
					break
		if target.is_empty(): target = _nearest_story_interaction(actor)
		if target.is_empty(): target = _nearest_house_interaction(actor)
		if target.is_empty():
			var npc := _nearest_story_npc(actor)
			if npc != null: target = {"name": "Talk to " + _npc_name(npc)}
	_context_button.visible = not target.is_empty()
	if not target.is_empty(): _context_button.text = str(target["name"])


func _talk_to_guard() -> void:
	if Game.is_paused or Game.has_won:
		return
	var player := _get_player()
	if player == null:
		return
	for book in get_tree().get_nodes_in_group("wander_chronicles"):
		if is_instance_valid(book) and player.global_position.distance_to(book.global_position) < 5.0:
			var campaign := load("res://scripts/seven_seals_campaign.gd")
			campaign.inspect_wander_chronicles(player.get_parent(), player, book)
			return
	for portal in get_tree().get_nodes_in_group("portal"):
		if is_instance_valid(portal) and player.global_position.distance_to(portal.global_position) < 5.0:
			Game.toast.emit("✦ Traversing Dimensional Portal to Aurelion! ✦")
			Game.play_audio("play_waypoint")
			FX.ring_burst(player.get_parent(), player.global_position, Color(0.45, 0.85, 1.0), 8.0)
			return
	for npc in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(npc) and npc.name == "LyraValestine_NPC" and player.global_position.distance_to(npc.global_position) < 5.0:
			Game.toast.emit("Lyra: 'Starbearer... Astra's barrier has cracked. We must hurry to Aurelion!'")
			Game.play_audio("play_ui_chime")
			_open_adventure("Quests")
			return
	for hollow in get_tree().get_nodes_in_group("hollow_entrance"):
		if hollow.call("try_interact", player):
			return
	var story_target := _nearest_story_interaction(player)
	if not story_target.is_empty():
		story_target["object"].call("try_interact", player)
		return
	var house_target := _nearest_house_interaction(player)
	if not house_target.is_empty():
		house_target["house"].call("try_interact", player)
		return
	var nearest := _nearest_story_npc(player)
	if nearest == null:
		Game.toast.emit("Move closer to a resident to talk.")
		return
	_open_npc_dialogue(nearest)

func _open_adventure(tab: String = "Character") -> void:
	if _adventure_menu != null and not Game.is_paused and not Game.has_won:
		_adventure_menu.call("open_menu", tab)


func _toggle_perf_monitor() -> void:
	if _perf_monitor != null:
		_perf_monitor.visible = not _perf_monitor.visible


func _repair_view() -> void:
	## Escape hatch for a blank 3D view: rebuild the camera, environment and
	## lights. Cheap, instant and safe to press at any time.
	var world := get_tree().current_scene
	if world and world.has_method("repair_render"):
		world.call("repair_render")
		Game.toast.emit("View rebuilt")
	else:
		Game.toast.emit("Nothing to repair here")


func _cycle_quality() -> void:
	Game.cycle_quality()
	_update_quality_label()
	var world := get_tree().current_scene
	if world and world.has_method("apply_quality"):
		world.call("apply_quality")


func _update_quality_label() -> void:
	if _quality_btn:
		_quality_btn.text = "Quality: %s" % Game.quality_name()


func _process(_delta: float) -> void:
	_context_clock -= _delta
	if _context_clock <= 0.0:
		_context_clock = 0.15
		_update_nearby_object_button()
	_compass_clock -= _delta
	if _compass_clock <= 0.0:
		_compass_clock = 0.10
		_update_compass()
	if _minimap != null and _minimap.visible:
		_minimap.queue_redraw()
	if _sensor_overlay != null and (_sensor_overlay.visible or Game.sensor_vision_active):
		_sensor_overlay.queue_redraw()
	if _sensor_btn != null:
		if Game.sensor_vision_active:
			var pulse := 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.008)
			_sensor_btn.modulate = Color(0.4, 0.9, 1.0, 1.0) * pulse
		else:
			_sensor_btn.modulate = Color.WHITE
	# Guard the bars: if _build() ever bails early these are null, and assigning
	# to a null property spams a script error every frame.
	if _energy == null or _stamina == null:
		return
	if not Game.is_paused:
		var max_e := Game.max_energy()
		if absf(_energy.max_value - max_e) > 0.05:
			_energy.max_value = max_e
		if absf(_last_energy - Game.energy) > 0.1:
			_last_energy = Game.energy
			_energy.value = Game.energy
		if absf(_last_stamina - Game.stamina) > 0.1:
			_last_stamina = Game.stamina
			_stamina.value = Game.stamina
		var target_stamina_alpha := 0.0 if is_equal_approx(Game.stamina, Game.MAX_STAMINA) else 1.0
		_stamina.modulate.a = move_toward(_stamina.modulate.a, target_stamina_alpha, _delta * 3.5)
		var player := _get_player()
		if player and is_instance_valid(player) and player.has_method("skill_ready_ratio"):
			var r: float = player.skill_ready_ratio()
			var sa := 0.45 + r * 0.55
			if absf(_last_skill_alpha - sa) > 0.02:
				_last_skill_alpha = sa
				_skill_button.modulate = Color(1, 1, 1, sa)
			var ba := 0.45 if Game.energy < float(Game.character()["burst_cost"]) else 1.0
			if absf(_last_burst_alpha - ba) > 0.02:
				_last_burst_alpha = ba
				_burst_button.modulate = Color(1, 1, 1, ba)


func _update_time_display() -> void:
	if _time_label == null or _time_icon == null:
		return
	var is_d := Game.is_day()
	var time_str := Game.get_time_of_day_string()
	var full_text := "%s · %s" % [time_str, "Day" if is_d else "Night"]
	if _time_label.text != full_text:
		_time_label.text = full_text
		_time_icon.text = "☀" if is_d else "☽"
		_time_icon.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45) if is_d else Color(0.68, 0.82, 1.0))


func _update_compass() -> void:
	_update_time_display()
	var player := _get_player()
	if player == null or _compass == null:
		return
	var ppos: Vector3 = player.global_position
	var best_sq := INF
	var target: Node3D = null

	_sigils_cache_timer -= 0.10
	if _sigils_cache_timer <= 0.0 or _sigils_cache.is_empty():
		_sigils_cache_timer = 1.0
		_sigils_cache = get_tree().get_nodes_in_group("sigil")

	_enemies_cache_timer -= 0.10
	if _enemies_cache_timer <= 0.0 or _enemies_cache.is_empty():
		_enemies_cache_timer = 1.0
		_enemies_cache = get_tree().get_nodes_in_group("enemy")

	for sigil in _sigils_cache:
		if is_instance_valid(sigil) and sigil is Node3D:
			var sn := sigil as Node3D
			var dsq := ppos.distance_squared_to(sn.global_position)
			if dsq < best_sq:
				best_sq = dsq
				target = sn
	if target == null:
		if _last_compass != "✦ all recovered":
			_last_compass = "✦ all recovered"
			_compass.text = _last_compass
		return
	var best := sqrt(best_sq)
	var to: Vector3 = target.global_position - ppos
	to.y = 0.0
	var bearing := atan2(-to.x, -to.z)
	var cam_yaw := 0.0
	if player.has_method("get_camera_yaw"):
		cam_yaw = player.get_camera_yaw()
	var rel := wrapf(bearing - cam_yaw, -PI, PI)
	var arrow := "↑"
	if rel > PI * 0.75 or rel < -PI * 0.75:
		arrow = "↓"
	elif rel > PI * 0.25:
		arrow = "←"
	elif rel < -PI * 0.25:
		arrow = "→"
	elif rel > PI * 0.08:
		arrow = "↖"
	elif rel < -PI * 0.08:
		arrow = "↗"
	var txt := "✦ %s  %.0fm" % [arrow, best]
	if txt != _last_compass:
		_last_compass = txt
		_compass.text = txt


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_toggle_map()


func _on_minimap_draw() -> void:
	if _minimap == null:
		return
	var player := _get_player()
	if player == null or not is_instance_valid(player):
		return
	var ppos: Vector3 = player.global_position
	var center := Vector2(48, 48)
	var radius := 42.0

	_minimap.draw_circle(center, radius, Color(0.06, 0.08, 0.15, 0.90))
	_minimap.draw_arc(center, radius * 0.55, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.15), 1.0, true)

	var cam_yaw := 0.0
	if player.has_method("get_camera_yaw"):
		cam_yaw = player.get_camera_yaw()

	var north_ang := -cam_yaw - PI * 0.5
	var n_pos := center + Vector2(cos(north_ang), sin(north_ang)) * (radius - 6.0)
	_minimap.draw_string(ThemeDB.fallback_font, n_pos + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, UI.GOLD)

	var radar_range := 65.0
	var scale_factor := (radius - 4.0) / radar_range
	for enemy in _enemies_cache:
		if is_instance_valid(enemy) and enemy is Node3D:
			var rel_pos: Vector3 = (enemy as Node3D).global_position - ppos
			rel_pos.y = 0.0
			var dist := rel_pos.length()
			if dist <= radar_range:
				var rx := rel_pos.x * cos(-cam_yaw) - rel_pos.z * sin(-cam_yaw)
				var rz := rel_pos.x * sin(-cam_yaw) + rel_pos.z * cos(-cam_yaw)
				var b_pos := center + Vector2(rx, rz) * scale_factor
				if center.distance_to(b_pos) <= radius - 3.0:
					_minimap.draw_circle(b_pos, 3.2, Color(1.0, 0.28, 0.28, 0.95))
					_minimap.draw_arc(b_pos, 4.5, 0.0, TAU, 14, Color(1.0, 0.6, 0.6, 0.6), 1.0, true)

	for sigil in _sigils_cache:
		if is_instance_valid(sigil) and sigil is Node3D:
			var rel_pos: Vector3 = (sigil as Node3D).global_position - ppos
			rel_pos.y = 0.0
			var rx := rel_pos.x * cos(-cam_yaw) - rel_pos.z * sin(-cam_yaw)
			var rz := rel_pos.x * sin(-cam_yaw) + rel_pos.z * cos(-cam_yaw)
			var b_pos := center + Vector2(rx, rz) * scale_factor
			if center.distance_to(b_pos) > radius - 4.0:
				b_pos = center + (b_pos - center).normalized() * (radius - 4.0)
			var d1 := b_pos + Vector2(0, -3.5)
			var d2 := b_pos + Vector2(3.5, 0)
			var d3 := b_pos + Vector2(0, 3.5)
			var d4 := b_pos + Vector2(-3.5, 0)
			_minimap.draw_colored_polygon(PackedVector2Array([d1, d2, d3, d4]), UI.GOLD)

	var player_yaw: float = player.rotation.y
	var rel_rot := player_yaw - cam_yaw
	var fwd := Vector2(sin(rel_rot), -cos(rel_rot))
	var rgt := Vector2(-fwd.y, fwd.x)
	var p1 := center + fwd * 7.5
	var p2 := center - fwd * 4.0 + rgt * 4.5
	var p3 := center - fwd * 4.0 - rgt * 4.5
	_minimap.draw_colored_polygon(PackedVector2Array([p1, p2, p3]), UI.GOLD)
	_minimap.draw_colored_polygon(PackedVector2Array([p1, center, p2]), Color(1.0, 0.92, 0.65))

	var rim_color: Color = Color(0.35, 0.85, 1.0, 0.95) if Game.sensor_vision_active else UI.GOLD
	_minimap.draw_arc(center, radius, 0.0, TAU, 48, rim_color, 2.2, true)
	_minimap.draw_arc(center, radius + 2.0, 0.0, TAU, 48, Color(rim_color.r, rim_color.g, rim_color.b, 0.35), 1.0, true)


func _on_sensor_overlay_draw() -> void:
	if _sensor_overlay == null or not Game.sensor_vision_active:
		return
	var vp_size := _sensor_overlay.get_viewport_rect().size
	var col := Color(0.35, 0.85, 1.0, 0.7)
	var margin := 24.0
	var arm := 32.0
	_sensor_overlay.draw_line(Vector2(margin, margin), Vector2(margin + arm, margin), col, 2.0)
	_sensor_overlay.draw_line(Vector2(margin, margin), Vector2(margin, margin + arm), col, 2.0)
	_sensor_overlay.draw_line(Vector2(vp_size.x - margin, margin), Vector2(vp_size.x - margin - arm, margin), col, 2.0)
	_sensor_overlay.draw_line(Vector2(vp_size.x - margin, margin), Vector2(vp_size.x - margin, margin + arm), col, 2.0)
	_sensor_overlay.draw_line(Vector2(margin, vp_size.y - margin), Vector2(margin + arm, vp_size.y - margin), col, 2.0)
	_sensor_overlay.draw_line(Vector2(margin, vp_size.y - margin), Vector2(margin, vp_size.y - margin - arm), col, 2.0)
	_sensor_overlay.draw_line(Vector2(vp_size.x - margin, vp_size.y - margin), Vector2(vp_size.x - margin - arm, vp_size.y - margin), col, 2.0)
	_sensor_overlay.draw_line(Vector2(vp_size.x - margin, vp_size.y - margin), Vector2(vp_size.x - margin, vp_size.y - margin - arm), col, 2.0)

	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for sigil in _sigils_cache:
		if is_instance_valid(sigil) and sigil is Node3D:
			var spos: Vector3 = (sigil as Node3D).global_position + Vector3(0, 1.4, 0)
			if not cam.is_position_behind(spos):
				var scr: Vector2 = cam.unproject_position(spos)
				var dist := cam.global_position.distance_to(spos)
				if dist < 95.0:
					var d1 := scr + Vector2(0, -7)
					var d2 := scr + Vector2(7, 0)
					var d3 := scr + Vector2(0, 7)
					var d4 := scr + Vector2(-7, 0)
					_sensor_overlay.draw_colored_polygon(PackedVector2Array([d1, d2, d3, d4]), Color(1.0, 0.85, 0.25, 0.95))
					_sensor_overlay.draw_arc(scr, 10.0, 0.0, TAU, 18, Color(0.35, 0.9, 1.0, 0.85), 1.8, true)
					_sensor_overlay.draw_string(ThemeDB.fallback_font, scr + Vector2(12, 4), "✦ Sigil %.0fm" % dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.55))


func _refresh_stats() -> void:
	_update_quality_label()
	if _hp_bar != null:
		_hp_bar.max_value = Game.max_hp()
		_hp_bar.value = Game.current_hp()
	if _hp_label != null:
		_hp_label.text = "%d / %d" % [int(Game.current_hp()), int(Game.max_hp())]
	if _char_info_label != null:
		var c_name := str(Game.character().get("name", "Hero"))
		var c_elem := str(Game.character().get("element", "Anemo"))
		_char_info_label.text = "Lv. %d  %s · %s" % [Game.character().get("level", 1), c_name, c_elem]
		_char_info_label.add_theme_color_override("font_color", UI.element_color(c_elem))
	for i in range(_party_buttons.size()):
		var btn: Button = _party_buttons[i]
		if is_instance_valid(btn):
			UI.button(btn, i == Game.party_index, true)
		if i < _party_hp_bars.size() and is_instance_valid(_party_hp_bars[i]):
			var bar: ProgressBar = _party_hp_bars[i]
			var c_data: Dictionary = Game.PARTY[i]
			bar.max_value = float(c_data.get("max_hp", 1000.0))
			bar.value = float(c_data.get("current_hp", bar.max_value))
		if i < _party_burst_orbs.size() and is_instance_valid(_party_burst_orbs[i]):
			var orb: Label = _party_burst_orbs[i]
			var is_burst_ready: bool = Game.energy >= float(Game.PARTY[i].get("burst_cost", 100.0))
			orb.modulate.a = 1.0 if is_burst_ready else 0.4


func _on_character_changed(_i: int) -> void:
	_refresh_stats()


func _on_sigils_changed(collected: int, total: int) -> void:
	_sigil_label.text = "%d / %d star sigils" % [collected, total]


func _on_quest_changed(text: String) -> void:
	_quest_label.text = text
	_refresh_quest_box()


func _on_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	# Long story echoes need time to read; short combat messages stay brief.
	_toast_tween.tween_interval(clampf(float(text.length()) / 16.0, 1.8, 8.0))
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.9)


func _on_game_won() -> void:
	_win_panel.visible = true
	_win_label.text = "You gathered all %d star sigils, cleared the slimes and woke the valley's waypoints.\n\nSigils %d/%d · Slimes %d · Waypoints %d" % [
		Game.TOTAL_SIGILS,
		Game.sigils_collected, Game.TOTAL_SIGILS,
		Game.slimes_defeated, Game.waypoints_activated,
	]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_cutscene_started(_id: String) -> void:
	if _world_map != null and _world_map.visible:
		_world_map.call("close_map")
	if has_node("Root"):
		get_node("Root").visible = false
	var touch := get_node_or_null("TouchControls") as Control
	if touch != null:
		touch.visible = false


func _on_cutscene_ended(_id: String) -> void:
	if has_node("Root"):
		get_node("Root").visible = true
		_refresh_stats()
	var touch := get_node_or_null("TouchControls") as Control
	if touch != null:
		touch.visible = true


func _toggle_map() -> void:
	if _world_map == null:
		return
	if _world_map.visible:
		_world_map.call("close_map")
	else:
		if _adventure_menu != null and _adventure_menu.visible:
			_adventure_menu.call("close_menu")
		if _quest_box != null and _quest_box.visible:
			_quest_box.visible = false
		_world_map.call("open_map")


func _toggle_quest_box() -> void:
	if _quest_box.visible:
		_quest_box.visible = false
	else:
		if _world_map != null and _world_map.visible:
			_world_map.call("close_map")
		_quest_box.visible = true
		_refresh_quest_box()


func _refresh_quest_box() -> void:
	if _quest_box == null or not _quest_box.visible:
		return
	var lines: Array[String] = []
	var story: Dictionary = Game.guard_story

	# 1. Main Prologue Quests (Always present & active)
	var seal_done := bool(story.get("seal_done", false))
	var seal_status := "Completed (Stone Bulwark unlocked)" if seal_done else ("Recover a star sigil (%d/1), then speak to Ilyra" % mini(Game.sigils_collected, 1))
	lines.append("Main Quest · A Light Remembered\n%s" % seal_status)

	var hollow_done := bool(story.get("hollow_done", false))
	var hollow_status := "Completed (Arc Lance unlocked)" if hollow_done else ("Defeat wandering slimes (%d/3), then speak to Ilyra" % mini(Game.slimes_defeated, 3))
	lines.append("Main Quest · Hollow Signs\n%s" % hollow_status)

	var memory_done := bool(story.get("memory_done", false))
	var memory_status := "Completed (Hollow Memory restored)" if memory_done else (
		"Return the fragment to Ilyra at Ashvale" if bool(story.get("memory_found", false)) else (
			"Search the Warden's chest in Ashvale Hollow" if Game.ashvale_hollow_cleared else "Enter Ashvale Hollow and defeat the Warden"
		)
	)
	lines.append("Main Quest · A Memory in the Hollow\n%s" % memory_status)

	# 2. Main Journey (Acts I - V)
	var next_story: Dictionary = Game.journey_next_quest()
	if not next_story.is_empty():
		lines.append("Main Journey · 25 Memories\n%s" % str(next_story.get("brief", "Investigate marked Hollows across the realm.")))

	# 3. Realm Objective
	var sigil_left := Game.TOTAL_SIGILS - Game.sigils_collected
	var realm_sigil_status := "All %d star sigils recovered!" % Game.TOTAL_SIGILS if sigil_left <= 0 else "Recover star sigils (%d/%d) across the realm" % [Game.sigils_collected, Game.TOTAL_SIGILS]
	lines.append("Realm Objective · The Star Sigils\n%s · %d waypoints lit" % [realm_sigil_status, Game.waypoints_activated])

	# 4. Epilogue & Narrative Threads
	var homecoming: String = Game.homecoming_objective()
	if not homecoming.is_empty(): lines.append("Epilogue · The Promise Carried Home\n" + homecoming)
	var dusk_objective: String = Game.dusk_lantern_objective()
	if not dusk_objective.is_empty(): lines.append("Nox · A Light for the Latecomer\n" + dusk_objective)
	var raven_objective: String = Game.raven_signal_objective()
	if not raven_objective.is_empty(): lines.append("Tamsin · The Warning We Share\n" + raven_objective)
	var concord_objective: String = Game.companion_concord_objective()
	if not concord_objective.is_empty(): lines.append("Companions · Three Voices, One Ward\n" + concord_objective)
	var orchard_objective: String = Game.orchard_story_objective()
	if not orchard_objective.is_empty(): lines.append("Orin · What the Roots Remember\n" + orchard_objective)
	var caravan_objective: String = Game.caravan_story_objective()
	if not caravan_objective.is_empty(): lines.append("Zara · The Last Caravan\n" + caravan_objective)
	var watch_objective: String = Game.watch_story_objective()
	if not watch_objective.is_empty(): lines.append("Bryn · A Watch for Everyone\n" + watch_objective)
	var wander_objective: String = Game.wander_story_objective()
	if not wander_objective.is_empty(): lines.append("Veya · The Wander That Waited\n" + wander_objective)
	var harbor_objective: String = Game.harbor_story_objective()
	if not harbor_objective.is_empty(): lines.append("Neri · A Bell Between Shores\n" + harbor_objective)
	var companion_objective: String = Game.ilyra_arc_objective()
	if not companion_objective.is_empty(): lines.append("Ilyra · The Names We Carry\n" + companion_objective)
	for site in SETTLEMENTS.SITES:
		for index in range(SETTLEMENTS.RESIDENT_COUNT):
			for kind in ["main", "side"]:
				var state: String = Game.settlement_quest_status(site["id"], kind, index)
				if state == "available":
					continue
				var resident: Dictionary = SETTLEMENTS.resident(site["id"], index)
				var detail: String = "Find nearby" if state == "active" else ("Return to resident" if state == "found" else "Completed")
				if kind == "side" and state == "active" and Game.resident_investigation_pending(str(site["id"]), index): detail = Game.RESIDENT_EXPEDITIONS.objective(str(site["id"]), index)
				lines.append("%s · %s · %s\n%s: %s" % [site["name"], resident["name"], kind.capitalize(), Game.settlement_quest_title(str(site["id"]), kind, index), detail])
	_quest_list.text = "\n\n".join(lines) if not lines.is_empty() else "No quests accepted yet. Talk to residents to find quests."


func _compact_bar_button(button: Button, icon_key: String = "") -> void:
	UI.button(button, false, true)
	if icon_key != "":
		UI.icon(button, icon_key)
		button.add_theme_constant_override("icon_max_width", 16)
		button.add_theme_constant_override("h_separation", 4)
