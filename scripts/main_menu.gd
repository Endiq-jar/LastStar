extends Control
## Title menu, with a static illustration rather than an always-rendering 3D
## viewport so the menu stays inexpensive on mobile devices.

const UI := preload("res://scripts/ui_style.gd")
const AdventureMenu := preload("res://scripts/adventure_menu.gd")
var _home_menu: Control
var _account_label: Label
var _account_btn: Button
const TITLE_BACKGROUND := preload("res://assets/ui/celestial_title.webp")

@onready var start_btn: Button = %StartButton
@onready var quit_btn: Button = %QuitButton
@onready var party_row: HBoxContainer = %PartyRow
@onready var quality_btn: Button = %QualityButton


func _ready() -> void:
	Game.set_paused(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.reset_run()
	Game.load_collection()
	_build_background()
	_style_menu()
	start_btn.pressed.connect(_on_start)
	quit_btn.pressed.connect(func(): get_tree().quit())
	quality_btn.pressed.connect(_cycle_quality)
	start_btn.grab_focus()
	if Game.is_mobile() or OS.has_feature("web"):
		quit_btn.visible = false
	_update_quality_label()
	_fill_party()
	_build_home_navigation()
	Game.auth_changed.connect(_refresh_account_bar)
	_refresh_account_bar()
	Game.ensure_authenticated.call_deferred()


func _build_home_navigation() -> void:
	start_btn.text = "✦  START JOURNEY  ✦"
	start_btn.custom_minimum_size = Vector2(0, 52)
	start_btn.add_theme_font_size_override("font_size", 18)
	UI.button(start_btn, true, true)
	quality_btn.visible = false
	var box := start_btn.get_parent() as VBoxContainer
	var grid := GridContainer.new()
	grid.name = "HomeNavigation"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	box.move_child(grid, start_btn.get_index() + 1)
	for page in ["Wardrobe", "Profile", "Settings", "Shop"]:
		var button := Button.new()
		button.name = page + "Button"
		button.text = page
		button.custom_minimum_size = Vector2(0, 42)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button(button, false, true)
		UI.icon(button, page)
		button.pressed.connect(_open_home_page.bind(page))
		grid.add_child(button)
	var acc_row := HBoxContainer.new()
	acc_row.name = "AccountRow"
	acc_row.add_theme_constant_override("separation", 8)
	box.add_child(acc_row)
	box.move_child(acc_row, grid.get_index() + 1)
	_account_label = Label.new()
	_account_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_account_label.add_theme_font_size_override("font_size", 13)
	_account_label.add_theme_color_override("font_color", UI.GOLD)
	_account_label.clip_text = true
	acc_row.add_child(_account_label)
	_account_btn = Button.new()
	_account_btn.name = "AccountSwitchButton"
	_account_btn.custom_minimum_size = Vector2(136, 36)
	UI.button(_account_btn, false, true)
	_account_btn.pressed.connect(_on_account_pressed)
	acc_row.add_child(_account_btn)

	# Top-Right Server Bar (Genshin / WuWa style)
	var top_right := HBoxContainer.new()
	top_right.name = "TopRightMeta"
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -340
	top_right.offset_top = 20
	top_right.offset_right = -24
	top_right.offset_bottom = 56
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 12)
	add_child(top_right)

	var server_badge := Label.new()
	server_badge.text = "✦ Server: Solaris Prime · Ping: 18ms"
	server_badge.add_theme_font_size_override("font_size", 12)
	server_badge.add_theme_color_override("font_color", UI.CYAN)
	server_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	server_badge.add_theme_constant_override("shadow_offset_x", 1)
	server_badge.add_theme_constant_override("shadow_offset_y", 1)
	top_right.add_child(server_badge)

	# Bottom-Right Version & Engine Info
	var bottom_right := Label.new()
	bottom_right.name = "VersionLabel"
	bottom_right.text = "✦ LastStar v1.2.0 · Open World Action RPG"
	bottom_right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.offset_left = -340
	bottom_right.offset_top = -42
	bottom_right.offset_right = -24
	bottom_right.offset_bottom = -16
	bottom_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom_right.add_theme_font_size_override("font_size", 11)
	bottom_right.add_theme_color_override("font_color", Color(0.75, 0.80, 0.92, 0.75))
	add_child(bottom_right)

	_home_menu = AdventureMenu.new()
	_home_menu.set("home_mode", true)
	add_child(_home_menu)


func _refresh_account_bar() -> void:
	if _account_label == null or _account_btn == null:
		return
	var mgr := Game.auth_manager()
	if mgr != null and bool(mgr.call("is_signed_in")):
		var dname := str(mgr.call("current_display_name"))
		var prov := str(mgr.call("provider_label"))
		_account_label.text = "%s · %s" % [dname, prov]
		_account_btn.text = "Switch / Account"
	else:
		_account_label.text = "Not signed in"
		_account_btn.text = "Sign In"


func _on_account_pressed() -> void:
	if Game.is_authenticated():
		Game.show_auth_gate(true)
	else:
		Game.ensure_authenticated()


func _open_home_page(page: String) -> void:
	if not Game.is_authenticated() and not Game.is_automated_env():
		Game.ensure_authenticated()
		return
	_home_menu.call("open_menu", page)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _home_menu != null and _home_menu.visible:
		_home_menu.call("close_menu")
		get_viewport().set_input_as_handled()


func _build_background() -> void:
	var art := TextureRect.new()
	art.name = "CelestialBackground"
	art.texture = TITLE_BACKGROUND
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	move_child(art, 0)


func _style_menu() -> void:
	var panel := get_node("LeftPanel/Panel") as PanelContainer
	get_node("LeftPanel/Panel/VBox/Blurb").visible = false
	get_node("LeftPanel/Panel/VBox/Footer").visible = false
	get_node("LeftPanel/Panel/VBox/Spacer").visible = false
	panel.add_theme_stylebox_override("panel", UI.panel(20.0, 0.92))
	start_btn.text = "✦  START JOURNEY  ✦"
	start_btn.custom_minimum_size = Vector2(0, 48)
	start_btn.add_theme_font_size_override("font_size", 16)
	UI.button(start_btn, true, true)
	UI.icon(start_btn, "Play")
	UI.icon(quit_btn, "Return")
	UI.button(quality_btn, false, true)
	UI.button(quit_btn, false, true)


func _cycle_quality() -> void:
	Game.cycle_quality()
	_update_quality_label()


func _update_quality_label() -> void:
	quality_btn.text = "✦  Graphics: %s" % Game.quality_name()


func _fill_party() -> void:
	for i in range(Game.PARTY.size()):
		var data: Dictionary = Game.PARTY[i]
		var c_name: String = str(data.get("name", "Hero"))
		var c_elem: String = str(data.get("element", "Anemo"))
		var elem_col: Color = UI.element_color(c_elem)

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(76, 96)
		var c_style := StyleBoxFlat.new()
		c_style.bg_color = Color(0.06, 0.08, 0.14, 0.85)
		c_style.border_width_left = 1
		c_style.border_width_top = 1
		c_style.border_width_right = 1
		c_style.border_width_bottom = 1
		c_style.border_color = UI.EDGE
		c_style.corner_radius_top_left = 8
		c_style.corner_radius_top_right = 8
		c_style.corner_radius_bottom_left = 8
		c_style.corner_radius_bottom_right = 8
		card.add_theme_stylebox_override("panel", c_style)
		party_row.add_child(card)

		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 3)
		card.add_child(v)

		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(44, 44)
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if UI.ICONS.has(c_name):
			port.texture = UI.ICONS[c_name]
		v.add_child(port)

		var name_label := Label.new()
		name_label.text = c_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94))
		v.add_child(name_label)

		var element := Label.new()
		element.text = c_elem
		element.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		element.add_theme_font_size_override("font_size", 11)
		element.add_theme_color_override("font_color", elem_col)
		v.add_child(element)


func _on_start() -> void:
	if not Game.is_authenticated() and not Game.is_automated_env():
		Game.ensure_authenticated()
		return
	Game.start_game()
