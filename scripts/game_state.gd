extends Node
## LastStar — global game state (autoload "Game").
##
## Owns the party, elemental energy, story progress and the signals the HUD
## listens to. Everything else in the game reads/writes through here so the
## UI never has to dig through the scene tree.

signal sigils_changed(collected: int, total: int)
signal character_changed(index: int)
signal quality_changed(tier: int)
signal stats_changed()
signal quest_changed(text: String)
signal toast(text: String)
signal waypoint_changed(name: String)
signal game_won()
signal respawned()
## Emitted when the player casts a Wander spell. player.gd performs the effect.
signal spell_cast(id: String, data: Dictionary)
signal collection_changed()
signal auth_changed()
signal day_night_changed(is_day: bool)
signal cutscene_started(id: String)
signal cutscene_ended(id: String)
signal sensor_vision_toggled(active: bool)
signal echo_acquired(echo_data: Dictionary)
signal echoes_updated()

var sensor_vision_active: bool = false
var sensor_vision_timer: float = 0.0
var _echo_regen_clock: float = 0.0

const SONATA_SETS: Dictionary = {
	"Sierra Gale": {
		"element": "Anemo",
		"color": Color(0.25, 0.95, 0.82),
		"two_piece": "+15% Anemo DMG & +15% Stamina Regen",
		"five_piece": "+35% Heavy & Plunge DMG, Gliding Cost -50%",
	},
	"Molten Rift": {
		"element": "Pyro",
		"color": Color(1.0, 0.42, 0.15),
		"two_piece": "+15% Pyro DMG & +14 Base ATK",
		"five_piece": "+35% Skill & Liberation Burst DMG",
	},
	"Void Thunder": {
		"element": "Electro",
		"color": Color(0.75, 0.45, 1.0),
		"two_piece": "+15% Electro DMG & +8% Crit Rate",
		"five_piece": "+35% Normal Attack DMG & Energy Recharge +30%",
	},
	"Celestial Light": {
		"element": "Universal",
		"color": Color(1.0, 0.84, 0.35),
		"two_piece": "+18% Base ATK & +12% Crit DMG",
		"five_piece": "+25% All Elemental DMG & +15% Crit Rate",
	},
	"Rejuvenating Glow": {
		"element": "Life",
		"color": Color(0.35, 0.92, 0.55),
		"two_piece": "+20% Max HP & Healing Bonus +15%",
		"five_piece": "Passive 2% HP Regeneration & Protective Ward",
	},
}

var echo_inventory: Array = []
var equipped_echoes: Array = [null, null, null, null, null]

var day_time: float = 0.32
var is_day_time: bool = true

func is_day() -> bool:
	return is_day_time

func is_night() -> bool:
	return not is_day_time

func get_day_time() -> float:
	return day_time

func get_time_of_day_string() -> String:
	var total_minutes: int = int(fposmod(day_time, 1.0) * 24.0 * 60.0) % 1440
	var hours: int = total_minutes / 60
	var minutes: int = total_minutes % 60
	var am_pm: String = "AM" if hours < 12 else "PM"
	var display_hour: int = hours % 12
	if display_hour == 0:
		display_hour = 12
	return "%02d:%02d %s" % [display_hour, minutes, am_pm]

const TOTAL_SIGILS := 12
const MAX_STAMINA := 100.0
const MAX_ENERGY := 100.0
const WORLD_PATH := "res://scenes/world.tscn"
const MENU_PATH := "res://scenes/main_menu.tscn"

## The travelling party. Original characters — no Genshin assets are used.
const PARTY := [
	{
		"name": "Sora",
		"title": "Wandering Gale",
		"element": "Anemo",
		"element_id": 0,
		"color": Color(0.92, 0.26, 0.24),
		# Black and red, per the brief. The previous values (0.62-0.87 near-white
		# blues) were an over-correction for clipping: I had chased the white-blob
		# artefact by lifting every albedo toward 1.0, which is exactly backwards.
		# A character reads as black-and-red because its albedos ARE dark, and the
		# toon ramp supplies the separation between the lit and shadowed halves.
		"hair": Color(0.13, 0.12, 0.16),
		"hair_tip": Color(0.72, 0.15, 0.18),
		"outfit": Color(0.14, 0.13, 0.17),
		"outfit_accent": Color(0.66, 0.13, 0.16),
		"skin": Color(0.88, 0.74, 0.66),
		"eye": Color(0.95, 0.28, 0.24),
		"cape": Color(0.52, 0.08, 0.12),
		"weapon": "sword",
		"max_hp": 1100.0,
		"attack": 42.0,
		"skill_name": "Gale Palm",
		"burst_name": "Tempest Bloom",
		"skill_cd": 4.5,
		"burst_cost": 55.0,
	},
	{
		"name": "Ember",
		"title": "Cinder of Dawn",
		"element": "Pyro",
		"element_id": 1,
		"color": Color(1.0, 0.55, 0.32),
		"hair": Color(0.55, 0.16, 0.12),
		"hair_tip": Color(1.0, 0.62, 0.24),
		"outfit": Color(0.30, 0.20, 0.18),
		"outfit_accent": Color(0.86, 0.30, 0.16),
		"skin": Color(0.88, 0.71, 0.62),
		"eye": Color(1.0, 0.62, 0.22),
		"cape": Color(1.0, 0.46, 0.26),
		"weapon": "catalyst",
		"max_hp": 940.0,
		"attack": 48.0,
		"skill_name": "Ember Ring",
		"burst_name": "Solar Flare",
		"skill_cd": 5.5,
		"burst_cost": 60.0,
	},
	{
		"name": "Volt",
		"title": "Storm Arrow",
		"element": "Electro",
		"element_id": 2,
		"color": Color(0.75, 0.56, 1.0),
		"hair": Color(0.29, 0.22, 0.42),
		"hair_tip": Color(0.78, 0.56, 1.0),
		"outfit": Color(0.20, 0.18, 0.28),
		"outfit_accent": Color(0.44, 0.28, 0.72),
		"skin": Color(0.84, 0.70, 0.63),
		"eye": Color(0.66, 0.44, 1.0),
		"cape": Color(0.66, 0.48, 1.0),
		"weapon": "bow",
		"max_hp": 1000.0,
		"attack": 45.0,
		"skill_name": "Static Snare",
		"burst_name": "Thunderfall",
		"skill_cd": 5.0,
		"burst_cost": 58.0,
	},
]

var party_index: int = 0
var health: Array[float] = []
var energy: float = 0.0
var stamina: float = MAX_STAMINA
var shield_points: float = 0.0

var atk_buff_mult := 1.0
var defense_buff_mult := 1.0
var haste_buff_mult := 1.0
var spell_power_buff_mult := 1.0
var light_regen_mult := 1.0
var stamina_cost_mult := 1.0
var speed_buff_mult := 1.0
var stagger_buff_mult := 1.0
var reflect_ratio := 0.0
var regen_buff_rate := 0.0
var resonance_bonus_mult := 1.0
var _combat_buff_timers: Dictionary = {}
var light_regen_hold := 0.0

var sigils_collected: int = 0
var slimes_defeated: int = 0
var waypoints_activated: int = 0
## Names of every waypoint already lit, so re-touching one doesn't inflate the count.
var waypoints_seen: Dictionary = {}
var last_waypoint_name: String = "Ashvale"
var checkpoint: Vector3 = Vector3.ZERO
var has_checkpoint: bool = false

var is_paused: bool = false
var has_won: bool = false
var quest_text: String = ""

## 0 = Balanced, 1 = Performance, 2 = High. Applied by the world when it loads.
var quality_tier: int = 2
## Set by Game.start_game(); the world consumes it and unpauses the tree on
## its first frame (queued scene changes can otherwise keep the menu pause).
var pending_unpause: bool = false
## False until the world has booted at least once this session.
var booted: bool = false
const QUALITY_NAMES := ["Ultra Low", "Low", "Medium", "High", "Ultra"]

## Shared world facts used by water, enemies and weather systems.
var water_level: float = 1.2
## Metres across the whole world. The terrain publishes this at startup so the
## map, the water surface and the compass agree on where the edge is.
var world_size: float = 10000.0
var lake_center: Vector2 = Vector2(48.0, 52.0)
var lake_radius: float = 92.0

## The player's spellbook (scripts/wander.gd), set once the player spawns so the
## HUD can read slots and cooldowns without reaching into the scene tree.
var wander: Wander

## Touch joystick vector, written by the mobile HUD each frame.
var touch_move: Vector2 = Vector2.ZERO
var touch_active: bool = false

## Offline collection persists independently of a single expedition.
const COLLECTION_FILE := "user://collection.cfg"
const WISH_ITEMS := ["Moonstone", "Starflower", "Sunshard", "Stormglass"]
const SETTLEMENT_SHOPS := preload("res://scripts/settlement_shops.gd")
var coins := 150
var starlight := 30
var potions := 2
var character_levels: Array[int] = [1, 1, 1]
var collectibles: Dictionary = {}
var wish_count := 0
var sigils_seen: Dictionary = {}
var story_complete := false
# First playable story slice, independent from the older sigil victory.
var guard_story: Dictionary = {"seal_accepted": true, "hollow_accepted": true, "memory_accepted": true}
var settlement_quests: Dictionary = {}
var ashvale_hollow_cleared := false
var dungeon_clears: Dictionary = {}
# Runtime-only flag: the underground finale uses its own floors and cleanup.
var in_final_dungeon := false
# Runtime only: the reward for clearing each fixed tier applies exclusively
# within an appropriate Hollow, never in the open world or ordinary encounters.
var hollow_resonance := 1.0
var resonance_source := ""
# Story memories are derived from unique dungeon clears, so old saves receive
# them automatically and repeat victories can never duplicate an item.
const STORY_DUNGEONS := preload("res://scripts/story_dungeons.gd")
const STORY_CHRONICLE := preload("res://scripts/story_chronicle.gd")
const STORY_JOURNEY := preload("res://scripts/story_journey.gd")
const REGIONAL_SIDE_STORIES := preload("res://scripts/regional_side_stories.gd")
const RESIDENT_SIDE_STORIES := preload("res://scripts/resident_side_stories.gd")
const RESIDENT_EXPEDITIONS := preload("res://scripts/resident_expeditions.gd")
const OPTIONAL_DUNGEONS := preload("res://scripts/optional_dungeons.gd")
const COMPANIONS := preload("res://scripts/companion_catalog.gd")
const SIDE_QUESTS := preload("res://scripts/side_quest_catalog.gd")
const NetworkGateScript := preload("res://scripts/network_gate.gd")
const ImmediateBatcherScript := preload("res://scripts/performance/immediate_batcher.gd")
const AuthManagerScript := preload("res://scripts/auth_manager.gd")
const AuthGateScript := preload("res://scripts/auth_gate.gd")
const DiscordRpcScript := preload("res://scripts/discord_rpc.gd")
const CutsceneDirectorScript := preload("res://scripts/cutscene_director.gd")
const SEVEN_SEALS := preload("res://scripts/seven_seals_catalog.gd")
var cutscene_director: Node
var is_cutscene_playing := false
var seven_seals_active: bool = false
var seven_seals_arc: int = 1
var seven_seals_main_quest: String = "main_01"
var seven_seals_quest_stage: int = 0
var seven_seals_completed_main: Array = []
var seven_seals_completed_side: Array = []
const MAX_ACTIVE_COMPANIONS := 2
const STORY_MEMORY_GOAL := 25
const MEMORY_SPELLS := {"memory_10": "tide_remedy", "memory_15": "winter_resolve", "memory_22": "dusk_seal"}
const STORY_MEMORIES := [
	{"id": "ashvale", "name": "The First Lamp", "lore": "When the Silence fell, Ashvale sheltered its neighbours beneath a shared light."},
	{"id": "memory_vault", "name": "The Sealed Record", "lore": "The Vault remembers seven seals, raised not to imprison the world but to protect its people."},
	{"id": "suncrest_roost", "name": "The Scorched Promise", "lore": "A dragon guarded the last caravan carrying a fragment of the old world's knowledge."},
]


func story_memory_owned(id: String) -> bool:
	return ashvale_hollow_cleared if id == "ashvale" else bool(dungeon_clears.get(id, false))


func is_seven_seals_active() -> bool:
	return seven_seals_active or bool(guard_story.get("seven_seals_active", false))


func complete_seven_seals_main(quest_id: String) -> void:
	if not seven_seals_completed_main.has(quest_id):
		seven_seals_completed_main.append(quest_id)
		guard_story["seven_seals_completed_main"] = seven_seals_completed_main
		coins += 500
		starlight += 100
		for i in range(SEVEN_SEALS.MAIN_QUESTS.size()):
			var q: Dictionary = SEVEN_SEALS.MAIN_QUESTS[i]
			if str(q["id"]) == quest_id:
				if i + 1 < SEVEN_SEALS.MAIN_QUESTS.size():
					var nxt: Dictionary = SEVEN_SEALS.MAIN_QUESTS[i + 1]
					seven_seals_main_quest = str(nxt["id"])
					seven_seals_arc = int(nxt.get("arc_index", 1))
					guard_story["seven_seals_quest"] = seven_seals_main_quest
					guard_story["seven_seals_arc"] = seven_seals_arc
					toast.emit("✦ NEW MAIN QUEST: %s ✦" % str(nxt["title"]))
				else:
					toast.emit("✦ THE LAST STAR HAS BEEN FULFILLED! ✦")
				break
		save_collection()
		collection_changed.emit()
		stats_changed.emit()


func complete_seven_seals_side(quest_id: String) -> void:
	if not seven_seals_completed_side.has(quest_id):
		seven_seals_completed_side.append(quest_id)
		guard_story["seven_seals_completed_side"] = seven_seals_completed_side
		coins += 150
		starlight += 40
		save_collection()
		collection_changed.emit()
		toast.emit("✦ Side Quest Completed! +150 Coins, +40 Starlight ✦")


# Stories are derived from clear flags, including saves made before the
# chronicle was added. Unrecovered memories never leak their revelations.
func story_account(id: String) -> String:
	if not story_memory_owned(id): return ""
	return STORY_CHRONICLE.account(id)


func story_connections() -> Array:
	var found: Array = []
	for connection in STORY_CHRONICLE.CONNECTIONS:
		var ids: Array = connection["ids"]
		if story_memory_owned(str(ids[0])) and story_memory_owned(str(ids[1])):
			found.append(connection)
	return found


# Act order is journal guidance only. Existing clear flags are authoritative,
# so old saves and memories recovered out of order are credited automatically.
func journey_acts() -> Array:
	var result: Array = []
	var unlocked := true
	for definition in STORY_JOURNEY.ACTS:
		var total := 0
		for quest in definition["quests"]:
			if story_memory_owned(str(quest["id"])): total += 1
		result.append({"definition": definition, "unlocked": unlocked, "done": total, "total": definition["quests"].size()})
		unlocked = unlocked and total == definition["quests"].size()
	return result


func journey_next_quest() -> Dictionary:
	for act in journey_acts():
		if not bool(act["unlocked"]): break
		for quest in act["definition"]["quests"]:
			if not story_memory_owned(str(quest["id"])): return quest
	return {}


func story_ending() -> String:
	if not bool(guard_story.get("keeper_defeated", false)): return ""
	var conclusion: String = STORY_CHRONICLE.ending(str(guard_story.get("memory_choice", "")), str(guard_story.get("keeper_resolution", "")))
	if int(guard_story.get("ilyra_arc_stage", 0)) == 4:
		if str(guard_story.get("ilyra_arc_choice", "")) == "names":
			conclusion += " Ilyra keeps the patrol's names at the memorial, with room for their families to correct the record."
		else:
			conclusion += " Ilyra delivers the patrol's letters to their families, who decide what to share."
	if int(guard_story.get("harbor_stage", 0)) == 3:
		match str(guard_story.get("harbor_choice", "")):
			"shared": conclusion += " Neri's crews pass warnings from boat to boat, giving every vessel a voice in the alarm."
			"station": conclusion += " Neri's harbour station keeps an open warning log, checked by two watches and accountable to the crews."
	if int(guard_story.get("wander_story_stage", 0)) == 4:
		if str(guard_story.get("wander_story_choice", "")) == "public":
			conclusion += " Veya preserves the Wander's message in a public archive, with the families' names withheld until they consent."
		else:
			conclusion += " Veya brings the Wander's message to the families first, leaving publication to them."
	if int(guard_story.get("concord_stage", 0)) == 4:
		if str(guard_story.get("concord_choice", "")) == "teach":
			conclusion += " Ilyra, Neri and Veya teach their shared ward openly, with every learner free to adapt it."
		else:
			conclusion += " Ilyra, Neri and Veya practise their shared ward with the people who first asked for it, before carrying it further."
	if bool(guard_story.get("bellwarden_done", false)):
		conclusion += " Ravenhold remembers the defender who waited at the gate, and Tamsin promises that no rear guard will be left uncounted."
	if int(guard_story.get("dusk_lantern_stage", 0)) == 3:
		match str(guard_story.get("dusk_lantern_choice", "")):
			"road": conclusion += " Duskhaven keeps a light on the road for travellers, with a keeper and supplies at the village."
			"door": conclusion += " Duskhaven keeps a light at the open door, with guides to meet travellers from the dark road."
	if int(guard_story.get("raven_signal_stage", 0)) == 3:
		match str(guard_story.get("raven_signal_choice", "")):
			"rotating": conclusion += " Ravenhold rotates its warning watch so every sentry learns to lead and to listen."
			"open": conclusion += " Ravenhold holds open warning drills with travellers and families as well as sentries."
	if int(guard_story.get("caravan_stage", 0)) == 4:
		match str(guard_story.get("caravan_choice", "")):
			"shelters": conclusion += " Zara's caravan network keeps shared shelters stocked along the pass, open to travellers whether or not they can pay."
			"guides": conclusion += " Zara and Bryn arrange paired guides between settlements, with a place in each caravan for travellers who cannot pay."
	if int(guard_story.get("orchard_story_stage", 0)) == 4:
		match str(guard_story.get("orchard_story_choice", "")):
			"share": conclusion += " Orin shares Orchard cuttings with Glassheaven, along with the knowledge to tend them without damaging the old roots."
			"shelter": conclusion += " Orin shelters a young cutting in the Orchard, where visitors help care for it and learn its history."
	if int(guard_story.get("watch_stage", 0)) == 3:
		if str(guard_story.get("watch_choice", "")) == "patrol":
			conclusion += " Frostmere's watch shares patrols across the pass, so no guide is left alone."
		else:
			conclusion += " Frostmere's families practise evacuation together, with a guide assigned to every group."
	if renewal_count() == STORY_CHRONICLE.RENEWAL_VOICES.size():
		conclusion += " At the heart of the Seal, seven witnesses offer their light freely; the promise is renewed together."
	if bool(guard_story.get("homecoming_done", false)):
		if str(guard_story.get("answer", "")) == "duty":
			conclusion += " Back in Ashvale, Ilyra remembers your promise to protect the valley. The people now share that watch with you."
		else:
			conclusion += " Back in Ashvale, Ilyra remembers your search for answers. The people now keep the questions open together."
	var quests: Dictionary = guard_story.get("companion_quests", {})
	var choices: Dictionary = guard_story.get("companion_choices", {})
	if int(quests.get("ember", 0)) == 2:
		conclusion += " Ember keeps Suncrest's caravan beacon blazing openly along every pass." if str(choices.get("ember", "")) == "kindle" else " Ember passes private flint-torches to wanderers crossing Suncrest at dusk."
	if int(quests.get("volt", 0)) == 2:
		conclusion += " Volt keeps watchtower storm-lines humming across Capital routes." if str(choices.get("volt", "")) == "strike" else " Volt anchors lightning wards over every farmhouse roof from Capital to Ashvale."
	if int(quests.get("prism", 0)) == 2:
		conclusion += " Prism beams clear warnings across Glassheaven's refracted horizon." if str(choices.get("prism", "")) == "focus" else " Prism scatters listening quartz shards so every town hears every voice."
	if int(quests.get("nox", 0)) == 2:
		conclusion += " Nox displays Duskhaven's altered and authentic ledgers side by side." if str(choices.get("nox", "")) == "expose" else " Nox protects witness keys across Duskhaven's surviving archive."
	if int(quests.get("delve", 0)) == 2:
		conclusion += " Delve reinforces the Deep's maintenance road for surface and quarry crews alike." if str(choices.get("delve", "")) == "mend" else " Delve outfits waystations along the Deep's stairs for anyone caught below."
	if int(quests.get("aster", 0)) == 2:
		conclusion += " Aster opens Starfall's sky register for every witness to sign." if str(choices.get("aster", "")) == "chart" else " Aster shares brass astrolabes across caravan roads so no guide navigates blind."
	return conclusion


# Optional, replay-safe epilogue interaction. Existing Keeper victories can
# return to the arena; it neither gates the ending nor changes prior rewards.
func renewal_mask() -> int:
	return int(guard_story.get("renewal_mask", 0)) & 127


func offer_renewal_light(index: int) -> bool:
	if not bool(guard_story.get("keeper_defeated", false)) or index < 0 or index >= STORY_CHRONICLE.RENEWAL_VOICES.size(): return false
	var bit := 1 << index
	var mask := renewal_mask()
	if (mask & bit) != 0: return false
	guard_story["renewal_mask"] = mask | bit
	save_collection()
	collection_changed.emit()
	return true


func renewal_count() -> int:
	var total := 0
	for index in range(STORY_CHRONICLE.RENEWAL_VOICES.size()):
		if (renewal_mask() & (1 << index)) != 0: total += 1
	return total


func homecoming_objective() -> String:
	if not bool(guard_story.get("keeper_defeated", false)): return ""
	if bool(guard_story.get("homecoming_done", false)): return "Completed · the promise carried home."
	if str(guard_story.get("keeper_resolution", "")).is_empty(): return "Return to the Last Seal and decide what to do with the Keeper's memory."
	if renewal_count() < STORY_CHRONICLE.RENEWAL_VOICES.size(): return "Hear the seven witnesses at the Last Seal (%d / 7)." % renewal_count()
	return "Return to Ashvale and speak to Ilyra to carry the promise home."


func homecoming_in_ashvale() -> bool:
	var actor := get_tree().get_first_node_in_group("player") as Node3D
	if actor == null or in_final_dungeon: return false
	var world := actor.get_parent()
	var manager: Node = world.get_node_or_null("Settlements") if world != null else null
	if manager == null: return false
	var sites: Array = manager.get("_sites")
	if sites.is_empty(): return false
	var center: Vector2 = sites[0]["resolved"]
	var point := Vector2(actor.global_position.x, actor.global_position.z)
	var ground := float(world.call("_height", point.x, point.y))
	return point.distance_to(center) <= SETTLEMENT_DATA.PAVING_HALF_SIZE and absf(actor.global_position.y - ground) < 8.0


func finish_homecoming() -> bool:
	if not bool(guard_story.get("keeper_defeated", false)) or str(guard_story.get("keeper_resolution", "")).is_empty() or renewal_count() != STORY_CHRONICLE.RENEWAL_VOICES.size() or bool(guard_story.get("homecoming_done", false)) or not homecoming_in_ashvale(): return false
	guard_story["homecoming_done"] = true
	starlight += 150
	save_collection()
	collection_changed.emit()
	return true


func resolve_keeper_memory(choice: String) -> bool:
	if not bool(guard_story.get("keeper_defeated", false)) or not ["witness", "private"].has(choice) or not str(guard_story.get("keeper_resolution", "")).is_empty():
		return false
	guard_story["keeper_resolution"] = choice
	save_collection()
	collection_changed.emit()
	return true


func all_story_memories() -> Array:
	return STORY_MEMORIES + STORY_DUNGEONS.ENTRIES


func story_memory_count() -> int:
	var count := 0
	for memory in all_story_memories():
		if story_memory_owned(str(memory["id"])): count += 1
	return count


func optional_dungeon_count() -> int:
	return OPTIONAL_DUNGEONS.count_cleared(dungeon_clears)


func dungeon_count() -> int:
	return story_memory_count() + optional_dungeon_count()


func region_chart_unlocked(site_id: String) -> bool:
	# A written guide rather than a graphical map. Existing completed quests
	# automatically unlock their chart without altering the save format.
	return settlement_quest_status(site_id, "main", 0) == "done"


func first_tier_clear_count() -> int:
	var count := 0
	for number in range(4, 24):
		if bool(dungeon_clears.get("memory_%02d" % number, false)): count += 1
	return count


func second_tier_clear_count() -> int:
	var count := 0
	for number in range(20):
		if bool(dungeon_clears.get("optional_%03d" % number, false)): count += 1
	return count


func third_tier_clear_count() -> int:
	var count := 0
	for number in range(20, 40):
		if bool(dungeon_clears.get("optional_%03d" % number, false)): count += 1
	return count


func fourth_tier_clear_count() -> int:
	var count := 0
	for number in range(40, 60):
		if bool(dungeon_clears.get("optional_%03d" % number, false)): count += 1
	return count


func original_hollow_clear_count() -> int:
	var count := story_memory_count()
	for number in range(OPTIONAL_DUNGEONS.ORIGINAL_COUNT):
		if bool(dungeon_clears.get("optional_%03d" % number, false)): count += 1
	return count


func hollow_tier(id: String) -> int:
	if OPTIONAL_DUNGEONS.DESIGNS.get_design(id).is_empty(): return 1
	var number := int(id.substr(9))
	if number < 20: return 2
	if number < 40: return 3
	return 4 if number < 60 else 5


func hollow_power_multiplier(id: String) -> float:
	match hollow_tier(id):
		2: return 20.0
		3: return 500.0
		4: return 7500.0
		5: return 15000.0
	return 1.0


# Earned offensive attunement addresses the extreme HP of the fixed tiers.
# Enemy health/damage and the required clear counts remain unchanged. Cache it
# on entry, not on every hit, and do not persist this transient combat context.
func earned_hollow_resonance(id: String) -> float:
	var tier := 5 if id == "last_seal" else hollow_tier(id)
	if tier >= 5 and fourth_tier_clear_count() >= 20: return 3000.0
	if tier >= 4 and third_tier_clear_count() >= 20: return 2000.0
	if tier >= 3 and second_tier_clear_count() >= 20: return 200.0
	if tier >= 2 and first_tier_clear_count() >= 20: return 10.0
	return 1.0


func enter_hollow_resonance(id: String) -> void:
	resonance_source = id
	hollow_resonance = earned_hollow_resonance(id)


func leave_hollow_resonance(id: String) -> void:
	if resonance_source != id: return
	resonance_source = ""
	hollow_resonance = 1.0


func can_enter_hollow(id: String, site_id: String, cleared: bool) -> bool:
	# Previously cleared dungeons remain revisit-able on older saves.
	if cleared: return true
	if id == "ashvale": return bool(guard_story.get("memory_accepted", false))
	var tier := hollow_tier(id)
	if tier >= 2 and first_tier_clear_count() < 20: return false
	if tier >= 3 and second_tier_clear_count() < 20: return false
	if tier >= 4 and third_tier_clear_count() < 20: return false
	if tier >= 5 and fourth_tier_clear_count() < 20: return false
	return bool(guard_story.get("memory_done", false)) and region_chart_unlocked(site_id)


func can_enter_finale() -> bool:
	# A completed ending remains revisit-able after updating an old save.
	return bool(guard_story.get("keeper_defeated", false)) or (bool(guard_story.get("memory_done", false)) and original_hollow_clear_count() == STORY_MEMORY_GOAL + OPTIONAL_DUNGEONS.ORIGINAL_COUNT)

const SETTLEMENT_DATA := preload("res://scripts/settlement_data.gd")
var wander_levels: Dictionary = {}
var wander_slots: Array = []
# Coins in older saves are displayed as Ane; retain the save key for migration.
var outfit_style := 0
var owned_outfits: Array = [0, 1, 2]
var owned_weapons: Array = []
var equipped_weapon := ""
var owned_wayfarer_armor := false
var equipped_wayfarer_armor := false
var owned_cosmetics: Array = []
var equipped_cosmetic := ""
var owned_blueprints: Array = []
const WEAPONS := preload("res://scripts/weapon_catalog.gd")
const COSMETIC_NAMES := {"star_pin": "Star hairpin", "moon_pin": "Moon hairpin", "caravan_pin": "Caravan hairpin", "bellwarden_pin": "Bellwarden hairpin"}
const BLUEPRINT_ID := "research_0_1_0_0_0"
const OUTFIT_NAMES := ["Original", "Moonlit blue", "Rose dusk", "Forest traveller", "Sunrise traveller"]
var camera_sensitivity := 1.0
const REBIND_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "skill", "burst", "party_next", "dodge", "heavy_attack", "parry"]
var _default_keys: Dictionary = {}
var dropped_items: Dictionary = {}
var next_drop_id := 1
const BACKPACK_NAMES := ["No backpack", "Trail backpack", "Explorer backpack"]
const BACKPACK_BONUS := [0, 5, 10]
const BACKPACK_PRICES := [0, 100, 250]
var owned_backpacks: Array[int] = [0]
var equipped_backpack := 0
const BetterGiSystemScript := preload("res://scripts/better_gi_system.gd")
const OptimizationSuiteScript := preload("res://scripts/performance/optimization_suite.gd")
var opt_suite: Node
var current_gi_mode: int = 0
var current_aa_mode: int = 1
var bettergi_system: CanvasLayer
var bettergi_auto_pick: bool = false
var bettergi_auto_dialogue: bool = false
var bettergi_streamer_uid_cover: bool = false
var bettergi_spin_assist: bool = false
var bettergi_fsr_scale: float = 1.0
var bettergi_fps_cap: int = 60
var bettergi_hdr_sdr_tonemap: bool = true
var bettergi_metric_overlay: bool = false
var _batcher: Node
var _auth_manager: Node
var _auth_gate: CanvasLayer
var _discord_rpc: Node
var _network_gate: CanvasLayer
var _net_prev_paused := false
var _net_prev_tree_paused := false
var _net_prev_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_quality()
	_setup_game_controls()
	_setup_settings()
	_setup_batcher()
	_setup_auth()
	_setup_discord_rpc()
	_setup_network_gate()
	_setup_cutscene_director()
	_setup_bettergi_system()
	_setup_optimization_suite()
	reset_account_state()
	load_collection()
	_sync_discord_rpc()


func _process(delta: float) -> void:
	if sensor_vision_active:
		sensor_vision_timer -= delta
		if sensor_vision_timer <= 0.0:
			sensor_vision_active = false
			sensor_vision_timer = 0.0
			sensor_vision_toggled.emit(false)

	# Sonata: Rejuvenating Glow 5-Piece passive HP regen
	_echo_regen_clock += delta
	if _echo_regen_clock >= 3.0:
		_echo_regen_clock = 0.0
		var sonatas := get_active_sonatas()
		if int(sonatas.get("Rejuvenating Glow", 0)) >= 5:
			heal(max_hp() * 0.02)


func play_audio(method_name: String) -> void:
	var amb := get_tree().get_first_node_in_group("ambience")
	if amb and amb.has_method(method_name):
		amb.call(method_name)


func activate_sensor_vision() -> void:
	sensor_vision_active = true
	sensor_vision_timer = 7.0
	play_audio("play_sensor_ping")
	sensor_vision_toggled.emit(true)
	toast.emit("✦ SENSOR VISION ACTIVE · 7s ✦")


func _setup_starter_echoes() -> void:
	if not echo_inventory.is_empty():
		return
	echo_inventory = [
		{
			"id": "echo_starter_gale",
			"name": "Gale Sovereign",
			"sonata": "Sierra Gale",
			"cost": 3,
			"rarity": 4,
			"level": 1,
			"main_stat": {"stat": "Anemo DMG%", "value": 14.0},
			"sub_stats": [{"stat": "ATK", "value": 12.0}, {"stat": "Energy Recharge%", "value": 10.0}],
			"description": "A resonant Anemo crest swirling with the winds of the frontier."
		},
		{
			"id": "echo_starter_blaze",
			"name": "Inferno Sentinel",
			"sonata": "Molten Rift",
			"cost": 3,
			"rarity": 4,
			"level": 1,
			"main_stat": {"stat": "Pyro DMG%", "value": 14.0},
			"sub_stats": [{"stat": "ATK", "value": 14.0}, {"stat": "Crit Rate%", "value": 5.0}],
			"description": "An ignited core pulsating with molten embers."
		},
		{
			"id": "echo_starter_thunder",
			"name": "Volt Specter",
			"sonata": "Void Thunder",
			"cost": 3,
			"rarity": 4,
			"level": 1,
			"main_stat": {"stat": "Electro DMG%", "value": 14.0},
			"sub_stats": [{"stat": "Crit DMG%", "value": 12.0}, {"stat": "ATK", "value": 10.0}],
			"description": "An electric phantom residue charged with relentless thunder."
		},
		{
			"id": "echo_starter_celestial",
			"name": "Celestial Plume",
			"sonata": "Celestial Light",
			"cost": 1,
			"rarity": 3,
			"level": 1,
			"main_stat": {"stat": "ATK", "value": 20.0},
			"sub_stats": [{"stat": "Crit Rate%", "value": 4.5}, {"stat": "Max HP", "value": 90.0}],
			"description": "A radiant starlight feather offering pure offensive vigor."
		},
		{
			"id": "echo_starter_glow",
			"name": "Bloom Aegis",
			"sonata": "Rejuvenating Glow",
			"cost": 1,
			"rarity": 3,
			"level": 1,
			"main_stat": {"stat": "Max HP", "value": 150.0},
			"sub_stats": [{"stat": "DEF", "value": 15.0}, {"stat": "Stamina Regen%", "value": 12.0}],
			"description": "A living crystal that restores vitality under pressure."
		}
	]
	equipped_echoes = ["echo_starter_gale", "echo_starter_blaze", "echo_starter_thunder", "echo_starter_celestial", "echo_starter_glow"]


func get_echo_by_id(id: String) -> Dictionary:
	for e in echo_inventory:
		if e is Dictionary and str(e.get("id", "")) == id:
			return e
	return {}


func equip_echo(slot: int, echo_id: String) -> bool:
	if slot < 0 or slot >= 5:
		return false
	var target := get_echo_by_id(echo_id)
	if target.is_empty():
		return false
	for i in range(equipped_echoes.size()):
		if str(equipped_echoes[i]) == echo_id:
			equipped_echoes[i] = null
	equipped_echoes[slot] = echo_id
	save_collection()
	echoes_updated.emit()
	stats_changed.emit()
	var echo_name: String = str(target.get("name", "Echo"))
	toast.emit("✦ Equipped %s (Slot %d) ✦" % [echo_name, slot + 1])
	return true


func unequip_echo(slot: int) -> bool:
	if slot < 0 or slot >= 5 or equipped_echoes[slot] == null:
		return false
	equipped_echoes[slot] = null
	save_collection()
	echoes_updated.emit()
	stats_changed.emit()
	toast.emit("✦ Unequipped Slot %d ✦" % (slot + 1))
	return true


func tune_echo(echo_id: String) -> bool:
	for i in range(echo_inventory.size()):
		var e: Dictionary = echo_inventory[i]
		if str(e.get("id", "")) == echo_id:
			var lvl: int = int(e.get("level", 1))
			if lvl >= 20:
				toast.emit("Echo is already at Maximum Level (Lv. 20)!")
				return false
			var starlight_cost := 4 + lvl
			var coin_cost := 20 + lvl * 5
			if starlight < starlight_cost or coins < coin_cost:
				toast.emit("Need %d Starlight and %d Coins to tune!" % [starlight_cost, coin_cost])
				return false
			starlight -= starlight_cost
			coins -= coin_cost
			e["level"] = lvl + 1
			if e.has("main_stat") and e["main_stat"] is Dictionary:
				var ms: Dictionary = e["main_stat"]
				ms["value"] = float(ms.get("value", 10.0)) * 1.15
			echo_inventory[i] = e
			save_collection()
			echoes_updated.emit()
			stats_changed.emit()
			play_audio("play_ui_chime")
			toast.emit("✦ Tuned %s to Lv. %d! ✦" % [str(e.get("name", "Echo")), lvl + 1])
			return true
	return false


func get_active_sonatas() -> Dictionary:
	var counts: Dictionary = {}
	for slot_id in equipped_echoes:
		if slot_id == null or str(slot_id).is_empty():
			continue
		var echo := get_echo_by_id(str(slot_id))
		if not echo.is_empty():
			var s: String = str(echo.get("sonata", ""))
			counts[s] = int(counts.get(s, 0)) + 1
	return counts


func get_echo_atk_bonus() -> float:
	var total := 0.0
	for slot_id in equipped_echoes:
		if slot_id == null or str(slot_id).is_empty():
			continue
		var echo := get_echo_by_id(str(slot_id))
		if not echo.is_empty():
			var ms: Dictionary = echo.get("main_stat", {})
			if str(ms.get("stat", "")) == "ATK":
				total += float(ms.get("value", 0.0))
			var subs: Array = echo.get("sub_stats", [])
			for sub in subs:
				if sub is Dictionary and str(sub.get("stat", "")) == "ATK":
					total += float(sub.get("value", 0.0))
	var sonatas := get_active_sonatas()
	if int(sonatas.get("Molten Rift", 0)) >= 2:
		total += 14.0
	if int(sonatas.get("Celestial Light", 0)) >= 2:
		total += float(character().get("attack", 40.0)) * 0.18
	return total


func get_echo_hp_bonus() -> float:
	var total := 0.0
	for slot_id in equipped_echoes:
		if slot_id == null or str(slot_id).is_empty():
			continue
		var echo := get_echo_by_id(str(slot_id))
		if not echo.is_empty():
			var ms: Dictionary = echo.get("main_stat", {})
			if str(ms.get("stat", "")) == "Max HP":
				total += float(ms.get("value", 0.0))
			var subs: Array = echo.get("sub_stats", [])
			for sub in subs:
				if sub is Dictionary and str(sub.get("stat", "")) == "Max HP":
					total += float(sub.get("value", 0.0))
	var sonatas := get_active_sonatas()
	if int(sonatas.get("Rejuvenating Glow", 0)) >= 2:
		total += float(character().get("max_hp", 1000.0)) * 0.20
	return total


func get_echo_crit_rate() -> float:
	var total := 0.05
	for slot_id in equipped_echoes:
		if slot_id == null or str(slot_id).is_empty():
			continue
		var echo := get_echo_by_id(str(slot_id))
		if not echo.is_empty():
			var ms: Dictionary = echo.get("main_stat", {})
			if str(ms.get("stat", "")) == "Crit Rate%":
				total += float(ms.get("value", 0.0)) * 0.01
			var subs: Array = echo.get("sub_stats", [])
			for sub in subs:
				if sub is Dictionary and str(sub.get("stat", "")) == "Crit Rate%":
					total += float(sub.get("value", 0.0)) * 0.01
	var sonatas := get_active_sonatas()
	if int(sonatas.get("Void Thunder", 0)) >= 2:
		total += 0.08
	if int(sonatas.get("Celestial Light", 0)) >= 5:
		total += 0.15
	return total


func get_echo_damage_mult(elem_id: int) -> float:
	var mult := 0.0
	var sonatas := get_active_sonatas()
	if elem_id == 0 and int(sonatas.get("Sierra Gale", 0)) >= 2:
		mult += 0.15
	elif elem_id == 1 and int(sonatas.get("Molten Rift", 0)) >= 2:
		mult += 0.15
	elif elem_id == 2 and int(sonatas.get("Void Thunder", 0)) >= 2:
		mult += 0.15
	if int(sonatas.get("Celestial Light", 0)) >= 5:
		mult += 0.25
	return mult


func roll_echo_drop(source_name: String, elem_id: int, rarity: int = 1) -> Dictionary:
	var roll := randf()
	var threshold := 1.0 if rarity >= 4 else (0.65 if rarity >= 2 else 0.45)
	if roll > threshold and not echo_inventory.is_empty():
		return {}

	var sonata_keys := ["Sierra Gale", "Molten Rift", "Void Thunder", "Celestial Light", "Rejuvenating Glow"]
	var sonata: String = sonata_keys[clampi(elem_id, 0, 2)]
	if randf() > 0.65:
		sonata = sonata_keys[randi() % sonata_keys.size()]

	var names_by_sonata := {
		"Sierra Gale": ["Zephyr Sovereign", "Tempest Wisp", "Aero Predator", "Gale Howler"],
		"Molten Rift": ["Inferno Core", "Blaze Golem", "Pyro Sprite", "Cinder Drake"],
		"Void Thunder": ["Volt Phantom", "Electro Sentry", "Storm Dynamo", "Surge Claw"],
		"Celestial Light": ["Starlight Herald", "Prism Warden", "Aegis Sentinel", "Radiant Archon"],
		"Rejuvenating Glow": ["Life Bloom", "Verdant Core", "Rooted Guardian", "Mend Sprite"]
	}
	var name_list: Array = names_by_sonata.get(sonata, ["Resonant Core"])
	var echo_name: String = str(name_list[randi() % name_list.size()])
	var echo_id := "echo_%d_%d" % [Time.get_ticks_msec(), randi() % 10000]

	var main_stat := {}
	var roll_stat := randi() % 3
	if roll_stat == 0:
		main_stat = {"stat": "ATK", "value": 15.0 + float(rarity) * 6.0}
	elif roll_stat == 1:
		main_stat = {"stat": "Max HP", "value": 100.0 + float(rarity) * 45.0}
	else:
		var elem_tag := "Anemo" if sonata == "Sierra Gale" else ("Pyro" if sonata == "Molten Rift" else ("Electro" if sonata == "Void Thunder" else "All"))
		main_stat = {"stat": "%s DMG%%" % elem_tag, "value": 10.0 + float(rarity) * 3.5}

	var sub_stats: Array[Dictionary] = [
		{"stat": "Crit Rate%", "value": 3.0 + float(rarity) * 1.2},
		{"stat": "ATK", "value": 6.0 + float(rarity) * 3.0}
	]

	var new_echo := {
		"id": echo_id,
		"name": echo_name,
		"sonata": sonata,
		"cost": 1 if rarity <= 2 else (3 if rarity <= 4 else 4),
		"rarity": clampi(rarity, 1, 5),
		"level": 1,
		"main_stat": main_stat,
		"sub_stats": sub_stats,
		"description": "Resonant entity absorbed from defeated %s." % source_name
	}

	echo_inventory.append(new_echo)
	save_collection()
	echo_acquired.emit(new_echo)
	echoes_updated.emit()
	play_audio("play_ui_chime")
	toast.emit("✦ ECHO ABSORBED: %s (%s) ✦" % [echo_name, sonata])
	return new_echo


func _setup_batcher() -> void:
	_batcher = ImmediateBatcherScript.new()
	add_child(_batcher)


func batcher() -> Node:
	return _batcher


func _setup_discord_rpc() -> void:
	_discord_rpc = DiscordRpcScript.new()
	add_child(_discord_rpc)
	auth_changed.connect(_sync_discord_rpc)
	sigils_changed.connect(_on_sigils_changed_rpc)
	character_changed.connect(_on_character_changed_rpc)
	waypoint_changed.connect(_on_waypoint_changed_rpc)


func _on_sigils_changed_rpc(_collected: int, _total: int) -> void:
	_sync_discord_rpc()


func _on_character_changed_rpc(_index: int) -> void:
	_sync_discord_rpc()


func _on_waypoint_changed_rpc(_wp_name: String) -> void:
	_sync_discord_rpc()


func _sync_discord_rpc() -> void:
	if _discord_rpc != null and is_instance_valid(_discord_rpc):
		_discord_rpc.call("sync_presence")


func discord_rpc() -> Node:
	return _discord_rpc


func _setup_auth() -> void:
	_auth_manager = AuthManagerScript.new()
	_auth_manager.connect("auth_succeeded", _on_auth_succeeded)
	_auth_manager.connect("signed_out", _on_auth_signed_out)
	add_child(_auth_manager)
	_auth_gate = AuthGateScript.new()
	add_child(_auth_gate)
	_auth_gate.call("setup", _auth_manager)


func auth_manager() -> Node:
	return _auth_manager


func auth_gate() -> CanvasLayer:
	return _auth_gate


func is_automated_env() -> bool:
	return _auth_gate != null and bool(_auth_gate.call("_is_automated_env"))


func is_authenticated() -> bool:
	return _auth_manager != null and bool(_auth_manager.call("is_signed_in"))


func ensure_authenticated() -> void:
	if not is_authenticated() and _auth_gate != null:
		_auth_gate.call("open_gate", false)


func show_auth_gate(allow_cancel: bool = true) -> void:
	if is_authenticated():
		save_collection()
	if _auth_gate != null:
		_auth_gate.call("open_gate", allow_cancel)


func sign_out_account() -> void:
	if is_authenticated():
		save_collection()
	if _auth_manager != null:
		_auth_manager.call("sign_out")


func _on_auth_succeeded(_session: Dictionary) -> void:
	reset_account_state()
	load_collection()
	auth_changed.emit()


func _on_auth_signed_out() -> void:
	reset_account_state()
	auth_changed.emit()
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path != MENU_PATH:
		quit_to_menu()
	if _auth_gate != null:
		_auth_gate.call("open_gate", false)


func reset_account_state() -> void:
	coins = 150
	starlight = 30
	potions = 2
	character_levels = [1, 1, 1]
	collectibles.clear()
	wish_count = 0
	guard_story.clear()
	settlement_quests.clear()
	ashvale_hollow_cleared = false
	dungeon_clears.clear()
	wander_levels.clear()
	wander_slots.clear()
	outfit_style = 0
	owned_outfits = [0, 1, 2]
	owned_weapons.clear()
	equipped_weapon = ""
	owned_wayfarer_armor = false
	equipped_wayfarer_armor = false
	owned_cosmetics.clear()
	equipped_cosmetic = ""
	owned_blueprints.clear()
	dropped_items.clear()
	next_drop_id = 1
	owned_backpacks = [0]
	equipped_backpack = 0
	echo_inventory.clear()
	equipped_echoes = [null, null, null, null, null]
	_setup_starter_echoes()
	seven_seals_active = false
	seven_seals_arc = 1
	seven_seals_main_quest = "main_01"
	seven_seals_quest_stage = 0
	seven_seals_completed_main.clear()
	seven_seals_completed_side.clear()
	wander = null
	is_cutscene_playing = false
	reset_run()
	collection_changed.emit()


func _collection_save_path() -> String:
	if _auth_manager != null and bool(_auth_manager.call("is_signed_in")):
		return str(_auth_manager.call("collection_file_path"))
	return COLLECTION_FILE


func _setup_network_gate() -> void:
	_network_gate = NetworkGateScript.new()
	_network_gate.connect("network_blocked", _on_network_blocked)
	_network_gate.connect("network_resumed", _on_network_resumed)
	add_child(_network_gate)


func network_gate() -> CanvasLayer:
	return _network_gate


func _setup_cutscene_director() -> void:
	cutscene_director = CutsceneDirectorScript.new()
	add_child(cutscene_director)


func play_cutscene(id: String, on_complete: Callable = Callable()) -> bool:
	if cutscene_director != null and cutscene_director.has_method("play_cutscene"):
		return bool(cutscene_director.call("play_cutscene", id, on_complete))
	return false


func is_cutscene_unlocked(id: String) -> bool:
	if cutscene_director != null and cutscene_director.has_method("is_cutscene_unlocked"):
		return bool(cutscene_director.call("is_cutscene_unlocked", id))
	return false


func should_play_cutscene_automatically() -> bool:
	return not is_automated_env() and DisplayServer.get_name() != "headless"


func check_network_now() -> void:
	if _network_gate != null:
		_network_gate.call("check_network_now", false)


func _on_network_blocked() -> void:
	_net_prev_paused = is_paused
	_net_prev_tree_paused = get_tree().paused
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == MENU_PATH:
		_net_prev_mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_net_prev_mouse_mode = Input.mouse_mode
	is_paused = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_network_resumed() -> void:
	is_paused = _net_prev_paused
	get_tree().paused = _net_prev_tree_paused
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == MENU_PATH:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = _net_prev_mouse_mode
	touch_move = Vector2.ZERO
	touch_active = false


func reset_run() -> void:
	resonance_source = ""
	hollow_resonance = 1.0
	in_final_dungeon = false
	party_index = 0
	health.clear()
	for c in PARTY:
		health.append(float(c["max_hp"]))
	energy = 25.0
	stamina = MAX_STAMINA
	shield_points = 0.0
	atk_buff_mult = 1.0
	defense_buff_mult = 1.0
	haste_buff_mult = 1.0
	spell_power_buff_mult = 1.0
	light_regen_mult = 1.0
	stamina_cost_mult = 1.0
	speed_buff_mult = 1.0
	stagger_buff_mult = 1.0
	reflect_ratio = 0.0
	regen_buff_rate = 0.0
	resonance_bonus_mult = 1.0
	_combat_buff_timers.clear()
	light_regen_hold = 0.0
	sigils_collected = 0
	slimes_defeated = 0
	waypoints_activated = 0
	waypoints_seen.clear()
	sigils_seen.clear()
	story_complete = false
	last_waypoint_name = "Ashvale"
	has_checkpoint = false
	checkpoint = Vector3.ZERO
	has_won = false
	is_paused = false
	get_tree().paused = false
	quest_text = ""
	_refresh_quest()
	emit_signal("stats_changed")
	emit_signal("sigils_changed", sigils_collected, TOTAL_SIGILS)
	emit_signal("character_changed", party_index)


func character() -> Dictionary:
	return PARTY[party_index]



func max_hp() -> float:
	return float(character()["max_hp"]) + regional_quest_hp_bonus() + get_echo_hp_bonus()


func _ensure_health() -> void:
	if health.size() != PARTY.size():
		health.clear()
		for c in PARTY:
			health.append(float(c["max_hp"]))


func current_hp() -> float:
	_ensure_health()
	return health[party_index]


func set_hp(value: float) -> void:
	_ensure_health()
	var m := max_hp()
	health[party_index] = clampf(value, 0.0, m)
	emit_signal("stats_changed")
	if health[party_index] <= 0.0:
		_on_party_down()


func heal(amount: float) -> void:
	set_hp(current_hp() + amount)


func max_energy() -> float:
	return MAX_ENERGY + float(maxi(0, character_levels[party_index] - 1)) * 18.0 + float(story_memory_count()) * 6.0


func light_regen_rate() -> float:
	return (2.6 + 0.35 * float(maxi(0, character_levels[party_index] - 1)) + companion_light_regen_bonus() + regional_quest_light_bonus()) * light_regen_mult


func grant_shield(amount: float, _duration: float = 8.0) -> void:
	shield_points = maxf(shield_points, maxf(0.0, amount))
	stats_changed.emit()


func set_combat_buff(kind: String, value: float, duration: float) -> void:
	_combat_buff_timers[kind] = maxf(float(_combat_buff_timers.get(kind, 0.0)), duration)
	match kind:
		"atk": atk_buff_mult = maxf(atk_buff_mult, value)
		"defense": defense_buff_mult = minf(defense_buff_mult, value) if value < 1.0 else maxf(defense_buff_mult, value)
		"haste": haste_buff_mult = maxf(haste_buff_mult, value)
		"spell_power": spell_power_buff_mult = maxf(spell_power_buff_mult, value)
		"light_regen": light_regen_mult = maxf(light_regen_mult, value)
		"stamina_cost": stamina_cost_mult = minf(stamina_cost_mult, value)
		"speed": speed_buff_mult = maxf(speed_buff_mult, value)
		"stagger": stagger_buff_mult = maxf(stagger_buff_mult, value)
		"reflect": reflect_ratio = maxf(reflect_ratio, value)
		"regen": regen_buff_rate = maxf(regen_buff_rate, value)
		"resonance": resonance_bonus_mult = maxf(resonance_bonus_mult, value)


func tick_combat_buffs(delta: float) -> void:
	if is_paused:
		return
	light_regen_hold = maxf(0.0, light_regen_hold - delta)
	if light_regen_hold <= 0.0 and energy < max_energy():
		add_energy(light_regen_rate() * delta)
	for kind in _combat_buff_timers.keys():
		var left := float(_combat_buff_timers[kind]) - delta
		if left <= 0.0:
			_combat_buff_timers.erase(kind)
			match str(kind):
				"atk": atk_buff_mult = 1.0
				"defense": defense_buff_mult = 1.0
				"haste": haste_buff_mult = 1.0
				"spell_power": spell_power_buff_mult = 1.0
				"light_regen": light_regen_mult = 1.0
				"stamina_cost": stamina_cost_mult = 1.0
				"speed": speed_buff_mult = 1.0
				"stagger": stagger_buff_mult = 1.0
				"reflect": reflect_ratio = 0.0
				"regen": regen_buff_rate = 0.0
				"resonance": resonance_bonus_mult = 1.0
		else:
			_combat_buff_timers[kind] = left
	if regen_buff_rate > 0.0 and current_hp() < max_hp():
		heal(regen_buff_rate * delta)


func damage(amount: float) -> void:
	var aegis := 1.0
	if hollow_resonance > 1.0:
		aegis = maxf(1.0, hollow_resonance * 0.85)
	var remaining := (maxf(0.0, amount) / aegis) * (0.9 if equipped_wayfarer_armor else 1.0) * defense_buff_mult * companion_defense_mult()
	if shield_points > 0.0:
		var absorbed := minf(shield_points, remaining)
		shield_points -= absorbed
		remaining -= absorbed
		if absorbed > 0.0:
			toast.emit("Bulwark absorbed %.0f damage" % absorbed)
	set_hp(current_hp() - remaining)


func add_stamina(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, MAX_STAMINA)
	emit_signal("stats_changed")


func drain_stamina(amount: float) -> void:
	stamina = clampf(stamina - amount * stamina_cost_mult, 0.0, MAX_STAMINA)
	emit_signal("stats_changed")


func add_energy(amount: float) -> void:
	energy = clampf(energy + amount, 0.0, max_energy())
	emit_signal("stats_changed")


func spend_energy(amount: float) -> bool:
	if energy + 0.001 < amount:
		return false
	energy = clampf(energy - amount, 0.0, max_energy())
	light_regen_hold = 1.0
	emit_signal("stats_changed")
	return true


func study_wander_spell(id: String) -> bool:
	if wander == null or wander.known(id):
		return false
	var data := wander.spell(id)
	if data.is_empty():
		return false
	var cost := maxi(8, int(data.get("study_cost", 12)))
	if str(data.get("category", "")) == "Forbidden" and story_memory_count() < 3 and not bool(guard_story.get("seal_done", false)):
		return false
	if starlight < cost:
		return false
	starlight -= cost
	wander.learn(id)
	save_wander()
	collection_changed.emit()
	return true


func attack_power() -> float:
	var base := (float(character()["attack"]) + regional_quest_atk_bonus() + get_echo_atk_bonus()) * (1.0 + 0.12 * float(character_levels[party_index] - 1)) * (1.0 + WEAPONS.bonus(equipped_weapon) if character()["weapon"] == "sword" else 1.0) * atk_buff_mult * companion_attack_bonus()
	return base * (1.0 + get_echo_damage_mult(int(character().get("element_id", 0))))


func switch_character(index: int) -> void:
	if index == party_index or index < 0 or index >= PARTY.size():
		return
	party_index = index
	var amb := get_tree().get_first_node_in_group("ambience")
	if amb and amb.has_method("play_switch"):
		amb.play_switch()
	emit_signal("character_changed", party_index)
	emit_signal("stats_changed")
	emit_signal("toast", "%s — %s" % [character()["name"], character()["element"]])


func next_character() -> void:
	switch_character((party_index + 1) % PARTY.size())


func _on_party_down() -> void:
	toast.emit("%s is down — waking at %s." % [character()["name"], last_waypoint_name])
	# Revive the whole party at half health, like a Genshin statue heal.
	for i in range(health.size()):
		health[i] = float(PARTY[i]["max_hp"]) * 0.5
	stamina = MAX_STAMINA
	energy = maxf(energy, 20.0)
	respawned.emit()
	emit_signal("stats_changed")


func collect_sigil(sigil_id: String = "") -> void:
	if has_won or (sigil_id != "" and sigils_seen.has(sigil_id)):
		return
	if sigil_id != "":
		sigils_seen[sigil_id] = true
	sigils_collected = mini(TOTAL_SIGILS, sigils_collected + 1)
	coins += 20
	starlight += 5
	if sigils_collected >= TOTAL_SIGILS:
		story_complete = true
	save_collection()
	collection_changed.emit()
	add_energy(14.0)
	sigils_changed.emit(sigils_collected, TOTAL_SIGILS)
	_refresh_quest()
	if sigils_collected >= TOTAL_SIGILS:
		toast.emit("All star sigils recovered. The journey continues.")


func register_slime() -> void:
	slimes_defeated += 1
	coins += 5
	save_collection()
	collection_changed.emit()
	add_energy(6.0)
	_refresh_quest()


func activate_waypoint(statue_name: String, pos: Vector3) -> void:
	if not waypoints_seen.has(statue_name):
		waypoints_seen[statue_name] = true
		waypoints_activated += 1
		coins += 15
		collection_changed.emit()
	last_waypoint_name = statue_name
	checkpoint = pos
	has_checkpoint = true
	save_collection()
	for i in range(health.size()):
		health[i] = float(PARTY[i]["max_hp"])
	stamina = MAX_STAMINA
	waypoint_changed.emit(statue_name)
	toast.emit("Waypoint: %s — party healed" % statue_name)
	emit_signal("stats_changed")
	_refresh_quest()


func _refresh_quest() -> void:
	if story_complete:
		quest_text = "Every star sigil is home. The valley remembers your name."
		quest_changed.emit(quest_text)
		return
	var parts: PackedStringArray = PackedStringArray()
	var left := TOTAL_SIGILS - sigils_collected
	if left > 0:
		parts.append("Recover %d more star sigils" % left)
	else:
		parts.append("All sigils recovered")
	if waypoints_activated <= 0:
		parts.append("Touch a waypoint statue to rest")
	if slimes_defeated < 6:
		parts.append("Clear the wandering slimes (%d/6)" % slimes_defeated)
	quest_text = " · ".join(parts)
	quest_changed.emit(quest_text)


func set_paused(paused: bool) -> void:
	if _network_gate != null and bool(_network_gate.call("is_blocking")):
		_net_prev_paused = paused
		_net_prev_tree_paused = paused
		_net_prev_mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
		is_paused = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	is_paused = paused
	get_tree().paused = paused
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_discord_rpc()


func start_game() -> void:
	if not is_authenticated() and _auth_gate != null and not bool(_auth_gate.call("_is_automated_env")):
		ensure_authenticated()
		return
	reset_run()
	load_collection()
	pending_unpause = true
	check_network_now()
	_sync_discord_rpc()
	get_tree().change_scene_to_file(WORLD_PATH)


func quit_to_menu() -> void:
	if _network_gate != null and bool(_network_gate.call("is_blocking")):
		_net_prev_paused = false
		_net_prev_tree_paused = false
		_net_prev_mouse_mode = Input.MOUSE_MODE_VISIBLE
		_sync_discord_rpc()
		get_tree().change_scene_to_file(MENU_PATH)
		return
	get_tree().paused = false
	is_paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync_discord_rpc()
	get_tree().change_scene_to_file(MENU_PATH)


func save_collection() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("collection", "coins", coins)
	cfg.set_value("collection", "starlight", starlight)
	cfg.set_value("collection", "potions", potions)
	cfg.set_value("collection", "levels", character_levels)
	cfg.set_value("collection", "items", collectibles)
	cfg.set_value("collection", "wishes", wish_count)
	cfg.set_value("collection", "owned_backpacks", owned_backpacks)
	cfg.set_value("collection", "equipped_backpack", equipped_backpack)
	cfg.set_value("collection", "outfit_style", outfit_style)
	cfg.set_value("collection", "owned_outfits", owned_outfits)
	cfg.set_value("collection", "owned_weapons", owned_weapons)
	cfg.set_value("collection", "equipped_weapon", equipped_weapon)
	cfg.set_value("collection", "owned_wayfarer_armor", owned_wayfarer_armor)
	cfg.set_value("collection", "equipped_wayfarer_armor", equipped_wayfarer_armor)
	cfg.set_value("collection", "owned_cosmetics", owned_cosmetics)
	cfg.set_value("collection", "equipped_cosmetic", equipped_cosmetic)
	cfg.set_value("collection", "owned_blueprints", owned_blueprints)
	cfg.set_value("story", "sigils_seen", sigils_seen)
	cfg.set_value("story", "sigils_collected", sigils_collected)
	cfg.set_value("story", "slimes_defeated", slimes_defeated)
	cfg.set_value("story", "waypoints_seen", waypoints_seen)
	cfg.set_value("story", "last_waypoint", last_waypoint_name)
	cfg.set_value("story", "has_checkpoint", has_checkpoint)
	cfg.set_value("story", "checkpoint", checkpoint)
	cfg.set_value("story", "complete", story_complete)
	cfg.set_value("story", "guard_story", guard_story)
	cfg.set_value("story", "settlement_quests", settlement_quests)
	cfg.set_value("story", "ashvale_hollow_cleared", ashvale_hollow_cleared)
	cfg.set_value("story", "dungeon_clears", dungeon_clears)
	cfg.set_value("wander", "levels", wander_levels)
	cfg.set_value("wander", "slots", wander_slots)
	cfg.set_value("story", "dropped_items", dropped_items)
	cfg.set_value("story", "next_drop_id", next_drop_id)
	cfg.set_value("echoes", "inventory", echo_inventory)
	cfg.set_value("echoes", "equipped", equipped_echoes)
	cfg.set_value("seven_seals", "active", seven_seals_active)
	cfg.set_value("seven_seals", "arc", seven_seals_arc)
	cfg.set_value("seven_seals", "main_quest", seven_seals_main_quest)
	cfg.set_value("seven_seals", "stage", seven_seals_quest_stage)
	cfg.set_value("seven_seals", "completed_main", seven_seals_completed_main)
	cfg.set_value("seven_seals", "completed_side", seven_seals_completed_side)
	var err := cfg.save(_collection_save_path())
	if err != OK:
		push_warning("LastStar: could not save the offline collection (%d)" % err)
	return err == OK


func load_collection() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_collection_save_path()) != OK:
		return
	var saved_sigils = cfg.get_value("story", "sigils_seen", {})
	sigils_seen = saved_sigils if saved_sigils is Dictionary else {}
	sigils_collected = clampi(int(cfg.get_value("story", "sigils_collected", 0)), 0, TOTAL_SIGILS)
	slimes_defeated = maxi(0, int(cfg.get_value("story", "slimes_defeated", 0)))
	var saved_waypoints = cfg.get_value("story", "waypoints_seen", {})
	waypoints_seen = saved_waypoints if saved_waypoints is Dictionary else {}
	waypoints_activated = waypoints_seen.size()
	last_waypoint_name = str(cfg.get_value("story", "last_waypoint", "Ashvale"))
	var saved_checkpoint = cfg.get_value("story", "checkpoint", Vector3.ZERO)
	checkpoint = saved_checkpoint if saved_checkpoint is Vector3 else Vector3.ZERO
	has_checkpoint = bool(cfg.get_value("story", "has_checkpoint", false)) and saved_checkpoint is Vector3
	story_complete = bool(cfg.get_value("story", "complete", false))
	var story_data = cfg.get_value("story", "guard_story", {})
	guard_story = story_data if story_data is Dictionary else {}
	if not guard_story.has("seal_accepted"):
		guard_story["seal_accepted"] = true
	if not guard_story.has("hollow_accepted"):
		guard_story["hollow_accepted"] = true
	if not guard_story.has("memory_accepted"):
		guard_story["memory_accepted"] = true
	var settlement_data = cfg.get_value("story", "settlement_quests", {})
	settlement_quests = settlement_data if settlement_data is Dictionary else {}
	ashvale_hollow_cleared = bool(cfg.get_value("story", "ashvale_hollow_cleared", false))
	var saved_dungeon_clears = cfg.get_value("story", "dungeon_clears", {})
	dungeon_clears = saved_dungeon_clears if saved_dungeon_clears is Dictionary else {}
	var levels_data = cfg.get_value("wander", "levels", {})
	wander_levels = levels_data if levels_data is Dictionary else {}
	# Existing clears earn these discoveries too, without resetting mastery.
	for memory_id in MEMORY_SPELLS:
		if bool(dungeon_clears.get(memory_id, false)):
			var spell_id: String = MEMORY_SPELLS[memory_id]
			if not wander_levels.has(spell_id): wander_levels[spell_id] = 1
			if wander != null and not wander.known(spell_id): wander.levels[spell_id] = 1
	var slots_data = cfg.get_value("wander", "slots", [])
	wander_slots = slots_data if slots_data is Array else []
	var saved_drops = cfg.get_value("story", "dropped_items", {})
	dropped_items = saved_drops if saved_drops is Dictionary else {}
	next_drop_id = maxi(1, int(cfg.get_value("story", "next_drop_id", 1)))
	_refresh_quest()
	sigils_changed.emit(sigils_collected, TOTAL_SIGILS)
	coins = maxi(0, int(cfg.get_value("collection", "coins", 150)))
	starlight = maxi(0, int(cfg.get_value("collection", "starlight", 30)))
	potions = maxi(0, int(cfg.get_value("collection", "potions", 2)))
	wish_count = maxi(0, int(cfg.get_value("collection", "wishes", 0)))
	owned_outfits = [0, 1, 2]
	var outfits = cfg.get_value("collection", "owned_outfits", [])
	if outfits is Array:
		for i in outfits:
			if int(i) >= 0 and int(i) < OUTFIT_NAMES.size() and not owned_outfits.has(int(i)):
				owned_outfits.append(int(i))
	outfit_style = int(cfg.get_value("collection", "outfit_style", 0))
	if not owned_outfits.has(outfit_style):
		outfit_style = 0
	var weapons = cfg.get_value("collection", "owned_weapons", [])
	owned_weapons = weapons if weapons is Array else []
	equipped_weapon = str(cfg.get_value("collection", "equipped_weapon", ""))
	if not owned_weapons.has(equipped_weapon) or WEAPONS.index_for_id(equipped_weapon) < 0:
		equipped_weapon = ""
	owned_wayfarer_armor = bool(cfg.get_value("collection", "owned_wayfarer_armor", false))
	equipped_wayfarer_armor = owned_wayfarer_armor and bool(cfg.get_value("collection", "equipped_wayfarer_armor", false))
	var cosmetics = cfg.get_value("collection", "owned_cosmetics", [])
	owned_cosmetics = cosmetics if cosmetics is Array else []
	equipped_cosmetic = str(cfg.get_value("collection", "equipped_cosmetic", ""))
	if not owned_cosmetics.has(equipped_cosmetic) or not COSMETIC_NAMES.has(equipped_cosmetic):
		equipped_cosmetic = ""
	var blueprints = cfg.get_value("collection", "owned_blueprints", [])
	owned_blueprints = blueprints if blueprints is Array else []
	# Grant unique rewards for quests completed before the rewards update.
	for site in SETTLEMENT_DATA.SITES:
		for index in range(SETTLEMENT_DATA.RESIDENT_COUNT):
			if settlement_quest_status(site["id"], "main", index) == "done":
				_grant_quest_weapon(site["id"], index)
			if settlement_quest_status(site["id"], "side", index) == "done":
				_grant_quest_weapon(site["id"], index)
				if index % 6 == 3: owned_wayfarer_armor = true
			if settlement_quest_status(site["id"], "main", index) == "done" or settlement_quest_status(site["id"], "side", index) == "done":
				_grant_resident_reward(index)
	owned_backpacks = [0]
	var saved_packs = cfg.get_value("collection", "owned_backpacks", [0])
	if saved_packs is Array:
		for pack in saved_packs:
			var index := int(pack)
			if index > 0 and index < BACKPACK_NAMES.size() and not owned_backpacks.has(index):
				owned_backpacks.append(index)
	equipped_backpack = int(cfg.get_value("collection", "equipped_backpack", 0))
	if not owned_backpacks.has(equipped_backpack):
		equipped_backpack = 0
	var levels = cfg.get_value("collection", "levels", [1, 1, 1])
	if levels is Array and levels.size() == PARTY.size():
		for i in range(PARTY.size()):
			character_levels[i] = clampi(int(levels[i]), 1, 10)
	var saved_items = cfg.get_value("collection", "items", {})
	if saved_items is Dictionary:
		collectibles = saved_items
	var saved_echoes = cfg.get_value("echoes", "inventory", [])
	if saved_echoes is Array and not saved_echoes.is_empty():
		echo_inventory = saved_echoes
	else:
		_setup_starter_echoes()
	var saved_equipped = cfg.get_value("echoes", "equipped", [])
	if saved_equipped is Array and saved_equipped.size() == 5:
		equipped_echoes = saved_equipped
	seven_seals_active = bool(cfg.get_value("seven_seals", "active", false))
	seven_seals_arc = int(cfg.get_value("seven_seals", "arc", 1))
	seven_seals_main_quest = str(cfg.get_value("seven_seals", "main_quest", "main_01"))
	seven_seals_quest_stage = int(cfg.get_value("seven_seals", "stage", 0))
	var saved_main = cfg.get_value("seven_seals", "completed_main", [])
	seven_seals_completed_main = saved_main if saved_main is Array else []
	var saved_side = cfg.get_value("seven_seals", "completed_side", [])
	seven_seals_completed_side = saved_side if saved_side is Array else []
	collection_changed.emit()
	echoes_updated.emit()


func grant_memory_spell(memory_id: String) -> String:
	var id := str(MEMORY_SPELLS.get(memory_id, ""))
	if id.is_empty(): return ""
	if not wander_levels.has(id): wander_levels[id] = 1
	if wander != null and not wander.known(id): wander.learn(id)
	return id


func save_wander() -> void:
	if wander == null:
		return
	wander_levels = wander.levels.duplicate(true)
	wander_slots = wander.slots.duplicate()
	save_collection()


func research_element_unlocked(index: int) -> bool:
	if index >= 0 and index <= 2: return true
	match index:
		3: return story_memory_owned("memory_10")
		4: return story_memory_owned("memory_15")
		5: return story_memory_owned("memory_24")
	return false


func research_spell(first: int, second: int, shape: int, reach: int, intensity: int) -> String:
	if wander == null or not bool(guard_story.get("seal_done", false)) or starlight < 10 or not research_element_unlocked(first) or not research_element_unlocked(second):
		return ""
	var id := Wander.research_id(first, second, shape, reach, intensity)
	if id == "" or wander.known(id):
		return ""
	starlight -= 10
	# learn() emits progress_changed, saving currency and the new spell together.
	wander.learn(id)
	collection_changed.emit()
	return id


func _settlement_quest_key(site_id: String, kind: String, resident_index: int) -> String:
	# Keep the original resident's key unchanged so existing saves migrate
	# without resetting their quests.
	return site_id + ":" + kind if resident_index == 0 else "%s:%d:%s" % [site_id, resident_index, kind]


func settlement_quest_status(site_id: String, kind: String, resident_index: int = 0) -> String:
	if SETTLEMENT_DATA.resident(site_id, resident_index).is_empty() or not ["main", "side"].has(kind):
		return "invalid"
	return str(settlement_quests.get(_settlement_quest_key(site_id, kind, resident_index), "available"))


func accept_settlement_quest(site_id: String, kind: String, resident_index: int = 0) -> bool:
	if settlement_quest_status(site_id, kind, resident_index) != "available":
		return false
	settlement_quests[_settlement_quest_key(site_id, kind, resident_index)] = "active"
	if kind == "side" and not RESIDENT_EXPEDITIONS.spec(site_id, resident_index).is_empty():
		var investigations: Dictionary = guard_story.get("resident_investigations", {})
		investigations[_settlement_quest_key(site_id, kind, resident_index)] = false
		guard_story["resident_investigations"] = investigations
	save_collection()
	collection_changed.emit()
	return true


func collect_settlement_item(site_id: String, kind: String, resident_index: int = 0) -> bool:
	if not resident_item_available(site_id, kind, resident_index):
		return false
	settlement_quests[_settlement_quest_key(site_id, kind, resident_index)] = "found"
	save_collection()
	collection_changed.emit()
	return true


# Only quests accepted after this feature receive an investigation flag. Old
# active saves have no flag and retain their original immediately collectable
# item, while old found/done saves and all original quest IDs remain unchanged.
func resident_investigation_pending(site_id: String, index: int) -> bool:
	if settlement_quest_status(site_id, "side", index) != "active": return false
	if RESIDENT_EXPEDITIONS.spec(site_id, index).is_empty(): return false
	var investigations: Dictionary = guard_story.get("resident_investigations", {})
	var key := _settlement_quest_key(site_id, "side", index)
	return investigations.has(key) and not bool(investigations[key])


func resident_item_available(site_id: String, kind: String, index: int) -> bool:
	return settlement_quest_status(site_id, kind, index) == "active" and (kind != "side" or not resident_investigation_pending(site_id, index))


func complete_resident_investigation(site_id: String, index: int) -> bool:
	if not resident_investigation_pending(site_id, index): return false
	var investigations: Dictionary = guard_story.get("resident_investigations", {})
	investigations[_settlement_quest_key(site_id, "side", index)] = true
	guard_story["resident_investigations"] = investigations
	save_collection()
	collection_changed.emit()
	return true


# Authored resident stories branch at the return step. Original quest keys,
# collectibles and rewards remain intact, including active/found/done old saves.
func complete_resident_story(site_id: String, resident_index: int, choice: String) -> bool:
	if RESIDENT_SIDE_STORIES.get_story(site_id, resident_index).is_empty() or not ["a", "b"].has(choice): return false
	if settlement_quest_status(site_id, "side", resident_index) != "found": return false
	var key := "resident_choice:" + _settlement_quest_key(site_id, "side", resident_index)
	guard_story[key] = choice
	return complete_settlement_quest(site_id, "side", resident_index)


func resident_story_choice(site_id: String, resident_index: int) -> String:
	return str(guard_story.get("resident_choice:" + _settlement_quest_key(site_id, "side", resident_index), ""))


func complete_settlement_quest(site_id: String, kind: String, resident_index: int = 0) -> bool:
	if settlement_quest_status(site_id, kind, resident_index) != "found":
		return false
	settlement_quests[_settlement_quest_key(site_id, kind, resident_index)] = "done"
	if kind == "main":
		coins += 25
		_grant_quest_weapon(site_id, resident_index)
	else:
		starlight += 10
		potions += 1 # Quest rewards are never lost even when the backpack is full.
		_grant_quest_weapon(site_id, resident_index)
		if resident_index % 6 == 3: owned_wayfarer_armor = true
	_grant_resident_reward(resident_index)
	save_collection()
	collection_changed.emit()
	return true


func _grant_quest_weapon(site_id: String, index: int) -> void:
	var id := WEAPONS.quest_weapon(site_id, index)
	if id != "" and not owned_weapons.has(id):
		owned_weapons.append(id)


func _grant_resident_reward(index: int) -> void:
	match index % 6:
		0:
			if not owned_weapons.has("trail_blade"): owned_weapons.append("trail_blade")
		1:
			if not owned_blueprints.has(BLUEPRINT_ID): owned_blueprints.append(BLUEPRINT_ID)
		2:
			if not owned_cosmetics.has("star_pin"): owned_cosmetics.append("star_pin")
		3:
			if not owned_outfits.has(3): owned_outfits.append(3)
		4:
			if not owned_weapons.has("leaf_blade"): owned_weapons.append("leaf_blade")

func guard_accept(quest: String, answer: String = "") -> bool:
	if not ["seal", "hollow"].has(quest) or bool(guard_story.get(quest + "_accepted", false)):
		return false
	guard_story[quest + "_accepted"] = true
	if quest == "seal" and ["duty", "curiosity"].has(answer):
		guard_story["answer"] = answer
	save_collection()
	quest_changed.emit(quest_text)
	collection_changed.emit()
	return true


func guard_can_complete(quest: String) -> bool:
	if not bool(guard_story.get(quest + "_accepted", false)) or bool(guard_story.get(quest + "_done", false)):
		return false
	return (quest == "seal" and sigils_collected >= 1) or (quest == "hollow" and slimes_defeated >= 3)


func guard_complete(quest: String) -> bool:
	if not guard_can_complete(quest) or wander == null:
		return false
	guard_story[quest + "_done"] = true
	var reward := "stone_bulwark" if quest == "seal" else "arc_lance"
	# Set completion before learn emits its save signal: the reward and quest
	# completion are then persisted together, with no repeatable reward window.
	wander.learn(reward)
	save_wander()
	collection_changed.emit()
	toast.emit("Wander discovery: %s" % wander.spell(reward)["name"])
	return true


# The Memory Vault story thread builds on the existing Ilyra save dictionary.
# These keys default safely for players with saves from before this chapter.
func accept_hollow_memory() -> bool:
	if not bool(guard_story.get("seal_done", false)) or bool(guard_story.get("memory_accepted", false)):
		return false
	guard_story["memory_accepted"] = true
	save_collection()
	collection_changed.emit()
	return true


func collect_hollow_memory() -> bool:
	if not ashvale_hollow_cleared or bool(guard_story.get("memory_found", false)):
		return false
	guard_story["memory_found"] = true
	save_collection()
	collection_changed.emit()
	toast.emit("Memory fragment recovered. Bring it to Ilyra.")
	return true


func resolve_hollow_memory(choice: String) -> bool:
	if not ["share", "study"].has(choice) or not bool(guard_story.get("memory_accepted", false)) or not bool(guard_story.get("memory_found", false)) or bool(guard_story.get("memory_done", false)) or wander == null:
		return false
	# Persist the decision before learning emits a save signal.
	guard_story["memory_done"] = true
	guard_story["memory_choice"] = choice
	guard_story["ilyra_bond"] = 2 if choice == "share" else 1
	var spell := "sun_spear" if choice == "share" else "tide_step"
	wander.learn(spell)
	save_wander()
	collection_changed.emit()
	toast.emit("Memory understood: %s learned." % wander.spell(spell)["name"])
	return true


# Optional personal quest. Stages are persisted in the existing guard_story
# dictionary and never gate the main Hollows or the Last Seal.
func begin_ilyra_arc() -> bool:
	if not bool(guard_story.get("memory_done", false)) or int(guard_story.get("ilyra_arc_stage", 0)) != 0: return false
	guard_story["ilyra_arc_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func read_ilyra_memorial() -> bool:
	if int(guard_story.get("ilyra_arc_stage", 0)) != 1: return false
	guard_story["ilyra_arc_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func hear_ilyra_guard_record() -> bool:
	if int(guard_story.get("ilyra_arc_stage", 0)) != 2 or not region_chart_unlocked("capital"): return false
	guard_story["ilyra_arc_stage"] = 3
	save_collection()
	collection_changed.emit()
	return true


func finish_ilyra_arc(choice: String) -> bool:
	if int(guard_story.get("ilyra_arc_stage", 0)) != 3 or not story_memory_owned("memory_vault") or not ["names", "letters"].has(choice): return false
	guard_story["ilyra_arc_stage"] = 5 if choice == "names" else 6
	guard_story["ilyra_arc_choice"] = choice
	save_collection()
	collection_changed.emit()
	return true


func complete_ilyra_arc() -> bool:
	var stage := int(guard_story.get("ilyra_arc_stage", 0))
	if stage != 5 and stage != 6: return false
	guard_story["ilyra_arc_stage"] = 4
	guard_story["ilyra_bond"] = maxi(3, int(guard_story.get("ilyra_bond", 0)))
	starlight += 60
	save_collection()
	collection_changed.emit()
	return true


func ilyra_arc_objective() -> String:
	match int(guard_story.get("ilyra_arc_stage", 0)):
		1: return "Read the patrol memorial west of Ashvale's center."
		2: return "Complete Captain Ren's main quest in Elaris Capital, then ask him about the sealed order."
		3: return "Clear the Memory Vault near Lunareth and speak to Ilyra."
		4: return "Completed · Ilyra's Gift is strengthened; 60 starlight received."
		5: return "Return to the patrol memorial west of Ashvale's center and read the names."
		6: return "Speak to Mira in Ashvale about delivering the families' letters."
	return ""


# A cross-region side story, stored alongside the existing story choices. The
# memory prerequisites count earlier victories and do not change Hollow gates.
func begin_harbor_story() -> bool:
	if int(guard_story.get("harbor_stage", 0)) != 0 or not region_chart_unlocked("tidefall"): return false
	guard_story["harbor_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func choose_harbor_story(choice: String) -> bool:
	if int(guard_story.get("harbor_stage", 0)) != 1 or not ["shared", "station"].has(choice): return false
	if not story_memory_owned("memory_11") or not story_memory_owned("memory_12") or not region_chart_unlocked("glassheaven"): return false
	guard_story["harbor_stage"] = 2
	guard_story["harbor_choice"] = choice
	save_collection()
	collection_changed.emit()
	return true


func finish_harbor_story() -> bool:
	if int(guard_story.get("harbor_stage", 0)) != 2 or wander == null: return false
	guard_story["harbor_stage"] = 3
	wander.learn("harbor_light")
	save_wander()
	collection_changed.emit()
	return true


func harbor_story_objective() -> String:
	match int(guard_story.get("harbor_stage", 0)):
		1: return "Recover The Drowned Bell near Tidefall and A Prism of Voices near Glassheaven, then complete Prism's main quest and speak to Prism."
		2: return "Return to Neri in Tidefall with the warning plan."
		3: return "Completed · Harbor Light learned."
	return ""


# A lost Wander investigation. Existing leader and memory clears are honored;
# the story does not add a new gate to the main progression.
func begin_wander_story() -> bool:
	if int(guard_story.get("wander_story_stage", 0)) != 0 or not region_chart_unlocked("lunareth"): return false
	guard_story["wander_story_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func trace_lost_wander() -> bool:
	if int(guard_story.get("wander_story_stage", 0)) != 1 or not region_chart_unlocked("evergloom") or not story_memory_owned("memory_09") or not story_memory_owned("memory_22"): return false
	guard_story["wander_story_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func recover_lost_wander() -> bool:
	if int(guard_story.get("wander_story_stage", 0)) != 2: return false
	guard_story["wander_story_stage"] = 3
	save_collection()
	collection_changed.emit()
	return true


func finish_wander_story(choice: String) -> bool:
	if int(guard_story.get("wander_story_stage", 0)) != 3 or not ["public", "families"].has(choice) or wander == null: return false
	guard_story["wander_story_stage"] = 4
	guard_story["wander_story_choice"] = choice
	wander.learn("echo_resonance")
	save_wander()
	collection_changed.emit()
	return true


func wander_story_objective() -> String:
	match int(guard_story.get("wander_story_stage", 0)):
		1: return "Recover The Wander's Mark near Lunareth and The Twilight Witness near Duskhaven. Complete Rook's main quest and speak to Rook in Evergloom."
		2: return "Examine the lost Wander east of Evergloom's center."
		3: return "Bring the lost Wander to Veya in Lunareth."
		4: return "Completed · Echo Resonance learned."
	return ""


# Ravenhold's warning drill uses a saved sequence and is independent of Hollow
# gates. A wrong signal resets only the drill; the player may retry indefinitely.
func begin_raven_signal_story() -> bool:
	if int(guard_story.get("raven_signal_stage", 0)) != 0 or not region_chart_unlocked("ravenhold"): return false
	guard_story["raven_signal_stage"] = 1
	guard_story["raven_signal_progress"] = 0
	save_collection()
	collection_changed.emit()
	return true


func ring_raven_signal(index: int) -> int:
	if int(guard_story.get("raven_signal_stage", 0)) != 1 or index < 0 or index > 2: return -1
	var order := [1, 0, 2] # warn the road, open the gate, then alert shelter
	var progress := clampi(int(guard_story.get("raven_signal_progress", 0)), 0, 2)
	progress = progress + 1 if index == order[progress] else 0
	guard_story["raven_signal_progress"] = progress
	if progress == 3: guard_story["raven_signal_stage"] = 2
	save_collection()
	collection_changed.emit()
	return progress


func finish_raven_signal_story(choice: String) -> bool:
	if int(guard_story.get("raven_signal_stage", 0)) != 2 or not ["rotating", "open"].has(choice): return false
	guard_story["raven_signal_stage"] = 3
	guard_story["raven_signal_choice"] = choice
	starlight += 70
	save_collection()
	collection_changed.emit()
	return true


func raven_signal_objective() -> String:
	match int(guard_story.get("raven_signal_stage", 0)):
		1: return "Read and ring Ravenhold's Road, Gate and Shelter posts in the order described (%d / 3). A wrong signal resets the drill." % clampi(int(guard_story.get("raven_signal_progress", 0)), 0, 2)
		2: return "Return to Tamsin and decide who will practise the warning."
		3: return "Completed · 70 starlight received."
	return ""


# Three lamps tell separate accounts; the guarded lamp uses a streamed
# encounter and only completed repairs are written to the existing save.
func begin_dusk_lantern_story() -> bool:
	if int(guard_story.get("dusk_lantern_stage", 0)) != 0 or not region_chart_unlocked("duskhaven"): return false
	guard_story["dusk_lantern_stage"] = 1
	guard_story["dusk_lantern_mask"] = 0
	save_collection()
	collection_changed.emit()
	return true


func repair_dusk_lantern(index: int) -> bool:
	if int(guard_story.get("dusk_lantern_stage", 0)) != 1 or index < 0 or index > 2: return false
	var mask := int(guard_story.get("dusk_lantern_mask", 0)) & 7
	var bit := 1 << index
	if (mask & bit) != 0: return false
	mask |= bit
	guard_story["dusk_lantern_mask"] = mask
	if mask == 7: guard_story["dusk_lantern_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func finish_dusk_lantern_story(choice: String) -> bool:
	if int(guard_story.get("dusk_lantern_stage", 0)) != 2 or not ["road", "door"].has(choice) or wander == null: return false
	guard_story["dusk_lantern_stage"] = 3
	guard_story["dusk_lantern_choice"] = choice
	wander.learn("lantern_pulse")
	save_wander()
	collection_changed.emit()
	return true


func dusk_lantern_objective() -> String:
	match int(guard_story.get("dusk_lantern_stage", 0)):
		1:
			var mask := int(guard_story.get("dusk_lantern_mask", 0)) & 7
			var count := 0
			for index in range(3):
				if (mask & (1 << index)) != 0: count += 1
			return "Inspect and mend the three damaged lanterns around Duskhaven (%d / 3). One is guarded by a scout." % count
		2: return "Return to Nox and decide where to place the next light."
		3: return "Completed · Lantern Pulse learned."
	return ""


# The hidden Bellwarden is independent of the 105 Hollow completion flags.
# Existing memory_20 clears qualify, and its reward is granted only once.
func complete_bellwarden() -> bool:
	if not story_memory_owned("memory_20") or bool(guard_story.get("bellwarden_done", false)): return false
	guard_story["bellwarden_done"] = true
	if not owned_cosmetics.has("bellwarden_pin"): owned_cosmetics.append("bellwarden_pin")
	starlight += 120
	save_collection()
	collection_changed.emit()
	return true


# The Orchard witnesses can be heard in any order, including across reloads.
# The investigation has no effect on the original memory or Hollow gates.
func begin_orchard_story() -> bool:
	if int(guard_story.get("orchard_story_stage", 0)) != 0 or not region_chart_unlocked("orchard"): return false
	guard_story["orchard_story_stage"] = 1
	guard_story["orchard_echoes"] = 0
	save_collection()
	collection_changed.emit()
	return true


func hear_orchard_echo(index: int) -> bool:
	if int(guard_story.get("orchard_story_stage", 0)) != 1 or index < 0 or index > 2: return false
	var mask := int(guard_story.get("orchard_echoes", 0)) & 7
	var bit := 1 << index
	if (mask & bit) != 0: return false
	mask |= bit
	guard_story["orchard_echoes"] = mask
	if mask == 7: guard_story["orchard_story_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func interpret_orchard_story() -> bool:
	if int(guard_story.get("orchard_story_stage", 0)) != 2 or not region_chart_unlocked("glassheaven") or not story_memory_owned("memory_18") or not story_memory_owned("memory_19"): return false
	guard_story["orchard_story_stage"] = 3
	save_collection()
	collection_changed.emit()
	return true


func finish_orchard_story(choice: String) -> bool:
	if int(guard_story.get("orchard_story_stage", 0)) != 3 or not ["share", "shelter"].has(choice) or wander == null: return false
	guard_story["orchard_story_stage"] = 4
	guard_story["orchard_story_choice"] = choice
	wander.learn("rootward")
	save_wander()
	collection_changed.emit()
	return true


func orchard_story_objective() -> String:
	match int(guard_story.get("orchard_story_stage", 0)):
		1:
			var mask := int(guard_story.get("orchard_echoes", 0)) & 7
			var count := 0
			for index in range(3):
				if (mask & (1 << index)) != 0: count += 1
			return "Hear the three root marks around the Orchard settlement (%d / 3)." % count
		2: return "Recover The Orchard's Roots and The Seed of Light, complete Prism's Glassheaven main quest, and ask Prism to interpret the marks."
		3: return "Return to Orin in the Orchard and choose how to protect the young cutting."
		4: return "Completed · Rootward learned."
	return ""


# Cross-region caravan rescue. New keys coexist with older saves and do not
# alter the original settlement quest states or Hollow progression.
func begin_caravan_story() -> bool:
	if int(guard_story.get("caravan_stage", 0)) != 0 or not region_chart_unlocked("suncrest"): return false
	guard_story["caravan_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func trace_caravan() -> bool:
	if int(guard_story.get("caravan_stage", 0)) != 1 or not region_chart_unlocked("frostmere"): return false
	guard_story["caravan_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func rescue_caravan() -> bool:
	if int(guard_story.get("caravan_stage", 0)) != 2: return false
	guard_story["caravan_stage"] = 3
	save_collection()
	collection_changed.emit()
	return true


func hear_caravan_survivor(index: int) -> bool:
	if int(guard_story.get("caravan_stage", 0)) != 3 or index < 0 or index > 1: return false
	var previous := int(guard_story.get("caravan_witnesses", 0)) & 3
	var next := previous | (1 << index)
	if next == previous: return false
	guard_story["caravan_witnesses"] = next
	save_collection()
	collection_changed.emit()
	return true


func finish_caravan_story(choice: String) -> bool:
	if int(guard_story.get("caravan_stage", 0)) != 3 or not ["shelters", "guides"].has(choice): return false
	guard_story["caravan_stage"] = 4
	guard_story["caravan_choice"] = choice
	if not owned_cosmetics.has("caravan_pin"): owned_cosmetics.append("caravan_pin")
	save_collection()
	collection_changed.emit()
	return true


func caravan_story_objective() -> String:
	match int(guard_story.get("caravan_stage", 0)):
		1: return "Complete Bryn's main quest in Frostmere and ask about the missing caravan."
		2: return "Search the caravan packs east of Frostmere's center and defeat the attackers. If interrupted, return to try again."
		3: return "Return to Zara in Suncrest and choose how to protect future travellers."
		4: return "Completed · Caravan hairpin added to Wardrobe."
	return ""


# Frostmere's optional defense is independent of the 105 Hollow clear flags.
func begin_watch_story() -> bool:
	if int(guard_story.get("watch_stage", 0)) != 0 or not region_chart_unlocked("frostmere"): return false
	guard_story["watch_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func complete_watch_defense() -> bool:
	if int(guard_story.get("watch_stage", 0)) != 1: return false
	guard_story["watch_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func finish_watch_story(choice: String) -> bool:
	if int(guard_story.get("watch_stage", 0)) != 2 or not ["patrol", "evacuation"].has(choice) or wander == null: return false
	guard_story["watch_stage"] = 3
	guard_story["watch_choice"] = choice
	wander.learn("watchfire")
	save_wander()
	collection_changed.emit()
	return true


func watch_story_objective() -> String:
	match int(guard_story.get("watch_stage", 0)):
		1: return "Signal the watch north of Frostmere's center and defeat both attackers. If interrupted, signal it again."
		2: return "Return to Bryn in Frostmere."
		3: return "Completed · Watchfire learned."
	return ""


# A shared companion quest follows each character's own history. Progress is
# explicit, one-time and stored in the existing guard_story save dictionary.
func begin_companion_concord() -> bool:
	if int(guard_story.get("concord_stage", 0)) != 0 or int(guard_story.get("ilyra_arc_stage", 0)) != 4 or int(guard_story.get("harbor_stage", 0)) != 3 or int(guard_story.get("wander_story_stage", 0)) != 4: return false
	guard_story["concord_stage"] = 1
	save_collection()
	collection_changed.emit()
	return true


func hear_concord_ilyra() -> bool:
	if int(guard_story.get("concord_stage", 0)) != 1: return false
	guard_story["concord_stage"] = 2
	save_collection()
	collection_changed.emit()
	return true


func hear_concord_neri() -> bool:
	if int(guard_story.get("concord_stage", 0)) != 2: return false
	guard_story["concord_stage"] = 3
	save_collection()
	collection_changed.emit()
	return true


func finish_companion_concord(choice: String) -> bool:
	if int(guard_story.get("concord_stage", 0)) != 3 or not ["practice", "teach"].has(choice) or wander == null: return false
	guard_story["concord_stage"] = 4
	guard_story["concord_choice"] = choice
	wander.learn("concord_ward")
	save_wander()
	collection_changed.emit()
	return true


func companion_concord_objective() -> String:
	match int(guard_story.get("concord_stage", 0)):
		1: return "Ask Ilyra about trusting a warning when you cannot see the danger."
		2: return "Ask Neri how her crews make sure a warning is understood."
		3: return "Return to Veya and choose how the companions will share their new pattern."
		4: return "Completed · Concord Ward learned; all three companion Gifts strengthened."
	return ""


func set_veya_following(following: bool) -> bool:
	if int(guard_story.get("wander_story_stage", 0)) != 4: return false
	guard_story["veya_following"] = following
	_sync_active_companion_order("veya", following)
	save_collection()
	collection_changed.emit()
	return true


func set_neri_following(following: bool) -> bool:
	if int(guard_story.get("harbor_stage", 0)) != 3: return false
	guard_story["neri_following"] = following
	_sync_active_companion_order("neri", following)
	save_collection()
	collection_changed.emit()
	return true


func set_ilyra_following(following: bool) -> bool:
	if not bool(guard_story.get("seal_done", false)):
		return false
	guard_story["ilyra_following"] = following
	_sync_active_companion_order("ilyra", following)
	save_collection()
	collection_changed.emit()
	return true


func companion_unlocked(id: String) -> bool:
	match id:
		"ilyra": return bool(guard_story.get("seal_done", false))
		"neri": return int(guard_story.get("harbor_stage", 0)) == 3
		"veya": return int(guard_story.get("wander_story_stage", 0)) == 4
		"ember", "volt", "prism", "nox", "delve", "aster":
			return companion_quest_stage(id) == 2
	return false


func companion_bond(id: String) -> int:
	if id == "ilyra":
		var b := int(guard_story.get("ilyra_bond", 1 if companion_unlocked("ilyra") else 0))
		var bonds: Dictionary = guard_story.get("companion_bonds", {})
		return maxi(b, int(bonds.get("ilyra", 0)))
	var map: Dictionary = guard_story.get("companion_bonds", {})
	var base := 2 if companion_unlocked(id) else (1 if companion_quest_stage(id) >= 1 else 0)
	return clampi(maxi(base, int(map.get(id, 0))), 0, 5)


func add_companion_bond(id: String, amount: int = 1) -> int:
	if not COMPANIONS.DATA.has(id):
		return 0
	var prev := companion_bond(id)
	var next := clampi(maxi(1, prev + amount), 1, 5)
	var map: Dictionary = guard_story.get("companion_bonds", {})
	map[id] = next
	guard_story["companion_bonds"] = map
	if id == "ilyra":
		guard_story["ilyra_bond"] = next
	if prev < 4 and next >= 4:
		var meta: Dictionary = COMPANIONS.info(id)
		toast.emit("%s's Gift Awakened! (%s)" % [str(meta.get("name", id)), str(meta.get("gift_name", "Gift"))])
	save_collection()
	collection_changed.emit()
	return next


func companion_following(id: String) -> bool:
	match id:
		"ilyra": return bool(guard_story.get("ilyra_following", false))
		"neri": return bool(guard_story.get("neri_following", false)) and int(guard_story.get("harbor_stage", 0)) == 3
		"veya": return bool(guard_story.get("veya_following", false)) and int(guard_story.get("wander_story_stage", 0)) == 4
	var list: Array = guard_story.get("companion_following", [])
	return list.has(id) and companion_unlocked(id)


func active_companions() -> Array[String]:
	var active: Array[String] = []
	for id in COMPANIONS.ORDER:
		if companion_following(id):
			active.append(id)
	return active


func _sync_active_companion_order(id: String, following: bool) -> void:
	var order: Array = guard_story.get("active_companion_order", [])
	order.erase(id)
	if following:
		order.append(id)
	guard_story["active_companion_order"] = order


func set_companion_following(id: String, following: bool) -> bool:
	if not COMPANIONS.DATA.has(id) or not companion_unlocked(id):
		return false
	if following:
		var cur := active_companions()
		if not cur.has(id) and cur.size() >= MAX_ACTIVE_COMPANIONS:
			var order: Array = guard_story.get("active_companion_order", [])
			var drop_id := str(order[0]) if not order.is_empty() and cur.has(str(order[0])) else cur[0]
			_set_companion_flag(drop_id, false)
			_sync_active_companion_order(drop_id, false)
	_set_companion_flag(id, following)
	_sync_active_companion_order(id, following)
	save_collection()
	collection_changed.emit()
	return true


func _set_companion_flag(id: String, following: bool) -> void:
	match id:
		"ilyra": guard_story["ilyra_following"] = following
		"neri": guard_story["neri_following"] = following
		"veya": guard_story["veya_following"] = following
		_:
			var list: Array = guard_story.get("companion_following", [])
			list.erase(id)
			if following:
				list.append(id)
			guard_story["companion_following"] = list


func companion_quest_stage(id: String) -> int:
	match id:
		"ilyra":
			var st := int(guard_story.get("ilyra_arc_stage", 0))
			return 2 if st == 4 else (1 if st > 0 else 0)
		"neri":
			var hs := int(guard_story.get("harbor_stage", 0))
			return 2 if hs == 3 else (1 if hs > 0 else 0)
		"veya":
			var ws := int(guard_story.get("wander_story_stage", 0))
			return 2 if ws == 4 else (1 if ws > 0 else 0)
	var quests: Dictionary = guard_story.get("companion_quests", {})
	return int(quests.get(id, 0))


func can_begin_companion_quest(id: String) -> bool:
	if companion_quest_stage(id) != 0:
		return false
	match id:
		"ember": return bool(guard_story.get("seal_done", false)) or story_memory_count() >= 1
		"volt": return bool(guard_story.get("seal_done", false)) or waypoints_activated >= 1
		"prism": return settlement_quest_status("glassheaven", "main", 0) == "done"
		"nox": return settlement_quest_status("duskhaven", "main", 0) == "done"
		"delve": return settlement_quest_status("deep", "main", 0) == "done"
		"aster": return settlement_quest_status("starfall", "main", 0) == "done"
	return false


func companion_quest_ready(id: String) -> bool:
	if companion_quest_stage(id) != 1:
		return false
	match id:
		"ember": return story_memory_owned("suncrest_roost") or slimes_defeated >= 3 or story_memory_count() >= 2
		"volt": return waypoints_activated >= 2 or slimes_defeated >= 4 or story_memory_owned("memory_07")
		"prism": return story_memory_owned("memory_12") or story_memory_owned("memory_13") or story_memory_count() >= 3
		"nox": return story_memory_owned("memory_22") or story_memory_owned("memory_23") or story_memory_count() >= 3
		"delve": return story_memory_owned("memory_24") or optional_dungeon_count() >= 1 or story_memory_count() >= 4
		"aster": return story_memory_owned("memory_16") or sigils_collected >= 2 or story_memory_count() >= 3
	return false


func begin_companion_quest(id: String) -> bool:
	if not can_begin_companion_quest(id):
		return false
	var quests: Dictionary = guard_story.get("companion_quests", {})
	quests[id] = 1
	guard_story["companion_quests"] = quests
	add_companion_bond(id, 1)
	save_collection()
	collection_changed.emit()
	return true


func complete_companion_quest(id: String, choice: String) -> bool:
	if not companion_quest_ready(id):
		return false
	var meta: Dictionary = COMPANIONS.info(id)
	var valid_choices: Dictionary = meta.get("choices", {})
	if not valid_choices.has(choice):
		return false
	var quests: Dictionary = guard_story.get("companion_quests", {})
	quests[id] = 2
	guard_story["companion_quests"] = quests
	var choices: Dictionary = guard_story.get("companion_choices", {})
	choices[id] = choice
	guard_story["companion_choices"] = choices
	starlight += 40
	var spell_id := str(meta.get("spell_id", ""))
	if wander != null and spell_id != "" and not wander.known(spell_id):
		wander.learn(spell_id)
		save_wander()
	var map: Dictionary = guard_story.get("companion_bonds", {})
	map[id] = maxi(3, int(map.get(id, 0)))
	guard_story["companion_bonds"] = map
	save_collection()
	collection_changed.emit()
	return true


func companion_quest_objective(id: String) -> String:
	match id:
		"ilyra": return ilyra_arc_objective()
		"neri": return harbor_story_objective()
		"veya": return wander_story_objective()
		"ember":
			match companion_quest_stage(id):
				0: return "Complete Ilyra's Seal check to earn Ember's trust."
				1: return "Defeat 3 slimes or recover Suncrest Roost, then resolve Ember's beacon choice."
				2: return "Completed · Magma Pool unlocked."
		"volt":
			match companion_quest_stage(id):
				0: return "Activate a Waypoint or finish Ilyra's Seal check to begin Volt's watch run."
				1: return "Activate 2 Waypoints or defeat 4 slimes, then decide Volt's storm-line plan."
				2: return "Completed · Thunder Call unlocked."
		"prism":
			match companion_quest_stage(id):
				0: return "Complete Prism's main quest in Glassheaven first."
				1: return "Recover Memory 12/13 (or 3 Hollow memories), then talk to Prism in Glassheaven."
				2: return "Completed · Prism Beam unlocked."
		"nox":
			match companion_quest_stage(id):
				0: return "Complete Nox's main quest in Duskhaven first."
				1: return "Recover Memory 22/23 (or 3 Hollow memories), then talk to Nox in Duskhaven."
				2: return "Completed · Shadow Lantern unlocked."
		"delve":
			match companion_quest_stage(id):
				0: return "Complete Delve's main quest in The Deep first."
				1: return "Recover Memory 24 or clear an optional Hollow, then talk to Delve in The Deep."
				2: return "Completed · Iron Bastion unlocked."
		"aster":
			match companion_quest_stage(id):
				0: return "Complete Aster's main quest in Starfall first."
				1: return "Recover Memory 16 or gather 2 Star Sigils, then talk to Aster in Starfall."
				2: return "Completed · Star Seekers unlocked."
	return ""


func companion_attack_bonus() -> float:
	var mult := 1.0
	var active := active_companions()
	if active.has("ember"):
		mult += 0.15 if companion_bond("ember") >= 4 else 0.08
	if active.has("ember") and active.has("delve"):
		mult += 0.10
	return mult


func companion_defense_mult() -> float:
	var mult := 1.0
	var active := active_companions()
	if active.has("delve") and companion_bond("delve") >= 4:
		mult *= 0.88
	if active.has("ember") and active.has("delve"):
		mult *= 0.90
	return mult


func companion_light_regen_bonus() -> float:
	var bonus := 0.0
	var active := active_companions()
	if active.has("prism") and companion_bond("prism") >= 4:
		bonus += 1.2
	if active.has("aster") and companion_bond("aster") >= 4:
		bonus += 1.5
	if active.has("volt") and active.has("aster"):
		bonus += 0.8
	return bonus


func companion_speed_bonus() -> float:
	var active := active_companions()
	if active.has("volt") and companion_bond("volt") >= 4:
		return 1.12
	return 1.0


func companion_haste_bonus() -> float:
	var mult := 1.0
	var active := active_companions()
	if active.has("neri") and companion_bond("neri") >= 4:
		mult *= 1.15
	if active.has("volt") and active.has("aster"):
		mult *= 1.12
	return mult


func active_companion_synergies() -> Array:
	return COMPANIONS.synergy_for(active_companions())


func regional_quest_status(qid: String) -> String:
	if SIDE_QUESTS.get_quest(qid).is_empty():
		return "invalid"
	var map: Dictionary = guard_story.get("regional_quests", {})
	return str(map.get(qid, "available"))


func regional_quest_unlocked(qid: String) -> bool:
	var q: Dictionary = SIDE_QUESTS.get_quest(qid)
	if q.is_empty():
		return false
	var pre := str(q.get("prereq", ""))
	if pre == "":
		return true
	if pre.begins_with("main:"):
		return settlement_quest_status(pre.substr(5), "main", 0) == "done"
	if pre.begins_with("memories:"):
		return story_memory_count() >= int(pre.substr(9))
	return regional_quest_status(pre) == "done"


func accept_regional_quest(qid: String) -> bool:
	if regional_quest_status(qid) != "available" or not regional_quest_unlocked(qid):
		return false
	var map: Dictionary = guard_story.get("regional_quests", {})
	map[qid] = "active"
	guard_story["regional_quests"] = map
	var q: Dictionary = SIDE_QUESTS.get_quest(qid)
	toast.emit("Quest accepted: %s" % str(q.get("title", qid)))
	save_collection()
	collection_changed.emit()
	return true


func advance_regional_quest(qid: String, amount: int = 1, goal: int = 1) -> bool:
	if regional_quest_status(qid) != "active":
		return false
	var steps: Dictionary = guard_story.get("regional_quest_steps", {})
	var cur := int(steps.get(qid, 0)) + maxi(1, amount)
	steps[qid] = cur
	guard_story["regional_quest_steps"] = steps
	if cur >= maxi(1, goal):
		var map: Dictionary = guard_story.get("regional_quests", {})
		map[qid] = "ready"
		guard_story["regional_quests"] = map
		var q: Dictionary = SIDE_QUESTS.get_quest(qid)
		toast.emit("%s ready to claim!" % str(q.get("title", qid)))
	save_collection()
	collection_changed.emit()
	return true


func complete_regional_quest(qid: String) -> bool:
	if regional_quest_status(qid) != "ready":
		return false
	var q: Dictionary = SIDE_QUESTS.get_quest(qid)
	var map: Dictionary = guard_story.get("regional_quests", {})
	map[qid] = "done"
	guard_story["regional_quests"] = map
	var rk := str(q.get("reward_kind", ""))
	var ra := str(q.get("reward_arg", ""))
	match rk:
		"item":
			if ra == "Potion":
				potions += 1
			elif WISH_ITEMS.has(ra):
				collectibles[ra] = int(collectibles.get(ra, 0)) + 1
		"spell_xp":
			if wander != null and not wander.slots.is_empty():
				var sid := str(wander.slots[0])
				if sid != "":
					wander.grant_mastery_xp(sid, maxi(1, int(ra)) * 12)
					save_wander()
		"bond":
			add_companion_bond(ra, 1)
		"stat_hp":
			var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
			bonuses["hp"] = float(bonuses.get("hp", 0.0)) + float(ra)
			guard_story["regional_bonuses"] = bonuses
			heal(float(ra))
		"stat_atk":
			var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
			bonuses["atk"] = float(bonuses.get("atk", 0.0)) + float(ra)
			guard_story["regional_bonuses"] = bonuses
		"stat_light":
			var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
			bonuses["light"] = float(bonuses.get("light", 0.0)) + float(ra)
			guard_story["regional_bonuses"] = bonuses
	var cons: Dictionary = guard_story.get("world_consequences", {})
	cons[qid] = str(q.get("consequence", ""))
	guard_story["world_consequences"] = cons
	toast.emit("Completed %s · %s" % [str(q.get("title", qid)), str(q.get("reward_text", ""))])
	save_collection()
	collection_changed.emit()
	stats_changed.emit()
	return true


func regional_quest_hp_bonus() -> float:
	var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
	return float(bonuses.get("hp", 0.0))


func regional_quest_atk_bonus() -> float:
	var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
	return float(bonuses.get("atk", 0.0))


func regional_quest_light_bonus() -> float:
	var bonuses: Dictionary = guard_story.get("regional_bonuses", {})
	return float(bonuses.get("light", 0.0))


func regional_completed_count(site_id: String = "") -> int:
	var map: Dictionary = guard_story.get("regional_quests", {})
	if site_id == "":
		var count := 0
		for k in map:
			if str(map[k]) == "done":
				count += 1
		return count
	var site_count := 0
	for q in SIDE_QUESTS.for_site(site_id):
		if str(map.get(str(q["id"]), "")) == "done":
			site_count += 1
	return site_count


func inventory_capacity() -> int:
	return 10 + int(BACKPACK_BONUS[equipped_backpack])


func inventory_used() -> int:
	var total := potions
	for item in WISH_ITEMS:
		total += maxi(0, int(collectibles.get(item, 0)))
	return total


func set_outfit_style(index: int) -> void:
	if not owned_outfits.has(index):
		return
	outfit_style = index
	save_collection()
	collection_changed.emit()
	character_changed.emit(party_index)


func settlement_quest_title(site_id: String, kind: String, index: int) -> String:
	if kind == "side" and index > 0:
		var resident_story: Dictionary = RESIDENT_SIDE_STORIES.get_story(site_id, index)
		if not resident_story.is_empty(): return str(resident_story["title"])
	if kind == "side" and index == 0:
		var story: Dictionary = REGIONAL_SIDE_STORIES.STORIES.get(site_id, {})
		if not story.is_empty(): return str(story["title"])
	var resident: Dictionary = SETTLEMENT_DATA.resident(site_id, index)
	return str(resident.get(kind, "Quest"))


func settlement_reward_text(kind: String, index: int, site_id: String) -> String:
	var base := "25 Ane" if kind == "main" else "10 starlight + 1 potion"
	var extras := ["Trail Blade", "Wind / Fire spell blueprint", "Star hairpin", "Forest traveller outfit", "Leaf Blade", ""]
	var extra: String = extras[index % 6]
	var weapon := WEAPONS.name_for_id(WEAPONS.quest_weapon(site_id, index))
	if weapon != "":
		base += " + " + weapon + " (unique)"
	if extra != "" and extra != weapon:
		base += " + " + extra + " (unique)"
	if kind == "side" and index % 6 == 3: base += " + Wayfarer armor (10% damage reduction)"
	if kind == "main" and index == 0: base += " + regional dungeon guide"
	return base


func equip_wayfarer_armor(equip: bool) -> bool:
	if equip and not owned_wayfarer_armor: return false
	equipped_wayfarer_armor = equip
	save_collection()
	collection_changed.emit()
	return true


func equip_reward_weapon(id: String) -> bool:
	if id != "" and (WEAPONS.index_for_id(id) < 0 or not owned_weapons.has(id)):
		return false
	equipped_weapon = id
	save_collection()
	collection_changed.emit()
	character_changed.emit(party_index)
	return true


func equip_reward_cosmetic(id: String) -> bool:
	if id != "" and (not COSMETIC_NAMES.has(id) or not owned_cosmetics.has(id)):
		return false
	equipped_cosmetic = id
	save_collection()
	collection_changed.emit()
	character_changed.emit(party_index)
	return true


func buy_reward_cosmetic(id: String) -> bool:
	if id != "moon_pin" or owned_cosmetics.has(id) or coins < 100:
		return false
	coins -= 100
	owned_cosmetics.append(id)
	save_collection()
	collection_changed.emit()
	return true


func buy_reward_outfit() -> bool:
	if owned_outfits.has(4) or coins < 150:
		return false
	coins -= 150
	owned_outfits.append(4)
	save_collection()
	collection_changed.emit()
	return true


func learn_reward_blueprint(id: String) -> bool:
	if id != BLUEPRINT_ID or not owned_blueprints.has(id) or wander == null or not wander.learn(id):
		return false
	save_wander()
	collection_changed.emit()
	return true


func buy_backpack(index: int) -> bool:
	if index <= 0 or index >= BACKPACK_NAMES.size() or owned_backpacks.has(index) or coins < BACKPACK_PRICES[index]:
		return false
	coins -= int(BACKPACK_PRICES[index])
	owned_backpacks.append(index)
	save_collection()
	collection_changed.emit()
	return true


func equip_backpack(index: int) -> bool:
	if not owned_backpacks.has(index) or index < 0 or index >= BACKPACK_NAMES.size():
		return false
	if inventory_used() > 10 + int(BACKPACK_BONUS[index]):
		return false
	equipped_backpack = index
	save_collection()
	collection_changed.emit()
	return true


func drop_item(item: String, position: Vector3) -> String:
	if item == "Potion":
		if potions <= 0:
			return ""
		potions -= 1
	elif WISH_ITEMS.has(item) and int(collectibles.get(item, 0)) > 0:
		collectibles[item] = int(collectibles[item]) - 1
		if collectibles[item] <= 0:
			collectibles.erase(item)
	else:
		return ""
	var id := str(next_drop_id)
	next_drop_id += 1
	dropped_items[id] = {"item": item, "position": position}
	save_collection()
	collection_changed.emit()
	return id


func recover_drop(id: String) -> bool:
	if not dropped_items.has(id) or inventory_used() >= inventory_capacity():
		return false
	var item := str(dropped_items[id].get("item", ""))
	if item == "Potion":
		potions += 1
	elif WISH_ITEMS.has(item):
		collectibles[item] = int(collectibles.get(item, 0)) + 1
	else:
		return false
	dropped_items.erase(id)
	save_collection()
	collection_changed.emit()
	return true


# These transactions operate on the original saved inventory and Ane balance.
# Sale price is below the purchase price, preventing currency duplication.
func buy_settlement_collectible(site_id: String) -> bool:
	var shop: Dictionary = SETTLEMENT_SHOPS.by_id(site_id)
	if shop.is_empty() or coins < SETTLEMENT_SHOPS.BUY_PRICE or inventory_used() >= inventory_capacity(): return false
	var item := str(shop.get("item", ""))
	if not WISH_ITEMS.has(item): return false
	coins -= SETTLEMENT_SHOPS.BUY_PRICE
	collectibles[item] = int(collectibles.get(item, 0)) + 1
	save_collection()
	collection_changed.emit()
	return true


func sell_settlement_collectible(site_id: String, item: String) -> bool:
	if SETTLEMENT_SHOPS.by_id(site_id).is_empty() or not WISH_ITEMS.has(item) or int(collectibles.get(item, 0)) <= 0: return false
	collectibles[item] = int(collectibles[item]) - 1
	if int(collectibles[item]) == 0: collectibles.erase(item)
	coins += SETTLEMENT_SHOPS.SELL_PRICE
	save_collection()
	collection_changed.emit()
	return true


func buy_potion() -> bool:
	if coins < 25 or inventory_used() >= inventory_capacity():
		return false
	coins -= 25
	potions += 1
	save_collection()
	collection_changed.emit()
	return true


func use_potion() -> bool:
	if potions <= 0 or current_hp() >= max_hp():
		return false
	potions -= 1
	heal(300.0)
	save_collection()
	collection_changed.emit()
	return true


func upgrade_character(index: int) -> bool:
	if index < 0 or index >= PARTY.size() or character_levels[index] >= 10:
		return false
	var cost := character_levels[index] * 50
	if coins < cost:
		return false
	coins -= cost
	character_levels[index] += 1
	save_collection()
	collection_changed.emit()
	stats_changed.emit()
	return true


func make_wish() -> String:
	if starlight < 30 or inventory_used() >= inventory_capacity():
		return ""
	starlight -= 30
	var item: String = WISH_ITEMS[randi_range(0, WISH_ITEMS.size() - 1)]
	collectibles[item] = int(collectibles.get(item, 0)) + 1
	wish_count += 1
	save_collection()
	collection_changed.emit()
	return item


func _setup_game_controls() -> void:
	# Add defaults without replacing keyboard/mouse bindings from the project.
	# Runtime setup works on desktop and Android Godot controller mappings.
	_add_key_default("dodge", KEY_C)
	_add_key_default("heavy_attack", KEY_R)
	_add_key_default("parry", KEY_V)
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	if not InputMap.action_has_event("parry", rmb):
		InputMap.action_add_event("parry", rmb)
	_add_key_default("journal", KEY_J)
	for i in range(5):
		_add_key_default("spell_%d" % (i + 1), KEY_1 + i)
	var buttons := {
		"jump": JOY_BUTTON_A, "dodge": JOY_BUTTON_B,
		"attack": JOY_BUTTON_X, "skill": JOY_BUTTON_Y,
		"sprint": JOY_BUTTON_LEFT_SHOULDER, "burst": JOY_BUTTON_RIGHT_SHOULDER,
		"pause": JOY_BUTTON_START, "journal": JOY_BUTTON_BACK,
		"interact": JOY_BUTTON_DPAD_UP, "party_next": JOY_BUTTON_DPAD_RIGHT,
		"heavy_attack": JOY_BUTTON_DPAD_DOWN,
		"spell_1": JOY_BUTTON_DPAD_LEFT,
		"spell_4": JOY_BUTTON_RIGHT_STICK, "spell_5": JOY_BUTTON_LEFT_STICK,
	}
	for action in buttons:
		var button := InputEventJoypadButton.new()
		button.button_index = buttons[action]
		if not InputMap.action_has_event(action, button):
			InputMap.action_add_event(action, button)
	for binding in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0], ["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["move_back", JOY_AXIS_LEFT_Y, 1.0], ["spell_2", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["spell_3", JOY_AXIS_TRIGGER_LEFT, 1.0]]:
		var axis := InputEventJoypadMotion.new()
		axis.axis = binding[1]
		axis.axis_value = binding[2]
		if not InputMap.action_has_event(binding[0], axis):
			InputMap.action_add_event(binding[0], axis)


func _add_key_default(action: String, key: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	var event := InputEventKey.new()
	event.physical_keycode = key as Key
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _setup_settings() -> void:
	for bus in ["Ambience", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for action in REBIND_ACTIONS:
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				_default_keys[action] = event.physical_keycode
				break
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return
	for bus in ["Master", "Ambience", "SFX"]:
		set_bus_level(bus, float(cfg.get_value("audio", bus, 1.0)), false)
	camera_sensitivity = clampf(float(cfg.get_value("controls", "sensitivity", 1.0)), 0.25, 2.0)
	for action in REBIND_ACTIONS:
		var key := int(cfg.get_value("keys", action, 0))
		if key > 0:
			_apply_key(action, key)
	bettergi_auto_pick = bool(cfg.get_value("bettergi", "auto_pick", false))
	bettergi_auto_dialogue = bool(cfg.get_value("bettergi", "auto_dialogue", false))
	bettergi_streamer_uid_cover = bool(cfg.get_value("bettergi", "streamer_uid_cover", false))
	bettergi_spin_assist = bool(cfg.get_value("bettergi", "spin_assist", false))
	bettergi_fsr_scale = float(cfg.get_value("bettergi", "fsr_scale", 1.0))
	bettergi_fps_cap = int(cfg.get_value("bettergi", "fps_cap", 60))
	bettergi_hdr_sdr_tonemap = bool(cfg.get_value("bettergi", "hdr_sdr_tonemap", true))
	bettergi_metric_overlay = bool(cfg.get_value("bettergi", "metric_overlay", false))
	current_gi_mode = int(cfg.get_value("graphics", "gi_mode", 0))
	current_aa_mode = int(cfg.get_value("graphics", "aa_mode", 1))


func set_bus_level(bus: String, value: float, persist: bool = true) -> void:
	if not ["Master", "Ambience", "SFX"].has(bus):
		return
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(value, 0.0, 1.0)))
	AudioServer.set_bus_mute(index, value <= 0.001)
	if persist:
		save_settings()


func set_sensitivity(value: float) -> void:
	camera_sensitivity = clampf(value, 0.25, 2.0)
	save_settings()


func key_for_action(action: String) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return int(event.physical_keycode)
	return 0


func rebind_action(action: String, key: int) -> bool:
	if not REBIND_ACTIONS.has(action) or key <= 0 or key in [KEY_ESCAPE, KEY_J, KEY_F3]:
		return false
	for other in REBIND_ACTIONS:
		if other != action and key_for_action(other) == key:
			return false
	_apply_key(action, key)
	save_settings()
	return true


func _apply_key(action: String, key: int) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	var binding := InputEventKey.new()
	binding.physical_keycode = key as Key
	InputMap.action_add_event(action, binding)


func reset_keys() -> void:
	for action in REBIND_ACTIONS:
		if _default_keys.has(action):
			_apply_key(action, int(_default_keys[action]))
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in ["Master", "Ambience", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			cfg.set_value("audio", bus, 0.0 if AudioServer.is_bus_mute(index) else db_to_linear(AudioServer.get_bus_volume_db(index)))
	cfg.set_value("controls", "sensitivity", camera_sensitivity)
	for action in REBIND_ACTIONS:
		cfg.set_value("keys", action, key_for_action(action))
	cfg.set_value("bettergi", "auto_pick", bettergi_auto_pick)
	cfg.set_value("bettergi", "auto_dialogue", bettergi_auto_dialogue)
	cfg.set_value("bettergi", "streamer_uid_cover", bettergi_streamer_uid_cover)
	cfg.set_value("bettergi", "spin_assist", bettergi_spin_assist)
	cfg.set_value("bettergi", "fsr_scale", bettergi_fsr_scale)
	cfg.set_value("bettergi", "fps_cap", bettergi_fps_cap)
	cfg.set_value("bettergi", "hdr_sdr_tonemap", bettergi_hdr_sdr_tonemap)
	cfg.set_value("bettergi", "metric_overlay", bettergi_metric_overlay)
	cfg.set_value("graphics", "gi_mode", current_gi_mode)
	cfg.set_value("graphics", "aa_mode", current_aa_mode)
	if cfg.save("user://settings.cfg") != OK:
		push_warning("LastStar: could not save settings")


func _setup_optimization_suite() -> void:
	if opt_suite == null:
		opt_suite = OptimizationSuiteScript.new()
		opt_suite.name = "OptimizationSuite"
		add_child(opt_suite)


func set_gi_mode(mode: int) -> void:
	current_gi_mode = mode
	var world := get_tree().get_first_node_in_group("world") as Node
	if world != null:
		var env_node: WorldEnvironment = world.get_node_or_null("WorldEnvironment")
		if env_node != null and env_node.environment != null and opt_suite != null:
			opt_suite.call("set_global_illumination_mode", env_node.environment, mode)
	save_settings()
	var names := ["Off", "SDFGI (Dynamic)", "VoxelGI", "Lightmap (Baked)"]
	toast.emit("Global Illumination: %s" % names[clampi(mode, 0, names.size() - 1)])


func set_aa_mode(mode: int) -> void:
	current_aa_mode = mode
	if opt_suite != null:
		opt_suite.call("set_anti_aliasing_mode", mode)
	save_settings()
	var names := ["Disabled", "FXAA (Fast)", "TAA (Temporal)", "MSAA 2x", "MSAA 4x", "MSAA 8x"]
	toast.emit("Anti-Aliasing: %s" % names[clampi(mode, 0, names.size() - 1)])


func _setup_bettergi_system() -> void:
	if bettergi_system == null:
		bettergi_system = BetterGiSystemScript.new()
		bettergi_system.name = "BetterGISystem"
		add_child(bettergi_system)


func set_bettergi_auto_pick(enabled: bool) -> void:
	bettergi_auto_pick = enabled
	save_settings()
	toast.emit("BetterGI Auto-Loot: %s" % ("Enabled" if enabled else "Disabled"))


func set_bettergi_auto_dialogue(enabled: bool) -> void:
	bettergi_auto_dialogue = enabled
	save_settings()
	toast.emit("BetterGI Auto-Dialogue: %s" % ("Enabled" if enabled else "Disabled"))


func set_bettergi_streamer_uid_cover(enabled: bool) -> void:
	bettergi_streamer_uid_cover = enabled
	save_settings()
	toast.emit("BetterGI Streamer Privacy Mode: %s" % ("Enabled" if enabled else "Disabled"))


func set_bettergi_spin_assist(enabled: bool) -> void:
	bettergi_spin_assist = enabled
	save_settings()
	toast.emit("BetterGI 360 Spin Macro [T]: %s" % ("Enabled" if enabled else "Disabled"))


func set_bettergi_fps_cap(fps: int) -> void:
	bettergi_fps_cap = fps
	Engine.max_fps = fps
	save_settings()
	toast.emit("Max FPS: %s" % ("Uncapped" if fps == 0 else str(fps)))


func set_bettergi_fsr_scale(scale_val: float) -> void:
	bettergi_fsr_scale = clampf(scale_val, 0.5, 1.5)
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = bettergi_fsr_scale
		if bettergi_fsr_scale != 1.0:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		else:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	save_settings()
	toast.emit("3D Render Scale: %d%% (%s)" % [int(bettergi_fsr_scale * 100.0), "FSR 1.0" if bettergi_fsr_scale != 1.0 else "Native"])


func set_bettergi_hdr_sdr_tonemap(enabled: bool) -> void:
	bettergi_hdr_sdr_tonemap = enabled
	if bettergi_system != null and bettergi_system.has_method("set_post_process_enabled"):
		bettergi_system.call("set_post_process_enabled", enabled)
	save_settings()
	toast.emit("HDR-to-SDR Tonemap: %s" % ("Enabled" if enabled else "Disabled"))


func set_bettergi_metric_overlay(enabled: bool) -> void:
	bettergi_metric_overlay = enabled
	if bettergi_system != null and bettergi_system.has_method("set_metric_overlay_visible"):
		bettergi_system.call("set_metric_overlay_visible", enabled)
	save_settings()
	toast.emit("Performance Telemetry Overlay: %s" % ("Enabled" if enabled else "Disabled"))


func quality_name() -> String:
	return QUALITY_NAMES[clampi(quality_tier, 0, QUALITY_NAMES.size() - 1)]


func set_quality_tier(tier: int) -> void:
	## Public setter used by the automatic performance tuner.
	quality_tier = clampi(tier, 0, QUALITY_NAMES.size() - 1)
	_save_quality()
	quality_changed.emit(quality_tier)


func cycle_quality() -> void:
	quality_tier = (quality_tier + 1) % QUALITY_NAMES.size()
	_save_quality()
	quality_changed.emit(quality_tier)
	toast.emit("Quality: %s" % quality_name())


func _save_quality() -> void:
	## Remember the choice: a phone that had to drop to Performance should not
	## silently go back to the heaviest preset on the next launch.
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality_tier", quality_tier)
	cfg.set_value("video", "quality_version", 2)
	cfg.save("user://video.cfg")


func _quality_from_config(cfg: ConfigFile) -> int:
	var value := int(cfg.get_value("video", "quality_tier", 0))
	if int(cfg.get_value("video", "quality_version", 1)) < 2:
		# Preserve old Balanced / Performance / High choices on upgrade.
		return [2, 1, 3][clampi(value, 0, 2)]
	return clampi(value, 0, QUALITY_NAMES.size() - 1)


func load_quality() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://video.cfg") == OK:
		quality_tier = _quality_from_config(cfg)


func boot_direct() -> void:
	## Called by the world when it is the very first scene (the Android app
	## opens straight into gameplay, no title screen).
	reset_run()
	load_collection()
	pending_unpause = true


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
