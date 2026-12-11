extends CanvasLayer
## In-engine cinematic director orchestrating narrative cutscenes across Acts I–V:
## - Act I: Awakening in Ashvale
## - Act I: Ashvale Hollow Memory Revelation ("Tell them we stayed")
## - Act II: The Memory Vault & Seven Shields Revelation
## - Act IV: Suncrest Roost Dragon Sentinel Encounter
## - Act V: Descent to the Last Seal & Keeper Confrontation
## - Act V: Keeper Defeat & The Seven Witnesses
## - Act V: Grand Finale Epilogue & Renewal of Elaris

signal cutscene_started(id: String)
signal cutscene_completed(id: String)

const UI := preload("res://scripts/ui_style.gd")
const RATE := 22050.0

const CUTSCENES := [
	{
		"id": "awakening",
		"act": "Act I",
		"act_tag": "ACT I · THE MISSING PATROL",
		"title": "Awakening in Ashvale",
		"desc": "Sora awakens in the hills of Ashvale as the First Silence stirs once more.",
		"unlock_hint": "Unlocked from the start of the journey",
		"shots": [
			{
				"cam_start": Vector3(0.0, 48.0, 65.0),
				"cam_end": Vector3(0.0, 24.0, 36.0),
				"look_start": Vector3(0.0, 4.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.2,
				"speaker": "Chronicle of Elaris",
				"text": "Long ago, the First Silence swept across Elaris, threatening to swallow every kingdom and memory into eternal dark.",
				"sfx": "revelation",
				"flash": Color(0.9, 0.95, 1.0, 0.4)
			},
			{
				"cam_start": Vector3(-25.0, 14.0, 28.0),
				"cam_end": Vector3(-8.0, 4.5, 14.0),
				"look_start": Vector3(0.0, 2.0, 0.0),
				"look_end": Vector3(0.0, 1.2, 0.0),
				"duration": 5.2,
				"speaker": "Chronicle of Elaris",
				"text": "Seven ancient Seals were raised across the realm to hold back the encroaching Hollows. But across centuries, their light has begun to flicker.",
				"sfx": "starlight",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(-4.0, 2.0, 5.0),
				"cam_end": Vector3(4.5, 1.6, 3.8),
				"look_start": Vector3(0.0, 1.2, 0.0),
				"look_end": Vector3(0.0, 1.3, 0.0),
				"duration": 5.4,
				"speaker": "Sora",
				"text": "A solitary ember pulses within your chest—the mark of the Last Star. You stir to wakefulness upon the morning hills of Ashvale.",
				"sfx": "starlight",
				"flash": Color(0.8, 0.9, 1.0, 0.5)
			},
			{
				"cam_start": Vector3(2.5, 2.2, -3.5),
				"cam_end": Vector3(4.0, 3.2, -6.5),
				"look_start": Vector3(12.0, 1.8, 15.0),
				"look_end": Vector3(24.0, 2.5, 26.0),
				"duration": 5.2,
				"speaker": "Star Guard Ilyra",
				"text": "Down the stone path, Star Guard Ilyra watches the failing lanterns of the village, searching for someone who can hear the valley's call.",
				"sfx": "revelation",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			}
		]
	},
	{
		"id": "ashvale_memory",
		"act": "Act I",
		"act_tag": "ACT I · THE MISSING PATROL",
		"title": "The Patrol's Oath",
		"desc": "The first memory fragment in Ashvale Hollow reveals the sacrifice of the missing patrol.",
		"unlock_hint": "Clear Ashvale Hollow and inspect the victory chest",
		"shots": [
			{
				"cam_start": Vector3(0.0, 3.5, 8.0),
				"cam_end": Vector3(0.0, 1.8, 4.0),
				"look_start": Vector3(0.0, 1.0, 0.0),
				"look_end": Vector3(0.0, 1.2, 0.0),
				"duration": 4.8,
				"speaker": "Hollow Resonance",
				"text": "As the shadows of the hollow subside, an ancient fragment of crystalline stone hovers into the air, radiating pure memory.",
				"sfx": "revelation",
				"flash": Color(0.7, 0.8, 1.0, 0.5)
			},
			{
				"cam_start": Vector3(-3.5, 1.6, 2.8),
				"cam_end": Vector3(3.5, 1.8, 2.8),
				"look_start": Vector3(0.0, 1.1, 0.0),
				"look_end": Vector3(0.0, 1.1, 0.0),
				"duration": 5.6,
				"speaker": "The Lost Patrol",
				"text": "'Tell them we stayed. In the Hollow's last light, we held this breach open long enough for Ashvale's families to escape.'",
				"sfx": "witness",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(2.0, 1.2, 2.0),
				"cam_end": Vector3(-1.5, 1.5, 1.8),
				"look_start": Vector3(0.0, 0.8, 0.0),
				"look_end": Vector3(0.0, 0.9, 0.0),
				"duration": 5.2,
				"speaker": "Sora",
				"text": "Beneath the stone, a scratched inscription reveals an official order commanding them to abandon the valley. They chose the people instead.",
				"sfx": "starlight",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(0.0, 4.2, 6.0),
				"cam_end": Vector3(0.0, 2.0, 3.5),
				"look_start": Vector3(0.0, 1.0, 0.0),
				"look_end": Vector3(0.0, 1.2, 0.0),
				"duration": 5.0,
				"speaker": "Star Guard Ilyra",
				"text": "Someone later called their silence desertion. But the memory is alive again—and the truth of Elaris begins to reawaken.",
				"sfx": "triumph",
				"flash": Color(0.9, 0.85, 0.6, 0.4)
			}
		]
	},
	{
		"id": "memory_vault",
		"act": "Act II",
		"act_tag": "ACT II · VOICES IN THE LIGHT",
		"title": "The Seven Shields",
		"desc": "The Memory Vault's deepest archive reveals the true nature of the Seven Seals.",
		"unlock_hint": "Discover and clear the Memory Vault near Lunareth",
		"shots": [
			{
				"cam_start": Vector3(0.0, 9.0, 16.0),
				"cam_end": Vector3(0.0, 4.0, 9.0),
				"look_start": Vector3(0.0, 2.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.0,
				"speaker": "Vault Archives",
				"text": "The crystalline monoliths of the Memory Vault hum with the resonance of a thousand preserved voices.",
				"sfx": "boss",
				"flash": Color(0.8, 0.9, 1.0, 0.4)
			},
			{
				"cam_start": Vector3(-6.0, 2.5, 7.0),
				"cam_end": Vector3(6.0, 3.0, 7.0),
				"look_start": Vector3(0.0, 1.5, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Ancient Scholar",
				"text": "'The Vault's oldest record describes seven shields, not seven prisons. Yet a single hand has crossed out the names of the people who raised them.'",
				"sfx": "revelation",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(0.0, 2.0, 4.5),
				"cam_end": Vector3(0.0, 1.5, 2.5),
				"look_start": Vector3(0.0, 1.0, 0.0),
				"look_end": Vector3(0.0, 1.0, 0.0),
				"duration": 5.5,
				"speaker": "Sora",
				"text": "Beneath the faded ink lies a warning: 'A shield held by one hand can become a lock. When fear commands the light, protection turns to isolation.'",
				"sfx": "witness",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(-4.0, 5.0, 10.0),
				"cam_end": Vector3(0.0, 2.2, 5.0),
				"look_start": Vector3(0.0, 2.0, -2.0),
				"look_end": Vector3(0.0, 1.5, -2.0),
				"duration": 4.8,
				"speaker": "Vault Guardian",
				"text": "The crystalline guardian awakens to test whether you seek knowledge to dominate the realm—or truth to set its people free.",
				"sfx": "boss",
				"flash": Color(0.9, 0.8, 0.5, 0.4)
			}
		]
	},
	{
		"id": "suncrest_roost",
		"act": "Act IV",
		"act_tag": "ACT IV · THE KEEPER'S SHADOW",
		"title": "The Caravan's Sentinel",
		"desc": "On the windswept heights of Suncrest Roost, the dragon sentinel guards the lost history of the Keeper.",
		"unlock_hint": "Discover and clear Suncrest Roost in the mountains",
		"shots": [
			{
				"cam_start": Vector3(0.0, 14.0, 25.0),
				"cam_end": Vector3(0.0, 6.0, 14.0),
				"look_start": Vector3(0.0, 3.0, 0.0),
				"look_end": Vector3(0.0, 2.0, 0.0),
				"duration": 5.0,
				"speaker": "Suncrest Gale",
				"text": "High above the clouds on the jagged crags of Suncrest, the mountain wind howls across the abandoned caravan pass.",
				"sfx": "boss",
				"flash": Color(1.0, 0.7, 0.4, 0.4)
			},
			{
				"cam_start": Vector3(-8.0, 4.0, 10.0),
				"cam_end": Vector3(8.0, 5.0, 10.0),
				"look_start": Vector3(0.0, 2.5, 0.0),
				"look_end": Vector3(0.0, 2.5, 0.0),
				"duration": 5.5,
				"speaker": "Zara's Ledger",
				"text": "'The dragon did not guard gold or jewels. It guarded the last caravan and the scraps of knowledge hidden among its ordinary cargo.'",
				"sfx": "revelation",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(0.0, 3.0, 6.0),
				"cam_end": Vector3(0.0, 1.8, 3.5),
				"look_start": Vector3(0.0, 1.5, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Caravan Survivor",
				"text": "'When the road burned, the travellers divided their record so no single loss could erase it. And among the guards who fought beside us was the one later called the Keeper.'",
				"sfx": "witness",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(5.0, 6.0, 12.0),
				"cam_end": Vector3(0.0, 3.0, 6.0),
				"look_start": Vector3(0.0, 2.5, -1.0),
				"look_end": Vector3(0.0, 2.0, -1.0),
				"duration": 4.8,
				"speaker": "Roost Dragon",
				"text": "The great winged sentinel spreads its burning crest, testing the bearer of the Last Star to see if the road can truly be reopened.",
				"sfx": "triumph",
				"flash": Color(1.0, 0.8, 0.5, 0.4)
			}
		]
	},
	{
		"id": "last_seal_descent",
		"act": "Act V",
		"act_tag": "ACT V · THE LAST STAR",
		"title": "Descent to the Last Seal",
		"desc": "Reaching depth 1000 beneath Aetheris to confront the Keeper at the heart of the world.",
		"unlock_hint": "Reach the Keeper in the Last Seal final descent",
		"shots": [
			{
				"cam_start": Vector3(0.0, 20.0, 35.0),
				"cam_end": Vector3(0.0, 6.0, 18.0),
				"look_start": Vector3(0.0, -2.0, -10.0),
				"look_end": Vector3(0.0, 0.0, -5.0),
				"duration": 5.2,
				"speaker": "The Abyss",
				"text": "At depth one thousand beneath Aetheris, the obsidian pillars of the Last Seal plunge into the primordial dark.",
				"sfx": "boss",
				"flash": Color(0.5, 0.4, 0.8, 0.5)
			},
			{
				"cam_start": Vector3(-10.0, 4.0, 12.0),
				"cam_end": Vector3(10.0, 5.0, 12.0),
				"look_start": Vector3(0.0, 2.0, -5.0),
				"look_end": Vector3(0.0, 2.0, -5.0),
				"duration": 5.6,
				"speaker": "The Keeper",
				"text": "'I watched a world go dark. I saw Ravenhold's walls crumble while people cried for help that never came. I will not let it happen again.'",
				"sfx": "boss",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(0.0, 3.0, 8.0),
				"cam_end": Vector3(0.0, 1.6, 4.0),
				"look_start": Vector3(0.0, 1.8, -4.0),
				"look_end": Vector3(0.0, 1.8, -4.0),
				"duration": 5.6,
				"speaker": "The Keeper",
				"text": "'Trust did not save the people at the wall. My Seals did! If you break my hold, who will answer when the Silence returns?'",
				"sfx": "revelation",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(4.0, 2.2, 6.0),
				"cam_end": Vector3(0.0, 1.8, 4.0),
				"look_start": Vector3(0.0, 2.0, -3.0),
				"look_end": Vector3(0.0, 2.0, -3.0),
				"duration": 5.2,
				"speaker": "Sora",
				"text": "Facing the solitary guardian of the abyss, Sora raises the Wander: 'Then show me a promise strong enough to outlive its keeper!'",
				"sfx": "triumph",
				"flash": Color(0.9, 0.85, 0.6, 0.5)
			}
		]
	},
	{
		"id": "keeper_defeat",
		"act": "Act V",
		"act_tag": "ACT V · THE LAST STAR",
		"title": "The Seven Witnesses",
		"desc": "The Keeper is overcome, and seven witnesses ignite their light to renew the Seal together.",
		"unlock_hint": "Defeat the Keeper in the Last Seal chamber",
		"shots": [
			{
				"cam_start": Vector3(0.0, 4.5, 9.0),
				"cam_end": Vector3(0.0, 2.0, 5.0),
				"look_start": Vector3(0.0, 1.0, 0.0),
				"look_end": Vector3(0.0, 1.0, 0.0),
				"duration": 5.0,
				"speaker": "The Keeper",
				"text": "The prismatic barrier fractures into brilliant stardust. The Keeper sinks down as centuries of solitary grief fall away.",
				"sfx": "witness",
				"flash": Color(1.0, 0.95, 0.8, 0.6)
			},
			{
				"cam_start": Vector3(-7.0, 3.0, 7.0),
				"cam_end": Vector3(7.0, 3.5, 7.0),
				"look_start": Vector3(0.0, 1.2, 0.0),
				"look_end": Vector3(0.0, 1.2, 0.0),
				"duration": 5.5,
				"speaker": "The Keeper",
				"text": "'I counted every person I lost. I could not bear to entrust the next life to chance... A shield was all I had left.'",
				"sfx": "revelation",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(0.0, 12.0, 16.0),
				"cam_end": Vector3(0.0, 5.0, 9.0),
				"look_start": Vector3(0.0, 1.0, 0.0),
				"look_end": Vector3(0.0, 1.0, 0.0),
				"duration": 6.0,
				"speaker": "The Seven Witnesses",
				"text": "Around the circle of the Seal, seven radiant lights ignite: Mira, Ren, Veya, Neri, Prism, Delve, and Seren. 'The Seals were raised to give the living time, not to make their choices for them.'",
				"sfx": "witness",
				"flash": Color(1.0, 0.85, 0.45, 0.4)
			},
			{
				"cam_start": Vector3(3.5, 2.0, 4.5),
				"cam_end": Vector3(-2.5, 2.5, 4.0),
				"look_start": Vector3(0.0, 1.5, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Sora & The Witnesses",
				"text": "'Then let us bear it together. A promise is not a prison when every voice can answer.' The seven witness lights pulse in harmony.",
				"sfx": "triumph",
				"flash": Color(1.0, 0.9, 0.7, 0.5)
			}
		]
	},
	{
		"id": "grand_finale",
		"act": "Grand Finale",
		"act_tag": "GRAND FINALE · THE LAST STAR",
		"title": "Renewal of Elaris",
		"desc": "The promise is carried home to Ashvale. Dawn breaks over all fourteen settlements as Elaris is renewed.",
		"unlock_hint": "Complete the homecoming in Ashvale after renewing the Last Seal",
		"shots": [
			{
				"cam_start": Vector3(0.0, 45.0, 60.0),
				"cam_end": Vector3(0.0, 18.0, 30.0),
				"look_start": Vector3(0.0, 3.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Chronicle of Elaris",
				"text": "Golden dawn breaks over the peaks of Elaris. Across the fourteen settlements, the ancient waypoints chime in unison.",
				"sfx": "triumph",
				"flash": Color(1.0, 0.95, 0.8, 0.5)
			},
			{
				"cam_start": Vector3(-20.0, 12.0, 25.0),
				"cam_end": Vector3(15.0, 8.0, 18.0),
				"look_start": Vector3(0.0, 2.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 6.0,
				"speaker": "The People of Elaris",
				"text": "In Ashvale, Capital, Lunareth and Tidefall, the hearths blaze warmly. In Frostmere, Suncrest, Orchard and Ravenhold, the mountain passes are clear and open to all.",
				"sfx": "starlight",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(-4.0, 2.5, 5.5),
				"cam_end": Vector3(4.0, 2.0, 4.5),
				"look_start": Vector3(0.0, 1.3, 0.0),
				"look_end": Vector3(0.0, 1.3, 0.0),
				"duration": 6.5,
				"speaker": "The Living Promise",
				"text": "At the Last Seal, the Keeper's grip breaks. The Seals do not fall: the people of Elaris take up the work together, keeping the promise the lost voices preserved.",
				"sfx": "witness",
				"flash": Color(0.0, 0.0, 0.0, 0.0)
			},
			{
				"cam_start": Vector3(1.5, 2.2, -3.5),
				"cam_end": Vector3(3.0, 3.0, -6.0),
				"look_start": Vector3(10.0, 1.8, 12.0),
				"look_end": Vector3(20.0, 2.2, 22.0),
				"duration": 6.0,
				"speaker": "The Last Star",
				"text": "When the world lost its light, one star remembered. It was never meant to shine alone. The journey continues, carried forward by the hands of all.",
				"sfx": "triumph",
				"flash": Color(1.0, 0.9, 0.6, 0.6)
			}
		]
	}
]

const EXPANSION_CUTSCENES := [
	{
		"id": "vorath_awakening",
		"act": "Expansion Act I",
		"act_tag": "EXPANSION ARC I · THE CRIMSON ARRIVAL",
		"title": "The Null Sovereign Awakens",
		"desc": "The Last Seal shatters, turning the sky crimson. The Wander Chronicles reveals the truth before Vorath descends.",
		"unlock_hint": "Conquer the Last Seal and escape the crumbling depths",
		"shots": [
			{
				"cam_start": Vector3(0.0, 50.0, 70.0),
				"cam_end": Vector3(0.0, 25.0, 35.0),
				"look_start": Vector3(0.0, 5.0, 0.0),
				"look_end": Vector3(0.0, 2.0, 0.0),
				"duration": 5.5,
				"speaker": "The Wander Chronicles",
				"text": "The dungeons were not tombs... they were anchors! Seven cradles raised by the Protectors to shield humanity from the devouring Null!",
				"sfx": "revelation",
				"flash": Color(0.9, 0.1, 0.2, 0.6)
			},
			{
				"cam_start": Vector3(-20.0, 15.0, 25.0),
				"cam_end": Vector3(5.0, 8.0, 15.0),
				"look_start": Vector3(0.0, 3.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Vorath, the Null Sovereign",
				"text": "Mortals of Astra... you have severed the boundary! Now gaze upon the crimson rift and know the hunger of the void!",
				"sfx": "dread",
				"flash": Color(0.65, 0.05, 0.75, 0.7)
			}
		]
	},
	{
		"id": "seven_seals_shattered",
		"act": "Expansion Act II",
		"act_tag": "EXPANSION ARC II · THE WORLD BEYOND",
		"title": "The Dimensional Gateways",
		"desc": "Vorath's defeat reveals the truth: the boundary was protecting Astra from the Exiled Dominion and the magicians of Elyndor.",
		"unlock_hint": "Defeat Vorath, the Null Sovereign",
		"shots": [
			{
				"cam_start": Vector3(0.0, 30.0, 45.0),
				"cam_end": Vector3(0.0, 12.0, 20.0),
				"look_start": Vector3(0.0, 2.0, 0.0),
				"look_end": Vector3(0.0, 1.5, 0.0),
				"duration": 5.5,
				"speaker": "Lyra Valestine",
				"text": "Starbearer! We are the magicians of Aurelion. The barrier between our worlds has fallen, and Emperor Caelthar prepares his march!",
				"sfx": "starlight",
				"flash": Color(0.4, 0.8, 1.0, 0.5)
			},
			{
				"cam_start": Vector3(-15.0, 10.0, 18.0),
				"cam_end": Vector3(10.0, 6.0, 12.0),
				"look_start": Vector3(0.0, 2.0, 0.0),
				"look_end": Vector3(0.0, 1.2, 0.0),
				"duration": 6.0,
				"speaker": "The Living Promise",
				"text": "Seven Kingdoms. Seven Protectors. Two worlds bound by a single truth. The age of the Seven Seals has begun.",
				"sfx": "triumph",
				"flash": Color(1.0, 0.85, 0.4, 0.5)
			}
		]
	}
]

var _is_active := false
var _current_cutscene_id := ""
var _current_cutscene_data: Dictionary = {}
var _current_shot_index := 0
var _shot_time := 0.0
var _shot_duration := 5.0
var _on_complete_callback: Callable = Callable()

var _cinematic_cam: Camera3D
var _prev_camera: Camera3D
var _cam_start_pos := Vector3.ZERO
var _cam_end_pos := Vector3.ZERO
var _cam_start_look := Vector3.ZERO
var _cam_end_look := Vector3.ZERO
var _focal_point := Vector3.ZERO

var _overlay_root: Control
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _flash_rect: ColorRect
var _header_panel: VBoxContainer
var _act_label: Label
var _title_label: Label
var _dialogue_panel: PanelContainer
var _speaker_label: Label
var _dialogue_label: Label
var _advance_hint: Label
var _skip_button: Button

var _audio_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}
var _is_skipping := false


func _ready() -> void:
	name = "CutsceneDirector"
	set("layer", 105)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_build_audio()
	set_process(false)
	set_process_input(false)


func _build_audio() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "CutsceneAudio"
	_audio_player.bus = "Ambience"
	_audio_player.volume_db = -3.0
	add_child(_audio_player)
	_sfx_cache["starlight"] = _bake_chime([523.25, 659.25, 783.99, 1046.5, 1318.5], 1.4, 0.35)
	_sfx_cache["revelation"] = _bake_chime([220.0, 329.63, 440.0, 554.37], 1.8, 0.38)
	_sfx_cache["boss"] = _bake_chime([110.0, 164.81, 220.0, 329.63], 2.0, 0.42)
	_sfx_cache["witness"] = _bake_chime([440.0, 554.37, 659.25, 880.0, 1108.7], 2.2, 0.38)
	_sfx_cache["triumph"] = _bake_chime([261.63, 329.63, 392.0, 523.25, 659.25, 783.99], 2.5, 0.40)


func _bake_chime(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var n := int(RATE * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / RATE
		var env := exp(-t * (3.5 / maxf(duration, 0.01)))
		var s := 0.0
		for k in range(freqs.size()):
			var f: float = freqs[k]
			s += sin(TAU * f * t) * (0.6 / (1.0 + float(k)))
		s = clampf(s * amp * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(RATE)
	stream.stereo = false
	stream.data = data
	return stream


func _play_sfx(kind: String) -> void:
	if _audio_player == null or not _sfx_cache.has(kind):
		return
	_audio_player.stream = _sfx_cache[kind]
	_audio_player.play()


func _build_ui() -> void:
	_overlay_root = Control.new()
	_overlay_root.name = "CutsceneOverlay"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.visible = false
	add_child(_overlay_root)

	_top_bar = ColorRect.new()
	_top_bar.name = "TopCinemaBar"
	_top_bar.color = Color(0.02, 0.02, 0.04, 1.0)
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.name = "BottomCinemaBar"
	_bottom_bar.color = Color(0.02, 0.02, 0.04, 1.0)
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.offset_top = 0.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(_bottom_bar)

	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashRect"
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_flash_rect)

	_header_panel = VBoxContainer.new()
	_header_panel.name = "HeaderPanel"
	_header_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_header_panel.offset_left = 32.0
	_header_panel.offset_top = 18.0
	_header_panel.offset_right = 600.0
	_header_panel.offset_bottom = 80.0
	_header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_root.add_child(_header_panel)

	_act_label = Label.new()
	_act_label.add_theme_font_size_override("font_size", 13)
	_act_label.add_theme_color_override("font_color", Color(0.85, 0.76, 0.52))
	_header_panel.add_child(_act_label)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 22)
	_title_label.add_theme_color_override("font_color", UI.TEXT)
	_header_panel.add_child(_title_label)

	_skip_button = Button.new()
	_skip_button.name = "SkipButton"
	_skip_button.text = "Skip ⏭ (ESC)"
	_skip_button.tooltip_text = "Skip this cinematic sequence"
	_skip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip_button.offset_left = -160.0
	_skip_button.offset_top = 20.0
	_skip_button.offset_right = -24.0
	_skip_button.offset_bottom = 60.0
	_skip_button.custom_minimum_size = Vector2(136, 40)
	UI.button(_skip_button, false, true)
	_skip_button.pressed.connect(skip_cutscene)
	_overlay_root.add_child(_skip_button)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 120.0
	_dialogue_panel.offset_right = -120.0
	_dialogue_panel.offset_bottom = -95.0
	_dialogue_panel.offset_top = -215.0
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_panel.add_theme_stylebox_override("panel", UI.panel(18.0, 0.88))
	_overlay_root.add_child(_dialogue_panel)

	var dlayout := VBoxContainer.new()
	dlayout.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(dlayout)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 16)
	_speaker_label.add_theme_color_override("font_color", UI.GOLD)
	dlayout.add_child(_speaker_label)

	_dialogue_label = Label.new()
	_dialogue_label.add_theme_font_size_override("font_size", 17)
	_dialogue_label.add_theme_color_override("font_color", UI.TEXT)
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlayout.add_child(_dialogue_label)

	_advance_hint = Label.new()
	_advance_hint.text = "✦  Click or Press Space / Enter to advance  ▾"
	_advance_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_advance_hint.add_theme_font_size_override("font_size", 12)
	_advance_hint.add_theme_color_override("font_color", UI.CYAN)
	dlayout.add_child(_advance_hint)


func play_cutscene(id: String, on_complete: Callable = Callable()) -> bool:
	var data := _find_cutscene(id)
	if data.is_empty():
		return false
	if _is_active:
		_end_cutscene(false)

	_current_cutscene_id = id
	_current_cutscene_data = data
	_current_shot_index = 0
	_shot_time = 0.0
	_on_complete_callback = on_complete
	_is_active = true
	_is_skipping = false
	Game.is_cutscene_playing = true

	_find_focal_point()
	_setup_camera()

	_overlay_root.visible = true
	_top_bar.offset_bottom = 0.0
	_bottom_bar.offset_top = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_top_bar, "offset_bottom", 75.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bottom_bar, "offset_top", -85.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	_act_label.text = str(data.get("act_tag", ""))
	_title_label.text = str(data.get("title", ""))

	_apply_shot(0)
	set_process(true)
	set_process_input(true)
	cutscene_started.emit(id)
	Game.cutscene_started.emit(id)
	return true


func is_cutscene_active() -> bool:
	return _is_active


func is_cutscene_unlocked(id: String) -> bool:
	match id:
		"awakening":
			return true
		"ashvale_memory":
			return bool(Game.guard_story.get("cutscene_ashvale_memory_seen", false)) or Game.ashvale_hollow_cleared or bool(Game.guard_story.get("memory_found", false)) or bool(Game.guard_story.get("memory_done", false)) or Game.story_memory_owned("ashvale")
		"memory_vault":
			return bool(Game.guard_story.get("cutscene_memory_vault_seen", false)) or bool(Game.dungeon_clears.get("memory_vault", false)) or Game.story_memory_owned("memory_vault")
		"suncrest_roost":
			return bool(Game.guard_story.get("cutscene_suncrest_roost_seen", false)) or bool(Game.dungeon_clears.get("suncrest_roost", false)) or Game.story_memory_owned("suncrest_roost")
		"last_seal_descent":
			return bool(Game.guard_story.get("cutscene_last_seal_descent_seen", false)) or bool(Game.guard_story.get("keeper_defeated", false)) or Game.can_enter_finale()
		"keeper_defeat":
			return bool(Game.guard_story.get("cutscene_keeper_defeat_seen", false)) or bool(Game.guard_story.get("keeper_defeated", false)) or Game.renewal_count() > 0 or not str(Game.guard_story.get("keeper_resolution", "")).is_empty()
		"grand_finale":
			return bool(Game.guard_story.get("cutscene_grand_finale_seen", false)) or bool(Game.guard_story.get("homecoming_done", false)) or (bool(Game.guard_story.get("keeper_defeated", false)) and Game.renewal_count() == 7 and not str(Game.guard_story.get("keeper_resolution", "")).is_empty())
		_:
			return bool(Game.guard_story.get("cutscene_" + id + "_seen", false))


func all_cutscenes() -> Array:
	return CUTSCENES


func skip_cutscene() -> void:
	if not _is_active or _is_skipping:
		return
	_is_skipping = true
	_end_cutscene(true)


func _find_cutscene(id: String) -> Dictionary:
	for c in CUTSCENES:
		if str(c["id"]) == id:
			return c
	for c in EXPANSION_CUTSCENES:
		if str(c["id"]) == id:
			return c
	return {}


func _find_focal_point() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D if get_tree() != null else null
	if player != null and is_instance_valid(player):
		_focal_point = player.global_position
	else:
		_focal_point = Vector3.ZERO


func _setup_camera() -> void:
	_prev_camera = get_viewport().get_camera_3d() if get_viewport() != null else null
	if _cinematic_cam == null:
		_cinematic_cam = Camera3D.new()
		_cinematic_cam.name = "CinematicCamera"
		_cinematic_cam.fov = 50.0
		_cinematic_cam.near = 0.05
		_cinematic_cam.far = 4200.0
		var root := get_tree().get_root() if get_tree() != null else null
		if root != null:
			root.add_child(_cinematic_cam)
	_cinematic_cam.current = true


func _apply_shot(index: int) -> void:
	var shots: Array = _current_cutscene_data.get("shots", [])
	if index < 0 or index >= shots.size():
		_end_cutscene(false)
		return
	_current_shot_index = index
	_shot_time = 0.0
	var shot: Dictionary = shots[index]
	_shot_duration = maxf(2.0, float(shot.get("duration", 5.0)))

	var start_offset: Vector3 = shot.get("cam_start", Vector3(0, 5, 8))
	var end_offset: Vector3 = shot.get("cam_end", Vector3(0, 3, 5))
	var look_start_off: Vector3 = shot.get("look_start", Vector3(0, 1.2, 0))
	var look_end_off: Vector3 = shot.get("look_end", Vector3(0, 1.2, 0))

	_cam_start_pos = _focal_point + start_offset
	_cam_end_pos = _focal_point + end_offset
	_cam_start_look = _focal_point + look_start_off
	_cam_end_look = _focal_point + look_end_off

	if _cinematic_cam != null and is_instance_valid(_cinematic_cam):
		_cinematic_cam.global_position = _cam_start_pos
		_cinematic_cam.look_at(_cam_start_look, Vector3.UP)

	_speaker_label.text = "✦  " + str(shot.get("speaker", "")) + "  ✦"
	var text_content := str(shot.get("text", ""))
	if _current_cutscene_id == "grand_finale" and index == 2:
		var custom_ending := Game.story_ending()
		if not custom_ending.is_empty():
			text_content = custom_ending
	_dialogue_label.text = text_content

	var sfx_kind := str(shot.get("sfx", ""))
	if not sfx_kind.is_empty():
		_play_sfx(sfx_kind)

	var flash_col: Color = shot.get("flash", Color(0, 0, 0, 0))
	if flash_col.a > 0.01:
		_flash_rect.color = flash_col
		var flash_tween := create_tween()
		flash_tween.tween_property(_flash_rect, "color:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _advance_shot() -> void:
	var shots: Array = _current_cutscene_data.get("shots", [])
	if _current_shot_index + 1 < shots.size():
		_apply_shot(_current_shot_index + 1)
	else:
		_end_cutscene(false)


func _process(delta: float) -> void:
	if not _is_active:
		return
	_shot_time += delta
	var t := clampf(_shot_time / _shot_duration, 0.0, 1.0)
	var smooth_t := smoothstep(0.0, 1.0, t)

	if _cinematic_cam != null and is_instance_valid(_cinematic_cam):
		var pos := _cam_start_pos.lerp(_cam_end_pos, smooth_t)
		var look := _cam_start_look.lerp(_cam_end_look, smooth_t)
		var drift := Vector3(sin(_shot_time * 0.7) * 0.05, cos(_shot_time * 0.5) * 0.03, 0.0)
		_cinematic_cam.global_position = pos + drift
		_cinematic_cam.look_at(look, Vector3.UP)

	if _advance_hint != null:
		_advance_hint.modulate.a = 0.4 + 0.6 * (0.5 + 0.5 * sin(_shot_time * 4.0))

	if _shot_time >= _shot_duration:
		_advance_shot()


func _input(event: InputEvent) -> void:
	if not _is_active:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		skip_cutscene()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		_advance_shot()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_shot()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed:
		_advance_shot()
		get_viewport().set_input_as_handled()


func _end_cutscene(skipped: bool) -> void:
	if not _is_active:
		return
	_is_active = false
	set_process(false)
	set_process_input(false)
	Game.is_cutscene_playing = false

	var id := _current_cutscene_id
	Game.guard_story["cutscene_" + id + "_seen"] = true
	Game.save_collection()

	if _cinematic_cam != null and is_instance_valid(_cinematic_cam):
		_cinematic_cam.current = false
		_cinematic_cam.queue_free()
		_cinematic_cam = null

	if _prev_camera != null and is_instance_valid(_prev_camera):
		_prev_camera.current = true

	var tween := create_tween().set_parallel(true)
	tween.tween_property(_top_bar, "offset_bottom", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_bottom_bar, "offset_top", 0.0, 0.3).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_overlay_root, "modulate:a", 0.0, 0.3)
	tween.chain().tween_callback(func():
		_overlay_root.visible = false
		_overlay_root.modulate.a = 1.0
	)

	cutscene_completed.emit(id)
	Game.cutscene_ended.emit(id)

	if _on_complete_callback.is_valid():
		var cb := _on_complete_callback
		_on_complete_callback = Callable()
		cb.call()
