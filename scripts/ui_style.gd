extends RefCounted
## Shared celestial UI palette and lightweight Godot controls.
##
## One module backs every screen in the game (HUD, menus, world map, dialogue,
## auth/network gates, settings). Deepen or retune the look here and it
## reaches the whole game without touching individual screens.

const INK := Color(0.043, 0.047, 0.118, 0.93)       # deep indigo-violet glass
const INK_RAISED := Color(0.078, 0.078, 0.165, 0.97) # slightly lighter card, for nested panels
const EDGE := Color(0.64, 0.70, 0.96, 0.55)          # starlight periwinkle border
const EDGE_BRIGHT := Color(0.78, 0.82, 1.0, 0.85)    # focus/hover border glow
const TEXT := Color(0.94, 0.95, 1.0, 1.0)
const TEXT_DIM := Color(0.72, 0.75, 0.92, 0.85)
const ACCENT := Color(0.95, 0.78, 0.42, 1.0)         # warm gilded gold
const ACCENT_BRIGHT := Color(1.0, 0.88, 0.56, 1.0)
const GLOW := Color(0.30, 0.38, 0.95, 0.22)          # soft blue-violet bloom for shadows
const DANGER := Color(1.0, 0.45, 0.45, 1.0)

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
static var _chip_cache: Dictionary = {}
static var _empty_focus: StyleBoxEmpty


static func icon(button_node: Button, key: String) -> void:
	if ICONS.has(key):
		button_node.icon = ICONS[key]
		button_node.expand_icon = true
		button_node.add_theme_constant_override("icon_max_width", 23)
		button_node.add_theme_constant_override("h_separation", 10)
		button_node.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT


## Core glass card used for every window, panel and dialogue box in the game.
## Deeper ink, a brighter starlit edge, a taller corner radius for a more
## "modern, elegant" silhouette, and a soft colour-bloom shadow instead of a
## flat black drop shadow.
static func panel(padding: float = 24.0, opacity: float = 0.94, raised: bool = false) -> StyleBoxFlat:
	var key := "%.1f:%.2f:%s" % [padding, opacity, raised]
	if _panel_cache.has(key):
		return _panel_cache[key]
	var base := INK_RAISED if raised else INK
	var style := StyleBoxFlat.new()
	style.bg_color = Color(base.r, base.g, base.b, opacity)
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.set_corner_radius_all(14)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	style.shadow_color = GLOW
	style.shadow_size = 16
	style.anti_aliasing = true
	_panel_cache[key] = style
	return style


## Small pill panel for currency counters, status badges and account tags.
static func chip(panel_node: PanelContainer, accent_border: bool = false) -> void:
	var key := "chip_%s" % accent_border
	if not _chip_cache.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = Color(INK.r, INK.g, INK.b, 0.82)
		style.border_color = ACCENT if accent_border else EDGE
		style.set_border_width_all(1)
		style.set_corner_radius_all(999)
		style.content_margin_left = 14
		style.content_margin_right = 14
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		_chip_cache[key] = style
	panel_node.add_theme_stylebox_override("panel", _chip_cache[key])


## Large display heading (screen titles, menu banners) — gold, with a soft
## dark outline so it stays legible over painted backgrounds.
static func title(label_node: Label, size: int = 30) -> void:
	label_node.add_theme_font_size_override("font_size", size)
	label_node.add_theme_color_override("font_color", ACCENT_BRIGHT)
	label_node.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.08, 0.85))
	label_node.add_theme_constant_override("outline_size", 6)


## Thin gilded divider for separating sections inside a panel.
static func divider(sep_node: Control) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.35)
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	sep_node.add_theme_stylebox_override("separator", style)


static func button(button_node: Button, highlighted: bool = false, compact: bool = false) -> void:
	var key := ("hi" if highlighted else "lo") + ("_compact" if compact else "")
	if not _btn_styles.has(key):
		var radius := 8 if compact else 12
		var normal := StyleBoxFlat.new()
		normal.bg_color = ACCENT if highlighted else Color(0.12, 0.12, 0.24, 0.80)
		normal.border_color = ACCENT_BRIGHT if highlighted else EDGE
		normal.set_border_width_all(1)
		normal.set_corner_radius_all(radius)
		normal.content_margin_left = 10 if compact else 18
		normal.content_margin_right = 10 if compact else 18
		normal.content_margin_top = 7 if compact else 9
		normal.content_margin_bottom = 7 if compact else 9
		normal.anti_aliasing = true
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = ACCENT_BRIGHT if highlighted else Color(0.22, 0.20, 0.38, 0.94)
		hover.border_color = ACCENT_BRIGHT if highlighted else EDGE_BRIGHT
		hover.shadow_color = GLOW
		hover.shadow_size = 8
		_btn_styles[key] = [normal, hover]
	if _empty_focus == null:
		_empty_focus = StyleBoxEmpty.new()
	var pair: Array = _btn_styles[key]
	button_node.add_theme_stylebox_override("normal", pair[0])
	button_node.add_theme_stylebox_override("hover", pair[1])
	button_node.add_theme_stylebox_override("pressed", pair[1])
	button_node.add_theme_stylebox_override("focus", _empty_focus)
	button_node.add_theme_color_override("icon_normal_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("icon_hover_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("icon_pressed_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("font_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("font_hover_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("font_pressed_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
	button_node.add_theme_color_override("font_focus_color", Color(0.14, 0.11, 0.05) if highlighted else TEXT)
