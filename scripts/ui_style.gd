extends RefCounted
## Shared celestial UI palette and lightweight Godot controls.

const INK := Color(0.055, 0.055, 0.13, 0.94)
const EDGE := Color(0.77, 0.72, 0.85, 0.62)
const TEXT := Color(0.95, 0.95, 1.0, 1.0)
const ACCENT := Color(0.90, 0.82, 0.66, 1.0)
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
}


static var _panel_cache: Dictionary = {}
static var _btn_styles: Dictionary = {}
static var _empty_focus: StyleBoxEmpty


static func icon(button_node: Button, key: String) -> void:
	if ICONS.has(key):
		button_node.icon = ICONS[key]
		button_node.expand_icon = true
		button_node.add_theme_constant_override("icon_max_width", 23)
		button_node.add_theme_constant_override("h_separation", 10)
		button_node.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func panel(padding: float = 24.0, opacity: float = 0.94) -> StyleBoxFlat:
	var key := "%.1f:%.2f" % [padding, opacity]
	if _panel_cache.has(key):
		return _panel_cache[key]
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK.r, INK.g, INK.b, opacity)
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	style.shadow_color = Color(0.02, 0.02, 0.08, 0.45)
	style.shadow_size = 10
	_panel_cache[key] = style
	return style


static func button(button_node: Button, highlighted: bool = false, compact: bool = false) -> void:
	var key := ("hi" if highlighted else "lo") + ("_compact" if compact else "")
	if not _btn_styles.has(key):
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.91, 0.82, 0.66, 0.98) if highlighted else Color(0.14, 0.13, 0.26, 0.85)
		normal.border_color = Color(0.73, 0.74, 0.97, 0.68)
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(5)
		normal.content_margin_left = 8 if compact else 16
		normal.content_margin_right = 8 if compact else 16
		normal.content_margin_top = 6 if compact else 8
		normal.content_margin_bottom = 6 if compact else 8
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.98, 0.90, 0.74, 0.98) if highlighted else Color(0.29, 0.25, 0.42, 0.96)
		_btn_styles[key] = [normal, hover]
	if _empty_focus == null:
		_empty_focus = StyleBoxEmpty.new()
	var pair: Array = _btn_styles[key]
	button_node.add_theme_stylebox_override("normal", pair[0])
	button_node.add_theme_stylebox_override("hover", pair[1])
	button_node.add_theme_stylebox_override("pressed", pair[1])
	button_node.add_theme_stylebox_override("focus", _empty_focus)
	button_node.add_theme_color_override("icon_normal_color", Color(0.16, 0.12, 0.22) if highlighted else TEXT)
	button_node.add_theme_color_override("icon_hover_color", Color(0.16, 0.12, 0.22) if highlighted else TEXT)
	button_node.add_theme_color_override("icon_pressed_color", Color(0.16, 0.12, 0.22) if highlighted else TEXT)
	button_node.add_theme_color_override("font_color", Color(0.12, 0.10, 0.25) if highlighted else TEXT)
	button_node.add_theme_color_override("font_hover_color", Color(0.12, 0.10, 0.25) if highlighted else TEXT)
	button_node.add_theme_color_override("font_pressed_color", Color(0.12, 0.10, 0.25) if highlighted else TEXT)
	button_node.add_theme_color_override("font_focus_color", Color(0.12, 0.10, 0.25) if highlighted else TEXT)
