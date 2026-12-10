extends RefCounted
## Genshin Impact & Wuthering Waves inspired celestial anime UI palette and controls.

const INK := Color(0.065, 0.075, 0.125, 0.94)
const INK_LIGHT := Color(0.11, 0.125, 0.19, 0.88)
const EDGE := Color(0.88, 0.78, 0.58, 0.82)
const EDGE_CYAN := Color(0.38, 0.86, 0.96, 0.85)
const TEXT := Color(0.96, 0.97, 1.0, 1.0)
const TEXT_MUTED := Color(0.72, 0.76, 0.84, 0.92)
const TEXT_DARK := Color(0.14, 0.12, 0.10, 1.0)
const ACCENT := Color(0.94, 0.84, 0.62, 1.0)
const GOLD := Color(0.96, 0.86, 0.60, 1.0)
const CYAN := Color(0.36, 0.88, 0.96, 1.0)
const PYRO := Color(0.98, 0.44, 0.26, 1.0)
const ELECTRO := Color(0.76, 0.52, 0.98, 1.0)
const ANEMO := Color(0.32, 0.88, 0.72, 1.0)

const ICONS := {
	"Wardrobe": preload("res://icons/ui/shirt_1.png"),
	"Profile": preload("res://icons/ui/singleplayer.png"),
	"Character": preload("res://icons/ui/singleplayer.png"),
	"Companions": preload("res://icons/ui/singleplayer.png"),
	"Settings": preload("res://icons/ui/gear.png"),
	"Shop": preload("res://icons/ui/shoppingCart.png"),
	"Inventory": preload("res://icons/ui/menuGrid.png"),
	"Quests": preload("res://icons/ui/book_2.png"),
	"Map": preload("res://icons/ui/home.png"),
	"Story": preload("res://icons/ui/book_2.png"),
	"Wish": preload("res://icons/ui/star.png"),
	"Level Up": preload("res://icons/ui/plus.png"),
	"Dialogue": preload("res://icons/ui/menuList.png"),
	"Weapon": preload("res://icons/ui/sword_7.png"),
	"Clothing": preload("res://icons/ui/shirt_1.png"),
	"Backpack": preload("res://icons/ui/breastplate.png"),
	"Audio": preload("res://icons/ui/audioOn.png"),
	"Controls": preload("res://icons/ui/gamepad.png"),
	"Play": preload("res://icons/ui/open.png"),
	"Pause": preload("res://icons/ui/pause.png"),
	"Close": preload("res://icons/ui/cross.png"),
	"Return": preload("res://icons/ui/return.png"),
	"Potion": preload("res://icons/items/potion.svg"),
	"Sora": preload("res://icons/characters/sora_portrait.png"),
	"Ember": preload("res://icons/characters/ember_portrait.png"),
	"Volt": preload("res://icons/characters/volt_portrait.png"),
	"Terminal": preload("res://icons/ui/terminal_crest.png"),
}


static var _panel_cache: Dictionary = {}
static var _btn_styles: Dictionary = {}
static var _empty_focus: StyleBoxEmpty


static func icon(button_node: Button, key: String) -> void:
	if ICONS.has(key):
		button_node.icon = ICONS[key]
		button_node.expand_icon = true
		button_node.add_theme_constant_override("icon_max_width", 22)
		button_node.add_theme_constant_override("h_separation", 8)
		button_node.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func panel(padding: float = 24.0, opacity: float = 0.94) -> StyleBoxFlat:
	var key := "%.1f:%.2f" % [padding, opacity]
	if _panel_cache.has(key):
		return _panel_cache[key]
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK.r, INK.g, INK.b, opacity)
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(10)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	style.shadow_color = Color(0.01, 0.02, 0.06, 0.65)
	style.shadow_size = 14
	_panel_cache[key] = style
	return style


static func sub_panel(padding: float = 12.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = INK_LIGHT
	style.border_color = Color(EDGE.r, EDGE.g, EDGE.b, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func button(button_node: Button, highlighted: bool = false, compact: bool = false) -> void:
	var key := ("hi" if highlighted else "lo") + ("_compact" if compact else "")
	if not _btn_styles.has(key):
		var normal := StyleBoxFlat.new()
		if highlighted:
			normal.bg_color = Color(0.94, 0.84, 0.62, 0.98)
			normal.border_color = Color(1.0, 0.94, 0.82, 0.95)
		else:
			normal.bg_color = Color(0.12, 0.13, 0.20, 0.88)
			normal.border_color = Color(0.85, 0.76, 0.58, 0.65)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(14 if compact else 18)
		normal.content_margin_left = 10 if compact else 18
		normal.content_margin_right = 10 if compact else 18
		normal.content_margin_top = 6 if compact else 9
		normal.content_margin_bottom = 6 if compact else 9

		var hover := normal.duplicate() as StyleBoxFlat
		if highlighted:
			hover.bg_color = Color(1.0, 0.92, 0.74, 1.0)
			hover.border_color = Color(1.0, 1.0, 0.92, 1.0)
		else:
			hover.bg_color = Color(0.20, 0.22, 0.32, 0.95)
			hover.border_color = Color(0.42, 0.88, 0.98, 0.90)
		_btn_styles[key] = [normal, hover]

	if _empty_focus == null:
		_empty_focus = StyleBoxEmpty.new()
	var pair: Array = _btn_styles[key]
	button_node.add_theme_stylebox_override("normal", pair[0])
	button_node.add_theme_stylebox_override("hover", pair[1])
	button_node.add_theme_stylebox_override("pressed", pair[1])
	button_node.add_theme_stylebox_override("focus", _empty_focus)
	button_node.add_theme_color_override("icon_normal_color", TEXT_DARK if highlighted else TEXT)
	button_node.add_theme_color_override("icon_hover_color", TEXT_DARK if highlighted else TEXT)
	button_node.add_theme_color_override("icon_pressed_color", TEXT_DARK if highlighted else TEXT)
	button_node.add_theme_color_override("font_color", TEXT_DARK if highlighted else TEXT)
	button_node.add_theme_color_override("font_hover_color", TEXT_DARK if highlighted else GOLD)
	button_node.add_theme_color_override("font_pressed_color", TEXT_DARK if highlighted else GOLD)
	button_node.add_theme_color_override("font_focus_color", TEXT_DARK if highlighted else TEXT)


static func element_color(element_name: String) -> Color:
	match element_name.to_lower():
		"anemo", "wind", "glacio": return ANEMO
		"pyro", "fire", "fusion": return PYRO
		"electro", "thunder", "conducto": return ELECTRO
		"hydro", "water": return CYAN
		_: return GOLD
