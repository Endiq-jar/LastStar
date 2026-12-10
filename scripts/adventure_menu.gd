extends Control
## Offline adventure screens. No real-money purchases or network accounts.

signal closed
const UI := preload("res://scripts/ui_style.gd")
const NpcAI := preload("res://scripts/npc_ai.gd")
const TABS := ["Character", "Companions", "Echoes", "Inventory", "Quests", "Wish", "Level Up", "Shop", "Profile", "Settings", "Story", "Wardrobe", "Dialogue", "Finale", "Epilogue"]
const HOME_TABS := ["Wardrobe", "Profile", "Settings", "Shop"]
const GAME_TABS := ["Inventory", "Character", "Echoes", "Quests", "Wish", "Level Up", "Story"]
var home_mode := false
var dialogue_site_id := ""
var dialogue_companion_id := ""
var shop_site_id := ""
var dialogue_resident_index := 0
const SETTLEMENTS := preload("res://scripts/settlement_data.gd")

var _npc_ai: Node
var _scroll: ScrollContainer
var _body: VBoxContainer
var _tab_buttons: Dictionary = {}
var _header: Label
var _balance: Label
var _tab := "Character"
var _status := ""
var _selected_item := ""
var _show_weapons := false
var _sort_alphabetical := false
var _binding_action := ""
var _close_button: Button
var _wander_slot := 0
var _wander_category := "All"
var _research_first := 0
var _research_second := 1
var _research_shape := 0
var _research_reach := 0
var _research_intensity := 0
var _side_quest_site := "ashvale"
var _chat_log_box: VBoxContainer
var _chat_input: LineEdit
var _chat_status: Label
var _chat_npc_key := ""
var _chat_npc_name := ""
var _active_chat_context: Dictionary = {}
var _settings_key_input: LineEdit
var _reconstructed_story_text := ""
var _story_reconstruction_status := ""
const ITEM_ICONS := {
	"Potion": preload("res://icons/items/potion.svg"),
	"Moonstone": preload("res://icons/items/moonstone.svg"),
	"Starflower": preload("res://icons/items/starflower.svg"),
	"Sunshard": preload("res://icons/items/sunshard.svg"),
	"Stormglass": preload("res://icons/items/stormglass.svg"),
}


func _ready() -> void:
	name = "AdventureMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_npc_ai = NpcAI.new()
	_npc_ai.name = "NpcAI"
	add_child(_npc_ai)
	_npc_ai.connect("reply_ready", _on_npc_ai_reply)
	_npc_ai.connect("story_reconstructed", _on_npc_ai_story_reconstructed)
	_build()
	Game.collection_changed.connect(_refresh)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.02, 0.09, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 24
	panel.offset_top = 20
	panel.offset_right = -24
	panel.offset_bottom = -20
	panel.add_theme_stylebox_override("panel", UI.panel(18.0, 0.97))
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	panel.add_child(layout)
	var bar := HBoxContainer.new()
	layout.add_child(bar)
	_header = Label.new()
	_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_theme_font_size_override("font_size", 25)
	_header.add_theme_color_override("font_color", UI.TEXT)
	bar.add_child(_header)
	var ane_icon := TextureRect.new()
	ane_icon.texture = preload("res://icons/items/ane.svg")
	ane_icon.custom_minimum_size = Vector2(25, 25)
	ane_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ane_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.add_child(ane_icon)
	_balance = Label.new()
	_balance.add_theme_font_size_override("font_size", 16)
	_balance.add_theme_color_override("font_color", UI.ACCENT)
	bar.add_child(_balance)
	var close := Button.new()
	close.text = ""
	close.tooltip_text = "Close"
	UI.icon(close, "Close")
	close.custom_minimum_size = Vector2(48, 42)
	UI.button(close)
	close.pressed.connect(close_menu)
	bar.add_child(close)
	_close_button = close
	# Persistent navigation rail mirrors the reference while keeping every
	# existing tab and the scrollable content area intact.
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 16)
	layout.add_child(content)
	var tabs: Array = HOME_TABS if home_mode else GAME_TABS
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 160
	rail.add_theme_constant_override("separation", 5)
	content.add_child(rail)
	for page in tabs:
		var tab := Button.new()
		tab.name = page.replace(" ", "") + "Tab"
		tab.text = page
		tab.custom_minimum_size = Vector2(0, 44)
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.add_theme_font_size_override("font_size", 15)
		UI.icon(tab, page)
		UI.button(tab)
		tab.pressed.connect(_select.bind(page))
		rail.add_child(tab)
		_tab_buttons[page] = tab
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	_scroll = scroll
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)

func open_menu(tab: String = "Character") -> void:
	if not TABS.has(tab):
		tab = "Character"
	if tab != "Dialogue":
		dialogue_companion_id = ""
	_tab = tab
	_status = ""
	visible = true
	if not home_mode:
		Game.set_paused(true)
	_refresh()
	_close_button.grab_focus()


func open_settlement_shop(site_id: String) -> void:
	if Game.SETTLEMENT_SHOPS.by_id(site_id).is_empty(): return
	shop_site_id = site_id
	open_menu("Shop")


func close_menu() -> void:
	shop_site_id = ""
	dialogue_companion_id = ""
	_chat_npc_key = ""
	if _npc_ai != null:
		_npc_ai.call("cancel_pending")
	_binding_action = ""
	visible = false
	if not home_mode:
		Game.set_paused(false)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	closed.emit()


func _select(tab: String) -> void:
	if tab != "Shop": shop_site_id = ""
	if tab != "Dialogue": dialogue_companion_id = ""
	_tab = tab
	_status = ""
	_refresh()


func _line(text: String, font_size: int = 17, color: Color = UI.TEXT) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_body.add_child(label)


func _action(text: String, callback: Callable, enabled: bool = true) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = not enabled
	UI.button(button)
	UI.icon(button, _action_icon(text))
	button.pressed.connect(callback)
	_body.add_child(button)


func _action_icon(text: String) -> String:
	var lower := text.to_lower()
	if lower.contains("potion"): return "Potion"
	if lower.contains("weapon") or lower.contains("blade") or lower.contains("sword"): return "Weapon"
	if lower.contains("outfit") or lower.contains("traveller") or lower.contains("hairpin"): return "Clothing"
	if lower.contains("backpack"): return "Backpack"
	if lower.contains("quest") or lower.contains("blueprint") or lower.contains("spell"): return "Quests"
	if _tab == "Settings": return "Settings"
	if _tab == "Shop": return "Shop"
	if _tab == "Wardrobe": return "Wardrobe"
	if _tab == "Character": return "Character"
	if _tab == "Inventory": return "Inventory"
	return "Wish" if _tab == "Wish" else "Story"


func _refresh() -> void:
	if _body == null or not visible:
		return
	_chat_log_box = null
	_chat_input = null
	_chat_status = null
	_settings_key_input = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for page in _tab_buttons:
		UI.button(_tab_buttons[page], page == _tab)
	_header.text = "✦  %s" % _tab.to_upper()
	_balance.text = "✧ %d starlight    ◇ %d Ane     " % [Game.starlight, Game.coins]
	match _tab:
		"Character": _character()
		"Companions": _companions()
		"Echoes": _echoes()
		"Inventory": _inventory()
		"Quests": _quests()
		"Wish": _wish()
		"Level Up": _level_up()
		"Shop": _shop()
		"Profile": _profile()
		"Settings": _settings()
		"Story": _story()
		"Wardrobe": _wardrobe()
		"Dialogue": _dialogue()
		"Finale": _finale_dialogue()
		"Epilogue": _epilogue()
	if _status != "":
		_line(_status, 16, UI.ACCENT)


func _character() -> void:
	var current := Game.character()
	var c_name: String = str(current.get("name", "Hero"))
	var c_elem: String = str(current.get("element", "Anemo"))
	var elem_col: Color = UI.element_color(c_elem)
	var c_lvl: int = Game.character_levels[Game.party_index]

	# Character Showcase Card (Genshin / WuWa style)
	var showcase := PanelContainer.new()
	showcase.custom_minimum_size = Vector2(0, 160)
	showcase.add_theme_stylebox_override("panel", UI.panel(14.0, 0.85))
	_body.add_child(showcase)

	var sc_hbox := HBoxContainer.new()
	sc_hbox.add_theme_constant_override("separation", 18)
	showcase.add_child(sc_hbox)

	# Avatar Portrait with gold border frame
	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(120, 120)
	var pf_style := StyleBoxFlat.new()
	pf_style.bg_color = Color(0.08, 0.10, 0.18, 0.9)
	pf_style.border_width_left = 2
	pf_style.border_width_top = 2
	pf_style.border_width_right = 2
	pf_style.border_width_bottom = 2
	pf_style.border_color = UI.GOLD
	pf_style.corner_radius_top_left = 10
	pf_style.corner_radius_top_right = 10
	pf_style.corner_radius_bottom_left = 10
	pf_style.corner_radius_bottom_right = 10
	port_frame.add_theme_stylebox_override("panel", pf_style)
	sc_hbox.add_child(port_frame)

	var port_tex := TextureRect.new()
	port_tex.custom_minimum_size = Vector2(116, 116)
	port_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if UI.ICONS.has(c_name):
		port_tex.texture = UI.ICONS[c_name]
	port_frame.add_child(port_tex)

	# Details Box
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 6)
	sc_hbox.add_child(details)

	var header_line := HBoxContainer.new()
	header_line.add_theme_constant_override("separation", 10)
	details.add_child(header_line)

	var name_lbl := Label.new()
	name_lbl.text = "%s  ·  %s" % [c_name, current.get("title", "Wayfarer")]
	name_lbl.add_theme_font_size_override("font_size", 22)
	name_lbl.add_theme_color_override("font_color", UI.GOLD)
	header_line.add_child(name_lbl)

	var elem_badge := Label.new()
	elem_badge.text = "✦ %s" % c_elem
	elem_badge.add_theme_font_size_override("font_size", 16)
	elem_badge.add_theme_color_override("font_color", elem_col)
	header_line.add_child(elem_badge)

	var stars := Label.new()
	stars.text = "★★★★★"
	stars.add_theme_font_size_override("font_size", 14)
	stars.add_theme_color_override("font_color", UI.GOLD)
	header_line.add_child(stars)

	var meta_lbl := Label.new()
	meta_lbl.text = "Level %d / 10   |   Weapon: %s" % [c_lvl, current.get("weapon", "Blade")]
	meta_lbl.add_theme_font_size_override("font_size", 14)
	meta_lbl.add_theme_color_override("font_color", Color(0.85, 0.90, 1.0))
	details.add_child(meta_lbl)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 3
	stats_grid.add_theme_constant_override("h_separation", 24)
	stats_grid.add_theme_constant_override("v_separation", 4)
	details.add_child(stats_grid)

	var s_hp := Label.new()
	s_hp.text = "Max HP:  %.0f / %.0f" % [Game.current_hp(), Game.max_hp()]
	s_hp.add_theme_font_size_override("font_size", 13)
	s_hp.add_theme_color_override("font_color", Color(0.3, 0.9, 0.6))
	stats_grid.add_child(s_hp)

	var s_atk := Label.new()
	s_atk.text = "Base ATK:  %.1f" % Game.attack_power()
	s_atk.add_theme_font_size_override("font_size", 13)
	s_atk.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	stats_grid.add_child(s_atk)

	var s_light := Label.new()
	s_light.text = "Energy / Light:  %.0f / %.0f (%.1f/s)" % [Game.energy, Game.max_energy(), Game.light_regen_rate()]
	s_light.add_theme_font_size_override("font_size", 13)
	s_light.add_theme_color_override("font_color", Color(0.75, 0.70, 1.0))
	stats_grid.add_child(s_light)

	var talents_lbl := Label.new()
	talents_lbl.text = "Resonance Skill: %s   ·   Resonance Liberation: %s" % [current.get("skill_name", "Skill"), current.get("burst_name", "Burst")]
	talents_lbl.add_theme_font_size_override("font_size", 13)
	talents_lbl.add_theme_color_override("font_color", Color(0.9, 0.92, 0.98))
	details.add_child(talents_lbl)

	_line("TRAVELLING PARTY / RESONATOR ROSTER", 15, UI.GOLD)
	for i in range(Game.PARTY.size()):
		var data: Dictionary = Game.PARTY[i]
		var is_active: bool = (i == Game.party_index)
		var p_name: String = str(data.get("name", "Hero"))
		var p_elem: String = str(data.get("element", "Anemo"))
		var p_lvl: int = Game.character_levels[i]
		var prefix := "▶ " if is_active else "  "
		_action("%s[%d]  %s   ·   %s   ·   Level %d%s" % [prefix, i + 1, p_name, p_elem, p_lvl, "   (ACTIVE)" if is_active else ""], _switch.bind(i))

	_line("COMPANIONS", 15, UI.GOLD)
	_action("Companions (%d / %d active) · Bonds, Synergies & Quests" % [Game.active_companions().size(), Game.MAX_ACTIVE_COMPANIONS], _select.bind("Companions"))

	_line("ECHOES & SONATA RESONANCE", 15, UI.GOLD)
	var sonata_counts := Game.get_active_sonatas()
	var sonata_str := ""
	for sn in sonata_counts:
		sonata_str += "%s (%d/5)  " % [sn, sonata_counts[sn]]
	if sonata_str.is_empty():
		sonata_str = "None active"
	_line("Active Sonata: %s · Crit Rate: %.1f%% · ATK Bonus: +%.0f" % [sonata_str, Game.get_echo_crit_rate() * 100.0, Game.get_echo_atk_bonus()], 13, UI.TEXT)
	_action("✦ Manage Echoes & Sonata Effects (%d Collected) ✦" % Game.echo_inventory.size(), _select.bind("Echoes"))


func _echoes() -> void:
	var sonata_panel := PanelContainer.new()
	sonata_panel.custom_minimum_size = Vector2(0, 110)
	sonata_panel.add_theme_stylebox_override("panel", UI.panel(12.0, 0.85))
	_body.add_child(sonata_panel)

	var sp_vbox := VBoxContainer.new()
	sp_vbox.add_theme_constant_override("separation", 6)
	sonata_panel.add_child(sp_vbox)

	var sp_title := Label.new()
	sp_title.text = "✦  SONATA RESONANCE EFFECTS (WUTHERING WAVES / GENSHIN ARTIFACTS)  ✦"
	sp_title.add_theme_font_size_override("font_size", 15)
	sp_title.add_theme_color_override("font_color", UI.GOLD)
	sp_vbox.add_child(sp_title)

	var sonata_counts: Dictionary = Game.get_active_sonatas()
	for s_name in Game.SONATA_SETS:
		var s_data: Dictionary = Game.SONATA_SETS[s_name]
		var count: int = int(sonata_counts.get(s_name, 0))
		var s_color: Color = s_data.get("color", UI.TEXT)
		var is_2pc := count >= 2
		var is_5pc := count >= 5
		var status_text := "[5-Piece Active]" if is_5pc else ("[2-Piece Active]" if is_2pc else "[Inactive]")

		var row := Label.new()
		row.text = "• %s (%d/5) %s: 2pc: %s | 5pc: %s" % [s_name, count, status_text, str(s_data["two_piece"]), str(s_data["five_piece"])]
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 13)
		row.add_theme_color_override("font_color", s_color if (is_2pc or is_5pc) else Color(0.6, 0.65, 0.75, 0.7))
		sp_vbox.add_child(row)

	_line("✦ EQUIPPED ECHO SLOTS (5 SLOTS)", 17, UI.ACCENT)
	for slot_idx in range(5):
		var slot_card := PanelContainer.new()
		slot_card.custom_minimum_size = Vector2(0, 72)
		slot_card.add_theme_stylebox_override("panel", UI.panel(10.0, 0.75))
		_body.add_child(slot_card)

		var sc_hbox := HBoxContainer.new()
		sc_hbox.add_theme_constant_override("separation", 12)
		slot_card.add_child(sc_hbox)

		var slot_label := Label.new()
		var slot_role := "MAIN ECHO (Active Skill)" if slot_idx == 0 else "SUB ECHO %d" % slot_idx
		slot_label.text = "Slot %d\n[%s]" % [slot_idx + 1, slot_role]
		slot_label.custom_minimum_size = Vector2(140, 0)
		slot_label.add_theme_font_size_override("font_size", 13)
		slot_label.add_theme_color_override("font_color", UI.GOLD if slot_idx == 0 else UI.ACCENT)
		sc_hbox.add_child(slot_label)

		var eq_id = Game.equipped_echoes[slot_idx]
		if eq_id == null or str(eq_id).is_empty():
			var empty_lbl := Label.new()
			empty_lbl.text = "Empty slot — select an Echo from the roster below to equip."
			empty_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty_lbl.add_theme_font_size_override("font_size", 13)
			empty_lbl.add_theme_color_override("font_color", Color(0.65, 0.7, 0.8, 0.6))
			sc_hbox.add_child(empty_lbl)
		else:
			var echo: Dictionary = Game.get_echo_by_id(str(eq_id))
			var info_vbox := VBoxContainer.new()
			info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sc_hbox.add_child(info_vbox)

			var e_title := Label.new()
			var stars := "★".repeat(clampi(int(echo.get("rarity", 3)), 1, 5))
			e_title.text = "%s %s (Lv. %d) · %s" % [stars, str(echo.get("name", "Echo")), int(echo.get("level", 1)), str(echo.get("sonata", ""))]
			e_title.add_theme_font_size_override("font_size", 14)
			var s_color: Color = Game.SONATA_SETS.get(str(echo.get("sonata", "")), {}).get("color", UI.ACCENT)
			e_title.add_theme_color_override("font_color", s_color)
			info_vbox.add_child(e_title)

			var ms: Dictionary = echo.get("main_stat", {})
			var e_stats := Label.new()
			e_stats.text = "Main: %s +%.1f" % [str(ms.get("stat", "Stat")), float(ms.get("value", 0.0))]
			e_stats.add_theme_font_size_override("font_size", 12)
			e_stats.add_theme_color_override("font_color", UI.TEXT)
			info_vbox.add_child(e_stats)

			var tune_btn := Button.new()
			tune_btn.text = "Tune / Lv+1"
			tune_btn.custom_minimum_size = Vector2(90, 36)
			UI.button(tune_btn)
			tune_btn.pressed.connect(func():
				Game.tune_echo(str(eq_id))
				_refresh()
			)
			sc_hbox.add_child(tune_btn)

			var unequip_btn := Button.new()
			unequip_btn.text = "Unequip"
			unequip_btn.custom_minimum_size = Vector2(80, 36)
			UI.button(unequip_btn)
			unequip_btn.pressed.connect(func():
				Game.unequip_echo(slot_idx)
				_refresh()
			)
			sc_hbox.add_child(unequip_btn)

	_line("✦ ECHO ROSTER (%d Collected)" % Game.echo_inventory.size(), 17, UI.GOLD)
	for echo_entry in Game.echo_inventory:
		if not (echo_entry is Dictionary):
			continue
		var eid: String = str(echo_entry.get("id", ""))
		var ename: String = str(echo_entry.get("name", "Echo"))
		var esonata: String = str(echo_entry.get("sonata", ""))
		var erarity: int = int(echo_entry.get("rarity", 3))
		var elev: int = int(echo_entry.get("level", 1))
		var ms: Dictionary = echo_entry.get("main_stat", {})
		var subs: Array = echo_entry.get("sub_stats", [])

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(0, 64)
		card.add_theme_stylebox_override("panel", UI.panel(8.0, 0.70))
		_body.add_child(card)

		var chbox := HBoxContainer.new()
		chbox.add_theme_constant_override("separation", 10)
		card.add_child(chbox)

		var civbox := VBoxContainer.new()
		civbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chbox.add_child(civbox)

		var cstars := "★".repeat(clampi(erarity, 1, 5))
		var chead := Label.new()
		chead.text = "%s %s (Lv. %d) — Sonata: %s" % [cstars, ename, elev, esonata]
		chead.add_theme_font_size_override("font_size", 13)
		var sc: Color = Game.SONATA_SETS.get(esonata, {}).get("color", UI.ACCENT)
		chead.add_theme_color_override("font_color", sc)
		civbox.add_child(chead)

		var sub_txt := ""
		for s in subs:
			if s is Dictionary:
				sub_txt += " | %s +%.1f" % [str(s.get("stat", "")), float(s.get("value", 0.0))]
		var cstat := Label.new()
		cstat.text = "Main: %s +%.1f%s" % [str(ms.get("stat", "Stat")), float(ms.get("value", 0.0)), sub_txt]
		cstat.add_theme_font_size_override("font_size", 12)
		cstat.add_theme_color_override("font_color", UI.TEXT)
		civbox.add_child(cstat)

		var equipped_slot := -1
		for s_idx in range(Game.equipped_echoes.size()):
			if str(Game.equipped_echoes[s_idx]) == eid:
				equipped_slot = s_idx
				break

		if equipped_slot >= 0:
			var eq_tag := Label.new()
			eq_tag.text = "[Slot %d]" % (equipped_slot + 1)
			eq_tag.add_theme_font_size_override("font_size", 12)
			eq_tag.add_theme_color_override("font_color", UI.GOLD)
			chbox.add_child(eq_tag)
		else:
			for target_s in range(5):
				var eq_btn := Button.new()
				eq_btn.text = "Equip S%d" % (target_s + 1)
				eq_btn.custom_minimum_size = Vector2(65, 32)
				UI.button(eq_btn)
				eq_btn.pressed.connect(func():
					Game.equip_echo(target_s, eid)
					_refresh()
				)
				chbox.add_child(eq_btn)


func _switch(index: int) -> void:
	Game.switch_character(index)
	_refresh()


func _inventory() -> void:
	_line("✦  RESONATOR ARSENAL & WEAPONS  ✦", 20, UI.GOLD)
	_line("Weapons are forged with unique elemental resonances. Swapping weapons dynamically scales attack power across all combos.")
	_action("✦  Weapons Arsenal · %d / %d Collected · %s" % [Game.owned_weapons.size(), Game.WEAPONS.COUNT, "Collapse" if _show_weapons else "Expand"], _toggle_weapons)
	if _show_weapons:
		_action("Default Blade%s" % (" · [EQUIPPED]" if Game.equipped_weapon == "" else ""), _equip_reward_weapon.bind(""), Game.equipped_weapon != "")
		for number in range(Game.WEAPONS.COUNT):
			var id: String = Game.WEAPONS.id_for_index(number)
			if Game.owned_weapons.has(id):
				var stars := "★★★★★" if number >= 70 else "★★★★"
				var bonus_pct := roundi(Game.WEAPONS.bonus(id) * 100.0)
				var is_eq: bool = (Game.equipped_weapon == id)
				var eq_tag := " · [EQUIPPED]" if is_eq else " · Equip"
				_action("%s  %s · +%d%% ATK%s" % [stars, Game.WEAPONS.name_for_id(id), bonus_pct, eq_tag], _equip_reward_weapon.bind(id), not is_eq)
	_line("ARMOR", 18, UI.ACCENT)
	if Game.owned_wayfarer_armor:
		_action("Wayfarer armor · 10% damage reduction · %s" % ("Unequip" if Game.equipped_wayfarer_armor else "Equip"), _toggle_armor)
	else:
		_line("Wayfarer armor: complete a mason's side quest. Armor is a stat item, not a character model.")
	if Game.owned_blueprints.has(Game.BLUEPRINT_ID):
		var known: bool = Game.wander != null and Game.wander.known(Game.BLUEPRINT_ID)
		_action("Wind / Fire blueprint · %s" % ("Learned" if known else "Learn spell"), _learn_blueprint, Game.wander != null and not known)
	var used: int = Game.inventory_used()
	var capacity: int = Game.inventory_capacity()
	_line("INVENTORY   %d / %d SLOTS" % [used, capacity], 22, UI.ACCENT)
	_line("Select an icon to use or drop an item. Each item occupies one slot.")
	if used > capacity:
		_line("Your existing collection exceeds capacity. No items were lost.", 16, UI.ACCENT)
	_action("Sort: %s  ·  tap to change" % ("Name" if _sort_alphabetical else "Type"), _toggle_sort)
	var entries: Array[String] = []
	for i in range(Game.potions):
		entries.append("Potion")
	for item in Game.WISH_ITEMS:
		for i in range(maxi(0, int(Game.collectibles.get(item, 0)))):
			entries.append(str(item))
	if _sort_alphabetical:
		entries.sort()
	if not entries.has(_selected_item):
		_selected_item = ""
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	for i in range(maxi(capacity, used)):
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(80, 64)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.button(slot)
		if i < entries.size():
			var item: String = entries[i]
			slot.icon = ITEM_ICONS[item]
			slot.expand_icon = true
			slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot.tooltip_text = item
			slot.pressed.connect(_select_item.bind(item))
		else:
			slot.disabled = true
			slot.add_theme_stylebox_override("disabled", UI.panel(8.0, 0.55))
			slot.tooltip_text = "Empty slot"
		grid.add_child(slot)
	if _selected_item != "":
		_line("Selected: %s" % _selected_item, 17, UI.ACCENT)
		if _selected_item == "Potion":
			_action("Use healing potion", _use_potion, Game.current_hp() < Game.max_hp())
		_action("Drop one %s into the world" % _selected_item, _drop_selected, get_tree().get_first_node_in_group("player") != null)


func _toggle_sort() -> void:
	_sort_alphabetical = not _sort_alphabetical
	_refresh()


func _select_item(item: String) -> void:
	_selected_item = item
	_refresh()


func _drop_selected() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _selected_item == "":
		return
	var position := player.global_position + player.global_basis.z * 3.0
	var world := player.get_parent()
	var terrain := world.get_node_or_null("Terrain")
	if terrain != null:
		position.y = float(terrain.call("get_height_at", position.x, position.z)) + 0.5
	var id: String = Game.drop_item(_selected_item, position)
	if id != "" and world.has_method("spawn_dropped_item"):
		world.call("spawn_dropped_item", id)
		_status = "Dropped nearby. Walk over it to pick it up."
	else:
		_status = "Unable to drop item."
	_refresh()


func _use_potion() -> void:
	_status = "Potion used." if Game.use_potion() else "No potion needed or available."
	_refresh()


func _quests() -> void:
	_line("STAR GUARD JOURNAL", 23, UI.ACCENT)
	var story := Game.guard_story
	if not bool(story.get("seal_accepted", false)):
		_line("Main · A Light Remembered: speak with Star Guard Ilyra in Ashvale.")
	elif bool(story.get("seal_done", false)):
		_line("Main · A Light Remembered: completed. Reward: Stone Bulwark.")
	else:
		_line("Main · A Light Remembered: recover a star sigil (%d / 1), then return to Ilyra." % mini(Game.sigils_collected, 1))
	if bool(story.get("hollow_accepted", false)):
		_line("Side · Hollow Signs: %s" % ("completed. Reward: Arc Lance." if bool(story.get("hollow_done", false)) else "defeat three slimes (%d / 3), then return to Ilyra." % mini(Game.slimes_defeated, 3)))
	if bool(story.get("memory_accepted", false)):
		var memory_status := "Completed · choice: %s" % str(story.get("memory_choice", "")) if bool(story.get("memory_done", false)) else ("Return the fragment to Ilyra" if bool(story.get("memory_found", false)) else "Defeat the Warden, then recover the fragment from the chest")
		_line("Main · A Memory in the Hollow: %s" % memory_status)
	var concord_objective: String = Game.companion_concord_objective()
	if not concord_objective.is_empty(): _line("Companions · Three Voices, One Ward: " + concord_objective)
	var ilyra_objective: String = Game.ilyra_arc_objective()
	if not ilyra_objective.is_empty(): _line("Companion · The Names We Carry: " + ilyra_objective)
	var dusk_objective: String = Game.dusk_lantern_objective()
	if not dusk_objective.is_empty(): _line("Side · A Light for the Latecomer: " + dusk_objective)
	var raven_objective: String = Game.raven_signal_objective()
	if not raven_objective.is_empty(): _line("Side · The Warning We Share: " + raven_objective)
	var orchard_objective: String = Game.orchard_story_objective()
	if not orchard_objective.is_empty(): _line("Side · What the Roots Remember: " + orchard_objective)
	var caravan_objective: String = Game.caravan_story_objective()
	if not caravan_objective.is_empty(): _line("Side · The Last Caravan: " + caravan_objective)
	var watch_objective: String = Game.watch_story_objective()
	if not watch_objective.is_empty(): _line("Side · A Watch for Everyone: " + watch_objective)
	var wander_objective: String = Game.wander_story_objective()
	if not wander_objective.is_empty(): _line("Side · The Wander That Waited: " + wander_objective)
	var harbor_objective: String = Game.harbor_story_objective()
	if not harbor_objective.is_empty(): _line("Side · A Bell Between Shores: " + harbor_objective)
	_line("✦  ABYSSAL EXPEDITIONS · THE 100 HOLLOWS  ✦", 20, UI.GOLD)
	_line("Conquer the 100 abyssal hollow chambers across five ascending difficulty tiers to attune the Last Seal in Aetheris.")
	var h_panel := PanelContainer.new()
	h_panel.add_theme_stylebox_override("panel", UI.panel(12.0, 0.85))
	_body.add_child(h_panel)
	var h_vbox := VBoxContainer.new()
	h_vbox.add_theme_constant_override("separation", 6)
	h_panel.add_child(h_vbox)

	var h_prog := Label.new()
	h_prog.text = "✦ Total Hollows Cleared: %d / 100  (Overall: %d / 105)" % [Game.original_hollow_clear_count(), Game.dungeon_count()]
	h_prog.add_theme_font_size_override("font_size", 15)
	h_prog.add_theme_color_override("font_color", UI.GOLD)
	h_vbox.add_child(h_prog)

	var t1 := Label.new()
	t1.text = "• Tier I (Chambers 1–20): %d / 20 Cleared · 10× Resonance" % Game.first_tier_clear_count()
	t1.add_theme_font_size_override("font_size", 13)
	t1.add_theme_color_override("font_color", UI.CYAN)
	h_vbox.add_child(t1)

	var t2 := Label.new()
	t2.text = "• Tier II (Chambers 21–40): %d / 20 Cleared · 200× Resonance" % Game.second_tier_clear_count()
	t2.add_theme_font_size_override("font_size", 13)
	t2.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
	h_vbox.add_child(t2)

	var t3 := Label.new()
	t3.text = "• Tier III (Chambers 41–60): %d / 20 Cleared · 2,000× Resonance" % Game.third_tier_clear_count()
	t3.add_theme_font_size_override("font_size", 13)
	t3.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
	h_vbox.add_child(t3)

	var t4 := Label.new()
	t4.text = "• Tier IV (Chambers 61–80): %d / 20 Cleared · 3,000× Resonance" % Game.fourth_tier_clear_count()
	t4.add_theme_font_size_override("font_size", 13)
	t4.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
	h_vbox.add_child(t4)

	var t5 := Label.new()
	t5.text = "• Tier V (Chambers 81–100): The Last Seal Descent · Final Attunement"
	t5.add_theme_font_size_override("font_size", 13)
	t5.add_theme_color_override("font_color", UI.GOLD)
	h_vbox.add_child(t5)

	if bool(story.get("keeper_defeated", false)):
		_line("Epilogue · Seven Witnesses: %d / 7 lights offered at the Last Seal. Return to its heart to hear the recorded promises; this is optional and does not change rewards." % Game.renewal_count())
	_line("THE MAIN JOURNEY · 25 MEMORIES", 18, UI.ACCENT)
	_line("The journal suggests a reading order, not a required route. Memories found early are already credited. Complete each settlement leader's main quest for written directions.")
	for act in Game.journey_acts():
		var definition: Dictionary = act["definition"]
		if not bool(act["unlocked"]):
			_line("Later chapter · %d / %d memories already recovered" % [act["done"], act["total"]])
			continue
		_line("%s · %d / %d" % [definition["title"], act["done"], act["total"]], 17, UI.ACCENT)
		_line(str(definition["intro"]))
		for quest in definition["quests"]:
			var id := str(quest["id"])
			var status := "Recovered" if Game.story_memory_owned(id) else "Investigate"
			_line("%s · %s" % [status, quest["brief"]])
		if int(act["done"]) == int(act["total"]): _line(str(definition["conclusion"]))
	var homecoming: String = Game.homecoming_objective()
	if not homecoming.is_empty(): _line("Epilogue · The Promise Carried Home: " + homecoming)
	_line("ASHVALE HOLLOW", 18, UI.ACCENT)
	_line("Cleared · reward claimed" if Game.ashvale_hollow_cleared else "Accept Ilyra's A Memory in the Hollow, then find the entrance near Ashvale. Dodge the Warden's warning circles.")
	_line("MEMORY VAULT", 18, UI.ACCENT)
	_line("Cleared · Verdant Bloom recovered" if bool(Game.dungeon_clears.get("memory_vault", false)) else "Find the Memory Vault near Lunareth. Defeat its scouts and the two-phase sentinel to learn Verdant Bloom.")
	_line("SUNCREST ROOST", 18, UI.ACCENT)
	_line("Cleared · Scorched Promise recovered" if bool(Game.dungeon_clears.get("suncrest_roost", false)) else "Find the Roost near Suncrest. Defeat its guardians and dragon for a memory, 200 Ane and 60 starlight.")
	_line("MEMORIES OF THE FIRST SILENCE · %d / %d" % [Game.story_memory_count(), Game.STORY_MEMORY_GOAL], 18, UI.ACCENT)
	for memory in Game.all_story_memories():
		if Game.story_memory_owned(str(memory["id"])):
			_line("%s — %s" % [memory["name"], memory["lore"]])
			var account: String = Game.story_account(str(memory["id"]))
			if not account.is_empty(): _line(account)
		else:
			var hint := str(SETTLEMENTS.SITES[int(memory["site"])]["name"]) if memory.has("site") else str(memory["id"]).replace("_", " ").capitalize()
			var reward_id := str(Game.MEMORY_SPELLS.get(str(memory["id"]), ""))
			var reward_hint := " · spell discovery" if not reward_id.is_empty() else ""
			if memory.has("site") and Game.region_chart_unlocked(str(SETTLEMENTS.SITES[int(memory["site"])]["id"])):
				_line("%s · %s%s" % [memory["name"], _dungeon_direction(str(memory["id"]), int(memory["site"])), reward_hint])
			else:
				_line("Undiscovered memory · near %s%s" % [hint, reward_hint])
	_line("CONNECTIONS · %d / %d" % [Game.story_connections().size(), Game.STORY_CHRONICLE.CONNECTIONS.size()], 18, UI.ACCENT)
	_line("Recover related memories to connect their accounts. They can be found in any order.")
	for connection in Game.story_connections():
		_line("%s — %s" % [connection["title"], connection["text"]])
	_line("Find two memory Hollows near each listed settlement. Their arenas share a common Hollow design.")
	_line("REGIONAL HOLLOWS · %d / %d" % [Game.optional_dungeon_count(), Game.OPTIONAL_DUNGEONS.COUNT], 18, UI.ACCENT)
	_line("Complete each settlement leader's main quest to earn its written dungeon guide. These encounters reuse Hollow arenas and enemy families; rewards are claimed once.")
	for optional_site in range(SETTLEMENTS.SITES.size()):
		var optional_done := 0
		var optional_total := 0
		for optional_index in range(Game.OPTIONAL_DUNGEONS.COUNT):
			var optional_entry: Dictionary = Game.OPTIONAL_DUNGEONS.entry(optional_index)
			if int(optional_entry["site"]) == optional_site:
				optional_total += 1
				if bool(Game.dungeon_clears.get(optional_entry["id"], false)): optional_done += 1
		var guide_site: Dictionary = SETTLEMENTS.SITES[optional_site]
		if Game.region_chart_unlocked(str(guide_site["id"])):
			_line("%s · guide earned · %d / %d regional Hollows cleared" % [guide_site["name"], optional_done, optional_total])
			for optional_index in range(Game.OPTIONAL_DUNGEONS.COUNT):
				var guide_entry: Dictionary = Game.OPTIONAL_DUNGEONS.entry(optional_index)
				if int(guide_entry["site"]) == optional_site:
					var guide_id := str(guide_entry["id"])
					var guide_tier: int = Game.hollow_tier(guide_id)
					var tier_label := " · Tier %d (%d×)" % [guide_tier, int(Game.hollow_power_multiplier(guide_id))] if guide_tier > 1 else ""
					_line("%s%s · %s · %s" % [guide_entry["name"], tier_label, "cleared" if bool(Game.dungeon_clears.get(guide_id, false)) else "uncleared", _dungeon_direction(guide_id, optional_site)])
		else:
			_line("%s · guide locked: complete %s's main quest" % [guide_site["name"], guide_site["npc"]])
	_line("THE LAST SEAL", 18, UI.ACCENT)
	if bool(Game.guard_story.get("keeper_defeated", false)):
		_line(Game.story_ending())
	else:
		_line("Aetheris · The underground gate requires Ilyra's memory quest and the original 100 Hollow victories (the five new Hollows are optional).")
	_line("REGIONAL SIDE QUESTS · %d / %d" % [Game.regional_completed_count(), Game.SIDE_QUESTS.QUESTS.size()], 18, UI.ACCENT)
	_line("168 authored tasks across 8 archetypes (hunt, escort, collect, puzzle, rescue, delivery, recon, clear). Rewards upgrade spells, items, companion bonds, and permanent stats.")
	var region_pick := HFlowContainer.new()
	region_pick.add_theme_constant_override("h_separation", 6)
	region_pick.add_theme_constant_override("v_separation", 6)
	_body.add_child(region_pick)
	for site_entry in SETTLEMENTS.SITES:
		var r_id := str(site_entry["id"])
		var rb := Button.new()
		rb.text = "%s (%d/12)" % [str(site_entry["name"]), Game.regional_completed_count(r_id)]
		rb.custom_minimum_size = Vector2(0, 32)
		UI.button(rb, _side_quest_site == r_id)
		rb.pressed.connect(_select_side_quest_site.bind(r_id))
		region_pick.add_child(rb)
	for rq in Game.SIDE_QUESTS.for_site(_side_quest_site):
		var qid := str(rq["id"])
		var rstatus := Game.regional_quest_status(qid)
		var arch := str(rq["archetype"]).capitalize()
		var unlocked := Game.regional_quest_unlocked(qid)
		var state_lbl := "Completed" if rstatus == "done" else ("Ready to claim" if rstatus == "ready" else ("In progress" if rstatus == "active" else ("Available" if unlocked else "Locked")))
		_line("[%s] %s · %s" % [arch, str(rq["title"]), state_lbl], 16, UI.ACCENT if rstatus in ["active", "ready"] else UI.TEXT)
		if rstatus == "done":
			_line("Consequence: %s · %s" % [str(rq["consequence"]), str(rq["reward_text"])], 14, Color(0.66, 0.94, 0.72))
		elif unlocked:
			_line("%s  Reward: %s." % [str(rq["objective"]), str(rq["reward_text"])], 14)
			if rstatus == "available":
				_action("Accept · %s" % str(rq["title"]), _accept_regional_quest.bind(qid))
			elif rstatus == "ready":
				_action("Claim reward · %s" % str(rq["title"]), _complete_regional_quest.bind(qid))
		else:
			_line("Requires prerequisite completion before accepting.", 14, Color(0.68, 0.70, 0.80))
	_line("SETTLEMENT QUESTS", 18, UI.ACCENT)
	var any_quest := false
	for site in SETTLEMENTS.SITES:
		for index in range(SETTLEMENTS.RESIDENT_COUNT):
			var resident := SETTLEMENTS.resident(site["id"], index)
			for kind in ["main", "side"]:
				var state: String = Game.settlement_quest_status(site["id"], kind, index)
				if state == "available":
					continue
				any_quest = true
				var detail := "Find nearby" if state == "active" else ("Return to resident" if state == "found" else "Complete")
				if kind == "side" and state == "active" and Game.resident_investigation_pending(str(site["id"]), index): detail = Game.RESIDENT_EXPEDITIONS.objective(str(site["id"]), index)
				_line("%s · %s · %s · %s: %s" % [site["name"], resident["name"], kind.capitalize(), Game.settlement_quest_title(str(site["id"]), kind, index), detail])
	if not any_quest:
		_line("Speak with residents in settlements to discover local quests.")
	_line("REGION NOTES", 18, UI.ACCENT)
	_line("Frostmere's snowy ground · Suncrest's savanna · the taiga west of Frostmere · Tidefall's tidal flats · Glassheaven's crystal-touched fantasy region. The written guides show nearby Hollows; the world has no graphical map.")
	_line("TRAVEL NOTES", 18, UI.ACCENT)
	_line("Approximate straight-line directions from your position. Explore on foot; there is no map or fast travel.")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var manager: Node = player.get_parent().get_node_or_null("Settlements") if player != null else null
	if manager != null:
		var sites: Array = manager.get("_sites")
		for site in sites:
			var delta: Vector2 = site["resolved"] - Vector2(player.global_position.x, player.global_position.z)
			var direction := "Here" if delta.length() < 30.0 else ("%s %s" % ["North" if delta.y < 0 else "South", "East" if delta.x > 0 else "West"])
			_line("%s · %s · %dm" % [site["name"], direction, int(delta.length())])

	_line("✦  EXPANSION: THE SEVEN SEALS · THE WORLD BEYOND THE DUNGEONS  ✦", 22, UI.GOLD)
	var seals_active: bool = Game.is_seven_seals_active()
	if not seals_active:
		_line("Status: Dormant · The Seven Seals Campaign begins after conquering the Last Seal and escaping the collapse.", 14, Color(0.7, 0.75, 0.85))
	else:
		_line("Status: ACTIVE · The Crimson Sky has unfolded across Astra.", 15, Color(1.0, 0.45, 0.45))

	var cur_arc_idx: int = Game.seven_seals_arc
	var arc_meta := {}
	for a in Game.SEVEN_SEALS.ARCS:
		if int(a["index"]) == cur_arc_idx:
			arc_meta = a
			break
	if not arc_meta.is_empty():
		_line("Active Arc: %s — %s" % [str(arc_meta["tag"]), str(arc_meta["title"])], 17, UI.GOLD)
		_line(str(arc_meta["desc"]), 13, UI.TEXT)

	var cur_mq_id: String = Game.seven_seals_main_quest
	var cur_mq := {}
	for mq in Game.SEVEN_SEALS.MAIN_QUESTS:
		if str(mq["id"]) == cur_mq_id:
			cur_mq = mq
			break
	if not cur_mq.is_empty():
		var mq_completed: bool = Game.seven_seals_completed_main.has(cur_mq_id)
		var status_str := "Completed" if mq_completed else "Active"
		_line("Main Quest: %s · [%s]" % [str(cur_mq["title"]), status_str], 16, UI.CYAN)
		_line("Objective: %s" % str(cur_mq["objective"]), 14, Color(0.9, 0.95, 1.0))
		_line("Reward: %s" % str(cur_mq["reward_text"]), 13, Color(1.0, 0.85, 0.5))
		if not mq_completed and seals_active:
			_action("Progress / Complete Main Quest: %s" % str(cur_mq["title"]), func():
				Game.complete_seven_seals_main(cur_mq_id)
				_refresh()
			)

	_line("✦  THE 15 EXPANSION MAIN QUESTS (ARCS I–VI)  ✦", 18, UI.GOLD)
	for mq_entry in Game.SEVEN_SEALS.MAIN_QUESTS:
		var qid: String = str(mq_entry["id"])
		var is_done: bool = Game.seven_seals_completed_main.has(qid)
		var is_cur: bool = (qid == cur_mq_id)
		var tag := " [COMPLETED]" if is_done else (" [ACTIVE]" if is_cur else " [LOCKED]")
		_line("• %s: %s%s" % [qid.to_upper(), str(mq_entry["title"]), tag], 14, UI.CYAN if is_cur else (Color(0.65, 0.94, 0.72) if is_done else Color(0.6, 0.65, 0.75)))

	_line("✦  THE 65 REGIONAL EXPANSION SIDE QUESTS  ✦", 18, UI.GOLD)
	_line("Authored quests spanning all 7 regions: Fallen Frontier, Aurelion, Shinkai, Tianlong, Nivara, Elyndor, and Origin Realm.")
	var sq_completed_count: int = Game.seven_seals_completed_side.size()
	_line("Expansion Side Quests Completed: %d / 65" % sq_completed_count, 14, UI.ACCENT)

	for region_name in ["Fallen Frontier", "Aurelion", "Shinkai", "Tianlong", "Nivara", "Elyndor", "Origin Realm"]:
		var regional_list: Array = []
		for sq in Game.SEVEN_SEALS.SIDE_QUESTS:
			if str(sq.get("region", "")) == region_name:
				regional_list.append(sq)
		_line("— %s (%d Quests) —" % [region_name.to_upper(), regional_list.size()], 15, UI.GOLD)
		for sq in regional_list:
			var sid: String = str(sq["id"])
			var is_sq_done: bool = Game.seven_seals_completed_side.has(sid)
			var arch_tag: String = str(sq["archetype"]).to_upper()
			var sq_status := "[Completed]" if is_sq_done else "[Available]"
			_line("[%s] #%02d %s · %s: %s" % [arch_tag, int(sq["num"]), str(sq["title"]), sq_status, str(sq["objective"])], 13, Color(0.65, 0.94, 0.72) if is_sq_done else UI.TEXT)
			if not is_sq_done and seals_active:
				_action("Complete Side Quest: %s" % str(sq["title"]), func():
					Game.complete_seven_seals_side(sid)
					_refresh()
				)

	_line("✦  THE SEVEN EXPANSION DUNGEONS & GUARDIANS  ✦", 18, UI.GOLD)
	for d in Game.SEVEN_SEALS.EXPANSION_DUNGEONS:
		_line("• %s — %s (%s) · Boss: %s" % [str(d["name"]), str(d["seal"]), str(d["region"]), str(d["boss"])], 13, UI.CYAN)

	_line("✦  THE SEVEN ANCIENT MAGIC DISCIPLINES  ✦", 18, UI.GOLD)
	for m in Game.SEVEN_SEALS.MAGIC_DISCIPLINES:
		_line("• %s (%s): %s" % [str(m["name"]), str(m["element"]), str(m["desc"])], 13, UI.TEXT)

	_line("THE VALLEY REMEMBERS", 23, UI.ACCENT)
	_line("Recover star sigils: %d / %d" % [Game.sigils_collected, Game.TOTAL_SIGILS])
	_line("Clear wandering slimes: %d / 6" % mini(Game.slimes_defeated, 6))
	_line("Activate a waypoint: %s" % ("Complete" if Game.waypoints_activated > 0 else "In progress"))
	_line("Current objective", 14, UI.ACCENT)
	_line(Game.quest_text)
	_line("Sigils, slimes, and new waypoints award offline currency as you play.")


func _wish() -> void:
	# Genshin / WuWa Gacha Convene Banner
	var banner := PanelContainer.new()
	banner.custom_minimum_size = Vector2(0, 200)
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.06, 0.08, 0.16, 0.95)
	b_style.border_width_left = 2
	b_style.border_width_top = 2
	b_style.border_width_right = 2
	b_style.border_width_bottom = 2
	b_style.border_color = UI.GOLD
	b_style.corner_radius_top_left = 14
	b_style.corner_radius_top_right = 14
	b_style.corner_radius_bottom_left = 14
	b_style.corner_radius_bottom_right = 14
	banner.add_theme_stylebox_override("panel", b_style)
	_body.add_child(banner)

	var b_box := VBoxContainer.new()
	b_box.add_theme_constant_override("separation", 8)
	banner.add_child(b_box)

	var b_header := Label.new()
	b_header.text = "✦  CELESTIAL RESONANCE  ·  EVENT CONVENE  ✦"
	b_header.add_theme_font_size_override("font_size", 22)
	b_header.add_theme_color_override("font_color", UI.GOLD)
	b_box.add_child(b_header)

	var b_sub := Label.new()
	b_sub.text = "Spend 30 earned Starlight to convene for rare relics, treasures, and catalysts. Equal drop rate; duplicates preserved. Pure offline progression."
	b_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_sub.add_theme_font_size_override("font_size", 14)
	b_sub.add_theme_color_override("font_color", Color(0.9, 0.93, 1.0))
	b_box.add_child(b_sub)

	var b_pool := Label.new()
	b_pool.text = "Available Treasures:  %s" % ", ".join(PackedStringArray(Game.WISH_ITEMS))
	b_pool.add_theme_font_size_override("font_size", 13)
	b_pool.add_theme_color_override("font_color", UI.CYAN)
	b_box.add_child(b_pool)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 16)
	b_box.add_child(btn_row)

	var wish1_btn := Button.new()
	wish1_btn.text = "✦ Convene x1  (30 Starlight)"
	wish1_btn.custom_minimum_size = Vector2(230, 48)
	UI.button(wish1_btn, true, true)
	wish1_btn.disabled = not (Game.starlight >= 30 and Game.inventory_used() < Game.inventory_capacity())
	wish1_btn.pressed.connect(_make_wish)
	btn_row.add_child(wish1_btn)


func _make_wish() -> void:
	var result := Game.make_wish()
	_status = "You received %s!" % result if result != "" else "Not enough starlight."
	_refresh()


func _level_up() -> void:
	_line("✦  RESONATOR ASCENSION & ENHANCEMENT  ✦", 22, UI.GOLD)
	_line("Levels increase base ATK scaling by +12% per rank. Maximum Ascension: Level 10.")
	for i in range(Game.PARTY.size()):
		var char_data: Dictionary = Game.PARTY[i]
		var c_name: String = str(char_data.get("name", "Hero"))
		var c_elem: String = str(char_data.get("element", "Anemo"))
		var level: int = Game.character_levels[i]
		var cost := level * 50
		var suffix := "MAX ASCENSION" if level >= 10 else "%d Ane" % cost
		var is_max := level >= 10
		var can_afford := (not is_max) and (Game.coins >= cost)
		_action("✦ %s · %s  |  Lv. %d / 10  →  %s" % [c_name, c_elem, level, suffix], _upgrade.bind(i), can_afford)


func _upgrade(index: int) -> void:
	_status = "%s levelled up!" % Game.PARTY[index]["name"] if Game.upgrade_character(index) else "Not enough Ane or already at max level."
	_refresh()


func _shop() -> void:
	var local_shop: Dictionary = Game.SETTLEMENT_SHOPS.by_id(shop_site_id)
	if local_shop.is_empty():
		_line("✦  THE SOUVENIR EXCHANGE & SHOP  ✦", 22, UI.GOLD)
	else:
		_line("✦  %s  ✦" % str(local_shop["name"]).to_upper(), 22, UI.GOLD)
		_line("%s: Welcome to %s. Browse our local stock or trade treasures you already carry." % [local_shop["merchant"], SETTLEMENTS.by_id(shop_site_id)["name"]])
		var local_item := str(local_shop["item"])
		_action("Buy %s · %d Ane" % [local_item, Game.SETTLEMENT_SHOPS.BUY_PRICE], _buy_local_collectible, Game.coins >= Game.SETTLEMENT_SHOPS.BUY_PRICE and Game.inventory_used() < Game.inventory_capacity())
		_line("Sell treasures · %d Ane each" % Game.SETTLEMENT_SHOPS.SELL_PRICE, 16, UI.CYAN)
		for item in Game.WISH_ITEMS:
			var count := int(Game.collectibles.get(item, 0))
			_action("Sell %s · owned %d" % [item, count], _sell_local_collectible.bind(item), count > 0)
		_line("✦  TRAVELLER SUPPLIES & COMMODITIES  ✦", 18, UI.GOLD)
	_line("Offline supplies only. Ane are earned by playing.")
	_action("Healing potion   ·   25 Ane", _buy_potion, Game.coins >= 25 and Game.inventory_used() < Game.inventory_capacity())
	_line("Potions require an empty inventory slot.")
	_action("Moon hairpin · %s" % ("Owned" if Game.owned_cosmetics.has("moon_pin") else "100 Ane"), _buy_moon_pin, not Game.owned_cosmetics.has("moon_pin") and Game.coins >= 100)
	_action("Sunrise traveller outfit · %s" % ("Owned" if Game.owned_outfits.has(4) else "150 Ane"), _buy_sunrise_outfit, not Game.owned_outfits.has(4) and Game.coins >= 150)
	for i in range(1, Game.BACKPACK_NAMES.size()):
		var owned: bool = Game.owned_backpacks.has(i)
		_action("%s  ·  +%d slots  ·  %s" % [Game.BACKPACK_NAMES[i], Game.BACKPACK_BONUS[i], "Owned" if owned else "%d Ane" % Game.BACKPACK_PRICES[i]], _buy_backpack.bind(i), not owned and Game.coins >= Game.BACKPACK_PRICES[i])


func _buy_local_collectible() -> void:
	_status = "Treasure added to your inventory." if Game.buy_settlement_collectible(shop_site_id) else "Not enough Ane or inventory is full."
	_refresh()


func _sell_local_collectible(item: String) -> void:
	_status = "Sold %s for %d Ane." % [item, Game.SETTLEMENT_SHOPS.SELL_PRICE] if Game.sell_settlement_collectible(shop_site_id, item) else "That treasure is not in your inventory."
	_refresh()


func _wardrobe() -> void:
	_line("✦  RESONATOR DRESSING ROOM & OUTFITS  ✦", 22, UI.GOLD)
	for i in Game.owned_outfits:
		_action("%s%s" % [Game.OUTFIT_NAMES[i], "  ·  Equipped" if i == Game.outfit_style else ""], _set_outfit.bind(i), i != Game.outfit_style)
	_line("✦  HAIR ACCESSORIES & RELICS  ✦", 18, UI.GOLD)
	_action("No hairpin%s" % (" · Equipped" if Game.equipped_cosmetic == "" else ""), _equip_reward_cosmetic.bind(""), Game.equipped_cosmetic != "")
	for id in Game.owned_cosmetics:
		if Game.COSMETIC_NAMES.has(id):
			_action("%s%s" % [Game.COSMETIC_NAMES[id], " · Equipped" if Game.equipped_cosmetic == id else " · Equip"], _equip_reward_cosmetic.bind(id), Game.equipped_cosmetic != id)
	_line("✦  FIELD BACKPACKS & STORAGE EXPANSIONS  ✦", 18, UI.GOLD)
	_line("Equipping a backpack increases inventory capacity. Buy backpacks in the home shop.")
	for i in Game.owned_backpacks:
		var equipped: bool = i == Game.equipped_backpack
		var fits: bool = Game.inventory_used() <= 10 + Game.BACKPACK_BONUS[i]
		var suffix := "Equipped" if equipped else ("Equip" if fits else "Too many items")
		_action("%s  ·  %d slots  ·  %s" % [Game.BACKPACK_NAMES[i], 10 + Game.BACKPACK_BONUS[i], suffix], _equip_backpack.bind(i), not equipped and fits)


func _set_outfit(index: int) -> void:
	Game.set_outfit_style(index)
	_status = "Outfit colour changed."
	_refresh()


func _equip_backpack(index: int) -> void:
	_status = "Backpack equipped." if Game.equip_backpack(index) else "Inventory does not fit."
	_refresh()


func _buy_backpack(index: int) -> void:
	_status = "Backpack purchased. Equip it in Wardrobe." if Game.buy_backpack(index) else "Unable to buy backpack."
	_refresh()


func _buy_potion() -> void:
	_status = "Potion added to your inventory." if Game.buy_potion() else "Not enough Ane."
	_refresh()


func _profile() -> void:
	_line("✦  ROVER PASSPORT & ROSTER PROFILE  ✦", 22, UI.GOLD)
	var auth := Game.auth_manager()
	if auth != null and bool(auth.call("is_signed_in")):
		var dname := str(auth.call("current_display_name"))
		var prov := str(auth.call("provider_label"))
		var email := str(auth.call("current_email"))
		var uid := str(auth.call("current_uid"))
		_line("Rover: %s  ·  Platform: %s" % [dname, prov], 17, UI.CYAN)
		if email != "":
			_line("Linked Email: %s" % email, 14)
		_line("UID: %s · Cloud Save Sync Active" % uid, 13, Color(0.75, 0.78, 0.90))
		if bool(auth.call("is_guest")):
			_action("✦  Upgrade Guest / Link Account", _switch_account)
		else:
			_action("✦  Switch Active Account", _switch_account)
		_action("Sign Out", _sign_out_account)
	else:
		_line("Offline Guest Rover Profile Active")
		_action("✦  Sign In / Link Account", _switch_account)

	_line("✦  EXPEDITION METRICS & WORLD EXPLORATION  ✦", 18, UI.GOLD)
	var cur_char := Game.character()
	_line("Active Resonator: %s  ·  Ascension Lv. %d / 10  ·  %s" % [cur_char["name"], Game.character_levels[Game.party_index], cur_char["element"]], 15, UI.element_color(str(cur_char["element"])))
	_line("★ Star Sigils Recovered:  %d / %d" % [Game.sigils_collected, Game.TOTAL_SIGILS])
	_line("⚔ Abyssal Slimes Purged:  %d" % Game.slimes_defeated)
	_line("✦ Teleport Waypoints Awakened:  %d" % Game.waypoints_activated)
	_line("✧ Celestial Convenes Made:  %d  ·  Treasures Discovered: %d / %d" % [Game.wish_count, Game.collectibles.size(), Game.WISH_ITEMS.size()])
	_line("All balances, starlight, levels, and realm achievements are saved automatically.")


func _switch_account() -> void:
	close_menu()
	if not home_mode:
		Game.save_collection()
		Game.quit_to_menu()
	Game.show_auth_gate(home_mode and Game.is_authenticated())


func _sign_out_account() -> void:
	close_menu()
	Game.sign_out_account()


func _settings() -> void:
	_line("✦  BETTER-GI TECH & OPTIMIZATION SUITE  ✦", 20, UI.GOLD)
	_line("Enhanced performance, automation, and graphics features inspired by BetterGI.")

	_line("— Display, Framerate & Upscaling —", 16, UI.CYAN)
	_line("Target Framerate Cap: %s" % ("Uncapped" if Game.bettergi_fps_cap == 0 else ("%d FPS" % Game.bettergi_fps_cap)), 14)
	var fps_options := [30, 60, 120, 144, 240, 0]
	var fps_row := HFlowContainer.new()
	fps_row.add_theme_constant_override("h_separation", 6)
	fps_row.add_theme_constant_override("v_separation", 6)
	_body.add_child(fps_row)
	for cap in fps_options:
		var fb := Button.new()
		fb.text = "%d FPS" % cap if cap > 0 else "Uncapped"
		fb.custom_minimum_size = Vector2(80, 32)
		UI.button(fb, Game.bettergi_fps_cap == cap)
		fb.pressed.connect(func():
			Game.set_bettergi_fps_cap(cap)
			_refresh()
		)
		fps_row.add_child(fb)

	_line("3D Resolution Scaling (FSR 1.0 Super Resolution): %d%%" % int(Game.bettergi_fsr_scale * 100.0), 14)
	var fsr_options := [0.5, 0.75, 1.0, 1.25, 1.5]
	var fsr_row := HFlowContainer.new()
	fsr_row.add_theme_constant_override("h_separation", 6)
	fsr_row.add_theme_constant_override("v_separation", 6)
	_body.add_child(fsr_row)
	for sc in fsr_options:
		var sb := Button.new()
		sb.text = "%d%% %s" % [int(sc * 100.0), "(FSR)" if sc != 1.0 else "(Native)"]
		sb.custom_minimum_size = Vector2(96, 32)
		UI.button(sb, is_equal_approx(Game.bettergi_fsr_scale, sc))
		sb.pressed.connect(func():
			Game.set_bettergi_fsr_scale(sc)
			_refresh()
		)
		fsr_row.add_child(sb)

	_action("HDR-to-SDR Color Grading (Linear-to-sRGB): %s" % ("Enabled" if Game.bettergi_hdr_sdr_tonemap else "Disabled"), func():
		Game.set_bettergi_hdr_sdr_tonemap(not Game.bettergi_hdr_sdr_tonemap)
		_refresh()
	)
	_action("Real-Time Hardware Diagnostics Overlay: %s" % ("Visible" if Game.bettergi_metric_overlay else "Hidden"), func():
		Game.set_bettergi_metric_overlay(not Game.bettergi_metric_overlay)
		_refresh()
	)

	_line("— Automation & Control Macros —", 16, UI.CYAN)
	_action("Auto-Pick Loot & Vacuum (Continuous F): %s" % ("Active" if Game.bettergi_auto_pick else "Inactive"), func():
		Game.set_bettergi_auto_pick(not Game.bettergi_auto_pick)
		_refresh()
	)
	_action("Auto-Dialogue & Story Fast-Forward: %s" % ("Active" if Game.bettergi_auto_dialogue else "Inactive"), func():
		Game.set_bettergi_auto_dialogue(not Game.bettergi_auto_dialogue)
		_refresh()
	)
	_action("Streamer Privacy Mode (Hide UID / Watermark): %s" % ("Active" if Game.bettergi_streamer_uid_cover else "Inactive"), func():
		Game.set_bettergi_streamer_uid_cover(not Game.bettergi_streamer_uid_cover)
		_refresh()
	)
	_action("360° Panoramic Spin Assist Macro [Key T]: %s" % ("Active" if Game.bettergi_spin_assist else "Inactive"), func():
		Game.set_bettergi_spin_assist(not Game.bettergi_spin_assist)
		_refresh()
	)

	_line("— Global Illumination & Anti-Aliasing —", 16, UI.CYAN)
	var gi_names := ["Off", "SDFGI", "VoxelGI", "Lightmap"]
	_line("Global Illumination: %s" % gi_names[clampi(Game.current_gi_mode, 0, gi_names.size() - 1)], 14)
	var gi_row := HFlowContainer.new()
	gi_row.add_theme_constant_override("h_separation", 6)
	gi_row.add_theme_constant_override("v_separation", 6)
	_body.add_child(gi_row)
	for i in range(gi_names.size()):
		var gb := Button.new()
		gb.text = gi_names[i]
		gb.custom_minimum_size = Vector2(88, 32)
		UI.button(gb, Game.current_gi_mode == i)
		gb.pressed.connect(func():
			Game.set_gi_mode(i)
			_refresh()
		)
		gi_row.add_child(gb)

	var aa_names := ["Disabled", "FXAA", "TAA", "MSAA 2x", "MSAA 4x", "MSAA 8x"]
	_line("Anti-Aliasing: %s" % aa_names[clampi(Game.current_aa_mode, 0, aa_names.size() - 1)], 14)
	var aa_row := HFlowContainer.new()
	aa_row.add_theme_constant_override("h_separation", 6)
	aa_row.add_theme_constant_override("v_separation", 6)
	_body.add_child(aa_row)
	for j in range(aa_names.size()):
		var ab := Button.new()
		ab.text = aa_names[j]
		ab.custom_minimum_size = Vector2(88, 32)
		UI.button(ab, Game.current_aa_mode == j)
		ab.pressed.connect(func():
			Game.set_aa_mode(j)
			_refresh()
		)
		aa_row.add_child(ab)

	_line("✦  GRAPHICS & RENDERING  ✦", 20, UI.GOLD)
	_line("Current quality: %s" % Game.quality_name())
	_action("Change graphics quality", _change_quality)
	_line("✦  AUDIO & ACOUSTIC RESONANCE  ✦", 20, UI.GOLD)
	for bus in ["Master", "Ambience", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			var value := 0.0 if AudioServer.is_bus_mute(index) else db_to_linear(AudioServer.get_bus_volume_db(index))
			_slider(bus, value, 0.0, 1.0, _set_bus.bind(bus))
	_line("✦  KEY BINDINGS & CONTROLS  ✦", 20, UI.GOLD)
	_slider("Camera sensitivity", Game.camera_sensitivity, 0.25, 2.0, Game.set_sensitivity)
	_line("Controller: left stick move · right stick look · A jump · B dodge · X attack · Y skill · shoulders sprint/burst · D-pad up talk, down heavy, right switch, left spell 1 · triggers spells 2–3 · stick clicks spells 4–5 · Start pause · Back journal.")
	_line("Keyboard: 1–5 cast Wander slots. Select an action below, then press a key. Escape cancels. Touch controls remain available.")
	if _binding_action != "":
		_line("Press a key for %s (Escape cancels)" % _binding_action.replace("_", " "), 17, UI.ACCENT)
	for action in Game.REBIND_ACTIONS:
		_action("%s   ·   %s" % [action.replace("_", " ").capitalize(), OS.get_keycode_string(Game.key_for_action(action))], _begin_binding.bind(action))
	_action("Restore default keys", _reset_bindings)
	_line("✦  NPC RESONANCE & CONVERSATIONS  ✦", 20, UI.GOLD)
	_line("Voice key status: %s" % NpcAI.key_source_label(), 15)
	var key_row := HBoxContainer.new()
	key_row.add_theme_constant_override("separation", 8)
	_body.add_child(key_row)
	_settings_key_input = LineEdit.new()
	_settings_key_input.secret = true
	_settings_key_input.placeholder_text = "Optional local Gemini API key"
	_settings_key_input.custom_minimum_size = Vector2(0, 40)
	_settings_key_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_settings_key_input)
	key_row.add_child(_settings_key_input)
	var save_key_btn := Button.new()
	save_key_btn.text = "Save Key"
	save_key_btn.custom_minimum_size = Vector2(104, 40)
	UI.button(save_key_btn)
	save_key_btn.pressed.connect(_save_local_gemini_key)
	key_row.add_child(save_key_btn)
	var clear_key_btn := Button.new()
	clear_key_btn.text = "Clear"
	clear_key_btn.custom_minimum_size = Vector2(78, 40)
	UI.button(clear_key_btn)
	clear_key_btn.pressed.connect(_clear_local_gemini_key)
	key_row.add_child(clear_key_btn)


func _slider(title: String, value: float, minimum: float, maximum: float, callback: Callable) -> void:
	var row := HBoxContainer.new()
	_body.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(190, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 36
	slider.value_changed.connect(callback)
	row.add_child(slider)


func _set_bus(value: float, bus: String) -> void:
	Game.set_bus_level(bus, value)


func _begin_binding(action: String) -> void:
	_binding_action = action
	_refresh()


func _reset_bindings() -> void:
	_binding_action = ""
	Game.reset_keys()
	_status = "Default keys restored."
	_refresh()


func _input(event: InputEvent) -> void:
	if not visible or _binding_action == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_ESCAPE:
		_status = "Key binding cancelled."
	elif Game.rebind_action(_binding_action, key):
		_status = "Key binding saved."
	else:
		_status = "Key unavailable or already assigned."
	_binding_action = ""
	get_viewport().set_input_as_handled()
	_refresh()


func _change_quality() -> void:
	Game.cycle_quality()
	var node := get_parent()
	while node != null:
		if node.has_method("apply_quality"):
			node.call("apply_quality")
			break
		node = node.get_parent()
	_refresh()


func _dialogue() -> void:
	if dialogue_companion_id != "":
		_companion_dialogue()
		return
	if dialogue_site_id != "":
		_settlement_dialogue()
		return
	_line("STAR GUARD ILYRA", 25, UI.ACCENT)
	var story := Game.guard_story
	if int(story.get("concord_stage", 0)) == 1:
		_line("Ilyra: I used to believe protecting someone meant deciding for them. When my patrol disappeared, I would not admit I needed help. Neri hears threats I cannot see; Veya notices patterns I miss. I can hold a ward open, but only if I trust their warning.")
		_action("Ask Ilyra to share her ward pattern", _hear_concord_ilyra)
	elif int(story.get("concord_stage", 0)) == 4:
		_line("Ilyra: When Neri calls and Veya reads the rhythm, I no longer have to guess where to hold the ward. Thank you for making room for all three of us to learn.")
	if bool(story.get("keeper_defeated", false)):
		_line("THE PROMISE CARRIED HOME", 18, UI.ACCENT)
		if bool(story.get("homecoming_done", false)):
			_line("Ilyra: The lamps are lit, and no one has to tend them alone. Whatever comes next, we will remember together.")
		elif str(story.get("keeper_resolution", "")).is_empty():
			_line("Ilyra: The Keeper's memory still waits at the Last Seal. Decide what to do with their testimony, then come home.")
		elif Game.renewal_count() < Game.STORY_CHRONICLE.RENEWAL_VOICES.size():
			_line("Ilyra: The witnesses left seven promises at the Seal. Hear them when you are ready, then come back to me.")
		elif not Game.homecoming_in_ashvale():
			_line("Ilyra: We have heard every promise. Let us return to Ashvale and tell the families what we found.")
		else:
			_line("Ilyra: I came to you with a missing patrol and a lamp going dark. We found more than answers. We found people willing to share the work of keeping the light.")
			if str(story.get("keeper_resolution", "")) == "witness": _line("Ilyra: The Keeper's voice can stand beside the witnesses, but it will never speak for them.")
			else: _line("Ilyra: The Keeper's privacy is theirs; the witnesses' stories remain their own. Neither has to erase the other.")
			_action("Carry the promise home · complete the epilogue", _finish_homecoming)

	if not bool(story.get("seal_accepted", false)):
		_line("Last night an Ashvale lamp went out. This morning its keeper could not remember who lit it. The same thing happened to my patrol's names. If the light is taking memories with it, we are running out of time.")
		_line("A star sigil may tell us why the Seven Seals are weakening. What brings you here, traveller?")
		_action("I want to protect the valley.", _accept_guard.bind("seal", "duty"))
		_action("I want to understand what happened.", _accept_guard.bind("seal", "curiosity"))
	else:
		var answer := str(story.get("answer", ""))
		_line("I remember your promise to protect this place." if answer == "duty" else "You wanted answers. The First Silence left more questions than records.")
		if bool(story.get("seal_done", false)):
			_line("The sigil is safe. Your Wander now holds the Stone Bulwark spell.")
		elif Game.guard_can_complete("seal"):
			_line("You found a sigil! Let me copy the defensive pattern into your Wander.")
			_action("Complete A Light Remembered · learn Stone Bulwark", _complete_guard.bind("seal"))
		else:
			_line("Please recover a star sigil and bring its light back here.")
		if not bool(story.get("hollow_accepted", false)):
			_line("The Hollow creatures have also begun gathering outside the shore.")
			_action("Offer to help · begin Hollow Signs", _accept_guard.bind("hollow", ""))
		elif bool(story.get("hollow_done", false)):
			_line("The shore is safer, thanks to you. Remember what you learned of Arc Lance.")
		elif Game.guard_can_complete("hollow"):
			_line("You drove them back. I found an arcane pattern for your Wander.")
			_action("Complete Hollow Signs · learn Arc Lance", _complete_guard.bind("hollow"))
		else:
			_line("Please defeat three slimes. Progress: %d / 3." % mini(Game.slimes_defeated, 3))
		if bool(story.get("seal_done", false)):
			_line("My Gift can mend wounds, but I could not save the patrol that vanished into the Hollow. I still carry their unanswered report.")
			if bool(story.get("ilyra_following", false)):
				_line("Ilyra accompanies you and heals you during nearby fights when your health is low.")
				if bool(story.get("neri_following", false)): _line("Ilyra: Neri's warning gives me time to raise a ward. We can watch each other's backs.")
				_action("Ask Ilyra to return to Ashvale", _set_ilyra_following.bind(false))
			else:
				_action("Ask Ilyra to travel with you", _set_ilyra_following.bind(true))
			if not bool(story.get("memory_accepted", false)):
				_line("The patrol described a memory fragment beyond the Ashvale Hollow's guardian. Could you recover it?")
				_action("Begin A Memory in the Hollow", _accept_hollow_memory)
			elif bool(story.get("memory_done", false)):
				if story.get("memory_choice", "") == "share":
					_line("The patrol's families know the truth. Thank you for trusting me with it. Our bond strengthens my healing Gift.")
				else:
					_line("We kept the fragment safe for the scholars. I still hope the families can hear its story someday.")
				_line("THE NAMES WE CARRY", 18, UI.ACCENT)
				match int(story.get("ilyra_arc_stage", 0)):
					0:
						_line("Ilyra: I trained to mend wounds. I never learned what to say to a family when the Guard will not let me give them a name. Will you help me find the missing patrol record?")
						_action("Help Ilyra · begin The Names We Carry", _begin_ilyra_arc)
					1:
						_line("Ilyra: The patrol memorial stands west of Ashvale's center. Read it and tell me what the Guard left out.")
					2:
						_line("Ilyra: The memorial has no names. Captain Ren in Elaris Capital may know why the order was sealed. Earn his trust through his main quest, then ask him.")
					3:
						if not Game.story_memory_owned("memory_vault"):
							_line("Ilyra: Ren kept a copy. The Memory Vault near Lunareth holds the matching record. Recover it, then return to me.")
						else:
							_line("Ilyra: The names match. Ren hid the record because the order was wrong; I stayed silent because I was afraid the families would blame me. They deserved a choice, not my silence.")
							_line("Ilyra asks how to return the names. Both choices strengthen her healing Gift and grant 60 starlight; the choice changes her later account.")
							_action("Read the names at the memorial", _finish_ilyra_arc.bind("names"))
							_action("Bring private letters to the families", _finish_ilyra_arc.bind("letters"))
					5:
						_line("Ilyra: Let us read the names at the memorial together. The families may add what the Guard forgot.")
					6:
						_line("Ilyra: Mira knows the families. Ask her to help us deliver their letters privately.")
					4:
						if str(story.get("ilyra_arc_choice", "")) == "names":
							_line("Ilyra: We read every name at the memorial. The families corrected our record where it was wrong. I will keep a place for their voices.")
						else:
							_line("Ilyra: We carried the letters to the families first. They can decide which memories to share. For once, the Guard will listen before it records.")
				if bool(story.get("keeper_defeated", false)):
					var resolution := str(story.get("keeper_resolution", ""))
					if resolution == "witness": _line("Ilyra: Their testimony is in the record, but it does not erase the people they silenced. That is where we begin again.")
					elif resolution == "private": _line("Ilyra: We can respect one person's privacy without hiding what happened to everyone else. I will make sure of it.")
					else: _line("Ilyra: The Keeper's memory is still at the Last Seal. We can return when you are ready to decide.")
				elif Game.story_memory_owned("memory_24") and Game.story_memory_owned("memory_25"):
					_line("Ilyra: The builders left a way to repair the Seals, not destroy them. No one has to carry the light alone. When the way to Aetheris is open, we bring the witnesses with us.")
				elif Game.story_memory_owned("memory_23"):
					_line("Ilyra: The missing voices were not just lost. Someone decided which parts of the truth we were allowed to keep. We have to reach the Last Seal with more than one answer.")
				elif Game.story_memory_owned("memory_17"):
					_line("Ilyra: The Keeper was a guard once. I understand wanting to protect everyone. I am afraid of what happens when fear makes that choice for them.")
				elif Game.story_memory_owned("memory_vault"):
					_line("Ilyra: The Vault calls the Seals shields. Then why were the names of the people who raised them erased?")
			elif bool(story.get("memory_found", false)):
				_line("The fragment remembers the patrol sealing a breach, not abandoning their post. What should we do with it?")
				_action("Share the truth with the families · learn Sun Spear", _resolve_hollow_memory.bind("share"))
				_action("Preserve it for research · learn Tide Step", _resolve_hollow_memory.bind("study"))
			else:
				_line("Defeat the Warden in Ashvale Hollow, then interact with the chest to recover the fragment. You can leave and try again.")
	_build_npc_chat_panel("ilyra", _ilyra_chat_context())


func _epilogue() -> void:
	_line("✦  THE LAST STAR  ·  EPILOGUE  ✦", 26, UI.GOLD)
	if not bool(Game.guard_story.get("homecoming_done", false)):
		_line("The promise has not yet been carried home.")
		return
	_line("When the world lost its light, one star remembered. It was never meant to shine alone.", 18)
	_line(Game.story_ending())
	_action("▶  Play Grand Finale Cutscene · Renewal of Elaris", _play_grand_finale_cutscene)
	_line("✦  THE JOURNEY CONTINUES  ✦", 20, UI.GOLD)
	_line("Elaris is still yours to explore. Your companions, unfinished quests and cleared Hollows remain available.")
	_action("Return to the journey", close_menu)


func _play_grand_finale_cutscene() -> void:
	close_menu()
	Game.play_cutscene("grand_finale", func():
		Game.game_won.emit()
	)


func _build_cutscenes_chronicle() -> void:
	if Game.cutscene_director == null:
		return
	var list: Array = Game.cutscene_director.call("all_cutscenes")
	for cutscene in list:
		var cid: String = str(cutscene.get("id", ""))
		var act_name: String = str(cutscene.get("act", ""))
		var title: String = str(cutscene.get("title", ""))
		var desc: String = str(cutscene.get("desc", ""))
		var hint: String = str(cutscene.get("unlock_hint", ""))
		var unlocked: bool = Game.is_cutscene_unlocked(cid)
		if unlocked:
			_action("▶ Replay: %s · %s" % [act_name, title], _play_cutscene_from_menu.bind(cid))
			_line("   %s" % desc, 13, Color(0.75, 0.75, 0.85, 0.8))
		else:
			_line("🔒 %s · %s — %s" % [act_name, title, hint], 13, Color(0.55, 0.55, 0.65))


func _play_cutscene_from_menu(id: String) -> void:
	close_menu()
	Game.play_cutscene(id)


func _finale_dialogue() -> void:
	_line("THE KEEPER'S MEMORY", 25, UI.ACCENT)
	if not bool(Game.guard_story.get("keeper_defeated", false)):
		_line("The Seal is still held. There is no decision to make yet.")
		return
	var resolution := str(Game.guard_story.get("keeper_resolution", ""))
	if not resolution.is_empty():
		_line(Game.story_ending())
		return
	_line("The Keeper is defeated, but their memory remains in the Seal. The witnesses' accounts are already safe; this choice concerns the Keeper's own testimony.")
	_line("Ilyra: We came here because one person decided what everyone else could remember. Whatever we choose, we must not let that happen again.")
	_action("Include the Keeper's testimony in the public record", _resolve_keeper_memory.bind("witness"))
	_action("Keep the Keeper's memory private; preserve the witnesses' accounts", _resolve_keeper_memory.bind("private"))
	_line("You can leave and decide later. This choice changes the epilogue and conversations; it does not change rewards or access.")


func _resolve_keeper_memory(choice: String) -> void:
	_status = "The decision is recorded." if Game.resolve_keeper_memory(choice) else "The decision is unavailable or already recorded."
	_refresh()


func _dungeon_direction(id: String, site_index: int) -> String:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null: return "near the settlement"
	var world := player.get_parent()
	var stream := world.get_node_or_null("StoryDungeons")
	var settlements := world.get_node_or_null("Settlements")
	if stream == null or settlements == null: return "near the settlement"
	var sites: Array = settlements.get("_sites")
	if site_index < 0 or site_index >= sites.size(): return "near the settlement"
	var center: Vector2 = sites[site_index]["resolved"]
	var locations: Array = stream.get("_extra_locations") + stream.get("_locations")
	for location in locations:
		if str(location["id"]) != id: continue
		var offset: Vector2 = location["pos"] - center
		var north_south := "south" if offset.y > 15 else ("north" if offset.y < -15 else "")
		var east_west := "east" if offset.x > 15 else ("west" if offset.x < -15 else "")
		return "about %d m %s%s of the settlement" % [roundi(offset.length()), north_south, east_west]
	return "near the settlement"


func _settlement_dialogue() -> void:
	var site := SETTLEMENTS.by_id(dialogue_site_id)
	if site.is_empty():
		_line("This resident is unavailable.")
		return
	var resident := SETTLEMENTS.resident(dialogue_site_id, dialogue_resident_index)
	if resident.is_empty():
		_line("This resident is unavailable.")
		return
	_line("%s  ·  %s" % [resident["name"], site["name"]], 25, UI.ACCENT)
	_line("%s — %s" % [resident["role"], site["lore"]])
	if dialogue_resident_index == 0:
		var leader_status: String = Game.settlement_quest_status(dialogue_site_id, "main", 0)
		for investigation_index in range(1, 18):
			var investigation: Dictionary = Game.RESIDENT_EXPEDITIONS.spec(dialogue_site_id, investigation_index)
			if not investigation.is_empty() and str(investigation["kind"]) == "witness" and Game.resident_investigation_pending(dialogue_site_id, investigation_index):
				var investigation_story: Dictionary = Game.RESIDENT_SIDE_STORIES.get_story(dialogue_site_id, investigation_index)
				_action("Ask about · " + str(investigation_story["title"]), _hear_resident_witness.bind(dialogue_site_id, investigation_index))
		var local_hook: String = str(Game.STORY_CHRONICLE.REGION_HOOKS.get(dialogue_site_id, ""))
		var payoff: Array = Game.STORY_CHRONICLE.REGIONAL_PAYOFFS.get(dialogue_site_id, [])
		if leader_status in ["available", "active"] and not local_hook.is_empty(): _line(local_hook)
		if leader_status == "found" and payoff.size() == 2: _line(str(payoff[0]))
		if leader_status == "done" and payoff.size() == 2: _line(str(payoff[1]))
		if dialogue_site_id == "ravenhold" and Game.story_memory_owned("memory_20"):
			if bool(Game.guard_story.get("bellwarden_done", false)):
				_line("Tamsin: The bell belonged to the defender who stayed behind at the gate. I have added their account to our watch roll. From now on, a patrol reports the rear guard's return as well as the road ahead.")
			else:
				_line("Tamsin: The fortress account mentions a cracked bell behind the last wall. We never learned who kept it ringing after the refugees passed. There may be more to find deep inside that Hollow.")
		if dialogue_site_id == "duskhaven":
			match int(Game.guard_story.get("dusk_lantern_stage", 0)):
				0:
					if leader_status == "done":
						_line("Nox: Three lights failed when the storm crossed Duskhaven. Some were left for travellers; one marked a family's open door. I cannot decide which to rebuild first without knowing who relied on them. Will you investigate?")
						_action("Help Nox · A Light for the Latecomer", _begin_dusk_lantern)
				1: _line("Nox: Look for the damaged lanterns at the edge of the village. Their keepers left notes. One is guarded by a Hollow scout; if you retreat, you can return.")
				2:
					_line("Nox: The road light brought strangers here, and the door light told them someone would welcome them. We have enough glass for one new lamp now. A road lamp needs a keeper; a door lamp needs guides to meet people on the road. Which shall we build first?")
					_action("Keep a road light with a keeper · learn Lantern Pulse", _finish_dusk_lantern.bind("road"))
					_action("Light the open door and send guides · learn Lantern Pulse", _finish_dusk_lantern.bind("door"))
				3: _line("Nox: The road light is tended in shifts. There is spare glass when the next storm comes." if str(Game.guard_story.get("dusk_lantern_choice", "")) == "road" else "Nox: The door is lit, and our guides meet travellers before they reach it. No one has to find the way alone.")
		if dialogue_site_id == "ravenhold":
			match int(Game.guard_story.get("raven_signal_stage", 0)):
				0:
					if leader_status == "done":
						_line("Tamsin: A warning is only useful if the people on the road have time to hear it. Our old drill called everyone to shelter before the gate was open. Will you help us practise a better order?")
						_action("Help Tamsin · The Warning We Share", _begin_raven_signal)
				1: _line("Tamsin: The Road, Gate and Shelter posts stand around the edge of Ravenhold. Each has a clue. Ring them in order; a wrong signal resets the drill, not the quest.")
				2:
					_line("Tamsin: You gave the road time, opened the gate and then warned the shelter. Should we rotate responsibility among our sentries, or invite families and travellers to practise with us?")
					_action("Rotate the sentries' watch · 70 starlight", _finish_raven_signal.bind("rotating"))
					_action("Hold open community drills · 70 starlight", _finish_raven_signal.bind("open"))
				3: _line("Tamsin: Each sentry will lead and listen in turn." if str(Game.guard_story.get("raven_signal_choice", "")) == "rotating" else "Tamsin: Travellers and families can practise the warning with us. They know the roads as well as we do.")
		if dialogue_site_id == "orchard":
			match int(Game.guard_story.get("orchard_story_stage", 0)):
				0:
					if leader_status == "done":
						_line("Orin: Our oldest tree has a young cutting. Some neighbours want to send it away; others fear losing the last thing our grandparents sheltered beneath. Three marks around the Orchard hold different accounts. Will you listen before we decide?")
						_action("Help Orin · What the Roots Remember", _begin_orchard_story)
				1: _line("Orin: The three root marks are west, northeast and southwest of the settlement center. Listen to all three; their order does not matter.")
				2: _line("Orin: Prism can help distinguish memory from wish. Recover the Orchard's Roots and Seed of Light and ask them in Glassheaven.")
				3:
					_line("Orin: The roots protected children, and the gardeners shared cuttings without destroying the old tree. We can send a cutting and care instructions to Glassheaven, or shelter it here and let visitors help tend it. What should we do first?")
					_action("Share a cutting with Glassheaven · learn Rootward", _finish_orchard_story.bind("share"))
					_action("Shelter the cutting here · learn Rootward", _finish_orchard_story.bind("shelter"))
				4: _line("Orin: Glassheaven has a cutting and the knowledge to tend it. The old roots are still protected." if str(Game.guard_story.get("orchard_story_choice", "")) == "share" else "Orin: Visitors help tend the sheltered cutting here, and the old roots remain undisturbed.")
		if dialogue_site_id == "glassheaven":
			if int(Game.guard_story.get("orchard_story_stage", 0)) == 2:
				if leader_status == "done" and Game.story_memory_owned("memory_18") and Game.story_memory_owned("memory_19"):
					_line("Prism: The marks agree with the two memories: the children sheltered under living roots, and careful cuttings carried their light elsewhere. There is no instruction forcing Orin to give the tree away. The keepers may choose.")
					_action("Bring Prism's interpretation to Orin", _interpret_orchard_story)
				else: _line("Prism: Complete my main quest and recover both Orchard memories. Then we can check the marks against the evidence.")
			elif int(Game.guard_story.get("orchard_story_stage", 0)) == 4:
				_line("Prism: We tend the shared cutting beside the village and record what it needs for the next keeper." if str(Game.guard_story.get("orchard_story_choice", "")) == "share" else "Prism: The cutting remains in the Orchard. I will visit and learn from its keepers instead of asking them to uproot it.")
		if dialogue_site_id == "suncrest":
			match int(Game.guard_story.get("caravan_stage", 0)):
				0:
					if leader_status == "done":
						_line("Zara: A caravan carrying medicine missed its report from the mountain pass. Its guides took a family who could not pay, and I fear my merchants will blame them for the delay. Find the travellers before we decide what happened.")
						_action("Help Zara · The Last Caravan", _begin_caravan_story)
				1, 2: _line("Zara: Bryn knows the mountain routes. Ask in Frostmere and bring everyone home if you can.")
				3:
					if (int(Game.guard_story.get("caravan_witnesses", 0)) & 1) != 0: _line("Zara: Tala says a stocked shelter would have made their stop safer. I will listen to the people who actually guide the route.")
					if (int(Game.guard_story.get("caravan_witnesses", 0)) & 2) != 0: _line("Zara: Esen offered to guide the next family. They are a neighbour, not cargo; the caravan council will hear them.")
					_line("Zara: The travellers are safe. They sheltered rather than abandon the family, but the pass remains dangerous. We can stock free shelters along the route, or train paired guides with space for people who cannot pay. Which should we promise first?")
					_action("Stock shared shelters · earn Caravan hairpin", _finish_caravan_story.bind("shelters"))
					_action("Train paired guides · earn Caravan hairpin", _finish_caravan_story.bind("guides"))
				4:
					_line("Zara: The shelters are stocked for anyone on the road. The merchants agreed to publish what they contribute." if str(Game.guard_story.get("caravan_choice", "")) == "shelters" else "Zara: Bryn's paired guides travel with every caravan now. No one is turned away for lack of a fare.")
		if dialogue_site_id == "frostmere" and int(Game.guard_story.get("caravan_stage", 0)) == 1:
			if leader_status == "done":
				_line("Bryn: I saw the caravan take shelter east of the village. Hollow scouts followed their tracks; the family stayed with the guides. Please clear the route while I prepare a welcome here.")
				_action("Follow Bryn's directions", _trace_caravan)
			else: _line("Bryn: Recover my trail record first, and I can trace the caravan safely.")
		if dialogue_site_id == "frostmere" and int(Game.guard_story.get("caravan_stage", 0)) == 4:
			_line("Bryn: The shelters are open to mountain travellers as well as merchants." if str(Game.guard_story.get("caravan_choice", "")) == "shelters" else "Bryn: My guides share the route in pairs, and the caravan carries neighbours without a fare.")
		if dialogue_site_id == "frostmere":
			match int(Game.guard_story.get("watch_stage", 0)):
				0:
					if leader_status == "done":
						_line("Bryn: My brother stayed at the rear of the old pass while the rest of us fled. I kept telling myself one brave guide was enough. Now scouts are approaching Frostmere, and I will not leave another guide alone. Will you stand the watch with us?")
						_action("Help Bryn · A Watch for Everyone", _begin_watch_story)
				1:
					_line("Bryn: Signal the watch north of the village center, then drive off both attackers. If you have to retreat, the watch can be signalled again.")
				2:
					_line("Bryn: We held because the watch warned us together. My brother never got a chance to return. Help me decide what we practise next: shared patrols on the pass, or evacuation drills with a guide for every family.")
					_action("Organise shared patrols · learn Watchfire", _finish_watch_story.bind("patrol"))
					_action("Practise guided evacuations · learn Watchfire", _finish_watch_story.bind("evacuation"))
				3:
					_line("Bryn: The pass patrols now travel in pairs and report to the village. No one has to hold the rear alone." if str(Game.guard_story.get("watch_choice", "")) == "patrol" else "Bryn: Every family knows where to meet a guide. We practise leaving together, not just holding the wall.")
		if dialogue_site_id == "lunareth" and int(Game.guard_story.get("wander_story_stage", 0)) == 4:
			match int(Game.guard_story.get("concord_stage", 0)):
				0:
					if int(Game.guard_story.get("ilyra_arc_stage", 0)) == 4 and int(Game.guard_story.get("harbor_stage", 0)) == 3:
						_line("Veya: Neri's warning and Ilyra's ward answer different parts of the same danger. I once tried to correct another scholar instead of asking what they meant. This time I want to build a pattern with them, not for them. Will you ask them what they need?")
						_action("Help the companions · Three Voices, One Ward", _begin_concord)
				1: _line("Veya: Ask Ilyra how she holds a ward when someone else sees the danger first.")
				2: _line("Veya: Ilyra's ward needs a warning she can trust. Ask Neri how the crews make a signal clear.")
				3:
					_line("Veya: Ilyra can hold the ward; Neri can warn her in time; I can slow the threat while the others move. We have a pattern, but no one person owns it. Should we practise with those who asked first, or teach it openly now?")
					_action("Practise with the first volunteers · learn Concord Ward", _finish_concord.bind("practice"))
					_action("Teach the pattern openly · learn Concord Ward", _finish_concord.bind("teach"))
				4: _line("Veya: We will practise with the first volunteers, listening for what they change before carrying it further." if str(Game.guard_story.get("concord_choice", "")) == "practice" else "Veya: The pattern is open for anyone to learn and adapt. I will record their corrections alongside ours.")
		if dialogue_site_id == "lunareth":
			match int(Game.guard_story.get("wander_story_stage", 0)):
				0:
					if leader_status == "done":
						_line("Veya: A Wander was lost on the Evergloom road, carrying messages entrusted to it by several people. I will not copy them without learning what their owners wanted. Will you find it?")
						_action("Help Veya · The Wander That Waited", _begin_wander_story)
				1:
					_line("Veya: The Wander's Mark and the Twilight Witness may explain its writing. Find those memories and ask Rook in Evergloom; they know the abandoned road.")
				2:
					_line("Veya: Rook found its trail. Search east of Evergloom's center and bring the Wander back without copying its pages.")
				3:
					_line("Veya: Its owners asked to choose who heard them. We can preserve the message publicly with their names withheld, or take it to their families first. Both routes protect their choice.")
					_action("Archive the anonymous message", _finish_wander_story.bind("public"))
					_action("Take the message to the families first", _finish_wander_story.bind("families"))
				4:
					_line("Veya: The anonymous message is in the archive; the families decide whether their names follow." if str(Game.guard_story.get("wander_story_choice", "")) == "public" else "Veya: The families have the message. They will decide whether it belongs in the archive.")
					_line("Veya: I once corrected a colleague's account until it matched mine. They stopped bringing me their questions. The lost Wander reminded me why listening must come before certainty.")
					_line("Veya: My Gift can slow nearby scouts. When Neri travels with us, her warning helps me interrupt one of their attacks. Large guardians resist the effect.")
					if bool(Game.guard_story.get("veya_following", false)):
						if bool(Game.guard_story.get("neri_following", false)): _line("Veya: Neri hears danger before I can read its pattern. She gives me the moment I need to answer it.")
						_action("Ask Veya to return to Lunareth", _set_veya_following.bind(false))
					else:
						_action("Invite Veya to travel with you", _set_veya_following.bind(true))
		if dialogue_site_id == "evergloom" and int(Game.guard_story.get("wander_story_stage", 0)) == 1:
			if leader_status == "done" and Game.story_memory_owned("memory_09") and Game.story_memory_owned("memory_22"):
				_line("Rook: The survey shows a courier sheltered east of here. The Wander's mark matches the witness's copy. The courier hid the book rather than let the voices be erased.")
				_action("Follow Rook's trail", _trace_lost_wander)
			else:
				_line("Rook: Complete my survey and recover the Wander's Mark and the Twilight Witness. With both records I can trace the courier's route.")
		if dialogue_site_id == "tidefall" and int(Game.guard_story.get("concord_stage", 0)) == 2:
			_line("Neri: A warning is not an order to panic. The crew repeats what they heard so the caller knows it arrived. Ilyra can hold her ward while Veya reads the threat; I will call and wait for their answer.")
			_action("Ask Neri to share the crew's warning", _hear_concord_neri)
		elif dialogue_site_id == "tidefall" and int(Game.guard_story.get("concord_stage", 0)) == 4:
			_line("Neri: Ilyra answers the warning and Veya gives us time. A signal works because someone is there to hear it.")
		if dialogue_site_id == "tidefall":
			match int(Game.guard_story.get("harbor_stage", 0)):
				0:
					if leader_status == "done":
						_line("Neri: The old warning bell rang too late for some crews. I want a signal every harbour can hear, but I won't ask them to trust another order they cannot question. Will you help?")
						_action("Help Neri · A Bell Between Shores", _begin_harbor_story)
				1:
					_line("Neri: Recover the drowned bell's account and the voices in Glassheaven's prism. Prism can help us decide how to carry a warning without losing anyone's voice.")
				2:
					if str(Game.guard_story.get("harbor_choice", "")) == "shared":
						_line("Neri: A bell on each boat means any crew can warn the others. It will take training to prevent false alarms, but no one harbour can silence the rest.")
					else:
						_line("Neri: A harbour station can check each warning before sounding it. We will publish the signals and keep a second watch so a single keeper cannot suppress them.")
					_line("Neri: Prism taught me how to hold a little light in reserve. Ilyra showed me how to brace against a wave. Let us teach the pattern to your Wander.")
					_action("Finish the warning plan · learn Harbor Light", _finish_harbor_story)
				3:
					_line("Neri: The crews are practising warnings from boat to boat. They can all raise the alarm." if str(Game.guard_story.get("harbor_choice", "")) == "shared" else "Neri: The harbour station keeps an open warning log, and two watches check each signal. The crews can challenge us if we get it wrong.")
					_line("Neri: My Gift can replenish your Light in combat. If Ilyra is travelling with us, we can also raise a small ward together.")
					if bool(Game.guard_story.get("neri_following", false)):
						if bool(Game.guard_story.get("ilyra_following", false)):
							_line("Neri: Ilyra taught me to brace before the wave. I taught her how the crews pass a warning from boat to boat. Together we have time to protect each other.")
						if bool(Game.guard_story.get("veya_following", false)): _line("Neri: I call the warning, Veya catches the rhythm. We can break a scout's attack before it reaches the crew.")
						_action("Ask Neri to return to Tidefall", _set_neri_following.bind(false))
					else:
						_action("Invite Neri to travel with you", _set_neri_following.bind(true))
		if dialogue_site_id == "glassheaven" and int(Game.guard_story.get("harbor_stage", 0)) == 1:
			if leader_status != "done" or not Game.story_memory_owned("memory_11") or not Game.story_memory_owned("memory_12"):
				_line("Prism: Finish my main quest, then bring the accounts from the Drowned Bell near Tidefall and the Prism of Voices near here. We need both before designing the warning.")
			else:
				_line("Prism: The bell gave people time, but its warning came late. The crystal kept many voices, but someone had to listen. Neri could give every boat a signal, or use a staffed harbour station to check the warnings.")
				_line("Prism: Neither is perfect. Choose the plan to take back to Neri; both teach Harbor Light.")
				_action("Give each crew a warning signal", _choose_harbor_story.bind("shared"))
				_action("Build a public harbour warning station", _choose_harbor_story.bind("station"))
		if dialogue_site_id in ["glassheaven", "duskhaven", "deep", "starfall"]:
			var site_cid := str({"glassheaven": "prism", "duskhaven": "nox", "deep": "delve", "starfall": "aster"}.get(dialogue_site_id, ""))
			var cmeta: Dictionary = Game.COMPANIONS.info(site_cid)
			var cstage: int = Game.companion_quest_stage(site_cid)
			_line("COMPANION ARC · %s" % str(cmeta.get("quest_title", "")), 17, UI.ACCENT)
			match cstage:
				0:
					if Game.can_begin_companion_quest(site_cid):
						_line("%s: I need someone who walks outside the official walls. Help me finish this work?" % str(cmeta.get("name", "")))
						_action("Companion Quest · %s — %s" % [str(cmeta.get("name", "")), str(cmeta.get("quest_title", ""))], _begin_companion_quest.bind(site_cid))
					else:
						_line(Game.companion_quest_objective(site_cid))
				1:
					if Game.companion_quest_ready(site_cid):
						_line("%s: Everything is ready. How should we preserve this truth?" % str(cmeta.get("name", "")))
						var chmap: Dictionary = cmeta.get("choices", {})
						for ch_key in chmap:
							_action(str(chmap[ch_key]), _complete_companion_quest.bind(site_cid, str(ch_key)))
					else:
						_line(Game.companion_quest_objective(site_cid))
				2:
					var active_now := Game.companion_following(site_cid)
					_line("%s: %s (Bond %d/5)" % [str(cmeta.get("name", "")), str(cmeta.get("gift_name", "")), Game.companion_bond(site_cid)])
					if active_now:
						_action("Ask %s to return to %s" % [str(cmeta.get("name", "")), str(cmeta.get("home_name", "town"))], _toggle_companion_follow.bind(site_cid, false))
					else:
						_action("Invite %s to travel with you" % str(cmeta.get("name", "")), _toggle_companion_follow.bind(site_cid, true))
		if dialogue_site_id == "ashvale" and int(Game.guard_story.get("ilyra_arc_stage", 0)) == 6:
			_line("Mira: I will help Ilyra carry the letters. Each family can decide what to keep and what to share. Thank you for bringing their loved ones home in words.")
			_action("Deliver the letters with Mira and Ilyra", _deliver_ilyra_letters)
		if dialogue_site_id == "capital" and int(Game.guard_story.get("ilyra_arc_stage", 0)) == 2:
			if leader_status == "done":
				_line("Ren: The patrol record was sealed under my command. I believed hiding a failed order would spare their families. The copy in Lunareth's Memory Vault can tell Ilyra what I would not.")
				_action("Ask Ren for the patrol record", _hear_ilyra_guard_record)
			else:
				_line("Ren: Recover my Seal report first. I need to know I can trust you with the patrol's sealed order.")
		if leader_status != "done": _line("Complete my main quest to receive a written guide to this region's Hollows.")
		elif bool(Game.guard_story.get("keeper_defeated", false)):
			var epilogue: String = str(Game.STORY_CHRONICLE.REGIONAL_EPILOGUES.get(dialogue_site_id, ""))
			if not epilogue.is_empty(): _line(epilogue)
			var resolution := str(Game.guard_story.get("keeper_resolution", ""))
			if resolution == "witness": _line("The Keeper's testimony will stand beside ours, not replace it.")
			elif resolution == "private": _line("We will share our own histories, even while the Keeper's memory remains private.")
	for kind in ["main", "side"]:
		var status: String = Game.settlement_quest_status(dialogue_site_id, kind, dialogue_resident_index)
		var title := "Main" if kind == "main" else "Side"
		var item: String = str(resident[kind])
		var side_story: Dictionary = Game.REGIONAL_SIDE_STORIES.STORIES.get(dialogue_site_id, {}) if kind == "side" and dialogue_resident_index == 0 else {}
		var resident_story: Dictionary = Game.RESIDENT_SIDE_STORIES.get_story(dialogue_site_id, dialogue_resident_index) if kind == "side" and dialogue_resident_index > 0 else {}
		if not resident_story.is_empty():
			_line("SIDE · " + str(resident_story["title"]), 17, UI.ACCENT)
			match status:
				"available":
					_line(str(resident_story["available"]))
					var investigate: String = Game.RESIDENT_EXPEDITIONS.objective(dialogue_site_id, dialogue_resident_index)
					if not investigate.is_empty(): _line(investigate)
					_line("Find the labelled %s near the settlement. Reward: %s." % [item, Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id)])
					_action("Accept side quest · " + str(resident_story["title"]), _accept_settlement.bind(kind))
				"active":
					if Game.resident_investigation_pending(dialogue_site_id, dialogue_resident_index): _line(Game.RESIDENT_EXPEDITIONS.objective(dialogue_site_id, dialogue_resident_index))
					else: _line("Please find my labelled %s near the settlement, then come back so we can decide what happens next." % item)
				"found":
					_line(str(resident_story["found"]))
					_line("Both choices grant: " + Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id))
					_action(str(resident_story["choice_a"]), _complete_resident_story.bind("a"))
					_action(str(resident_story["choice_b"]), _complete_resident_story.bind("b"))
				"done":
					var decision: String = Game.resident_story_choice(dialogue_site_id, dialogue_resident_index)
					if decision in ["a", "b"]: _line(str(resident_story["after_" + decision]))
					else: _line("Thank you for returning the %s. The choice was made before this account was recorded." % item)
			continue
		if not side_story.is_empty():
			_line("SIDE · " + str(side_story["title"]), 17, UI.ACCENT)
			_line(str(side_story.get(status, "")))
			if status == "available":
				_line("Look for the labelled %s near the settlement. Reward: %s." % [item, Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id)])
				_action("Accept side quest · " + str(side_story["title"]), _accept_settlement.bind(kind))
			elif status == "found":
				_action("Return %s · reward %s" % [item, Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id)], _complete_settlement.bind(kind))
			elif status == "done" and bool(Game.guard_story.get("keeper_defeated", false)):
				_line(str(side_story["after"]))
			continue
		match status:
			"available":
				_line("%s quest: Could you find my %s? Look for my labelled glowing item near this settlement. Reward: %s." % [title, item, Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id)])
				_action("Accept %s quest · %s" % [title.to_lower(), item], _accept_settlement.bind(kind))
			"active":
				_line("%s quest: Find my labelled %s near the settlement and bring it back." % [title, item])
			"found":
				_action("Return %s · reward %s" % [item, Game.settlement_reward_text(kind, dialogue_resident_index, dialogue_site_id)], _complete_settlement.bind(kind))
			"done":
				_line("%s quest: Thank you for returning the %s." % [title, item])
	_build_npc_chat_panel("site:%s:%d" % [dialogue_site_id, dialogue_resident_index], _resident_chat_context(site, resident))


func _accept_settlement(kind: String) -> void:
	_status = "Quest accepted. Look for the glowing item near the settlement." if Game.accept_settlement_quest(dialogue_site_id, kind, dialogue_resident_index) else "Quest already accepted."
	if kind == "side" and Game.resident_investigation_pending(dialogue_site_id, dialogue_resident_index): _status = Game.RESIDENT_EXPEDITIONS.objective(dialogue_site_id, dialogue_resident_index)
	_refresh()


func _hear_resident_witness(site_id: String, index: int) -> void:
	var account: String = str(Game.RESIDENT_SIDE_STORIES.get_story(site_id, index).get("found", ""))
	_status = account + " Find the labelled item near the settlement." if Game.complete_resident_investigation(site_id, index) else "The account is no longer needed."
	_refresh()


func _complete_resident_story(choice: String) -> void:
	_status = "Quest complete. Reward collected." if Game.complete_resident_story(dialogue_site_id, dialogue_resident_index, choice) else "Find the item first."
	_refresh()


func _complete_settlement(kind: String) -> void:
	_status = "Quest complete. Reward collected." if Game.complete_settlement_quest(dialogue_site_id, kind, dialogue_resident_index) else "Find the item first."
	_refresh()


func _accept_guard(quest: String, answer: String) -> void:
	_status = "Quest added to your journal." if Game.guard_accept(quest, answer) else "Quest already accepted."
	_refresh()


func _complete_guard(quest: String) -> void:
	_status = "Quest complete. Assign the new spell in the spellbook." if Game.guard_complete(quest) else "Objective not yet complete."
	_refresh()


func _story() -> void:
	_line("✦  THE WORLD CHRONICLE & LORE  ✦", 22, UI.GOLD)
	_line("The valley's scattered stars have fallen quiet. Sora and her companions travel between the waypoints to bring their light home.")
	_line("✦  Recover twelve sigils and discover the landmarks of the valley.")
	_line("Long ago, the First Silence nearly extinguished Elaris. Seven Seals guard the world, but Hollows have begun to open and memories of the past are scattered.")
	_line("Visit Star Guard Ilyra in Ashvale. A recovered sigil leads to a memory in the Hollow, and a choice about who should hear its story.")
	_line("Seek the memories in Ashvale Hollow, the Memory Vault and Suncrest Roost. Recover all 25 memories and clear the other 75 Hollows to open the Last Seal.")
	if bool(Game.guard_story.get("keeper_defeated", false)):
		_line(Game.story_ending())
		if bool(Game.guard_story.get("homecoming_done", false)): _action("Read the completed epilogue", _select.bind("Epilogue"))

	_line("✦  GEMINI CHRONICLE RECONSTRUCTION  ✦", 18, UI.GOLD)
	_line("Synthesize discovered memory fragments and world milestones into the illuminated Saga of Elaris using Gemini AI.")
	var key_status := NpcAI.key_source_label()
	_line("Chronicler engine: %s" % key_status, 14, UI.CYAN)
	_action("✦  Reconstruct Realm Story with Gemini  ✦", _trigger_story_reconstruction, _npc_ai != null and not _npc_ai.is_busy())
	if _story_reconstruction_status != "":
		_line(_story_reconstruction_status, 14, UI.ACCENT)
	if _reconstructed_story_text != "":
		var s_panel := PanelContainer.new()
		s_panel.add_theme_stylebox_override("panel", UI.panel(14.0, 0.94))
		_body.add_child(s_panel)
		var s_box := VBoxContainer.new()
		s_box.add_theme_constant_override("separation", 8)
		s_panel.add_child(s_box)
		var s_lbl := Label.new()
		s_lbl.text = _reconstructed_story_text
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s_lbl.add_theme_font_size_override("font_size", 14)
		s_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
		s_box.add_child(s_lbl)

	_line("✦  CINEMATIC MEMORIES & CUTSCENES  ✦", 18, UI.GOLD)
	_line("Relive the pivotal narrative milestones across Acts I–V:")
	_build_cutscenes_chronicle()
	if Game.wander != null:
		_line("✦  WANDER RESONANCE RESEARCH  ✦", 18, UI.GOLD)
		if not bool(Game.guard_story.get("seal_done", false)):
			_line("Complete Ilyra's A Light Remembered quest to unlock spell research.")
		else:
			_line("Combine two elements and adjust shape, range and power. Each recipe costs 10 starlight. Water, Ice and Earth unlock through memories near Tidefall, Frostmere and The Deep.")
			_action("First element: %s" % Wander.RESEARCH_ELEMENTS[_research_first], _cycle_research.bind("first"))
			_action("Second element: %s" % Wander.RESEARCH_ELEMENTS[_research_second], _cycle_research.bind("second"))
			_action("Shape: %s" % ("Pulse around you" if _research_shape else "Focused ahead"), _cycle_research.bind("shape"))
			_action("Reach: %s" % ("Long" if _research_reach else "Close"), _cycle_research.bind("reach"))
			_action("Power: %s" % ("Strong" if _research_intensity else "Efficient"), _cycle_research.bind("intensity"))
			var recipe := Wander.research_id(_research_first, _research_second, _research_shape, _research_reach, _research_intensity)
			var preview: Dictionary = Game.wander.spell(recipe)
			_line("%s · %.0f Light · %.0fm range · %.1f power" % [preview["name"], preview["cost"], preview["range"], preview["power"]])
			var elements_ready: bool = Game.research_element_unlocked(_research_first) and Game.research_element_unlocked(_research_second)
			if not elements_ready: _line("Recover the matching memory before researching this element.")
			_action("Discover this spell · 10 starlight", _research_spell, elements_ready and Game.starlight >= 10 and not Game.wander.known(recipe))
		_line("WANDER CODEX & MASTERY (%d / %d authored · Light %.0f max, +%.1f/s)" % [Game.wander.known_count(), Wander.total_catalogue_count(), Game.max_energy(), Game.light_regen_rate()], 18, UI.ACCENT)
		var equipped := Game.wander.equipped_at(_wander_slot)
		var equipped_name: String = Game.wander.display_name(equipped) if equipped != "" else "Empty"
		_action("Slot %d: %s · choose another slot" % [_wander_slot + 1, equipped_name], _cycle_wander_slot)
		_action("Clear this spell slot", _equip_wander.bind(""), equipped != "")
		_action("Category filter: %s · switch category" % _wander_category, _cycle_wander_category)
		for id in Game.wander.known_ids():
			if Game.wander.known(id):
				var sdata: Dictionary = Game.wander.spell(id)
				if _wander_category != "All" and str(sdata.get("category", "")) != _wander_category:
					continue
				_action("%s [%s] · Lv %d / 30 · equip in slot %d" % [Game.wander.display_name(id), str(sdata.get("category", "")), Game.wander.level_of(id), _wander_slot + 1], _equip_wander.bind(id))
				if id == "frost_shard" or id == "gale_palm" or Game.wander.is_evolved(id):
					_line(Game.wander.mastery_hint(id))
		_line("STUDY UNLEARNED TOMES (%s)" % _wander_category, 16, UI.ACCENT)
		for id in Wander.ids_in_category(_wander_category):
			if not Game.wander.known(id):
				var sdata: Dictionary = Game.wander.spell(id)
				var scost := maxi(8, int(sdata.get("study_cost", 12)))
				var cat := str(sdata.get("category", ""))
				var forbidden_locked := cat == "Forbidden" and Game.story_memory_count() < 3 and not bool(Game.guard_story.get("seal_done", false))
				var label := "%s [%s] · %d starlight — %s" % [str(sdata["name"]), cat, scost, str(sdata["desc"])]
				if forbidden_locked:
					label += " (requires 3 story memories)"
				_action(label, _study_wander.bind(id), not forbidden_locked and Game.starlight >= scost)


func _cycle_wander_category() -> void:
	var cats: Array = ["All"] + Wander.categories()
	var idx := (cats.find(_wander_category) + 1) % cats.size()
	_wander_category = str(cats[idx])
	_refresh()


func _study_wander(id: String) -> void:
	if Game.study_wander_spell(id):
		_status = "Learned %s!" % Game.wander.display_name(id)
	else:
		_status = "Unable to learn spell right now."
	_refresh()


func _cycle_research(field: String) -> void:
	match field:
		"first": _research_first = (_research_first + 1) % Wander.RESEARCH_ELEMENTS.size()
		"second": _research_second = (_research_second + 1) % Wander.RESEARCH_ELEMENTS.size()
		"shape": _research_shape = 1 - _research_shape
		"reach": _research_reach = 1 - _research_reach
		"intensity": _research_intensity = 1 - _research_intensity
	_refresh()


func _research_spell() -> void:
	var id: String = Game.research_spell(_research_first, _research_second, _research_shape, _research_reach, _research_intensity)
	_status = "Discovered %s. Assign it below." % Game.wander.spell(id)["name"] if id != "" else "Unable to discover this recipe."
	_refresh()


func _cycle_wander_slot() -> void:
	_wander_slot = (_wander_slot + 1) % 5
	_refresh()


func _equip_wander(id: String) -> void:
	if Game.wander != null and Game.wander.set_slot(_wander_slot, id):
		_status = "Spell slot updated."
	else:
		_status = "Unable to equip spell."
	_refresh()


func _toggle_armor() -> void:
	Game.equip_wayfarer_armor(not Game.equipped_wayfarer_armor)
	_status = "Armor equipment updated."
	_refresh()


func _equip_reward_weapon(id: String) -> void:
	_status = "Weapon equipped for sword users." if Game.equip_reward_weapon(id) else "Weapon unavailable."
	_refresh()


func _equip_reward_cosmetic(id: String) -> void:
	_status = "Hair accessory changed." if Game.equip_reward_cosmetic(id) else "Accessory unavailable."
	_refresh()


func _learn_blueprint() -> void:
	_status = "Spell learned. Assign it in Story or the spell wheel." if Game.learn_reward_blueprint(Game.BLUEPRINT_ID) else "Spell already learned or unavailable."
	_refresh()


func _buy_moon_pin() -> void:
	_status = "Moon hairpin purchased. Equip it in Wardrobe." if Game.buy_reward_cosmetic("moon_pin") else "Unable to purchase."
	_refresh()


func _buy_sunrise_outfit() -> void:
	_status = "Sunrise outfit purchased. Equip it in Wardrobe." if Game.buy_reward_outfit() else "Unable to purchase."
	_refresh()


func _toggle_weapons() -> void:
	_show_weapons = not _show_weapons
	_refresh()


func _finish_homecoming() -> void:
	if Game.finish_homecoming():
		_status = "The promise is carried home. You received 150 starlight."
		_tab = "Epilogue"
	else:
		_status = "Hear the witnesses, resolve the Keeper's memory and return to Ashvale first."
	_refresh()


func _begin_dusk_lantern() -> void:
	_status = "A Light for the Latecomer added to your journal." if Game.begin_dusk_lantern_story() else "Complete Nox's main quest first."
	_refresh()


func _finish_dusk_lantern(choice: String) -> void:
	_status = "The light's future is chosen. Lantern Pulse is learned." if Game.finish_dusk_lantern_story(choice) else "Repair all three lanterns first."
	_refresh()


func _begin_concord() -> void:
	_status = "Three Voices, One Ward added to your journal." if Game.begin_companion_concord() else "Complete all three companions' personal stories first."
	_refresh()


func _hear_concord_ilyra() -> void:
	_status = "Ilyra shares her ward pattern. Speak to Neri." if Game.hear_concord_ilyra() else "Ask Veya about the shared pattern first."
	_refresh()


func _hear_concord_neri() -> void:
	_status = "Neri shares the crew's warning. Return to Veya." if Game.hear_concord_neri() else "Ask Ilyra first."
	_refresh()


func _finish_concord(choice: String) -> void:
	_status = "The companions' Gifts are strengthened and Concord Ward is learned." if Game.finish_companion_concord(choice) else "Hear both companions first."
	_refresh()


func _begin_raven_signal() -> void:
	_status = "The Warning We Share added to your journal." if Game.begin_raven_signal_story() else "Complete Tamsin's main quest first."
	_refresh()


func _finish_raven_signal(choice: String) -> void:
	_status = "The warning plan is recorded; you receive 70 starlight." if Game.finish_raven_signal_story(choice) else "Complete the warning drill first."
	_refresh()


func _begin_orchard_story() -> void:
	_status = "What the Roots Remember added to your journal." if Game.begin_orchard_story() else "Complete Orin's main quest first."
	_refresh()


func _interpret_orchard_story() -> void:
	_status = "Prism's interpretation is ready. Return to Orin." if Game.interpret_orchard_story() else "Hear all three marks and recover both memories first."
	_refresh()


func _finish_orchard_story(choice: String) -> void:
	_status = "The cutting's future is chosen. Rootward is learned." if Game.finish_orchard_story(choice) else "Speak to Prism first."
	_refresh()


func _begin_caravan_story() -> void:
	_status = "The Last Caravan added to your journal." if Game.begin_caravan_story() else "Complete Zara's main quest first."
	_refresh()


func _trace_caravan() -> void:
	_status = "Search east of Frostmere's center." if Game.trace_caravan() else "Complete Bryn's main quest first."
	_refresh()


func _finish_caravan_story(choice: String) -> void:
	_status = "The travellers' plan is recorded. The Caravan hairpin is in Wardrobe." if Game.finish_caravan_story(choice) else "Find the caravan first."
	_refresh()


func _begin_watch_story() -> void:
	_status = "A Watch for Everyone added to your journal." if Game.begin_watch_story() else "Complete Bryn's main quest first."
	_refresh()


func _finish_watch_story(choice: String) -> void:
	_status = "The watch plan is recorded. Watchfire is learned." if Game.finish_watch_story(choice) else "Defend the watch first."
	_refresh()


func _set_veya_following(following: bool) -> void:
	_status = "Veya joins your journey." if following else "Veya returns to Lunareth."
	if not Game.set_companion_following("veya", following): _status = "Complete The Wander That Waited first."
	_refresh()


func _set_neri_following(following: bool) -> void:
	_status = "Neri joins your journey." if following else "Neri returns to Tidefall."
	if not Game.set_companion_following("neri", following): _status = "Complete A Bell Between Shores first."
	_refresh()


func _begin_wander_story() -> void:
	_status = "The Wander That Waited added to your journal." if Game.begin_wander_story() else "Complete Veya's main quest first."
	_refresh()


func _trace_lost_wander() -> void:
	_status = "Rook traced the courier. Search east of Evergloom's center." if Game.trace_lost_wander() else "Recover both memories and complete Rook's main quest first."
	_refresh()


func _finish_wander_story(choice: String) -> void:
	_status = "Message entrusted. Echo Resonance learned; assign it in the spellbook." if Game.finish_wander_story(choice) else "Recover the lost Wander first."
	_refresh()


func _begin_harbor_story() -> void:
	_status = "A Bell Between Shores added to your journal." if Game.begin_harbor_story() else "Complete Neri's main quest first."
	_refresh()


func _choose_harbor_story(choice: String) -> void:
	_status = "Warning plan recorded. Return to Neri." if Game.choose_harbor_story(choice) else "Recover both memories and complete Prism's main quest first."
	_refresh()


func _finish_harbor_story() -> void:
	_status = "Harbor Light learned. Assign it in the spellbook." if Game.finish_harbor_story() else "The warning plan is not ready."
	_refresh()


func _begin_ilyra_arc() -> void:
	_status = "The Names We Carry added to your journal." if Game.begin_ilyra_arc() else "Resolve Ilyra's Hollow memory first."
	_refresh()


func _hear_ilyra_guard_record() -> void:
	_status = "Ren's account recorded. Find the matching record in the Memory Vault." if Game.hear_ilyra_guard_record() else "Complete Ren's main quest first."
	_refresh()


func _finish_ilyra_arc(choice: String) -> void:
	_status = "Choice recorded. Complete the final step in Ashvale." if Game.finish_ilyra_arc(choice) else "Recover the Vault memory first."
	_refresh()


func _deliver_ilyra_letters() -> void:
	_status = "The letters are delivered. Ilyra's Gift is strengthened; you received 60 starlight." if Game.complete_ilyra_arc() else "The letters are not ready."
	_refresh()


func _accept_hollow_memory() -> void:
	_status = "A Memory in the Hollow added to your journal." if Game.accept_hollow_memory() else "Complete Ilyra's first quest first."
	_refresh()


func _resolve_hollow_memory(choice: String) -> void:
	_status = "Memory resolved. Your new spell is available in Story and the spell wheel." if Game.resolve_hollow_memory(choice) else "The memory is not ready to resolve."
	_refresh()


func _set_ilyra_following(following: bool) -> void:
	_status = "Ilyra joins your journey." if following else "Ilyra returns to Ashvale."
	if not Game.set_companion_following("ilyra", following):
		_status = "Complete Ilyra's first quest first."
	_refresh()


func _companions() -> void:
	var active := Game.active_companions()
	_line("✦  RESONANCE COMPANIONS & BONDS  ✦", 22, UI.GOLD)
	if active.is_empty():
		_line("No companions travelling right now. Unlock companions through their quests and bring up to 2 into the field for Gifts and Pair Synergies.", 15)
	else:
		var names: Array[String] = []
		for aid in active:
			names.append(str(Game.COMPANIONS.info(aid).get("name", aid)))
		_line("Active resonance pair: %s" % " + ".join(names), 16, UI.CYAN)
		var syns := Game.active_companion_synergies()
		if not syns.is_empty():
			for syn in syns:
				_line("Pair Synergy · %s: %s" % [str(syn["name"]), str(syn["desc"])], 15, Color(0.65, 0.94, 0.72))
		elif active.size() == 2:
			_line("Pair Bonus: +15% Gift potency from travelling together.", 15, Color(0.75, 0.88, 1.0))

	_line("✦  COMPANION ARCHIVE & RESONANCE ROSTER (9)  ✦", 20, UI.GOLD)
	for cid in Game.COMPANIONS.ORDER:
		var meta: Dictionary = Game.COMPANIONS.info(cid)
		var unlocked := Game.companion_unlocked(cid)
		var bond := Game.companion_bond(cid)
		var stars := ""
		for s in range(5):
			stars += "★" if s < bond else "☆"
		var following := Game.companion_following(cid)
		var status_tag := "ACTIVE" if following else ("Ready" if unlocked else "Locked")
		_line("%s — %s (%s · %s)  %s  [%s]" % [str(meta["name"]), str(meta["title"]), str(meta["element"]), str(meta["home_name"]), stars, status_tag], 18, UI.ACCENT if following else UI.TEXT)
		_line(str(meta["summary"]), 14)
		_line("Gift · %s: %s | %s" % [str(meta["gift_name"]), str(meta["gift_base"]), str(meta["gift_awakened"])], 14, Color(0.78, 0.88, 1.0))
		if bond >= 1 and bond <= 5:
			var blines: Array = meta.get("bond_lines", [])
			if bond - 1 < blines.size():
				_line(str(blines[bond - 1]), 14, Color(0.86, 0.82, 0.96))
		var obj := Game.companion_quest_objective(cid)
		if obj != "":
			_line("Personal Quest · %s: %s" % [str(meta["quest_title"]), obj], 14, UI.ACCENT)
		if unlocked:
			_action("Rest %s at %s" % [str(meta["name"]), str(meta["home_name"])] if following else "Invite %s to travel (%d/%d)" % [str(meta["name"]), active.size(), Game.MAX_ACTIVE_COMPANIONS], _toggle_companion_follow.bind(cid, not following))
			if bond < 5:
				_action("Deepen Bond with %s (%d/5 · 20 starlight)" % [str(meta["name"]), bond], _gift_companion_bond.bind(cid), Game.starlight >= 20)
		elif cid in ["ember", "volt"]:
			var qst := Game.companion_quest_stage(cid)
			if qst == 0 and Game.can_begin_companion_quest(cid):
				_action("Begin %s's Quest · %s" % [str(meta["name"]), str(meta["quest_title"])], _begin_companion_quest.bind(cid))
			elif qst == 1 and Game.companion_quest_ready(cid):
				var chs: Dictionary = meta.get("choices", {})
				for ckey in chs:
					_action("%s · %s" % [str(meta["name"]), str(chs[ckey])], _complete_companion_quest.bind(cid, str(ckey)))
		_action("Talk to %s" % str(meta["name"]), _open_companion_dialogue.bind(cid))

	_line("✦  THE SEVEN SEALS EXPANSION COMPANIONS (6)  ✦", 20, UI.GOLD)
	for comp in Game.SEVEN_SEALS.EXPANSION_COMPANIONS:
		var c_name: String = str(comp["name"])
		var c_title: String = str(comp["title"])
		var c_elem: String = str(comp["element"])
		var c_weapon: String = str(comp["weapon"])
		var c_role: String = str(comp["role"])
		var c_desc: String = str(comp["desc"])
		_line("%s — %s (%s · %s · %s)" % [c_name, c_title, c_elem, c_weapon.capitalize(), c_role], 16, UI.CYAN)
		_line("%s | Skill: %s · Liberation: %s" % [c_desc, str(comp["skill"]), str(comp["burst"])], 13, Color(0.85, 0.9, 0.98))


func _toggle_companion_follow(id: String, following: bool) -> void:
	var cname := str(Game.COMPANIONS.info(id).get("name", id))
	if Game.set_companion_following(id, following):
		_status = "%s now travels with you (max 2 active)." % cname if following else "%s returns to camp." % cname
	else:
		_status = "Complete %s's personal quest first." % cname
	_refresh()


func _gift_companion_bond(id: String) -> void:
	if Game.starlight < 20 or Game.companion_bond(id) >= 5:
		_status = "Need 20 starlight (or Bond already maxed)."
		_refresh()
		return
	Game.starlight -= 20
	var b := Game.add_companion_bond(id, 1)
	_status = "%s reached Bond %d/5!" % [str(Game.COMPANIONS.info(id).get("name", id)), b]
	_refresh()


func _begin_companion_quest(id: String) -> void:
	var title := str(Game.COMPANIONS.info(id).get("quest_title", "Quest"))
	_status = "%s added to your journal." % title if Game.begin_companion_quest(id) else "Not ready to begin %s yet." % title
	_refresh()


func _complete_companion_quest(id: String, choice: String) -> void:
	var meta: Dictionary = Game.COMPANIONS.info(id)
	if Game.complete_companion_quest(id, choice):
		_status = "%s completed! %s unlocked and signature spell learned (+40 starlight)." % [str(meta.get("quest_title", "")), str(meta.get("name", id))]
	else:
		_status = "Finish the objective before resolving this quest."
	_refresh()


func _select_side_quest_site(site_id: String) -> void:
	_side_quest_site = site_id
	_refresh()


func _accept_regional_quest(qid: String) -> void:
	_status = "Side quest accepted." if Game.accept_regional_quest(qid) else "Unlock its prerequisite first."
	_refresh()


func _complete_regional_quest(qid: String) -> void:
	_status = "Side quest completed!" if Game.complete_regional_quest(qid) else "Quest not ready to claim yet."
	_refresh()


func _open_companion_dialogue(cid: String) -> void:
	dialogue_site_id = ""
	dialogue_companion_id = cid
	_select("Dialogue")


func _companion_dialogue() -> void:
	var meta: Dictionary = Game.COMPANIONS.info(dialogue_companion_id)
	if meta.is_empty():
		_line("Companion unavailable.")
		return
	var cname := str(meta.get("name", dialogue_companion_id))
	var bond := Game.companion_bond(dialogue_companion_id)
	_line("%s  ·  %s" % [cname, str(meta.get("title", "Companion"))], 25, UI.ACCENT)
	_line(str(meta.get("summary", "")))
	_line("Element: %s   |   Home: %s   |   Bond: %d / 5" % [str(meta.get("element", "")), str(meta.get("home_name", "")), bond], 15, Color(0.84, 0.88, 1.0))
	if bond >= 1 and bond <= 5:
		var blines: Array = meta.get("bond_lines", [])
		if bond - 1 < blines.size():
			_line(str(blines[bond - 1]), 15, Color(0.86, 0.82, 0.96))
	_action("Open Companions Roster", _select.bind("Companions"))
	_build_npc_chat_panel("companion:%s" % dialogue_companion_id, _companion_chat_context(dialogue_companion_id))


func _ilyra_chat_context() -> Dictionary:
	var state_bits: Array[String] = []
	state_bits.append("Player %s has %d of 12 sigils and defeated %d slimes." % [str(Game.character()["name"]), Game.sigils_collected, Game.slimes_defeated])
	if bool(Game.guard_story.get("keeper_defeated", false)):
		state_bits.append("The Keeper at the Last Seal was defeated.")
	elif bool(Game.guard_story.get("seal_done", false)):
		state_bits.append("The player recovered a star sigil for Ashvale.")
	return {
		"name": "Ilyra",
		"role": "Star Guard watching Ashvale",
		"place": "Ashvale",
		"lore": "Ashvale keeps the first lamps lit for travellers leaving the shore.",
		"world_state": " ".join(state_bits),
		"sigils": Game.sigils_collected,
		"slimes": Game.slimes_defeated,
	}


func _resident_chat_context(site: Dictionary, resident: Dictionary) -> Dictionary:
	var main_st: String = Game.settlement_quest_status(dialogue_site_id, "main", dialogue_resident_index)
	var side_st: String = Game.settlement_quest_status(dialogue_site_id, "side", dialogue_resident_index)
	var state_text := "Player %s has %d sigils and %d slimes defeated. Main task: %s (%s). Side task: %s (%s)." % [
		str(Game.character()["name"]), Game.sigils_collected, Game.slimes_defeated,
		str(resident.get("main", "")), main_st, str(resident.get("side", "")), side_st]
	return {
		"name": str(resident.get("name", "villager")),
		"role": str(resident.get("role", "villager")),
		"place": str(site.get("name", "Elaris")),
		"lore": str(site.get("lore", "")),
		"world_state": state_text,
		"sigils": Game.sigils_collected,
		"slimes": Game.slimes_defeated,
	}


func _companion_chat_context(cid: String) -> Dictionary:
	var meta: Dictionary = Game.COMPANIONS.info(cid)
	var state_text := "Travelling with %s. Bond level %d of 5. Following: %s. Sigils %d of 12, slimes %d." % [
		str(Game.character()["name"]), Game.companion_bond(cid),
		"yes" if Game.companion_following(cid) else "no",
		Game.sigils_collected, Game.slimes_defeated]
	return {
		"name": str(meta.get("name", cid)),
		"role": str(meta.get("title", "travelling companion")),
		"place": str(meta.get("home_name", "the road")),
		"lore": str(meta.get("summary", "")),
		"world_state": state_text,
		"sigils": Game.sigils_collected,
		"slimes": Game.slimes_defeated,
	}


func _build_npc_chat_panel(npc_key: String, ctx: Dictionary) -> void:
	_chat_npc_key = npc_key
	_chat_npc_name = str(ctx.get("name", "npc")).to_lower()
	_active_chat_context = ctx.duplicate(true)
	var box_panel := PanelContainer.new()
	box_panel.name = "NpcChatPanel"
	box_panel.add_theme_stylebox_override("panel", UI.panel(14.0, 0.88))
	_body.add_child(box_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	box_panel.add_child(vbox)

	var heading := Label.new()
	heading.text = "CHAT · %s" % str(ctx.get("name", "NPC")).to_upper()
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", UI.ACCENT)
	vbox.add_child(heading)

	_chat_log_box = VBoxContainer.new()
	_chat_log_box.name = "NpcChatLog"
	_chat_log_box.add_theme_constant_override("separation", 5)
	vbox.add_child(_chat_log_box)

	var hist: Array = _npc_ai.call("history_for", npc_key) if _npc_ai != null else []
	if hist.is_empty():
		var hint := Label.new()
		hint.name = "ChatEmptyHint"
		hint.text = "say anything below to talk"
		hint.add_theme_font_size_override("font_size", 14)
		hint.add_theme_color_override("font_color", Color(0.72, 0.74, 0.86, 0.82))
		_chat_log_box.add_child(hint)
	else:
		for turn in hist:
			if turn is Dictionary:
				_append_chat_line(str(turn.get("speaker", "")), str(turn.get("text", "")))

	_chat_status = Label.new()
	_chat_status.name = "NpcChatStatus"
	_chat_status.visible = false
	_chat_status.add_theme_font_size_override("font_size", 13)
	_chat_status.add_theme_color_override("font_color", Color(0.74, 0.80, 0.96))
	vbox.add_child(_chat_status)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	_chat_input = LineEdit.new()
	_chat_input.name = "NpcChatInput"
	_chat_input.placeholder_text = "say something..."
	_chat_input.max_length = 180
	_chat_input.custom_minimum_size = Vector2(0, 42)
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(_chat_input)
	_chat_input.text_submitted.connect(_submit_npc_chat_line)
	row.add_child(_chat_input)

	var send_btn := Button.new()
	send_btn.name = "NpcChatSend"
	send_btn.text = "Send"
	send_btn.custom_minimum_size = Vector2(92, 42)
	UI.button(send_btn, true)
	send_btn.pressed.connect(_submit_npc_chat)
	row.add_child(send_btn)


func _style_line_edit(edit: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.08, 0.18, 0.94)
	normal.border_color = Color(0.73, 0.74, 0.97, 0.68)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = UI.ACCENT
	edit.add_theme_stylebox_override("normal", normal)
	edit.add_theme_stylebox_override("focus", focus)
	edit.add_theme_color_override("font_color", UI.TEXT)
	edit.add_theme_color_override("font_placeholder_color", Color(0.65, 0.68, 0.82, 0.75))
	edit.add_theme_font_size_override("font_size", 15)


func _append_chat_line(speaker: String, msg: String) -> void:
	if _chat_log_box == null or not is_instance_valid(_chat_log_box):
		return
	var hint := _chat_log_box.get_node_or_null("ChatEmptyHint")
	if hint != null:
		hint.queue_free()
	var line := Label.new()
	line.text = "%s: %s" % [speaker, msg]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 15)
	var is_player := speaker == "you"
	line.add_theme_color_override("font_color", Color(0.76, 0.86, 1.0) if is_player else UI.ACCENT)
	_chat_log_box.add_child(line)
	_scroll_to_bottom.call_deferred()


func _scroll_to_bottom() -> void:
	if _scroll != null and is_instance_valid(_scroll):
		var vbar := _scroll.get_v_scroll_bar()
		if vbar != null:
			_scroll.scroll_vertical = int(vbar.max_value)


func _submit_npc_chat_line(_submitted: String) -> void:
	_submit_npc_chat()


func _submit_npc_chat() -> void:
	if _chat_input == null or not is_instance_valid(_chat_input) or _npc_ai == null:
		return
	var msg := _chat_input.text.strip_edges()
	if msg == "":
		return
	_chat_input.text = ""
	if _chat_input.is_inside_tree():
		_chat_input.grab_focus()
	_append_chat_line("you", msg)
	if _chat_status != null and is_instance_valid(_chat_status):
		_chat_status.text = "..."
		_chat_status.visible = true
	_npc_ai.call("ask_npc", _chat_npc_key, _active_chat_context, msg)


func _on_npc_ai_reply(key: String, reply_text: String, _used_fallback: bool) -> void:
	if not visible or _tab != "Dialogue" or key != _chat_npc_key:
		return
	if _chat_status != null and is_instance_valid(_chat_status):
		_chat_status.visible = false
		_chat_status.text = ""
	_append_chat_line(_chat_npc_name, reply_text)


func _save_local_gemini_key() -> void:
	if _settings_key_input == null or not is_instance_valid(_settings_key_input):
		return
	if NpcAI.save_local_api_key(_settings_key_input.text):
		_status = "Local NPC voice key saved."
	else:
		_status = "Enter a valid key before saving."
	_refresh()


func _clear_local_gemini_key() -> void:
	NpcAI.clear_local_api_key()
	_status = "Local NPC voice key cleared."
	_refresh()


func _trigger_story_reconstruction() -> void:
	if _npc_ai == null:
		return
	_story_reconstruction_status = "✦ Chronicler is synthesizing memory fragments and world chronicles..."
	_refresh()
	var ctx: Dictionary = {
		"memory_count": Game.story_memory_count(),
		"sigils": Game.sigils_collected,
		"total_sigils": Game.TOTAL_SIGILS,
		"slimes": Game.slimes_defeated,
		"waypoints": Game.waypoints_activated,
		"memories_summary": "Accounts of Ashvale patrol, Memory Vault shields, Suncrest dragon, drowned bells of Tidefall, and the Last Seal",
		"recent_events": Game.quest_text
	}
	_npc_ai.call("reconstruct_story", ctx)


func _on_npc_ai_story_reconstructed(story_text: String, used_fallback: bool) -> void:
	_story_reconstruction_status = "✦ Chronicle reconstructed via offline synthesis." if used_fallback else "✦ Chronicle successfully reconstructed with Gemini!"
	_reconstructed_story_text = story_text
	if visible and _tab == "Story":
		_refresh()


