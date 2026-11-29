extends RefCounted
## Catalog of all 9 companions: identity, element, personal quest, Bond Ranks 1-5,
## Gift Awakening effects, signature Wander spell, ending impact, and Pair Synergies.

const ORDER: Array[String] = [
	"ilyra", "neri", "veya", "ember", "volt", "prism", "nox", "delve", "aster"
]

const DATA := {
	"ilyra": {
		"name": "Ilyra",
		"title": "Star Guard",
		"element": "Light",
		"element_id": 2,
		"home": "ashvale",
		"home_name": "Ashvale",
		"coat": Color(0.19, 0.29, 0.45),
		"accent": Color(0.84, 0.72, 0.36),
		"skin": Color(0.76, 0.59, 0.49),
		"quest_title": "The Names We Carry",
		"spell_id": "sun_spear",
		"gift_name": "Sanctuary Pulse",
		"gift_base": "Heals HP during combat when health falls below 80%.",
		"gift_awakened": "Bond 4+: Restores greater HP and projects a +45 Light Shield.",
		"summary": "A steadfast Star Guard seeking truth for the patrol erased from Ashvale's watch book.",
		"bond_lines": [
			"Bond 1: Keeps watch silently from the edge of the hearth.",
			"Bond 2: Shares her patrol oath and lowers her guard in battle.",
			"Bond 3: Places Ashvale's families above sealed orders.",
			"Bond 4 (Awakened): Sanctuary Pulse weaves a protective ward around every heal.",
			"Bond 5: Swears no witness will ever stand in the dark alone."
		],
	},
	"neri": {
		"name": "Neri",
		"title": "Harbor Elder",
		"element": "Water",
		"element_id": 1,
		"home": "tidefall",
		"home_name": "Tidefall",
		"coat": Color(0.18, 0.42, 0.56),
		"accent": Color(0.45, 0.84, 0.94),
		"skin": Color(0.74, 0.58, 0.46),
		"quest_title": "A Bell Between Shores",
		"spell_id": "harbor_light",
		"gift_name": "Harbor Surge",
		"gift_base": "Replenishes Burst Light during combat.",
		"gift_awakened": "Bond 4+: Surges extra Light and grants a +15% Haste breeze.",
		"summary": "Tidefall's steady harbor pilot who refuses to let warning signals belong to one gatekeeper.",
		"bond_lines": [
			"Bond 1: Watches the tide line before speaking.",
			"Bond 2: Teaches the boat-to-boat horn cadence.",
			"Bond 3: Entrusts her harbour lantern codes to your Wander.",
			"Bond 4 (Awakened): Harbor Surge accelerates casting recovery across combat.",
			"Bond 5: Maps every safe cove across Elaris for anyone caught in the fog."
		],
	},
	"veya": {
		"name": "Veya",
		"title": "Wander Scholar",
		"element": "Void",
		"element_id": 5,
		"home": "lunareth",
		"home_name": "Lunareth",
		"coat": Color(0.32, 0.24, 0.48),
		"accent": Color(0.76, 0.62, 0.98),
		"skin": Color(0.78, 0.64, 0.55),
		"quest_title": "The Wander That Waited",
		"spell_id": "concord_ward",
		"gift_name": "Temporal Anchor",
		"gift_base": "Slows nearby Hollow scouts and breaks their focus.",
		"gift_awakened": "Bond 4+: Extends slow duration and drains enemy poise.",
		"summary": "A Lunareth scholar unlearning the habit of editing inconvenient voices out of the record.",
		"bond_lines": [
			"Bond 1: Measures every sentence twice before recording it.",
			"Bond 2: Shares unedited margin notes from Lunareth's archive.",
			"Bond 3: Defends witnesses who disagree with official chronologies.",
			"Bond 4 (Awakened): Temporal Anchor fractures enemy poise on every pulse.",
			"Bond 5: Keeps a blank column in every book for the next voice to write."
		],
	},
	"ember": {
		"name": "Ember",
		"title": "Blazing Vanguard",
		"element": "Fire",
		"element_id": 0,
		"home": "suncrest",
		"home_name": "Suncrest",
		"coat": Color(0.62, 0.20, 0.14),
		"accent": Color(1.0, 0.56, 0.24),
		"skin": Color(0.79, 0.60, 0.48),
		"quest_title": "Ashes of Suncrest",
		"spell_id": "magma_pool",
		"gift_name": "Emberflare",
		"gift_base": "Scorches nearby foes for 1.35x Fire damage on cooldown.",
		"gift_awakened": "Bond 4+: Ignites foes for 1.85x damage and grants +15% Attack.",
		"summary": "A fierce outrider chasing the truth of a desert signal tower extinguished in the Silence.",
		"choices": {
			"kindle": "Rekindle the caravan beacon publicly",
			"guard": "Pass the flint torch privately to travellers"
		},
		"bond_lines": [
			"Bond 1: Tests your stance with sharp, impatient sparks.",
			"Bond 2: Shares roasted rations beside dying campfires.",
			"Bond 3: Hands over the Suncrest hearth-seal she carried alone.",
			"Bond 4 (Awakened): Emberflare superheats allies for +15% Attack power.",
			"Bond 5: Keeps a spare torch lit on her pack strictly for companions."
		],
	},
	"volt": {
		"name": "Volt",
		"title": "Storm Outrider",
		"element": "Electro",
		"element_id": 3,
		"home": "capital",
		"home_name": "Capital",
		"coat": Color(0.20, 0.34, 0.44),
		"accent": Color(0.42, 0.92, 0.88),
		"skin": Color(0.75, 0.61, 0.50),
		"quest_title": "Currents of the Watch",
		"spell_id": "thunder_call",
		"gift_name": "Tempest Arc",
		"gift_base": "Strikes the nearest threat with lightning, draining 30 Poise.",
		"gift_awakened": "Bond 4+: Chains a heavier bolt (50 Poise) and grants +12% Move Speed.",
		"summary": "A courier who ran storm-lines between Capital watchtowers after commanders stopped replying.",
		"choices": {
			"strike": "Clear the storm-lines for rapid dispatch",
			"shield": "Reinforce village lightning rods first"
		},
		"bond_lines": [
			"Bond 1: Measures distance in heartbeats and wind shifts.",
			"Bond 2: Admits how many towers stood dark when he arrived.",
			"Bond 3: Synchronises his arc cadence with your dodge timing.",
			"Bond 4 (Awakened): Tempest Arc electrifies footwork for +12% movement speed.",
			"Bond 5: Promises no courier will ride into blind thunder again."
		],
	},
	"prism": {
		"name": "Prism",
		"title": "Crystal Archivist",
		"element": "Crystal",
		"element_id": 2,
		"home": "glassheaven",
		"home_name": "Glassheaven",
		"coat": Color(0.32, 0.44, 0.56),
		"accent": Color(0.72, 0.92, 1.0),
		"skin": Color(0.80, 0.68, 0.60),
		"quest_title": "The Unbroken Lens",
		"spell_id": "prism_beam",
		"gift_name": "Refracted Aegis",
		"gift_base": "Projects a +40 Starlight Barrier and +6 Light in combat.",
		"gift_awakened": "Bond 4+: Barrier rises to +75 Shield and adds +1.2/s Light regen.",
		"summary": "Glassheaven's crystal artisan preserving contradictory voices inside living quartz.",
		"choices": {
			"focus": "Focus the lens into a harbour-wide signal",
			"scatter": "Split tiny listening shards across every settlement"
		},
		"bond_lines": [
			"Bond 1: Studies the resonance in your Starlight sigils.",
			"Bond 2: Lets you hear cracked recordings nobody else could decode.",
			"Bond 3: Refuses to silence a single discordant frequency.",
			"Bond 4 (Awakened): Refracted Aegis triples barrier density and Light flow.",
			"Bond 5: Cuts a twin crystal so your voice stays recorded beside theirs."
		],
	},
	"nox": {
		"name": "Nox",
		"title": "Twilight Witness",
		"element": "Shadow",
		"element_id": 5,
		"home": "duskhaven",
		"home_name": "Duskhaven",
		"coat": Color(0.18, 0.16, 0.28),
		"accent": Color(0.68, 0.54, 0.96),
		"skin": Color(0.73, 0.61, 0.54),
		"quest_title": "The Ink Between Pages",
		"spell_id": "shadow_lantern",
		"gift_name": "Nightbreak Mark",
		"gift_base": "Exposes enemy gaps, dealing 1.25x Shadow hit and 40 Poise drain.",
		"gift_awakened": "Bond 4+: Breaks 65 Poise and interrupts telegraph wind-ups.",
		"summary": "A Duskhaven archivist preserving burnt testimonies alongside the forged pages meant to hide them.",
		"choices": {
			"expose": "Publish both the forgery and the rescued truth",
			"preserve": "Guard the rescued pages with witness keys"
		},
		"bond_lines": [
			"Bond 1: Speaks softly and notices every shadow behind a pillar.",
			"Bond 2: Shows how to spot altered dates in old Seal decrees.",
			"Bond 3: Trusts you with the unburned original ledger.",
			"Bond 4 (Awakened): Nightbreak Mark interrupts charging enemies cleanly.",
			"Bond 5: Promises every erased name in Duskhaven will outlive the Seal."
		],
	},
	"delve": {
		"name": "Delve",
		"title": "Deepstone Mason",
		"element": "Earth",
		"element_id": 4,
		"home": "deep",
		"home_name": "The Deep",
		"coat": Color(0.40, 0.31, 0.22),
		"accent": Color(0.86, 0.72, 0.42),
		"skin": Color(0.72, 0.55, 0.44),
		"quest_title": "Beneath the Keystone",
		"spell_id": "iron_bastion",
		"gift_name": "Keystone Ward",
		"gift_base": "Heals +75 HP and braces stance with a heavy shockwave.",
		"gift_awakened": "Bond 4+: Heals +115 HP, breaks 45 Poise, and cuts incoming damage 12%.",
		"summary": "A quarry engineer from The Deep reopening maintenance stairs carved beneath the Seals.",
		"choices": {
			"mend": "Reinforce the maintenance route for every town",
			"brace": "Anchor emergency shelters along the deep stairs"
		},
		"bond_lines": [
			"Bond 1: Taps walls for hollow mortar before trusting any corridor.",
			"Bond 2: Shares quarry lamps tuned to survive abyssal fog.",
			"Bond 3: Shows where the old builders signed their names behind plaster.",
			"Bond 4 (Awakened): Keystone Ward hardens your defense by 12% continuously.",
			"Bond 5: Swears the Deep will remain a road, never a tomb."
		],
	},
	"aster": {
		"name": "Aster",
		"title": "Starfall Astronomer",
		"element": "Star",
		"element_id": 2,
		"home": "starfall",
		"home_name": "Starfall",
		"coat": Color(0.22, 0.26, 0.50),
		"accent": Color(1.0, 0.88, 0.52),
		"skin": Color(0.80, 0.66, 0.58),
		"quest_title": "The Nameless Chart",
		"spell_id": "star_seekers",
		"gift_name": "Meteor Cadence",
		"gift_base": "Calls an astral strike (1.4x power) and grants +8 Light.",
		"gift_awakened": "Bond 4+: Twin astral strikes and +1.5/s Light regeneration aura.",
		"summary": "A stargazer proving no single founder owns the fallen star that lit Elaris.",
		"choices": {
			"chart": "Open Starfall's sky register to every settlement",
			"share": "Distribute portable brass astrolabes along trade routes"
		},
		"bond_lines": [
			"Bond 1: Compares fallen meteor fragments against your sigil glow.",
			"Bond 2: Points out constellations omitted from capital star-charts.",
			"Bond 3: Lets you calibrate Starfall's master brass horizon ring.",
			"Bond 4 (Awakened): Meteor Cadence rains twin bolts and restores +1.5 Light/s.",
			"Bond 5: Dedicates a blank horizon chart to whoever walks next."
		],
	},
}

const PAIR_SYNERGIES := [
	{"pair": ["ilyra", "neri"], "name": "Harbor Shield", "desc": "Ilyra's healing raises a +25 ward; Neri adds +8 Light on pulse."},
	{"pair": ["veya", "neri"], "name": "Warning Cadence", "desc": "Veya's slow + Neri's signal interrupt scouts mid-swing."},
	{"pair": ["ilyra", "veya"], "name": "Measured Oath", "desc": "Wards hold +20% longer and drain extra enemy poise."},
	{"pair": ["ember", "volt"], "name": "Overload Flash", "desc": "Fire & Electro strikes detonate shockwaves (+25% Gift damage)."},
	{"pair": ["ember", "delve"], "name": "Forge Hearth", "desc": "Combines +10% Attack and +10% Defense across the party."},
	{"pair": ["volt", "aster"], "name": "Skyborne Current", "desc": "Stacks +12% Haste and accelerates Light recovery."},
	{"pair": ["prism", "nox"], "name": "Split Shadow", "desc": "Refracts shadow breaks into +30 Starlight Shields."},
	{"pair": ["prism", "aster"], "name": "Refracted Horizon", "desc": "Prism amplifies Aster's astral beams (+1.8x Gift burst)."},
	{"pair": ["nox", "veya"], "name": "Double Margin", "desc": "Exposed weak points stay vulnerable +2s with extra poise shred."},
	{"pair": ["delve", "ilyra"], "name": "Living Keystone", "desc": "Double defensive pulses restore both HP and Barrier."},
	{"pair": ["ember", "aster"], "name": "Solarfall", "desc": "Calls searing star-embers whenever foes cluster within 6m."},
	{"pair": ["volt", "nox"], "name": "Breach Runner", "desc": "Parries and staggers surge +12 Light and haste."},
]


static func info(id: String) -> Dictionary:
	return DATA.get(id, {})


static func synergy_for(active: Array[String]) -> Array:
	var matches: Array = []
	for syn in PAIR_SYNERGIES:
		var p: Array = syn["pair"]
		if active.has(str(p[0])) and active.has(str(p[1])):
			matches.append(syn)
	return matches
