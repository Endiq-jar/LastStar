class_name Wander
extends RefCounted
## The Wander — the spellbook every Gifted character carries.
##
## Owns the 112-spell catalogue across 8 categories (Construct, Decoy, Spatial,
## Defensive, Enhancement, Arcane, Forbidden, Elemental), mastery levels 1..30
## with Lv 30 evolutions, the five equipped spell slots, and independent
## cooldowns.

signal slots_changed()
signal progress_changed()
signal spell_levelled(id: String, level: int)
signal spell_cast(id: String)

const MAX_SLOTS := 5
const MAX_SPELL_LEVEL := 30
const CATALOG_DATA := preload("res://scripts/wander_catalog.gd")

static var CATALOGUE: Dictionary = CATALOG_DATA.build_catalogue()

## Equipped slot ids, length MAX_SLOTS. Empty string means an empty slot.
var slots: Array[String] = ["ember_shot", "gale_palm", "", "", ""]
## id -> mastery level
var levels: Dictionary = {}
# Indices 0–2 are kept stable for existing research recipes and save files.
const RESEARCH_ELEMENTS := ["Wind", "Fire", "Lightning", "Water", "Ice", "Earth"]
const RESEARCH_COLORS := [Color(0.45, 0.95, 0.8), Color(1.0, 0.55, 0.25), Color(0.72, 0.6, 1.0), Color(0.36, 0.75, 0.95), Color(0.63, 0.85, 1.0), Color(0.78, 0.65, 0.42)]
const RESEARCH_ICONS := ["aqua", "ember", "arcane", "aqua", "aqua", "verdant"]
## id -> seconds remaining on cooldown (0 = ready)
var cooldowns: Dictionary = {}


func _init() -> void:
	for id in CATALOGUE:
		if bool(CATALOGUE[id].get("starter", false)):
			levels[id] = 1


func learn(id: String) -> bool:
	if spell(id).is_empty() or known(id):
		return false
	levels[id] = 1
	progress_changed.emit()
	slots_changed.emit()
	return true


func restore(saved_levels: Dictionary, saved_slots: Array) -> void:
	# Ignore unrecognised data; starter spells are always available.
	for id in saved_levels:
		if not spell(str(id)).is_empty():
			levels[id] = clampi(int(saved_levels[id]), 1, MAX_SPELL_LEVEL)
			levels[str(id) + "_xp"] = clampi(int(saved_levels.get(str(id) + "_xp", 0)), 0, 180)
	if saved_slots.size() == MAX_SLOTS:
		var used: Array[String] = []
		for i in range(MAX_SLOTS):
			var id := str(saved_slots[i])
			if id == "" or (known(id) and not used.has(id)):
				slots[i] = id
				if id != "":
					used.append(id)
			else:
				slots[i] = ""


static func categories() -> Array:
	return CATALOG_DATA.CATEGORIES


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for id in CATALOGUE.keys():
		out.append(str(id))
	out.sort()
	return out


static func ids_in_category(category: String) -> Array[String]:
	var out: Array[String] = []
	for id in CATALOGUE.keys():
		if category == "All" or str(CATALOGUE[id].get("category", "")) == category:
			out.append(str(id))
	out.sort()
	return out


static func total_catalogue_count() -> int:
	return CATALOGUE.size()


static func research_id(first: int, second: int, shape: int, reach: int, intensity: int) -> String:
	if first < 0 or first >= RESEARCH_ELEMENTS.size() or second < 0 or second >= RESEARCH_ELEMENTS.size() or shape < 0 or shape > 1 or reach < 0 or reach > 1 or intensity < 0 or intensity > 1:
		return ""
	return "research_%d_%d_%d_%d_%d" % [first, second, shape, reach, intensity]


func spell(id: String) -> Dictionary:
	if CATALOGUE.has(id):
		return CATALOGUE[id]
	var parts := id.split("_")
	if parts.size() != 6 or parts[0] != "research":
		return {}
	for i in range(1, 6):
		if not parts[i].is_valid_int():
			return {}
	var a := int(parts[1])
	var b := int(parts[2])
	var shape := int(parts[3])
	var reach := int(parts[4])
	var intensity := int(parts[5])
	if research_id(a, b, shape, reach, intensity) != id:
		return {}
	var shape_name := "Pulse" if shape == 1 else "Focused"
	return {
		"name": "%s / %s %s %s %s" % [RESEARCH_ELEMENTS[a], RESEARCH_ELEMENTS[b], shape_name, "Long" if reach else "Close", "Strong" if intensity else "Efficient"],
		"category": "Elemental", "element": a, "secondary_element": b,
		"color": RESEARCH_COLORS[a].lerp(RESEARCH_COLORS[b], 0.5),
		"icon": RESEARCH_ICONS[a],
		"cost": 12.0 + shape * 4.0 + reach * 5.0 + intensity * 8.0,
		"cooldown": 2.0 + shape * 1.0 + intensity * 0.8,
		"power": 1.2 + intensity * 1.0,
		"radius": (4.0 + reach * 2.0) if shape == 1 else 0.0,
		"range": (5.0 + reach * 4.0) if shape == 1 else (10.0 + reach * 12.0),
		"desc": "Experimental two-element spell. Both elements affect damage.",
		"evo_name": "Resonant Fusion",
		"evo_desc": "Amplifies combined elemental shock across wider radius.",
	}


func is_evolved(id: String) -> bool:
	return level_of(id) >= MAX_SPELL_LEVEL


func display_name(id: String) -> String:
	var data := spell(id)
	if data.is_empty():
		return ""
	var base := str(data.get("name", id))
	if is_evolved(id):
		var evo := str(data.get("evo_name", ""))
		if evo != "":
			return "%s ✦ %s" % [base, evo]
	return base


func mastery_hint(id: String) -> String:
	var data := spell(id)
	var evo := str(data.get("evo_name", "Mastered Form"))
	var evo_desc := str(data.get("evo_desc", "Maximum potency unlocked."))
	match id:
		"frost_shard": return "Lv.10 slows Hollow scouts and raiders; Lv.20 extends the slow; Lv.30 evolves -> %s (%s). Bosses resist slow." % [evo, evo_desc]
		"gale_palm": return "Lv.15 interrupts Hollow scouts and raiders; Lv.30 evolves -> %s (%s). Bosses resist interrupt." % [evo, evo_desc]
		_:
			if data.is_empty():
				return "Repeated use raises mastery up to level 30."
			return "Lv.10/20 empower scaling; Lv.30 evolves -> %s: %s" % [evo, evo_desc]


func known_ids() -> Array[String]:
	var result: Array[String] = []
	for id in levels:
		if known(str(id)):
			result.append(str(id))
	return result


func known_count() -> int:
	var count := 0
	for id in CATALOGUE.keys():
		if known(str(id)):
			count += 1
	return count


func known(id: String) -> bool:
	return id != "" and levels.has(id) and not spell(id).is_empty()


func level_of(id: String) -> int:
	return int(levels.get(id, 0))


func equipped_at(i: int) -> String:
	if i < 0 or i >= slots.size():
		return ""
	return slots[i]


func set_slot(i: int, id: String) -> bool:
	if i < 0 or i >= MAX_SLOTS:
		return false
	if id != "" and not known(id):
		return false
	# A spell may only occupy one slot at a time.
	for j in range(MAX_SLOTS):
		if j != i and slots[j] == id:
			slots[j] = ""
	slots[i] = id
	slots_changed.emit()
	progress_changed.emit()
	return true


func cooldown_left(id: String) -> float:
	return maxf(0.0, float(cooldowns.get(id, 0.0)))


func cooldown_ratio(id: String) -> float:
	## 0 = just fired, 1 = ready. Drives the sweep on the spell button.
	var data := spell(id)
	if data.is_empty():
		return 1.0
	var total: float = maxf(0.01, float(data["cooldown"]))
	return 1.0 - clampf(cooldown_left(id) / total, 0.0, 1.0)


func can_cast(id: String, light: float) -> bool:
	if not known(id):
		return false
	if cooldown_left(id) > 0.0:
		return false
	return light >= float(spell(id)["cost"])


func is_ready(id: String) -> bool:
	return known(id) and cooldown_left(id) <= 0.0


func begin_cast(id: String) -> Dictionary:
	var data := spell(id)
	if data.is_empty():
		return {}
	cooldowns[id] = float(data["cooldown"])
	spell_cast.emit(id)
	_add_mastery(id)
	progress_changed.emit()
	return data


func _add_mastery(id: String) -> void:
	# Mastery is deliberately slow: casting a spell is practice, not a switch.
	var lvl := level_of(id)
	if lvl >= MAX_SPELL_LEVEL:
		return
	var xp: int = int(levels.get(id + "_xp", 0)) + 1
	levels[id + "_xp"] = xp
	if xp >= lvl * 6:
		levels[id] = lvl + 1
		levels[id + "_xp"] = 0
		spell_levelled.emit(id, lvl + 1)


func grant_mastery_xp(id: String, amount: int) -> bool:
	if not known(id) or amount <= 0:
		return false
	var lvl := level_of(id)
	if lvl >= MAX_SPELL_LEVEL:
		return false
	var xp: int = int(levels.get(id + "_xp", 0)) + amount
	while lvl < MAX_SPELL_LEVEL and xp >= lvl * 6:
		xp -= lvl * 6
		lvl += 1
		spell_levelled.emit(id, lvl)
	levels[id] = lvl
	levels[id + "_xp"] = 0 if lvl >= MAX_SPELL_LEVEL else xp
	progress_changed.emit()
	return true


func reduce_cooldowns(seconds: float, except_id: String = "") -> void:
	var changed := false
	for id in cooldowns.keys():
		if str(id) == except_id:
			continue
		var v := float(cooldowns[id])
		if v > 0.0:
			cooldowns[id] = maxf(0.0, v - seconds)
			changed = true
	if changed:
		slots_changed.emit()


func reset_cooldowns(except_id: String = "") -> void:
	var changed := false
	for id in cooldowns.keys():
		if str(id) == except_id:
			continue
		if float(cooldowns[id]) > 0.0:
			cooldowns[id] = 0.0
			changed = true
	if changed:
		slots_changed.emit()


func tick(delta: float, haste_mult: float = 1.0) -> void:
	var step := delta * maxf(0.25, haste_mult)
	var changed := false
	for id in cooldowns.keys():
		var v := float(cooldowns[id])
		if v > 0.0:
			cooldowns[id] = maxf(0.0, v - step)
			changed = true
	if changed:
		slots_changed.emit()
