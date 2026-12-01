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
var _toast_tween: Tween
var _context_button: Button
var _context_clock := 0.0
var _compass_clock := 0.0
var _last_compass := ""
var _last_energy := -1.0
var _last_stamina := -1.0
var _last_skill_alpha := -1.0
var _last_burst_alpha := -1.0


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

	# ---- top-left: sigils + quest ---------------------------------------
	var quest_panel := PanelContainer.new()
	quest_panel.name = "QuestPanel"
	quest_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	quest_panel.offset_left = 22
	quest_panel.offset_top = 16
	quest_panel.offset_right = 570
	quest_panel.offset_bottom = 126
	quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_panel.add_theme_stylebox_override("panel", UI.panel(12.0, 0.62))
	root.add_child(quest_panel)
	var top_left := VBoxContainer.new()
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left.add_theme_constant_override("separation", 4)
	quest_panel.add_child(top_left)

	var sigil_row := HBoxContainer.new()
	sigil_row.add_theme_constant_override("separation", 8)
	top_left.add_child(sigil_row)
	var sigil_icon := Label.new()
	sigil_icon.text = "✦"
	sigil_icon.add_theme_font_size_override("font_size", 26)
	sigil_icon.add_theme_color_override("font_color", UI.ACCENT)
	sigil_row.add_child(sigil_icon)
	_sigil_label = Label.new()
	_sigil_label.text = "0 / 12 star sigils"
	_sigil_label.add_theme_font_size_override("font_size", 21)
	_sigil_label.add_theme_color_override("font_color", Color(1.0, 0.97, 0.9))
	_sigil_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_sigil_label.add_theme_constant_override("shadow_offset_x", 2)
	_sigil_label.add_theme_constant_override("shadow_offset_y", 2)
	sigil_row.add_child(_sigil_label)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	top_left.add_child(time_row)
	_time_icon = Label.new()
	_time_icon.text = "☀"
	_time_icon.add_theme_font_size_override("font_size", 16)
	_time_icon.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	_time_icon.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_time_icon.add_theme_constant_override("shadow_offset_x", 1)
	_time_icon.add_theme_constant_override("shadow_offset_y", 1)
	time_row.add_child(_time_icon)
	_time_label = Label.new()
	_time_label.text = "07:40 AM · Day"
	_time_label.add_theme_font_size_override("font_size", 15)
	_time_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.88))
	_time_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_time_label.add_theme_constant_override("shadow_offset_x", 1)
	_time_label.add_theme_constant_override("shadow_offset_y", 1)
	time_row.add_child(_time_label)

	_quest_label = Label.new()
	_quest_label.text = ""
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_label.add_theme_font_size_override("font_size", 15)
	_quest_label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0, 0.92))
	_quest_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_quest_label.add_theme_constant_override("shadow_offset_x", 1)
	_quest_label.add_theme_constant_override("shadow_offset_y", 1)
	top_left.add_child(_quest_label)

	# ---- top-right: compass + pause --------------------------------------
	var top_right := HBoxContainer.new()
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -530
	top_right.offset_top = 16
	top_right.offset_right = -22
	top_right.offset_bottom = 70
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 14)
	root.add_child(top_right)

	_compass = Label.new()
	_compass.text = "✦ —"
	_compass.add_theme_font_size_override("font_size", 18)
	_compass.add_theme_color_override("font_color", UI.ACCENT)
	_compass.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_compass.add_theme_constant_override("shadow_offset_x", 2)
	_compass.add_theme_constant_override("shadow_offset_y", 2)
	top_right.add_child(_compass)

	var map_button := Button.new()
	map_button.name = "MapButton"
	map_button.text = "Map"
	map_button.custom_minimum_size = Vector2(88, 46)
	UI.button(map_button)
	UI.icon(map_button, "Map")
	map_button.pressed.connect(_toggle_map)
	top_right.add_child(map_button)

	var quest_button := Button.new()
	quest_button.name = "QuestsButton"
	quest_button.text = "Quests"
	quest_button.custom_minimum_size = Vector2(88, 46)
	UI.button(quest_button)
	UI.icon(quest_button, "Quests")
	quest_button.pressed.connect(_toggle_quest_box)
	top_right.add_child(quest_button)

	var pause_btn := _round_button("", Vector2(46, 46))
	UI.icon(pause_btn, "Pause")
	pause_btn.tooltip_text = "Pause"
	pause_btn.pressed.connect(_pause)
	top_right.add_child(pause_btn)

	# Compact, scrollable quest list; the game continues while it is open.
	_quest_box = PanelContainer.new()
	_quest_box.name = "QuestBox"
	_quest_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_quest_box.offset_left = -370
	_quest_box.offset_right = -22
	_quest_box.offset_top = 76
	_quest_box.offset_bottom = 370
	_quest_box.add_theme_stylebox_override("panel", UI.panel(12.0, 0.96))
	_quest_box.visible = false
	root.add_child(_quest_box)
	var box_contents := VBoxContainer.new()
	_quest_box.add_child(box_contents)
	var box_heading := Label.new()
	box_heading.text = "QUESTS"
	box_heading.add_theme_color_override("font_color", UI.ACCENT)
	box_heading.add_theme_font_size_override("font_size", 18)
	box_contents.add_child(box_heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box_contents.add_child(scroll)
	_quest_list = Label.new()
	_quest_list.name = "QuestList"
	_quest_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quest_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quest_list.add_theme_font_size_override("font_size", 15)
	scroll.add_child(_quest_list)

	# ---- bottom-left: the Wander spell wheel ---------------------------
	# (The old party-swap strip used to live here. Party switching is on the
	# keyboard/T key and the pause menu; the thumb corner belongs to spells.)
	var wheel_script := load(SPELL_WHEEL_PATH)
	if wheel_script != null:
		_spell_wheel = wheel_script.new()
	else:
		push_error("LastStar: could not load " + SPELL_WHEEL_PATH)
	if _spell_wheel != null:
		_spell_wheel.name = "SpellWheel"
		root.add_child(_spell_wheel)

	# ---- bottom-center: stamina + burst energy -------------------------
	var bottom_center := VBoxContainer.new()
	bottom_center.name = "BottomCenter"
	bottom_center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom_center.offset_left = -290
	bottom_center.offset_right = 80
	bottom_center.offset_top = -178
	bottom_center.offset_bottom = -18
	bottom_center.add_theme_constant_override("separation", 6)
	root.add_child(bottom_center)

	var navigation := HBoxContainer.new()
	navigation.name = "GameplayNavigation"
	navigation.alignment = BoxContainer.ALIGNMENT_CENTER
	navigation.add_theme_constant_override("separation", 4)
	bottom_center.add_child(navigation)
	for entry in [["Inventory", "Bag", "Inventory"], ["Journal", "Journal", "Character"]]:
		var button := Button.new()
		button.name = entry[0] + "Button"
		button.text = entry[1]
		button.custom_minimum_size = Vector2(0, 34)
		button.add_theme_font_size_override("font_size", 12)
		_compact_bar_button(button, "Quests" if entry[0] == "Journal" else str(entry[0]))
		button.pressed.connect(_open_adventure.bind(entry[2]))
		navigation.add_child(button)

	var talk := Button.new()
	talk.name = "TalkButton"
	talk.text = "Talk"
	talk.custom_minimum_size = Vector2(0, 34)
	talk.add_theme_font_size_override("font_size", 12)
	_compact_bar_button(talk)
	talk.pressed.connect(_talk_to_guard)
	navigation.add_child(talk)
	_context_button = Button.new()
	_context_button.name = "NearbyObjectButton"
	_context_button.custom_minimum_size = Vector2(110, 38)
	_context_button.visible = false
	UI.button(_context_button)
	_context_button.pressed.connect(_use_nearby_house_object)
	bottom_center.add_child(_context_button)
	var dodge := Button.new()
	dodge.name = "DodgeButton"
	dodge.text = "Dodge"
	dodge.custom_minimum_size = Vector2(0, 34)
	dodge.add_theme_font_size_override("font_size", 12)
	_compact_bar_button(dodge)
	dodge.pressed.connect(func(): _emit_action("dodge"))
	navigation.add_child(dodge)
	var heavy := Button.new()
	heavy.name = "HeavyButton"
	heavy.text = "Heavy"
	heavy.custom_minimum_size = Vector2(0, 34)
	heavy.add_theme_font_size_override("font_size", 12)
	_compact_bar_button(heavy)
	heavy.pressed.connect(func(): _emit_action("heavy_attack"))
	navigation.add_child(heavy)
	var parry := Button.new()
	parry.name = "ParryButton"
	parry.text = "Parry"
	parry.custom_minimum_size = Vector2(0, 34)
	parry.add_theme_font_size_override("font_size", 12)
	_compact_bar_button(parry)
	parry.pressed.connect(func(): _emit_action("parry"))
	navigation.add_child(parry)

	var energy_row := HBoxContainer.new()
	energy_row.add_theme_constant_override("separation", 8)
	energy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_center.add_child(energy_row)
	var e_label := Label.new()
	e_label.text = "Burst"
	e_label.add_theme_font_size_override("font_size", 13)
	e_label.add_theme_color_override("font_color", Color(1, 0.92, 0.65))
	energy_row.add_child(e_label)
	_energy = ProgressBar.new()
	_energy.max_value = Game.MAX_ENERGY
	_energy.custom_minimum_size = Vector2(220, 12)
	_energy.show_percentage = false
	_energy.add_theme_stylebox_override("background", _bar_bg())
	_energy.add_theme_stylebox_override("fill", _bar_fill(Color(0.70, 0.65, 0.98)))
	energy_row.add_child(_energy)

	_stamina = ProgressBar.new()
	_stamina.max_value = Game.MAX_STAMINA
	_stamina.custom_minimum_size = Vector2(330, 10)
	_stamina.show_percentage = false
	_stamina.add_theme_stylebox_override("background", _bar_bg())
	_stamina.add_theme_stylebox_override("fill", _bar_fill(Color(0.65, 0.80, 1.0)))
	bottom_center.add_child(_stamina)

	# ---- bottom-right: actions ------------------------------------------
	var actions := HBoxContainer.new()
	actions.name = "ActionCluster"
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.offset_left = -470
	actions.offset_top = -156
	actions.offset_right = -24
	actions.offset_bottom = -24
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	root.add_child(actions)

	# Fires on press, repeats while held (see scripts/hold_button.gd). Godot's
	# `pressed` signal only fires on release, which felt like input lag on a
	# phone.
	var jump_btn := _action_button("Jump", Color(0.55, 0.9, 1.0), Vector2(84, 84), "jump")
	actions.add_child(jump_btn)
	HoldButton.bind(jump_btn, _press_jump)

	_skill_button = _action_button("Skill", Color(0.5, 0.95, 0.75), Vector2(100, 100), "skill")
	actions.add_child(_skill_button)
	HoldButton.bind(_skill_button, func(): _emit_action("skill"))

	var attack_btn := _action_button("Slash", Color(1.0, 0.8, 0.45), Vector2(118, 118), "attack")
	actions.add_child(attack_btn)
	HoldButton.bind(attack_btn, func(): _emit_action("attack"))

	_burst_button = _action_button("Burst", Color(1.0, 0.72, 0.4), Vector2(100, 100), "burst")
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
	_pause_panel.add_theme_stylebox_override("panel", _panel_style())
	_pause_panel.visible = false
	root.add_child(_pause_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(pv)
	var ptitle := Label.new()
	ptitle.text = "✦  JOURNEY PAUSED  ✦"
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ptitle.add_theme_font_size_override("font_size", 24)
	ptitle.add_theme_color_override("font_color", UI.TEXT)
	pv.add_child(ptitle)
	var resume := _round_button("Resume", Vector2(300, 48))
	UI.button(resume, true)
	resume.pressed.connect(_resume)
	pv.add_child(resume)
	_quality_btn = _round_button("Quality: Balanced", Vector2(300, 44))
	UI.button(_quality_btn)
	_quality_btn.pressed.connect(_cycle_quality)
	pv.add_child(_quality_btn)
	var monitor_btn := _round_button("Performance monitor (F3)", Vector2(300, 44))
	UI.button(monitor_btn)
	monitor_btn.pressed.connect(_toggle_perf_monitor)
	pv.add_child(monitor_btn)
	var repair := _round_button("Repair view (if the world is black)", Vector2(300, 44))
	UI.button(repair)
	repair.pressed.connect(_repair_view)
	pv.add_child(repair)
	var to_menu := _round_button("Return to the menu", Vector2(300, 44))
	UI.button(to_menu)
	to_menu.pressed.connect(func(): Game.quit_to_menu())
	pv.add_child(to_menu)
	var hint := Label.new()
	hint.text = "WASD · Shift sprint · Space jump/glide · C dodge\nLMB attack · R heavy · E skill · Q burst · 1–5 spells"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9, 0.85))
	pv.add_child(hint)

	# ---- win banner -----------------------------------------------------
	_win_panel = PanelContainer.new()
	_win_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_win_panel.offset_left = -280
	_win_panel.offset_right = 280
	_win_panel.offset_top = -170
	_win_panel.offset_bottom = 170
	_win_panel.add_theme_stylebox_override("panel", _panel_style())
	_win_panel.visible = false
	root.add_child(_win_panel)

	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 12)
	_win_panel.add_child(wv)
	var wtitle := Label.new()
	wtitle.text = "Starlight Restored"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wtitle.add_theme_font_size_override("font_size", 34)
	wtitle.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	wv.add_child(wtitle)
	_win_label = Label.new()
	_win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_win_label.add_theme_font_size_override("font_size", 16)
	wv.add_child(_win_label)
	var back := _round_button("Return to the menu", Vector2(280, 46))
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


## A round action button with a drawn icon plus a small caption underneath.
## Text-only buttons read poorly on a phone: an icon is recognisable at a glance
## while a word has to be read every time.
func _action_button(text: String, _color: Color, size: Vector2, icon_name: String = "") -> Button:
	var b := _round_button("", size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.25, 0.84)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.76, 0.75, 0.98, 0.88)
	var r := int(min(size.x, size.y) * 0.5)
	sb.corner_radius_top_left = r
	sb.corner_radius_top_right = r
	sb.corner_radius_bottom_left = r
	sb.corner_radius_bottom_right = r
	b.add_theme_stylebox_override("normal", sb)
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.30, 0.26, 0.50, 0.96)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_font_size_override("font_size", 17)

	var tex := _icon_texture(icon_name)
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Icon fills the disc; the caption sits in the lower third.
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var pad := size.x * 0.16
		pic.offset_left = pad
		pic.offset_top = pad * 0.7
		pic.offset_right = -pad
		pic.offset_bottom = -pad
		b.add_child(pic)

		if text != "":
			var cap := Label.new()
			cap.text = text
			cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cap.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			cap.add_theme_font_size_override("font_size", maxi(11, int(size.x * 0.15)))
			cap.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
			cap.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
			cap.add_theme_constant_override("shadow_offset_x", 1)
			cap.add_theme_constant_override("shadow_offset_y", 1)
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			cap.offset_top = -maxi(16, int(size.y * 0.26))
			b.add_child(cap)
	else:
		b.text = text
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
	var actor := get_tree().get_first_node_in_group("player") as Node3D
	var target: Dictionary = {}
	if actor != null and not Game.is_paused and not Game.has_won:
		target = _nearest_story_interaction(actor)
		if target.is_empty(): target = _nearest_house_interaction(actor)
		if target.is_empty():
			var npc := _nearest_story_npc(actor)
			if npc != null: target = {"name": "Talk to " + _npc_name(npc)}
	_context_button.visible = not target.is_empty()
	if not target.is_empty(): _context_button.text = str(target["name"])


func _talk_to_guard() -> void:
	if Game.is_paused or Game.has_won:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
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
		var player := get_tree().get_first_node_in_group("player")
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
	var player := get_tree().get_first_node_in_group("player")
	if player == null or _compass == null:
		return
	var ppos: Vector3 = (player as Node3D).global_position
	var best_sq := INF
	var target: Node3D = null
	for sigil in get_tree().get_nodes_in_group("sigil"):
		if sigil is Node3D:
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


func _refresh_stats() -> void:
	# Party HP lives in the pause menu and the character sheet now that the
	# bottom-left strip is the spell wheel. Keep the quality label in sync here
	# since stats_changed fires on every energy/stamina change.
	_update_quality_label()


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
