extends RefCounted
## Complete 112-spell Wander codex across 8 categories (14 authored spells each).
## Every spell retains backward-compatible IDs/stats for existing saves & quests
## and gains a distinct Lv 10/20 trait plus a Lv 30 Evolved form.

const CATEGORIES := [
	"Construct",
	"Decoy",
	"Spatial",
	"Defensive",
	"Enhancement",
	"Arcane",
	"Forbidden",
	"Elemental",
]

static func _e(
	spell_name: String,
	category: String,
	element: int,
	color: Color,
	icon: String,
	cost: float,
	cooldown: float,
	power: float,
	radius: float,
	spell_range: float,
	behavior: String,
	desc: String,
	evo_name: String,
	evo_desc: String,
	starter: bool = false,
	study_cost: int = 12
) -> Dictionary:
	return {
		"name": spell_name,
		"category": category,
		"element": element,
		"color": color,
		"icon": icon,
		"cost": cost,
		"cooldown": cooldown,
		"power": power,
		"radius": radius,
		"range": spell_range,
		"behavior": behavior,
		"desc": desc,
		"evo_name": evo_name,
		"evo_desc": evo_desc,
		"starter": starter,
		"study_cost": study_cost,
	}


static func build_catalogue() -> Dictionary:
	var c := {}
	# ---- ELEMENTAL (14) --------------------------------------------------
	c["ember_shot"] = _e("Ember Shot", "Elemental", 1, Color(1.0, 0.55, 0.25), "ember", 12.0, 1.6, 1.5, 0.0, 26.0, "elem_bolt",
		"A focused burst of fire in front of you.", "Solar Volley", "Fires three blazing bolts that scorch all foes ahead.", true, 0)
	c["gale_palm"] = _e("Gale Palm", "Elemental", 0, Color(0.45, 0.95, 0.8), "aqua", 14.0, 2.4, 1.8, 4.5, 6.0, "elem_cone",
		"A shove of compressed air in front of you.", "Tempest Surge", "Expands into a violent shock cone that interrupts and launches scouts.", true, 0)
	c["frost_shard"] = _e("Frost Shard", "Elemental", 4, Color(0.55, 0.85, 1.0), "aqua", 16.0, 3.0, 2.0, 0.0, 30.0, "elem_bolt",
		"A focused burst of ice in front of you.", "Permafrost Lance", "Pierces lines with prolonged deep-freeze shatter burst.", true, 0)
	c["sun_spear"] = _e("Sun Spear", "Elemental", 1, Color(1.0, 0.86, 0.4), "radiant", 26.0, 4.2, 2.8, 1.6, 40.0, "elem_spear",
		"Hurls a lance of concentrated daylight.", "Helios Pillar", "Detonates on impact into a lingering sun-flare ring.", false, 20)
	c["cinder_fan"] = _e("Cinder Fan", "Elemental", 1, Color(1.0, 0.44, 0.2), "ember", 18.0, 3.6, 1.7, 5.2, 12.0, "elem_cone",
		"Sweeps five fiery sparks across a frontal arc.", "Wildfire Fan", "Wide 8-spark inferno igniting lingering scorch fields.", false, 10)
	c["chain_bolt"] = _e("Chain Bolt", "Elemental", 2, Color(0.75, 0.6, 1.0), "arcane", 20.0, 4.0, 1.9, 6.0, 24.0, "elem_chain",
		"Strikes a target with lightning that arcs to nearby enemies.", "Storm Lattice", "Arcs through up to 6 targets with double Electro shock.", false, 12)
	c["tidal_wave"] = _e("Tidal Wave", "Elemental", 3, Color(0.32, 0.72, 1.0), "aqua", 22.0, 5.2, 2.1, 5.5, 14.0, "elem_wave",
		"Sends a surging crest of water pushing foes backward.", "Abyssal Surge", "Crashing tsunami knocking back raiders and soothing HP.", false, 12)
	c["stone_spires"] = _e("Stone Spires", "Elemental", 5, Color(0.84, 0.68, 0.38), "verdant", 23.0, 5.5, 2.3, 4.8, 15.0, "elem_spires",
		"Thrusts jagged earth spikes along the ground ahead.", "Tectonic Ridge", "Double fault-line spires that stagger armored Hollows.", false, 14)
	c["cyclone_ring"] = _e("Cyclone Ring", "Elemental", 0, Color(0.5, 0.96, 0.82), "aqua", 21.0, 5.0, 1.6, 6.5, 8.0, "elem_cyclone",
		"Whips up a spinning wind ring that draws nearby scouts inward.", "Eye of Gales", "Massive vortex lifting scouts and refunding stamina.", false, 14)
	c["magma_pool"] = _e("Magma Pool", "Elemental", 1, Color(0.98, 0.36, 0.14), "ember", 25.0, 7.0, 1.5, 5.5, 10.0, "elem_pool",
		"Cracks the earth into a molten pool burning enemies inside.", "Caldera Melt", "Leaves an intense magma crater erupting twice.", false, 16)
	c["thunder_call"] = _e("Thunder Call", "Elemental", 2, Color(0.86, 0.72, 1.0), "arcane", 28.0, 6.2, 3.0, 3.6, 28.0, "elem_strike",
		"Calls a vertical lightning bolt onto the nearest target ahead.", "Heaven's Verdict", "Twin thunderbolts strike with stun-interrupt shockwave.", false, 16)
	c["glacier_lance"] = _e("Glacier Lance", "Elemental", 4, Color(0.62, 0.9, 1.0), "aqua", 24.0, 4.8, 2.5, 2.4, 30.0, "elem_spear",
		"Launches a heavy glacial spear that deeply chills foes.", "Glacial Cataclysm", "Explodes into a crystal nova freezing scouts for 5s.", false, 16)
	c["quake_stomp"] = _e("Quake Stomp", "Elemental", 5, Color(0.76, 0.6, 0.34), "verdant", 26.0, 6.4, 2.4, 7.2, 0.0, "elem_quake",
		"Slams the ground to stagger and shatter nearby enemies.", "Shatterpeak Quake", "Triple seismic ripple breaking poise across the arena.", false, 18)
	c["elemental_tempest"] = _e("Elemental Tempest", "Elemental", 0, Color(0.7, 0.92, 1.0), "radiant", 34.0, 9.0, 3.2, 8.5, 0.0, "elem_tempest",
		"Unleashes swirling Wind, Fire, and Lightning around you.", "Prismatic Apocalypse", "Triggers triple-element chain reactions across all enemies.", false, 24)

	# ---- CONSTRUCT (14) --------------------------------------------------
	c["verdant_bloom"] = _e("Verdant Bloom", "Construct", 0, Color(0.5, 0.9, 0.55), "verdant", 22.0, 7.5, 1.2, 5.5, 0.0, "construct_thorns",
		"Brambles erupt and hold the ground.", "Elder Bramble Crown", "Massive living briar fortress pulsing rapid thorns and slow.", false, 14)
	c["stone_pillar"] = _e("Stone Pillar", "Construct", 5, Color(0.82, 0.7, 0.45), "verdant", 20.0, 8.0, 1.4, 2.2, 4.5, "construct_pillar",
		"Raises a solid climbable stone spire blocking enemy sight.", "Monolith Spire", "Tectonic pillar erupting shockwaves on summon and fade.", false, 10)
	c["bastion_wall"] = _e("Bastion Wall", "Construct", 5, Color(0.74, 0.64, 0.44), "verdant", 24.0, 9.5, 1.1, 3.8, 3.5, "construct_wall",
		"Erects a wide stone barricade shielding against charges.", "Citadel Rampart", "Reinforced wall granting Light and defense aura nearby.", false, 12)
	c["sky_step_pad"] = _e("Sky Step Pad", "Construct", 0, Color(0.52, 0.95, 0.85), "aqua", 16.0, 6.5, 0.5, 2.4, 2.0, "construct_pad",
		"Places a buoyant wind sigil pad launching you skyward.", "Zephyr Galeway", "Higher launch spire restoring mid-air stamina on bounce.", false, 12)
	c["ember_brazier"] = _e("Ember Brazier", "Construct", 1, Color(1.0, 0.52, 0.22), "ember", 25.0, 10.0, 1.1, 8.0, 3.0, "construct_turret",
		"Conjures a blazing flame totem firing embers at nearby foes.", "Inferno Furnace", "Rapid-fire twin flame turret scorching multiple foes.", false, 14)
	c["storm_pylon"] = _e("Storm Pylon", "Construct", 2, Color(0.76, 0.58, 1.0), "arcane", 26.0, 10.5, 1.15, 9.0, 3.5, "construct_turret",
		"Plants a crackling Electro pylon zapping up to 3 enemies.", "Tempest Tesla Spire", "High-voltage pylon interrupting scouts every shock.", false, 14)
	c["frost_obelisk"] = _e("Frost Obelisk", "Construct", 4, Color(0.6, 0.88, 1.0), "aqua", 24.0, 10.0, 0.95, 7.0, 3.0, "construct_aura_slow",
		"Summons a cryo monolith chilling and damaging foes in range.", "Glacier Citadel", "Freezing aura spire radiating continuous ice shards.", false, 14)
	c["sanctuary_bell"] = _e("Sanctuary Bell", "Construct", 3, Color(0.52, 0.86, 0.96), "radiant", 28.0, 14.0, 0.0, 6.0, 2.0, "construct_heal",
		"Places a resonant chime restoring party HP every second.", "Cathedral Chime", "Resonant bell granting HP heal plus Light and shield pulses.", false, 18)
	c["light_beacon"] = _e("Light Beacon", "Construct", 2, Color(1.0, 0.9, 0.52), "radiant", 22.0, 14.0, 0.4, 6.5, 2.0, "construct_light",
		"Anchors a prism beacon radiating Light regeneration nearby.", "Starheart Prism", "Radiant spire regenerating triple Light and boosting ATK.", false, 18)
	c["iron_snare_post"] = _e("Iron Snare Post", "Construct", 5, Color(0.64, 0.66, 0.72), "verdant", 20.0, 9.0, 0.9, 6.5, 5.0, "construct_aura_slow",
		"Drives an anchor post tethering and slowing scouts nearby.", "Chainwarden Stake", "Crushes posture and slows even heavy raiders in sight.", false, 14)
	c["gale_windmill"] = _e("Gale Windmill", "Construct", 0, Color(0.48, 0.96, 0.82), "aqua", 21.0, 9.0, 0.85, 6.0, 3.0, "construct_turret",
		"Spins a wind vane knocking back scouts and speeding allies.", "Skywheel Turbine", "Powerful gale engine pulsing wind blades and haste.", false, 16)
	c["earth_bridge"] = _e("Earth Bridge", "Construct", 5, Color(0.78, 0.64, 0.42), "verdant", 18.0, 8.5, 0.8, 3.0, 6.0, "construct_bridge",
		"Forms a solid stone slab projecting forward for footing.", "Canyon Causeway", "Extended reinforced bridge lasting 22s with shield aura.", false, 16)
	c["star_turret"] = _e("Star Turret", "Construct", 2, Color(0.78, 0.72, 1.0), "arcane", 28.0, 11.0, 1.35, 11.0, 3.0, "construct_turret",
		"Suspends an arcane star crystal shooting homing bolts.", "Astral Observatory", "Fires dual piercing starlight beams across 15m.", false, 20)
	c["worldroot_monolith"] = _e("Worldroot Monolith", "Construct", 0, Color(0.45, 0.88, 0.48), "verdant", 34.0, 15.0, 1.5, 7.5, 3.0, "construct_monolith",
		"Raises an ancient root pillar shielding allies and striking foes.", "Yggdrasil Heart", "Grand sanctuary monument uniting thorns, shields, and Light.", false, 24)

	# ---- DECOY (14) ------------------------------------------------------
	c["mist_double"] = _e("Mist Double", "Decoy", 3, Color(0.46, 0.82, 1.0), "aqua", 16.0, 8.0, 0.8, 9.0, 3.5, "decoy_basic",
		"Projects a watery mirage drawing nearby enemy aggro.", "Tidal Doppelganger", "Long-lived water phantom bursting in a healing mist.", false, 10)
	c["cinder_effigy"] = _e("Cinder Effigy", "Decoy", 1, Color(1.0, 0.5, 0.24), "ember", 18.0, 8.5, 2.0, 9.0, 3.5, "decoy_explode",
		"Leaves a fiery straw image that explodes when fading.", "Pyre Marionette", "High-heat lure detonating twice in a blazing nova.", false, 10)
	c["static_mirage"] = _e("Static Mirage", "Decoy", 2, Color(0.78, 0.6, 1.0), "arcane", 19.0, 9.0, 1.6, 9.5, 3.5, "decoy_shock",
		"Creates a lightning phantom shocking nearby lured scouts.", "Thunder Eidolon", "Continuously arcs Electro jolts to every drawn enemy.", false, 12)
	c["ice_sculpture"] = _e("Ice Sculpture", "Decoy", 4, Color(0.65, 0.9, 1.0), "aqua", 20.0, 9.0, 1.8, 9.0, 3.0, "decoy_slow",
		"Carves an icy duplicate slowing attackers and shattering on fade.", "Crystal Sovereign", "Frozen statue freezing scouts solid on detonation.", false, 12)
	c["earth_golem_lure"] = _e("Stone Effigy", "Decoy", 5, Color(0.8, 0.68, 0.44), "verdant", 22.0, 10.0, 1.4, 10.0, 3.0, "decoy_tank",
		"Shapes a tough earthen sentinel absorbing heavy blows.", "Colossus Bait", "High-durability golem slamming the ground as it crumbles.", false, 14)
	c["gale_wisp"] = _e("Gale Wisp", "Decoy", 0, Color(0.48, 0.95, 0.82), "aqua", 15.0, 7.0, 1.0, 11.0, 4.5, "decoy_basic",
		"Sends a drifting breeze wisp pulling scouts far off-line.", "Zephyr Specter", "Wide-taunt wind spirit boosting player dodge recovery.", false, 12)
	c["shadow_lantern"] = _e("Shadow Lantern", "Decoy", 2, Color(0.6, 0.48, 0.92), "arcane", 21.0, 9.5, 1.5, 10.5, 4.0, "decoy_weaken",
		"Hangs a dusk lure pulling aggro and slowing nearby foes.", "Eclipse Beacon", "Draws even hardened raiders and strips their pace.", false, 14)
	c["mirror_twin"] = _e("Mirror Twin", "Decoy", 0, Color(0.76, 0.86, 1.0), "radiant", 23.0, 10.0, 1.7, 9.5, 3.0, "decoy_slash",
		"Summons a luminous twin periodically slashing lured enemies.", "Prismatic Blade Twin", "Relentless duelist decoy striking twice every second.", false, 16)
	c["echo_choir"] = _e("Echo Choir", "Decoy", 2, Color(0.68, 0.78, 1.0), "arcane", 22.0, 10.5, 1.5, 12.0, 4.0, "decoy_shock",
		"Places a singing light decoy interrupting scouts within earshot.", "Resonant Chorus", "Acoustic phantom chaining interrupt waves across 12m.", false, 16)
	c["ash_scarecrow"] = _e("Ash Scarecrow", "Decoy", 1, Color(0.88, 0.44, 0.3), "ember", 20.0, 9.5, 1.8, 13.0, 5.0, "decoy_explode",
		"Plants a charred Hollow-scent lure with wide taunt pull.", "Cinder Warden Husk", "Massive aggro flare erupting into three fire rings.", false, 16)
	c["prism_silhouette"] = _e("Prism Silhouette", "Decoy", 3, Color(0.84, 0.94, 1.0), "radiant", 22.0, 10.0, 1.6, 10.0, 3.5, "decoy_slow",
		"Refracts daylight into a dazzling decoy blinding nearby scouts.", "Aurora Phantom", "Blinding flash interrupts foes and restores 15 Light.", false, 18)
	c["thorn_husk"] = _e("Thorn Husk", "Decoy", 0, Color(0.46, 0.84, 0.48), "verdant", 21.0, 9.5, 1.7, 9.5, 3.5, "decoy_shock",
		"Weaves a bramble decoy retaliating against melee attackers.", "Briar Revenant", "Explodes in piercing thorns while healing the caster.", false, 18)
	c["storm_vane_lure"] = _e("Storm Vane Lure", "Decoy", 2, Color(0.72, 0.62, 1.0), "arcane", 25.0, 11.0, 2.2, 11.5, 4.0, "decoy_shock",
		"Plants a lightning-rod decoy drawing thunderbolts onto foes.", "Tempest Conduit", "Calls lightning strikes onto the decoy every 1.5s.", false, 20)
	c["astral_twin"] = _e("Astral Twin", "Decoy", 2, Color(0.95, 0.88, 0.65), "radiant", 30.0, 12.0, 2.5, 14.0, 4.0, "decoy_astral",
		"Manifests a starlight double drawing all scouts and pulsing Light.", "Celestial Simulacrum", "Invincible decoy slashing foes and overflowing Light.", false, 24)

	# ---- SPATIAL (14) ----------------------------------------------------
	c["tide_step"] = _e("Tide Step", "Spatial", 3, Color(0.4, 0.75, 1.0), "aqua", 18.0, 6.0, 0.6, 1.0, 14.0, "spatial_blink",
		"Slips forward through a ripple of water.", "Abyssal Blink", "Longer phase blink releasing a tidal slash on arrival.", false, 12)
	c["gale_vault"] = _e("Gale Vault", "Spatial", 0, Color(0.5, 0.96, 0.86), "aqua", 14.0, 5.0, 0.8, 3.5, 8.0, "spatial_launch",
		"Surges upward on a compressed column of wind for plunge setups.", "Skyward Ascent", "Launches higher and empowers next aerial plunge hit.", false, 10)
	c["void_pull"] = _e("Void Pull", "Spatial", 2, Color(0.62, 0.5, 0.96), "arcane", 22.0, 7.5, 1.5, 8.0, 10.0, "spatial_pull",
		"Collapses space ahead to draw nearby enemies into one cluster.", "Singularity Well", "Double gravity pulse pulling foes tight and staggering.", false, 12)
	c["wind_tunnel"] = _e("Wind Tunnel", "Spatial", 0, Color(0.46, 0.94, 0.82), "aqua", 19.0, 5.5, 1.4, 3.0, 16.0, "spatial_dash_damage",
		"Dashes through a forward air corridor slicing enemies passed.", "Gale Corridor", "Leaves an accelerating slipstream damaging across 20m.", false, 12)
	c["horizon_blink"] = _e("Horizon Blink", "Spatial", 2, Color(0.75, 0.7, 1.0), "radiant", 24.0, 7.5, 1.8, 4.0, 22.0, "spatial_blink_burst",
		"Blinks up to 22m forward and blasts your departure point.", "Starstride Warp", "Blasts both departure and arrival points with zero stamina.", false, 14)
	c["rift_swap"] = _e("Rift Slip", "Spatial", 2, Color(0.68, 0.52, 0.98), "arcane", 20.0, 6.5, 1.9, 2.5, 16.0, "spatial_backstab",
		"Folds space behind the nearest enemy in front for a strike.", "Phantom Ambush", "Automatically strikes from behind with +50% stagger.", false, 14)
	c["anchor_recall"] = _e("Anchor Recall", "Spatial", 3, Color(0.44, 0.82, 0.96), "aqua", 18.0, 8.0, 1.2, 4.0, 0.0, "spatial_anchor",
		"Marks your footing; cast again within 8s to snap safely back.", "Chrono Anchor", "Snapping back restores 15% HP, stamina, and triggers blast.", false, 16)
	c["updraft_column"] = _e("Updraft Column", "Spatial", 0, Color(0.55, 0.96, 0.8), "aqua", 18.0, 7.5, 1.1, 4.5, 4.0, "spatial_launch_aoe",
		"Erupts an updraft lifting both caster and light scouts.", "Tempest Spire", "Sustained air lift refreshing double jump and glide.", false, 14)
	c["gravity_slam"] = _e("Gravity Slam", "Spatial", 5, Color(0.76, 0.62, 0.42), "verdant", 24.0, 7.0, 2.4, 5.5, 11.0, "spatial_slam",
		"Vaults ahead and crashes down with crushing weight.", "Meteor Impact", "Heavy shockwave interrupting and pinning enemies.", false, 16)
	c["fold_step"] = _e("Fold Step", "Spatial", 0, Color(0.58, 0.9, 1.0), "aqua", 11.0, 3.2, 0.5, 1.5, 8.0, "spatial_blink",
		"Rapid short-range fold dash with brief evasion grace.", "Flicker Step", "Two-charge rapid phase hop refunding dodge stamina.", false, 12)
	c["spatial_shear"] = _e("Spatial Shear", "Spatial", 2, Color(0.78, 0.58, 1.0), "arcane", 25.0, 7.0, 2.3, 4.5, 14.0, "spatial_pull",
		"Tears space along a forward line pulling targets inward.", "Dimensional Cleave", "Rends armor and stacks enemies tightly in front.", false, 18)
	c["starlight_gate"] = _e("Starlight Gate", "Spatial", 2, Color(0.95, 0.86, 0.56), "radiant", 22.0, 8.5, 1.3, 3.5, 18.0, "spatial_blink_burst",
		"Opens a luminous fold restoring stamina upon stepping through.", "Astral Portal", "Refreshes Light and grants brief haste after teleporting.", false, 18)
	c["orbital_fling"] = _e("Orbital Fling", "Spatial", 0, Color(0.46, 0.88, 0.96), "aqua", 20.0, 7.0, 1.8, 6.5, 0.0, "spatial_repel",
		"Distorts space outward, hurling nearby scouts away from you.", "Repulsion Horizon", "Wide kinetic burst pushing enemies cleanly out of melee.", false, 18)
	c["chronoshift_step"] = _e("Chronoshift Step", "Spatial", 2, Color(0.82, 0.72, 1.0), "arcane", 28.0, 10.0, 1.6, 3.0, 12.0, "spatial_haste_blink",
		"Phases forward while shaving 2s off other spell cooldowns.", "Timestream Leap", "Shaves 4s off active cooldowns and restores 25 stamina.", false, 22)

	# ---- DEFENSIVE (14) --------------------------------------------------
	c["stone_bulwark"] = _e("Stone Bulwark", "Defensive", 5, Color(0.85, 0.72, 0.45), "verdant", 20.0, 8.0, 0.4, 3.0, 0.0, "def_shield",
		"Wraps the party in a damage-absorbing stone shield.", "Bastion Monolith", "Massive stone ward granting poise and reflective shards.", false, 10)
	c["tide_remedy"] = _e("Tide Remedy", "Defensive", 3, Color(0.38, 0.8, 0.92), "aqua", 24.0, 16.0, 0.0, 0.0, 0.0, "def_heal",
		"Restore a portion of your health. Mastery improves the healing.", "Oceanic Renewal", "Restores major HP plus cleanses negative debuffs.", false, 14)
	c["rootward"] = _e("Rootward", "Defensive", 0, Color(0.48, 0.88, 0.48), "verdant", 23.0, 14.0, 0.0, 5.0, 0.0, "def_shield_slow",
		"Raise a small shield and briefly slow nearby scouts in sight. Bosses resist the slow.", "Canopy Sanctuary", "Stronger barrier plus extended slow and trickle heal.", false, 14)
	c["watchfire"] = _e("Watchfire", "Defensive", 1, Color(1.0, 0.68, 0.35), "ember", 24.0, 14.0, 0.0, 0.0, 0.0, "def_heal_shield",
		"Restore a little health and raise a modest shield. Mastery improves both.", "Hearthkeeper Flame", "Doubled heal/shield plus warming ATK aura.", false, 14)
	c["harbor_light"] = _e("Harbor Light", "Defensive", 3, Color(0.48, 0.86, 0.94), "aqua", 22.0, 15.0, 0.0, 0.0, 0.0, "def_shield_stam",
		"Raise a small shield and restore stamina; mastery improves both.", "Beacon Refuge", "Full stamina surge alongside hardened harbor barrier.", false, 14)
	c["concord_ward"] = _e("Concord Ward", "Defensive", 2, Color(0.66, 0.83, 1.0), "arcane", 28.0, 18.0, 0.0, 5.0, 0.0, "def_shield_slow",
		"Combine a protective ward with a brief slowing pulse against scouts in sight. Bosses resist the slow.", "Unity Covenant", "Heavy party shield, wide slow, and brief damage cut.", false, 20)
	c["glacial_shell"] = _e("Glacial Shell", "Defensive", 4, Color(0.6, 0.9, 1.0), "aqua", 22.0, 12.0, 0.8, 4.5, 0.0, "def_dr_chill",
		"Encases the party in frost cutting incoming damage by 35%.", "Permafrost Aegis", "50% damage reduction plus chilling retaliation pulse.", false, 12)
	c["mirror_aegis"] = _e("Mirror Aegis", "Defensive", 2, Color(0.84, 0.88, 1.0), "radiant", 24.0, 12.0, 0.0, 0.0, 0.0, "def_reflect",
		"Reflective barrier returning 45% of blocked hits to attackers.", "Prism Retribution", "90% damage reflection plus parry window extension.", false, 14)
	c["iron_bastion"] = _e("Iron Bastion", "Defensive", 5, Color(0.7, 0.72, 0.78), "verdant", 26.0, 14.0, 0.0, 0.0, 0.0, "def_dr_heavy",
		"Unbreakable stance cutting incoming damage by 50% for 6s.", "Fortress Unyielding", "Heavy shield plus 60% mitigation and stagger immunity.", false, 16)
	c["purifying_spring"] = _e("Purifying Spring", "Defensive", 3, Color(0.45, 0.9, 0.96), "aqua", 20.0, 12.0, 0.0, 0.0, 0.0, "def_cleanse",
		"Cleanses curses/slows and restores modest HP and stamina.", "Sacred Fountain", "Instant full cleanse, large heal, and brief shield.", false, 14)
	c["dawn_sanctuary"] = _e("Dawn Sanctuary", "Defensive", 1, Color(1.0, 0.84, 0.5), "radiant", 26.0, 16.0, 0.0, 5.5, 0.0, "def_regen",
		"Blesses your stance with steady healing and poise for 8s.", "Sunrise Sanctum", "Strong continuous regeneration plus damage mitigation.", false, 16)
	c["wind_veil"] = _e("Wind Veil", "Defensive", 0, Color(0.52, 0.96, 0.84), "aqua", 17.0, 9.0, 0.0, 0.0, 0.0, "def_evasion",
		"Surrounds you in swift wind raising evasion and dodge haste.", "Gale Shroud", "Speed surge, shield veil, and halved dodge stamina.", false, 14)
	c["earth_anchor"] = _e("Earth Anchor", "Defensive", 5, Color(0.78, 0.62, 0.36), "verdant", 23.0, 12.0, 1.0, 4.0, 0.0, "def_dr_chill",
		"Roots your footing to absorb massive blows and pulse shock.", "Bedrock Bulwark", "High shield + 45% defense + ground stagger wave.", false, 16)
	c["starlight_covenant"] = _e("Starlight Covenant", "Defensive", 2, Color(0.96, 0.9, 0.62), "radiant", 32.0, 18.0, 0.0, 6.0, 0.0, "def_covenant",
		"Emergency heal + massive shield + defense ward around caster.", "Eternal Covenant", "Restores 35% HP, massive shield, and 40% DR.", false, 24)

	# ---- ENHANCEMENT (14) ------------------------------------------------
	c["winter_resolve"] = _e("Winter Resolve", "Enhancement", 4, Color(0.65, 0.85, 1.0), "aqua", 18.0, 12.0, 0.0, 0.0, 0.0, "enh_stamina",
		"Recover stamina for dodging and sprinting.", "Glacial Endurance", "Restores full stamina and removes sprint drain for 6s.", false, 12)
	c["ember_edge"] = _e("Ember Edge", "Enhancement", 1, Color(1.0, 0.5, 0.25), "ember", 18.0, 11.0, 0.0, 0.0, 0.0, "enh_atk",
		"Infuses weapons with fire, granting +30% ATK for 10s.", "Blazing Sovereign", "+50% ATK and scorching bonus on every hit.", false, 12)
	c["storm_tempo"] = _e("Storm Tempo", "Enhancement", 2, Color(0.76, 0.58, 1.0), "arcane", 20.0, 12.0, 0.0, 0.0, 0.0, "enh_haste",
		"Accelerates spell and skill cooldown recovery by 35% for 10s.", "Lightning Cadence", "55% faster cooldowns plus rapid attack swing.", false, 14)
	c["gale_stride"] = _e("Gale Stride", "Enhancement", 0, Color(0.48, 0.96, 0.82), "aqua", 15.0, 9.0, 0.0, 0.0, 0.0, "enh_speed",
		"Boosts movement speed and cuts sprint stamina cost for 9s.", "Zephyr Velocity", "High speed surge with zero sprint/glide stamina cost.", false, 10)
	c["focused_mind"] = _e("Focused Mind", "Enhancement", 2, Color(0.85, 0.88, 1.0), "radiant", 14.0, 12.0, 0.0, 0.0, 0.0, "enh_light_regen",
		"Triples passive Light regeneration for 10s.", "Lucid Mindscape", "Instant +20 Light refund plus 4x Light regeneration.", false, 14)
	c["thunder_infusion"] = _e("Thunder Infusion", "Enhancement", 2, Color(0.7, 0.55, 1.0), "arcane", 19.0, 11.0, 0.0, 0.0, 0.0, "enh_atk",
		"Charges melee strikes with Electro resonance (+28% ATK).", "Volt Overcharge", "+45% ATK and faster Light gain on melee strikes.", false, 14)
	c["frost_coating"] = _e("Frost Coating", "Enhancement", 4, Color(0.58, 0.88, 1.0), "aqua", 18.0, 11.0, 0.0, 0.0, 0.0, "enh_atk_slow",
		"Coats blades in ice so attacks chill and slow foes (+20% ATK).", "Rime Edge", "+35% ATK and extended slow on every weapon strike.", false, 14)
	c["earthen_might"] = _e("Earthen Might", "Enhancement", 5, Color(0.84, 0.7, 0.42), "verdant", 21.0, 12.0, 0.0, 0.0, 0.0, "enh_stagger",
		"Amplifies heavy attack stagger and weapon force by +40%.", "Titan Grip", "+65% stagger pressure plus bonus shield on heavy hit.", false, 16)
	c["astral_surge"] = _e("Astral Surge", "Enhancement", 2, Color(0.88, 0.74, 1.0), "radiant", 22.0, 13.0, 0.0, 0.0, 0.0, "enh_spell_power",
		"Increases Wander spell power by +25% for 12s.", "Archmage Resonance", "+45% spell power and faster cast recovery.", false, 16)
	c["warriors_oath"] = _e("Warrior's Oath", "Enhancement", 1, Color(0.98, 0.48, 0.36), "ember", 20.0, 12.0, 0.0, 0.0, 0.0, "enh_atk",
		"Raises +35% attack power and sharpens parry timing for 10s.", "Vanguard Resolve", "+55% ATK and wider lethal guard-counter window.", false, 16)
	c["light_conduit"] = _e("Light Conduit", "Enhancement", 3, Color(0.98, 0.9, 0.56), "radiant", 16.0, 13.0, 0.0, 0.0, 0.0, "enh_light_regen",
		"Channels ambient Starlight into steady Light recovery for 12s.", "Solar Conduit", "Surges Light capacity regen and boosts Elemental power.", false, 16)
	c["wind_feathers"] = _e("Wind Feathers", "Enhancement", 0, Color(0.6, 0.96, 0.88), "aqua", 14.0, 10.0, 0.0, 0.0, 0.0, "enh_speed",
		"Lightens the body for swift gliding and tireless leaps for 12s.", "Skyborn Wings", "Weightless glide regen and rapid dash tempo.", false, 14)
	c["keen_resonance"] = _e("Keen Resonance", "Enhancement", 2, Color(0.76, 0.82, 1.0), "arcane", 24.0, 15.0, 0.0, 0.0, 0.0, "enh_spell_power",
		"Sharpens Hollow Resonance and spell scaling by +30% for 12s.", "Pure Harmonic", "+50% spell amplification and +15% defense.", false, 20)
	c["star_overdrive"] = _e("Star Overdrive", "Enhancement", 2, Color(1.0, 0.88, 0.55), "radiant", 30.0, 16.0, 0.0, 0.0, 0.0, "enh_overdrive",
		"Unites ATK, Haste, Speed, and Light regen surges for 9s.", "Transcendent Apex", "Full peak enhancement across attack, cooldowns, and Light.", false, 24)

	# ---- ARCANE (14) -----------------------------------------------------
	c["arc_lance"] = _e("Arc Lance", "Arcane", 2, Color(0.72, 0.6, 1.0), "arcane", 24.0, 5.0, 2.6, 2.2, 34.0, "arcane_beam",
		"A powerful arcane strike against foes ahead.", "Astral Rail", "Pierces every target along a 40m starlight beam.", false, 14)
	c["echo_resonance"] = _e("Echo Resonance", "Arcane", 2, Color(0.72, 0.78, 1.0), "arcane", 25.0, 12.0, 1.15, 5.0, 0.0, "arcane_slow",
		"Damage and briefly slow nearby foes in sight. Bosses resist the slow.", "Harmonic Reverberation", "Twin echo waves doubling damage and slow duration.", false, 14)
	c["lantern_pulse"] = _e("Lantern Pulse", "Arcane", 2, Color(1.0, 0.77, 0.46), "radiant", 26.0, 13.0, 0.9, 4.5, 0.0, "arcane_interrupt",
		"A short-range flash damages foes in sight and briefly interrupts scouts. Bosses resist interruption.", "Dawnbreak Flash", "Wide blinding flash staggering even heavy raiders.", false, 16)
	c["dusk_seal"] = _e("Dusk Seal", "Arcane", 2, Color(0.72, 0.55, 0.95), "arcane", 26.0, 10.0, 1.0, 6.0, 0.0, "arcane_interrupt",
		"Interrupt nearby Hollow scouts and raiders. Bosses resist the interrupt.", "Twilight Mandate", "Crushing seal interrupting wide radius and draining poise.", false, 18)
	c["star_seekers"] = _e("Star Seekers", "Arcane", 2, Color(0.84, 0.74, 1.0), "radiant", 20.0, 4.5, 2.1, 10.0, 24.0, "arcane_seekers",
		"Launches 3 homing arcane bolts at visible enemies.", "Constellation Barrage", "Fires 6 tracking star bolts piercing armor.", false, 12)
	c["prism_beam"] = _e("Prism Beam", "Arcane", 2, Color(0.7, 0.88, 1.0), "radiant", 25.0, 6.0, 2.7, 2.8, 32.0, "arcane_beam",
		"Projects a focused ray slicing every foe along the line.", "Spectral Cannon", "Widened radiant beam staggering targets on contact.", false, 14)
	c["runic_snare"] = _e("Runic Snare", "Arcane", 2, Color(0.68, 0.6, 0.98), "arcane", 19.0, 8.0, 1.2, 6.0, 0.0, "arcane_slow",
		"Inscribes a sigil ring slowing scouts for 4s.", "Binding Mandala", "Snares wide radius and interrupts enemy preparations.", false, 14)
	c["dispel_pulse"] = _e("Dispel Pulse", "Arcane", 2, Color(0.8, 0.9, 1.0), "radiant", 21.0, 7.5, 1.6, 6.5, 0.0, "arcane_dispel",
		"Breaks enemy guard states and weakens nearby threats.", "Nullification Wave", "Shatters shields/poise and refunds 12 Light per hit.", false, 14)
	c["astral_nova"] = _e("Astral Nova", "Arcane", 2, Color(0.88, 0.78, 1.0), "radiant", 28.0, 8.5, 2.6, 7.5, 0.0, "arcane_nova",
		"Radiates a radial starlight detonation knocking foes back.", "Supernova Burst", "Massive arcane blast dealing 3.8x power with stagger.", false, 18)
	c["glyph_chain"] = _e("Glyph Chain", "Arcane", 2, Color(0.74, 0.64, 1.0), "arcane", 22.0, 5.5, 2.0, 8.0, 22.0, "arcane_seekers",
		"Chains arcane runes across up to 4 grouped targets.", "Sigil Cascade", "Chains across 7 foes with escalating damage.", false, 16)
	c["memory_echo"] = _e("Memory Echo", "Arcane", 2, Color(0.78, 0.82, 0.98), "arcane", 23.0, 6.5, 2.3, 4.5, 14.0, "arcane_echo",
		"Strikes ahead and triggers a delayed second shockwave.", "Resonant Afterimage", "Unleashes three staggered echo shocks in place.", false, 16)
	c["silence_halo"] = _e("Silence Halo", "Arcane", 2, Color(0.66, 0.56, 0.94), "arcane", 24.0, 9.5, 1.4, 8.5, 0.0, "arcane_interrupt",
		"Sweeps a wide halo interrupting telegraphing foes.", "Mute Sanctum", "Extends interrupt and slows all struck enemies.", false, 18)
	c["orbiting_sigils"] = _e("Orbiting Sigils", "Arcane", 2, Color(0.86, 0.72, 1.0), "radiant", 24.0, 10.0, 1.2, 3.6, 0.0, "arcane_orbit",
		"Summons 3 rotating arcane runes striking nearby foes for 10s.", "Orrery Crown", "Five rapid orbiting star runes slicing enemies around you.", false, 20)
	c["celestial_convergence"] = _e("Celestial Convergence", "Arcane", 2, Color(0.96, 0.88, 0.64), "radiant", 32.0, 10.5, 3.4, 6.0, 24.0, "arcane_nova",
		"Calls intersecting beams down on the targets ahead.", "Starfall Convergence", "Triple intersecting beams with massive stagger impact.", false, 24)

	# ---- FORBIDDEN (14) --------------------------------------------------
	c["blood_spark"] = _e("Blood Spark", "Forbidden", 1, Color(0.86, 0.16, 0.28), "ember", 10.0, 3.5, 3.1, 4.2, 16.0, "forb_hp_burst",
		"Sacrifices 10% HP to hurl a violent crimson blast.", "Crimson Rite", "High-power burst healing half its HP cost on hit.", false, 16)
	c["abyss_rend"] = _e("Abyss Rend", "Forbidden", 2, Color(0.55, 0.14, 0.62), "arcane", 14.0, 5.0, 3.4, 5.0, 10.0, "forb_hp_cleave",
		"Sacrifices 12% HP to tear a void arc staggering foes.", "Void Severance", "Massive frontal void slash shredding enemy posture.", false, 16)
	c["hollow_pact"] = _e("Hollow Pact", "Forbidden", 2, Color(0.62, 0.18, 0.55), "arcane", 16.0, 12.0, 0.0, 0.0, 0.0, "forb_pact",
		"Trades 15% HP for +55% ATK and reckless risk for 10s.", "Abyssal Pact", "+80% ATK surge with restored shield buffer.", false, 18)
	c["soul_siphon"] = _e("Soul Siphon", "Forbidden", 2, Color(0.74, 0.22, 0.48), "arcane", 20.0, 7.5, 2.4, 6.0, 12.0, "forb_lifesteal",
		"Drains life from enemies ahead, healing HP per target struck.", "Soul Harvest", "High-leech wave restoring HP and Light per foe.", false, 16)
	c["eclipse_collapse"] = _e("Eclipse Collapse", "Forbidden", 2, Color(0.46, 0.16, 0.52), "arcane", 24.0, 9.0, 3.2, 8.0, 10.0, "forb_implosion",
		"Pays 12% HP to pull foes inward into a crushing implosion.", "Black Horizon", "Violent gravity crush followed by delayed abyssal pop.", false, 18)
	c["cinder_oath"] = _e("Cinder Oath", "Forbidden", 1, Color(0.95, 0.24, 0.18), "ember", 18.0, 12.0, 0.0, 0.0, 0.0, "forb_cinder_oath",
		"Burns 12% HP to empower spells by +60% for 8s.", "Ashen Sovereign", "+85% spell power and blazing weapon aura.", false, 18)
	c["void_leech"] = _e("Void Leech", "Forbidden", 2, Color(0.58, 0.18, 0.64), "arcane", 22.0, 11.0, 1.6, 6.5, 0.0, "forb_lifesteal",
		"Unleashes a draining vortex siphoning HP and Light.", "Abyssal Drain", "Sustained leech pulse sustaining caster in crowds.", false, 20)
	c["shattered_hourglass"] = _e("Shattered Hourglass", "Forbidden", 2, Color(0.8, 0.28, 0.68), "arcane", 22.0, 18.0, 0.0, 0.0, 0.0, "forb_reset_cd",
		"Pays 15% HP to immediately reset other Wander cooldowns.", "Paradox Rupture", "Resets all other cooldowns and refunds 20 Light.", false, 22)
	c["black_thorn_crown"] = _e("Black Thorn Crown", "Forbidden", 0, Color(0.52, 0.22, 0.44), "verdant", 18.0, 10.0, 2.2, 5.5, 0.0, "forb_thorns",
		"Pays 10% HP to erupt lethal dark briars around you.", "Crown of Night", "Double dark-thorn ring draining HP from foes to caster.", false, 18)
	c["dusk_cataclysm"] = _e("Dusk Cataclysm", "Forbidden", 2, Color(0.62, 0.16, 0.46), "arcane", 28.0, 11.0, 4.2, 7.5, 0.0, "forb_hp_burst",
		"Pays 16% HP for a devastating abyssal explosion.", "Nightfall Ruin", "Colossal 5.2x cataclysm staggering all nearby threats.", false, 22)
	c["oblivion_gaze"] = _e("Oblivion Gaze", "Forbidden", 2, Color(0.72, 0.18, 0.56), "arcane", 20.0, 7.0, 3.6, 2.0, 24.0, "forb_execute",
		"Pays 10% HP to execute weakened enemies for bonus damage.", "Final Judgment", "Deals massive amplified execution damage below 50% HP.", false, 20)
	c["ash_requiem"] = _e("Ash Requiem", "Forbidden", 1, Color(0.88, 0.26, 0.24), "ember", 22.0, 10.0, 2.8, 6.5, 0.0, "forb_hp_burst",
		"Pays HP and stamina to loose three consecutive shockwaves.", "Requiem of Embers", "Triple cinder shockwave healing on multi-target hits.", false, 20)
	c["pale_martyrdom"] = _e("Pale Martyrdom", "Forbidden", 2, Color(0.86, 0.72, 0.92), "radiant", 16.0, 10.0, 3.0, 7.0, 0.0, "forb_shield_blast",
		"Detonates active shield + 10% HP into a shattering nova.", "Radiant Sacrifice", "Turns shields into colossal blast and restores Light.", false, 22)
	c["last_eclipse"] = _e("Last Eclipse", "Forbidden", 2, Color(0.84, 0.2, 0.52), "arcane", 35.0, 14.0, 5.0, 9.0, 0.0, "forb_hp_burst",
		"Sacrifices 20% HP to call down colossal eclipse devastation.", "Eclipse of the Last Star", "Ultimate forbidden cataclysm draining life back on hit.", false, 28)

	return c
