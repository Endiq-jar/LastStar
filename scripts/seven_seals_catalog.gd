extends RefCounted
## The Seven Seals: The World Beyond the Dungeons
## Master narrative and content catalog defining:
## - 6 Story Arcs (Arcs I to VI)
## - 15 Authored Main Quests
## - 65 Authored Regional Side Quests across 7 World Regions
## - 7 Playable World Regions
## - 7 Expansion Dungeons and Multi-Phase Bosses
## - 7 Advanced Magic Disciplines (Astral, Void, Chrono, Genesis, Inferno, Tempest, Aether)
## - Expansion Companions, Protectors, and Antagonists

const ARCS := [
	{
		"index": 1,
		"id": "arc_1",
		"tag": "ARC I",
		"title": "The Crimson Arrival",
		"desc": "The Keeper has fallen, the anchors have crumbled, and the sky has turned crimson. Vorath descends upon Astra as the Seven Seals fracture.",
		"quests": ["main_01", "main_02", "main_03"]
	},
	{
		"index": 2,
		"id": "arc_2",
		"tag": "ARC II",
		"title": "The Academy of Seven Stars",
		"desc": "Beyond the dimensional rift lies Aurelion, the grand floating bastion of magicians. Study the forbidden disciplines to counter the void.",
		"quests": ["main_04", "main_05", "main_06"]
	},
	{
		"index": 3,
		"id": "arc_3",
		"tag": "ARC III",
		"title": "The Seven Broken Kingdoms",
		"desc": "The rift has shaken the foundations of Shinkai, Tianlong, and Nivara. Unite the fractured realms before the dominion consumes them.",
		"quests": ["main_07", "main_08", "main_09"]
	},
	{
		"index": 4,
		"id": "arc_4",
		"tag": "ARC IV",
		"title": "The Truth Behind the Protectors",
		"desc": "Uncover the secret records of the Seven Legendary Protectors who sacrificed another civilization to preserve Astra.",
		"quests": ["main_10", "main_11", "main_12"]
	},
	{
		"index": 5,
		"id": "arc_5",
		"tag": "ARC V",
		"title": "The War Beyond the Stars",
		"desc": "Cross the great barrier into Elyndor to confront Emperor Caelthar Veyr and the Exiled Dominion's vanguard.",
		"quests": ["main_13", "main_14"]
	},
	{
		"index": 6,
		"id": "arc_6",
		"tag": "ARC VI",
		"title": "The Last Star",
		"desc": "Descend into the Origin Realm to face Noctis, decide the fate of both worlds, and reignite the Origin Star.",
		"quests": ["main_15"]
	}
]

const MAIN_QUESTS := [
	{
		"id": "main_01",
		"arc_index": 1,
		"title": "The World After Silence",
		"brief": "The Last Seal has collapsed and the sky has turned crimson. Ascend to the surface and witness the world's awakening.",
		"objective": "Escape the crumbling final dungeon and reach the surface of Astra.",
		"npc": "Ilyra",
		"stages": [
			{"stage": 0, "desc": "Escape the crumbling Hollow chamber before it collapses completely."},
			{"stage": 1, "desc": "Reach the open surface and survey the blood-red sky."},
			{"stage": 2, "desc": "Confront the manifestation of the Wander Chronicles."}
		],
		"reward_text": "300 Starlight, 1000 Coins, Wander Codex: Void Attunement"
	},
	{
		"id": "main_02",
		"arc_index": 1,
		"title": "A Book Without a Beginning",
		"brief": "A golden, rune-inscribed tome hovers above the ruins of the Seal. Listen to the truth of the Seven Protectors.",
		"objective": "Interact with the floating Wander Chronicles and read its ancient decree.",
		"npc": "Wander Chronicles",
		"stages": [
			{"stage": 0, "desc": "Approach the floating Wander Chronicles above the ruined seal."},
			{"stage": 1, "desc": "Decipher the seven golden glyphs of the ancient protectors."},
			{"stage": 2, "desc": "Brace for the descending celestial shadow."}
		],
		"reward_text": "Wander Chronicles unlocked in Archive, 500 Starlight"
	},
	{
		"id": "main_03",
		"arc_index": 1,
		"title": "When the Sky Opened",
		"brief": "Vorath, the Null Sovereign, descends through the crimson rift. Stand your ground against the world-eater.",
		"objective": "Defeat Vorath, the Null Sovereign in four combat phases.",
		"npc": "Vorath",
		"stages": [
			{"stage": 0, "desc": "Phase 1: Shatter Vorath's void armor and evade null spikes."},
			{"stage": 1, "desc": "Phase 2: Disrupt the cosmic gravitational pull and cleanse null sentinels."},
			{"stage": 2, "desc": "Phase 3: Dodge the dimensional collapse laser sweeps and destroy the null core."},
			{"stage": 3, "desc": "Phase 4: Strike the exposed sovereign core and listen to its dying revelation."}
		],
		"reward_text": "Null Sovereign Echo (5★), Void Resonance unlocked, 2500 Coins"
	},
	{
		"id": "main_04",
		"arc_index": 2,
		"title": "The Last Light of Humanity",
		"brief": "Vorath's fall opened spatial gateways across Astra. Strange human magicians clad in celestial silver have appeared.",
		"objective": "Investigate the newly opened portal near Ashvale and speak with Lyra Valestine.",
		"npc": "Lyra Valestine",
		"stages": [
			{"stage": 0, "desc": "Approach the celestial gateway pulsating outside Ashvale."},
			{"stage": 1, "desc": "Defeat the rogue dimensional beasts emerging from the portal."},
			{"stage": 2, "desc": "Parley with the envoy from Aurelion, Lyra Valestine."}
		],
		"reward_text": "Companion Unlocked: Lyra Valestine (Astral/Mage), 800 Coins"
	},
	{
		"id": "main_05",
		"arc_index": 2,
		"title": "The Other Side of the Gate",
		"brief": "Step through the dimensional portal into Aurelion, the floating academy city of magicians.",
		"objective": "Traverse the celestial rift into Aurelion.",
		"npc": "Eldric Voss",
		"stages": [
			{"stage": 0, "desc": "Step through the celestial gate to Aurelion."},
			{"stage": 1, "desc": "Walk the starry promenades to the Grand Archon Hall."},
			{"stage": 2, "desc": "Present the Starbearer's mark to Dean Eldric Voss."}
		],
		"reward_text": "Aurelion Fast Travel unlocked, Astral Discipline unlocked"
	},
	{
		"id": "main_06",
		"arc_index": 2,
		"title": "An Enemy's Mercy",
		"brief": "A raid from the Exiled Dominion strikes the academy's outer perimeter. Defend the students and capture their commander.",
		"objective": "Repel the Dominion vanguard attacking Aurelion's gates.",
		"npc": "Riven Ashcroft",
		"stages": [
			{"stage": 0, "desc": "Defend the Grand Library entrance from dominion vanguard."},
			{"stage": 1, "desc": "Defeat vanguard commander Riven Ashcroft in single combat."},
			{"stage": 2, "desc": "Choose to spare Riven and uncover the Dominion's plight."}
		],
		"reward_text": "Companion Unlocked: Riven Ashcroft, Dominion Greatsword"
	},
	{
		"id": "main_07",
		"arc_index": 3,
		"title": "The City of Seven Stars",
		"brief": "The continental barriers are fracturing. Travel to Shinkai, the realm of eternal cherry blossoms and shrines.",
		"objective": "Journey to Shinkai and speak with Shrine Maiden Elyssia Moonveil.",
		"npc": "Elyssia Moonveil",
		"stages": [
			{"stage": 0, "desc": "Take the dimensional ferry to the shores of Shinkai."},
			{"stage": 1, "desc": "Cleanse the corrupt spirit blossoms around the Sacred Mirror."},
			{"stage": 2, "desc": "Receive Elyssia's pledge to restore the Lunar Seal."}
		],
		"reward_text": "Companion Unlocked: Elyssia Moonveil, Chrono Magic unlocked"
	},
	{
		"id": "main_08",
		"arc_index": 3,
		"title": "The Forgotten Examination",
		"brief": "Tianlong's Jade Dragon Mountain is trembling as magma and lightning swirl around its peaks.",
		"objective": "Climb Tianlong Mountain and awaken the sleeping elemental dragon.",
		"npc": "Master Jin",
		"stages": [
			{"stage": 0, "desc": "Ascend the Cloud Stairs of Tianlong."},
			{"stage": 1, "desc": "Ring the Three Bronze Bells in harmonic cadence."},
			{"stage": 2, "desc": "Receive the blessing of the Jade Dragon."}
		],
		"reward_text": "Genesis Discipline unlocked, +40 Permanent Base ATK"
	},
	{
		"id": "main_09",
		"arc_index": 3,
		"title": "The First Protector's Memory",
		"brief": "Nivara's frozen waste holds the tomb of Aetherion, the First Protector of humanity.",
		"objective": "Explore the Frozen Hourglass dungeon in Nivara and recover Aetherion's memory.",
		"npc": "Chronos Wraith",
		"stages": [
			{"stage": 0, "desc": "Enter the Frozen Hourglass dungeon in Nivara."},
			{"stage": 1, "desc": "Solve the chronological ice prism puzzles."},
			{"stage": 2, "desc": "Defeat the Chronos Wraith and absorb Aetherion's legacy."}
		],
		"reward_text": "Aetherion's Chrono Feather, 1500 Starlight"
	},
	{
		"id": "main_10",
		"arc_index": 4,
		"title": "Seven Kingdoms, One War",
		"brief": "Assemble the council of representatives in Aurelion to forge an alliance between Astra and the Magicians.",
		"objective": "Convene the Council of Seven Stars in the Grand Conclave.",
		"npc": "Eldric Voss",
		"stages": [
			{"stage": 0, "desc": "Deliver the summons to delegates in Shinkai, Tianlong, and Nivara."},
			{"stage": 1, "desc": "Address the Conclave and reveal the true purpose of the ancient seals."},
			{"stage": 2, "desc": "Repel the assassin sent by the Exiled Dominion."}
		],
		"reward_text": "Grand Alliance Banner, 2000 Coins, 500 Starlight"
	},
	{
		"id": "main_11",
		"arc_index": 4,
		"title": "The Prince Without a Crown",
		"brief": "Darius Ignis, the outcast prince of Elyndor, offers to guide you through the impenetrable Great Barrier.",
		"objective": "Meet Darius at the border outpost and find the secret conduit.",
		"npc": "Darius Ignis",
		"stages": [
			{"stage": 0, "desc": "Meet Darius at the scorched border of the Great Barrier."},
			{"stage": 1, "desc": "Infiltrate the Imperial Power Conduit."},
			{"stage": 2, "desc": "Disable the barrier's outer dampener field."}
		],
		"reward_text": "Companion Unlocked: Darius Ignis (Inferno), Barrier Access"
	},
	{
		"id": "main_12",
		"arc_index": 4,
		"title": "The Truth Beneath the Barrier",
		"brief": "Deep within the Worldroot Depths lies the horrific secret: the barrier sustains Astra by drawing life from Elyndor.",
		"objective": "Explore the Worldroot Depths and confront the Thorn King.",
		"npc": "Thorn King",
		"stages": [
			{"stage": 0, "desc": "Descend into the roots beneath the dimensional threshold."},
			{"stage": 1, "desc": "Examine the soul siphon feeding Astra's barrier."},
			{"stage": 2, "desc": "Defeat the Thorn King and make the fateful choice: sever or recalibrate."}
		],
		"reward_text": "Genesis Seed (5★), +200 Max HP, 1000 Starlight"
	},
	{
		"id": "main_13",
		"arc_index": 5,
		"title": "The Betrayal of the Seventh",
		"brief": "Noctis, the Seventh Protector, was never dead. He has allied with Emperor Caelthar to shatter the Origin Star.",
		"objective": "Infiltrate the Imperial Abyss and confront General Vael Zorath.",
		"npc": "Vael Zorath",
		"stages": [
			{"stage": 0, "desc": "Breach the imperial fortress gates of Elyndor."},
			{"stage": 1, "desc": "Overcome the elite legion of null knights."},
			{"stage": 2, "desc": "Defeat General Vael Zorath and secure the path to the capital."}
		],
		"reward_text": "Imperial Abyss Cleared, Tempest Discipline unlocked"
	},
	{
		"id": "main_14",
		"arc_index": 5,
		"title": "The Empire Beyond Stars",
		"brief": "Confront Emperor Caelthar Veyr in the capital of Elyndor as the skies begin to collapse.",
		"objective": "March on the Imperial Palace and challenge Emperor Caelthar.",
		"npc": "Emperor Caelthar",
		"stages": [
			{"stage": 0, "desc": "Advance through the burning streets of Elyndor's capital."},
			{"stage": 1, "desc": "Engage Emperor Caelthar Veyr atop the Spire of Heaven."},
			{"stage": 2, "desc": "Witness Noctis taking the emperor's power and descending to the Origin Realm."}
		],
		"reward_text": "Emperor's Regalia, Origin Gateway unlocked, 3000 Coins"
	},
	{
		"id": "main_15",
		"arc_index": 6,
		"title": "The Last Star",
		"brief": "The final battle for all reality. Enter the Origin Realm, defeat Noctis and the resurrected Null Sovereign, and decide the fate of both worlds.",
		"objective": "Enter the Origin Sanctuary, defeat the final manifestation, and choose your ending.",
		"npc": "Noctis",
		"stages": [
			{"stage": 0, "desc": "Traverse the shattered crystalline bridge of the Origin Realm."},
			{"stage": 1, "desc": "Defeat Noctis in his ascended celestial form."},
			{"stage": 2, "desc": "Purge the ultimate Null Sovereign entity."},
			{"stage": 3, "desc": "Choose the Ultimate Fate: Unite Worlds, Renew Astra, or Transcend Reality."}
		],
		"reward_text": "The Last Star Achieved, True Ending unlocked, Infinite Mastery"
	}
]

const SIDE_QUESTS := [
	# --- FALLEN FRONTIER (Quests 01-10) ---
	{"id": "ff_sq_01", "region": "Fallen Frontier", "num": 1, "title": "The Boy Who Waited", "archetype": "rescue", "npc": "Toby", "brief": "A young boy waits near the shattered outpost for a father who never returned from the Hollow.", "objective": "Find Toby's father's compass inside the frontier ruins and comfort the boy.", "reward": "Item: Starlight Locket, +15 Max HP"},
	{"id": "ff_sq_02", "region": "Fallen Frontier", "num": 2, "title": "A Letter Never Delivered", "archetype": "delivery", "npc": "Captain Darren", "brief": "An old courier bag was found beneath fallen masonry, containing an unsent letter to Ashvale.", "objective": "Deliver the letter to the elderly weaver in Ashvale.", "reward": "50 Coins, 20 Starlight"},
	{"id": "ff_sq_03", "region": "Fallen Frontier", "num": 3, "title": "The Last Meal at Home", "archetype": "collect", "npc": "Martha", "brief": "A refugee family fled in haste and left behind their family cooking pot and heirloom spices.", "objective": "Retrieve the cooking supplies from the overrun farmstead.", "reward": "Potions x3, +2 Base ATK"},
	{"id": "ff_sq_04", "region": "Fallen Frontier", "num": 4, "title": "Missing at Sunset", "archetype": "hunt", "npc": "Sentry Jack", "brief": "Scouts reported shadows moving along the red horizon after the collapse.", "objective": "Hunt down 4 Crimson Prowlers threatening the watchpost.", "reward": "75 Coins, 30 Starlight"},
	{"id": "ff_sq_05", "region": "Fallen Frontier", "num": 5, "title": "The Knight's Broken Promise", "archetype": "investigation", "npc": "Sir Raymond", "brief": "A knight swore to protect the frontier beacon. The beacon is dark and Raymond's shield lies broken.", "objective": "Investigate Raymond's last stand and rekindle the beacon fire.", "reward": "Raymond's Shield Crest, +10 DEF"},
	{"id": "ff_sq_06", "region": "Fallen Frontier", "num": 6, "title": "A Village Without Shadows", "archetype": "puzzle", "npc": "Old Luke", "brief": "An eerie anomaly causes the ruined village huts to cast no shadows under the red sky.", "objective": "Align the 3 light prism sundials to restore proper natural shadows.", "reward": "Wander Mastery +1 Lv, 40 Starlight"},
	{"id": "ff_sq_07", "region": "Fallen Frontier", "num": 7, "title": "The Merchant of Ashes", "archetype": "escort", "npc": "Garrick", "brief": "An eccentric merchant insists on hauling salvaged relics through monster territory.", "objective": "Escort Garrick's pack lizard safely to the frontier redoubt.", "reward": "Rare Gemstone, 120 Coins"},
	{"id": "ff_sq_08", "region": "Fallen Frontier", "num": 8, "title": "Three Names on a Grave", "archetype": "investigation", "npc": "Sister Claire", "brief": "Three fallen sentinels share a makeshift grave. Trace their family names for the register.", "objective": "Inspect the dog tags around the boundary stones and report to Claire.", "reward": "50 Starlight, +18 Max HP"},
	{"id": "ff_sq_09", "region": "Fallen Frontier", "num": 9, "title": "The Little Guardian", "archetype": "rescue", "npc": "Pip", "brief": "A domesticated mechanical sentinel is cornered by void wolves.", "objective": "Defeat the wolves and repair the mechanical companion.", "reward": "Mechanical Core, Companion EXP +500"},
	{"id": "ff_sq_10", "region": "Fallen Frontier", "num": 10, "title": "Before the Red Sky Returns", "archetype": "clear", "npc": "Commander Vane", "brief": "A massive crimson rift threatens to overwhelm the remaining frontier bastion.", "objective": "Cleanse the Crimson Rift and slay the Rift Behemoth.", "reward": "Crimson Core (4★), 200 Coins, 100 Starlight"},

	# --- AURELION (Quests 11-20) ---
	{"id": "aur_sq_11", "region": "Aurelion", "num": 11, "title": "The Student Who Failed", "archetype": "dialogue", "npc": "Lucas", "brief": "A student failed his final celestial evocation exam and fears expulsion.", "objective": "Tutor Lucas in stellar mana circulation and help him pass the retake.", "reward": "Spellbook: Starlight Dart, 50 Starlight"},
	{"id": "aur_sq_12", "region": "Aurelion", "num": 12, "title": "Forbidden Spell No. 17", "archetype": "puzzle", "npc": "Archivist Sonya", "brief": "A dangerous forbidden incantation leaked from the restricted archives.", "objective": "Solve the arcane cipher wheel to seal the dangerous parchment.", "reward": "Astral Mana Fragment, +3 ATK"},
	{"id": "aur_sq_13", "region": "Aurelion", "num": 13, "title": "The Library That Moves", "archetype": "investigation", "npc": "Professor Vance", "brief": "The academy's floating bookshelves have rearranged themselves into an infinite labyrinth.", "objective": "Navigate the shifting shelves and recover the lost Atlas of Dimensions.", "reward": "Atlas Map Token, 60 Starlight"},
	{"id": "aur_sq_14", "region": "Aurelion", "num": 14, "title": "A Rival's Challenge", "archetype": "combat", "npc": "Kaelen", "brief": "The top battle mage of the graduating class demands a duel in the amphitheater.", "objective": "Defeat Kaelen in a non-lethal magic duel.", "reward": "Duelist's Cape, 150 Coins"},
	{"id": "aur_sq_15", "region": "Aurelion", "num": 15, "title": "The Missing Professor", "archetype": "rescue", "npc": "Dean Eldric", "brief": "Professor Theresa went to investigate a dimensional fluctuation and vanished.", "objective": "Locate Theresa trapped in a time-bubble and dispel the temporal stasis.", "reward": "Chrono Shard, 80 Starlight"},
	{"id": "aur_sq_16", "region": "Aurelion", "num": 16, "title": "The Secret of the Empty Classroom", "archetype": "investigation", "npc": "Ghost of Mary", "brief": "A spectral voice echoes from Classroom 4B every midnight.", "objective": "Uncover the thirty-year-old memory crystal hidden under the floorboards.", "reward": "Memory Echo: The Class of Stars, +25 Max HP"},
	{"id": "aur_sq_17", "region": "Aurelion", "num": 17, "title": "The Last Examination", "archetype": "puzzle", "npc": "Examiner Thorne", "brief": "Participate in the legendary Seven Stars trial of wisdom, reflex, and mana management.", "objective": "Complete the 3 trial chambers within the time limit.", "reward": "Scholar's Ring (+8% Energy Recharge), 100 Starlight"},
	{"id": "aur_sq_18", "region": "Aurelion", "num": 18, "title": "A Spell Without a Gift", "archetype": "dialogue", "npc": "Nora", "brief": "A student born without innate magic is trying to forge an artificial spell matrix.", "objective": "Gather raw celestial quartz to power Nora's mechanical wand.", "reward": "Artificer's Prism, 120 Coins"},
	{"id": "aur_sq_19", "region": "Aurelion", "num": 19, "title": "The Academy's Dark Basement", "archetype": "clear", "npc": "Janitor Boris", "brief": "Escaped alchemical oozes have infested the academy substructure.", "objective": "Purge the basement vaults and eliminate the Prime Slime.", "reward": "Slime Core (4★), 200 Coins"},
	{"id": "aur_sq_20", "region": "Aurelion", "num": 20, "title": "A Promise Under Seven Stars", "archetype": "dialogue", "npc": "Lyra Valestine", "brief": "Lyra reflects on why she left her family in Elyndor to study in the sky.", "objective": "Join Lyra at the Starview Spire and share a quiet moment.", "reward": "Companion Bond +2 (Lyra), Lyra's Pendant"},

	# --- SHINKAI (Quests 21-29) ---
	{"id": "shi_sq_21", "region": "Shinkai", "num": 21, "title": "Petals in the Rain", "archetype": "collect", "npc": "Hana", "brief": "Ceremonial blue lotus blossoms must be gathered during the rain for the ancestral shrine.", "objective": "Collect 5 Rain-Kissed Lotuses along the misty lakeshore.", "reward": "Lotus Tea, +20 Max HP"},
	{"id": "shi_sq_22", "region": "Shinkai", "num": 22, "title": "The Shrine's Silent Bell", "archetype": "repair", "npc": "Priestess Kazue", "brief": "The ancient bronze bell has lost its spiritual chime due to void corrosion.", "objective": "Cleanse the bell clapper using purified spring water.", "reward": "Shrine Talisman, 60 Starlight"},
	{"id": "shi_sq_23", "region": "Shinkai", "num": 23, "title": "The Fox Who Remembered", "archetype": "escort", "npc": "Kitsune Ren", "brief": "A golden three-tailed spirit fox guides you toward an overgrown ancestral torii gate.", "objective": "Follow the fox through the bamboo groves safely.", "reward": "Fox Spirit Bell, +4 Base ATK"},
	{"id": "shi_sq_24", "region": "Shinkai", "num": 24, "title": "A Sword Beneath the Lake", "archetype": "puzzle", "npc": "Old Swordsmith", "brief": "A legendary katana rests beneath the mirror lake, protected by water pillars.", "objective": "Lower the 3 water gates in the correct elemental order.", "reward": "Weapon: Muramasa Blade (4★)"},
	{"id": "shi_sq_25", "region": "Shinkai", "num": 25, "title": "The Daughter of the Moon", "archetype": "dialogue", "npc": "Elyssia Moonveil", "brief": "Elyssia reveals the burden of her lineage as the guardian of the Lunar Mirror.", "objective": "Accompany Elyssia to the Moon Pavilion for the evening prayer.", "reward": "Companion Bond +2 (Elyssia), 80 Starlight"},
	{"id": "shi_sq_26", "region": "Shinkai", "num": 26, "title": "The Village Festival", "archetype": "defense", "npc": "Village Chief Kenji", "brief": "Void shadows threaten to disrupt the annual Tanabata lantern release.", "objective": "Defend the floating lanterns from 3 waves of shadow bats.", "reward": "Festival Kimono Cosmetic, 250 Coins"},
	{"id": "shi_sq_27", "region": "Shinkai", "num": 27, "title": "The Forgotten Samurai", "archetype": "combat", "npc": "Ghost of Kojiro", "brief": "A wandering warrior's spirit cannot rest until he has fought a worthy swordsman.", "objective": "Defeat Kojiro in an honorable sword duel on the bridge.", "reward": "Samurai Crest, 100 Starlight"},
	{"id": "shi_sq_28", "region": "Shinkai", "num": 28, "title": "The Red Thread", "archetype": "investigation", "npc": "Yuki", "brief": "A mythical red thread of fate has appeared tied around the sacred camphor tree.", "objective": "Trace the thread across the village to uncover the lovers' lost vow.", "reward": "Thread of Destiny Token, +30 Max HP"},
	{"id": "shi_sq_29", "region": "Shinkai", "num": 29, "title": "A Thousand Falling Petals", "archetype": "clear", "npc": "Priestess Kazue", "brief": "The ancient Cherry Tree of Eternity is withering under a void blight parasite.", "objective": "Ascend the Great Tree and purge the Corrupted Blossom Queen.", "reward": "Cherry Sovereign Echo (4★), 200 Starlight"},

	# --- TIANLONG (Quests 30-38) ---
	{"id": "tl_sq_30", "region": "Tianlong", "num": 30, "title": "The Jade Dragon's Egg", "archetype": "rescue", "npc": "Elder Bai", "brief": "Poachers from the outer rifts stole an unhatched emerald dragon egg.", "objective": "Track the poachers to the dragon ridge and recover the egg intact.", "reward": "Dragon Scale Charm, +5 Base ATK"},
	{"id": "tl_sq_31", "region": "Tianlong", "num": 31, "title": "The Mountain That Breathes", "archetype": "puzzle", "npc": "Geomancer Tao", "brief": "Geothermal steam vents on the volcanic slopes are pulsing in irregular rhythms.", "objective": "Adjust the 4 brass dragon spouts to balance the mountain's qi.", "reward": "Genesis Mana Node, 70 Starlight"},
	{"id": "tl_sq_32", "region": "Tianlong", "num": 32, "title": "The Last Tea Ceremony", "archetype": "dialogue", "npc": "Master Jin", "brief": "Master Jin wishes to brew one final pot of Cloud Mist Tea before the storm strikes.", "objective": "Boil mountain spring water and listen to Jin's tales of the First War.", "reward": "Celestial Tea Flask, +10% Stamina Regen"},
	{"id": "tl_sq_33", "region": "Tianlong", "num": 33, "title": "The Merchant's Debt", "archetype": "delivery", "npc": "Fat Merchant Chen", "brief": "Chen owes valuable silk bolts to the mountain monastery.", "objective": "Transport the silk bales through the windy gorge without taking heavy damage.", "reward": "300 Coins, 50 Starlight"},
	{"id": "tl_sq_34", "region": "Tianlong", "num": 34, "title": "The Bridge Between Brothers", "archetype": "investigation", "npc": "Brother Zhang", "brief": "Two brothers built opposite halves of the grand gorge bridge, then quarreled for decades.", "objective": "Mediate the feud and help them fasten the central golden keystone.", "reward": "Keystone of Unity, +35 Max HP"},
	{"id": "tl_sq_35", "region": "Tianlong", "num": 35, "title": "A Thousand-Year Promise", "archetype": "investigation", "npc": "Stone Tablet", "brief": "An inscription carved by the Dragon Sovereign a millennium ago remains unread.", "objective": "Transcribe the dragon script using inkstone rubbings.", "reward": "Dragon Roar Technique, 80 Starlight"},
	{"id": "tl_sq_36", "region": "Tianlong", "num": 36, "title": "The Temple of Empty Prayers", "archetype": "clear", "npc": "Monk Wu", "brief": "Demons of the outer dark have desecrated the Thousand-Statue Temple.", "objective": "Cleanse the temple pavilions and banish the Asura demon.", "reward": "Asura's Fist Weapon (4★), 100 Starlight"},
	{"id": "tl_sq_37", "region": "Tianlong", "num": 37, "title": "The Guardian's Apprentice", "archetype": "combat", "npc": "Xiao Long", "brief": "A young martial artist wants to test his dragon-palm style against your sword.", "objective": "Spar with Xiao Long and teach him the virtue of restraint.", "reward": "Dragon Palm Scroll, 150 Coins"},
	{"id": "tl_sq_38", "region": "Tianlong", "num": 38, "title": "The Dragon Beneath the Clouds", "archetype": "hunt", "npc": "Elder Bai", "brief": "A corrupted thunder drake is nesting in the storm clouds above the monastery.", "objective": "Slay the Thunder Drake atop the highest peak.", "reward": "Thunder Drake Horn (4★), 250 Starlight"},

	# --- NIVARA (Quests 39-46) ---
	{"id": "niv_sq_39", "region": "Nivara", "num": 39, "title": "Footprints in the Snow", "archetype": "investigation", "npc": "Hunter Bjorn", "brief": "Giant claw tracks lead into the frozen ravine where no beast should survive.", "objective": "Follow the trail through the blizzard to the hidden ice cave.", "reward": "Frostbite Pelt, +20 Max HP"},
	{"id": "niv_sq_40", "region": "Nivara", "num": 40, "title": "The Frozen Wedding", "archetype": "investigation", "npc": "Astrid", "brief": "Fifty years ago, a wedding party was trapped in a sudden avalanche.", "objective": "Recover the silver wedding band from the glacier shelf.", "reward": "Silver Vow Ring, 60 Starlight"},
	{"id": "niv_sq_41", "region": "Nivara", "num": 41, "title": "The Girl in the Ice", "archetype": "rescue", "npc": "Freya", "brief": "A young mage froze herself in permafrost to survive the Silence.", "objective": "Carefully melt the ice casing using controlled Pyro magic.", "reward": "Permafrost Crystal, 80 Starlight"},
	{"id": "niv_sq_42", "region": "Nivara", "num": 42, "title": "The Warmest Winter", "archetype": "collect", "npc": "Grandma Olga", "brief": "The village children are shivering as the blizzard intensifies.", "objective": "Gather 6 Fire-Moss tufts from the hot springs.", "reward": "Thermal Cloak, +15 DEF"},
	{"id": "niv_sq_43", "region": "Nivara", "num": 43, "title": "The Lost Expedition", "archetype": "rescue", "npc": "Cartographer Sven", "brief": "A royal survey team lost their way in the Whiteout Pass.", "objective": "Signal the survivors using flares and guide them to safety.", "reward": "Survey Map of Nivara, 180 Coins"},
	{"id": "niv_sq_44", "region": "Nivara", "num": 44, "title": "A Voice Beneath the Glacier", "archetype": "puzzle", "npc": "Ice Whisper", "brief": "Subterranean acoustic rifts create melodic singing beneath the glacier.", "objective": "Harmonize your Wander magic with the three singing ice spires.", "reward": "Glacial Harmony Melody, 90 Starlight"},
	{"id": "niv_sq_45", "region": "Nivara", "num": 45, "title": "The Clock That Stopped", "archetype": "repair", "npc": "Clockmaker Hans", "brief": "The town's grand chronometer froze the exact second the First Silence hit.", "objective": "Replace the shattered brass escapement gear and wind the springs.", "reward": "Chrono Cog, Chrono Mastery +1 Lv"},
	{"id": "niv_sq_46", "region": "Nivara", "num": 46, "title": "The Last Fire of Nivara", "archetype": "defense", "npc": "Chieftain Torstein", "brief": "Frost wraiths assault the central hearth bonfire during the longest night.", "objective": "Protect the eternal flame from 4 waves of ice wraiths.", "reward": "Eternal Hearth Ember (5★), 200 Starlight"},

	# --- ELYNDOR (Quests 47-56) ---
	{"id": "ely_sq_47", "region": "Elyndor", "num": 47, "title": "A Kingdom That Was Stolen", "archetype": "dialogue", "npc": "Historian Malia", "brief": "Listen to the forgotten history of how Elyndor was severed from the prime world.", "objective": "Study the shattered marble reliefs in the ruined capital square.", "reward": "Elyndorian History Tome, 70 Starlight"},
	{"id": "ely_sq_48", "region": "Elyndor", "num": 48, "title": "The Enemy's Childhood", "archetype": "investigation", "npc": "Riven Ashcroft", "brief": "Riven returns to the abandoned orphanage where he grew up hungry during the barrier years.", "objective": "Recover Riven's wooden carving from the rubble.", "reward": "Companion Bond +2 (Riven), Riven's Memento"},
	{"id": "ely_sq_49", "region": "Elyndor", "num": 49, "title": "The Soldier Who Wanted Peace", "archetype": "rescue", "npc": "Deserter Eric", "brief": "An imperial soldier threw down his weapons and was condemned by the inquisition.", "objective": "Break Eric out of the imperial garrison dungeon.", "reward": "Imperial Prison Key, 100 Starlight"},
	{"id": "ely_sq_50", "region": "Elyndor", "num": 50, "title": "A Father's Last Command", "archetype": "delivery", "npc": "General Voss", "brief": "Eldric Voss receives a sealed letter left by his estranged father before his execution.", "objective": "Deliver the letter to Eldric and uncover his family's burden.", "reward": "Companion Bond +2 (Eldric), Voss Signet Ring"},
	{"id": "ely_sq_51", "region": "Elyndor", "num": 51, "title": "The Royal Family's Secret", "archetype": "puzzle", "npc": "Darius Ignis", "brief": "Darius knows of a secret royal chamber hidden inside the fortress fountain.", "objective": "Solve the royal crest light alignment puzzle.", "reward": "Royal Scepter Token, 120 Starlight"},
	{"id": "ely_sq_52", "region": "Elyndor", "num": 52, "title": "The City of Forgotten Names", "archetype": "investigation", "npc": "Nameless Beggar", "brief": "The lower city residents had their names stripped by imperial decree.", "objective": "Restore the ancestral registry book in the cathedral archives.", "reward": "Citizen's Medal, +40 Max HP"},
	{"id": "ely_sq_53", "region": "Elyndor", "num": 53, "title": "The Mage Without a Gift", "archetype": "dialogue", "npc": "Celia", "brief": "A girl in Elyndor was persecuted for being unable to cast imperial fire magic.", "objective": "Teach Celia how to channel the gentle light of Astra.", "reward": "Astra's Gift Seed, 80 Starlight"},
	{"id": "ely_sq_54", "region": "Elyndor", "num": 54, "title": "A Crown Made of Lies", "archetype": "combat", "npc": "Inquisitor Malachar", "brief": "The Emperor's high inquisitor ambushes you in the cathedral cloisters.", "objective": "Defeat Inquisitor Malachar in a deadly magic confrontation.", "reward": "Inquisitor's Mantle (4★), 250 Coins"},
	{"id": "ely_sq_55", "region": "Elyndor", "num": 55, "title": "The Last Train to the Capital", "archetype": "escort", "npc": "Conductor Paul", "brief": "The last mag-lev train carrying wounded refugees is trapped on a broken viaduct.", "objective": "Repair the rail conductor nodes while fighting off void flyers.", "reward": "Train Pass, 150 Starlight"},
	{"id": "ely_sq_56", "region": "Elyndor", "num": 56, "title": "Two Worlds, One Home", "archetype": "dialogue", "npc": "Mira Solenne", "brief": "Mira reflects on the shared suffering of both worlds and pledges reconciliation.", "objective": "Converse with Mira at the border overlook.", "reward": "Companion Bond +3 (Mira), +50 Max HP"},

	# --- ORIGIN REALM (Quests 57-65) ---
	{"id": "or_sq_57", "region": "Origin Realm", "num": 57, "title": "The Star That Fell Upward", "archetype": "puzzle", "npc": "Falling Star", "brief": "Inverted gravity pulls luminous star shards toward the ceiling of reality.", "objective": "Leap across inverted gravity platforms to catch the rising star.", "reward": "Ascendant Stardust, +6 Base ATK"},
	{"id": "or_sq_58", "region": "Origin Realm", "num": 58, "title": "Memories of the First World", "archetype": "investigation", "npc": "Echo of Genesis", "brief": "Glimpses of reality before the prime division float like glass prisms.", "objective": "Collect 3 Primordial Shards from the crystalline spires.", "reward": "Genesis Shard (5★), 100 Starlight"},
	{"id": "or_sq_59", "region": "Origin Realm", "num": 59, "title": "Seven Voices in the Dark", "archetype": "puzzle", "npc": "Choir of Voices", "brief": "The spiritual echoes of all seven protectors speak in dissonant harmonies.", "objective": "Tune the 7 resonance pillars until all voices sing in unison.", "reward": "Protector's Chorus Echo (5★), 150 Starlight"},
	{"id": "or_sq_60", "region": "Origin Realm", "num": 60, "title": "The Protector's Final Letter", "archetype": "investigation", "npc": "Noctis's Shadow", "brief": "A diary fragment left behind by Noctis before his fall into the abyss.", "objective": "Read Noctis's warning to the future Starbearer.", "reward": "Diary of Noctis, 120 Starlight"},
	{"id": "or_sq_61", "region": "Origin Realm", "num": 61, "title": "The Room Outside Time", "archetype": "puzzle", "npc": "Chronos Mirror", "brief": "A pocket dimension where time flows backward, freezing spells in mid-air.", "objective": "Manipulate time-frozen projectiles to strike three switches at once.", "reward": "Chrono Sphere (5★), 140 Starlight"},
	{"id": "or_sq_62", "region": "Origin Realm", "num": 62, "title": "The Name of the Null", "archetype": "combat", "npc": "Null Shadow", "brief": "A remnant avatar of Vorath challenges your resolve.", "objective": "Defeat the Null Shadow in single combat.", "reward": "Null Essence, +8 Base ATK"},
	{"id": "or_sq_63", "region": "Origin Realm", "num": 63, "title": "A Thousand Broken Futures", "archetype": "investigation", "npc": "Mirror of Fate", "brief": "Gaze into the mirror that shows timelines where the Silence consumed everything.", "objective": "Shatter the despair illusions and reaffirm your determination.", "reward": "Hope's Reflection, +60 Max HP"},
	{"id": "or_sq_64", "region": "Origin Realm", "num": 64, "title": "The Last Wish", "archetype": "collect", "npc": "Star Sprite", "brief": "The final dying wish of Astra's first child needs starlight to be fulfilled.", "objective": "Offer 100 Starlight to grant the ancient wish.", "reward": "Cosmic Wish Blessing (+15% Crit DMG), 500 Coins"},
	{"id": "or_sq_65", "region": "Origin Realm", "num": 65, "title": "When Tomorrow Begins", "archetype": "clear", "npc": "Avatar of the Star", "brief": "The core of the Origin Star is threatened by the final void singularity.", "objective": "Defend the Origin Star from the Singularity Leviathan.", "reward": "Crown of Astra (5★), 300 Starlight"}
]

const EXPANSION_DUNGEONS := [
	{
		"id": "dungeon_shattered_observatory",
		"name": "The Shattered Observatory",
		"region": "Aurelion",
		"boss_name": "Astral Warden",
		"element": "Astral",
		"desc": "A floating celestial laboratory where magicians studied the stars beyond Astra."
	},
	{
		"id": "dungeon_drowned_cathedral",
		"name": "The Drowned Cathedral",
		"region": "Shinkai",
		"boss_name": "Leviathan of Silence",
		"element": "Void",
		"desc": "A sunken sanctuary submerged beneath Shinkai's sacred mirror lake."
	},
	{
		"id": "dungeon_worldroot_depths",
		"name": "The Worldroot Depths",
		"region": "Fallen Frontier",
		"boss_name": "Thorn King",
		"element": "Genesis",
		"desc": "Colossal roots that link the life forces of Astra and Elyndor."
	},
	{
		"id": "dungeon_frozen_hourglass",
		"name": "The Frozen Hourglass",
		"region": "Nivara",
		"boss_name": "Chronos Wraith",
		"element": "Chrono",
		"desc": "A temporal temple frozen in perpetual blizzards where time flows backwards."
	},
	{
		"id": "dungeon_imperial_abyss",
		"name": "The Imperial Abyss",
		"region": "Elyndor",
		"boss_name": "Vael Zorath",
		"element": "Tempest",
		"desc": "The iron fortress dungeons where the Exiled Dominion forged their weapons."
	},
	{
		"id": "dungeon_null_cathedral",
		"name": "The Null Cathedral",
		"region": "Elyndor",
		"boss_name": "Eryndra",
		"element": "Inferno",
		"desc": "The dark cathedral where Emperor Caelthar conducted forbidden null rituals."
	},
	{
		"id": "dungeon_origin_sanctuary",
		"name": "The Origin Sanctuary",
		"region": "Origin Realm",
		"boss_name": "Null Sovereign",
		"element": "Aether",
		"desc": "The birthplace of magic where the Origin Star first crystallized."
	}
]

const MAGIC_DISCIPLINES := [
	{
		"id": "astral",
		"name": "Astral",
		"color": Color(0.45, 0.75, 1.0),
		"desc": "Harnesses pure starlight for precision piercing beams and orbital flares.",
		"spells": [
			{"id": "astral_lance", "name": "Astral Lance", "cost": 15.0, "power": 48.0, "range": 22.0, "type": "beam"},
			{"id": "stellar_nova", "name": "Stellar Nova", "cost": 30.0, "power": 85.0, "range": 12.0, "type": "aoe"},
			{"id": "starfall_orbit", "name": "Starfall Orbit", "cost": 25.0, "power": 35.0, "range": 6.0, "type": "orbit"}
		]
	},
	{
		"id": "void",
		"name": "Void",
		"color": Color(0.65, 0.25, 0.95),
		"desc": "Manipulates dimensional rifts to crush gravity and drain enemy vitality.",
		"spells": [
			{"id": "null_crush", "name": "Null Crush", "cost": 20.0, "power": 55.0, "range": 16.0, "type": "vortex"},
			{"id": "abyssal_step", "name": "Abyssal Step", "cost": 12.0, "power": 25.0, "range": 10.0, "type": "blink"},
			{"id": "event_horizon", "name": "Event Horizon", "cost": 45.0, "power": 120.0, "range": 18.0, "type": "ultimate"}
		]
	},
	{
		"id": "chrono",
		"name": "Chrono",
		"color": Color(0.95, 0.85, 0.35),
		"desc": "Bends time to slow enemy attacks, accelerate ally movement, and reverse damage.",
		"spells": [
			{"id": "temporal_anchor", "name": "Temporal Anchor", "cost": 18.0, "power": 30.0, "range": 14.0, "type": "slow"},
			{"id": "time_dilation", "name": "Time Dilation", "cost": 25.0, "power": 45.0, "range": 8.0, "type": "haste"},
			{"id": "rewind_pulse", "name": "Rewind Pulse", "cost": 35.0, "power": 60.0, "range": 10.0, "type": "heal"}
		]
	},
	{
		"id": "genesis",
		"name": "Genesis",
		"color": Color(0.35, 0.95, 0.55),
		"desc": "Summons living earthen brambles and restorative nature shields.",
		"spells": [
			{"id": "verdant_thorn", "name": "Verdant Thorn", "cost": 15.0, "power": 42.0, "range": 18.0, "type": "projectile"},
			{"id": "living_barrier", "name": "Living Barrier", "cost": 28.0, "power": 50.0, "range": 6.0, "type": "shield"},
			{"id": "earth_shatter", "name": "Earth Shatter", "cost": 38.0, "power": 95.0, "range": 14.0, "type": "burst"}
		]
	},
	{
		"id": "inferno",
		"name": "Inferno",
		"color": Color(1.0, 0.35, 0.15),
		"desc": "Incinerates targets with high-temperature volcanic fire and ignition waves.",
		"spells": [
			{"id": "solar_eruption", "name": "Solar Eruption", "cost": 18.0, "power": 52.0, "range": 16.0, "type": "explosion"},
			{"id": "flame_sweep", "name": "Flame Sweep", "cost": 22.0, "power": 65.0, "range": 8.0, "type": "cone"},
			{"id": "supernova_cataclysm", "name": "Cataclysm", "cost": 50.0, "power": 140.0, "range": 20.0, "type": "ultimate"}
		]
	},
	{
		"id": "tempest",
		"name": "Tempest",
		"color": Color(0.35, 0.65, 1.0),
		"desc": "Commands gale vortexes and arc lightning chains to stagger crowds.",
		"spells": [
			{"id": "arc_chain", "name": "Arc Chain", "cost": 16.0, "power": 46.0, "range": 20.0, "type": "chain"},
			{"id": "cyclone_burst", "name": "Cyclone Burst", "cost": 24.0, "power": 70.0, "range": 12.0, "type": "vortex"},
			{"id": "thunder_strike", "name": "Thunder Strike", "cost": 36.0, "power": 110.0, "range": 18.0, "type": "strike"}
		]
	},
	{
		"id": "aether",
		"name": "Aether",
		"color": Color(1.0, 0.95, 0.65),
		"desc": "The primordial element that fuses all disciplines into transcendent power.",
		"spells": [
			{"id": "aether_blade", "name": "Aether Blade", "cost": 20.0, "power": 60.0, "range": 15.0, "type": "slash"},
			{"id": "celestial_ward", "name": "Celestial Ward", "cost": 30.0, "power": 75.0, "range": 10.0, "type": "shield"},
			{"id": "origin_singularity", "name": "Origin Singularity", "cost": 60.0, "power": 160.0, "range": 24.0, "type": "ultimate"}
		]
	}
]

const EXPANSION_COMPANIONS := [
	{
		"id": "lyra",
		"name": "Lyra Valestine",
		"title": "Archon of Starlight",
		"region": "Aurelion",
		"element": "Astral",
		"weapon": "catalyst",
		"role": "Ranged DPS / Battery",
		"desc": "A brilliant young scholar from the floating academy who seeks to mend the rift.",
		"max_hp": 980.0,
		"attack": 52.0,
		"skill": "Starlight Cascade",
		"burst": "Supernova Flare"
	},
	{
		"id": "elyssia",
		"name": "Elyssia Moonveil",
		"title": "Shrine Maiden of the Moon",
		"region": "Shinkai",
		"element": "Chrono",
		"weapon": "bow",
		"role": "Time Control / Support",
		"desc": "Guardian of the Sacred Mirror in Shinkai who can manipulate local time.",
		"max_hp": 1020.0,
		"attack": 46.0,
		"skill": "Temporal Bloom",
		"burst": "Lunar Eclipse"
	},
	{
		"id": "riven",
		"name": "Riven Ashcroft",
		"title": "Blade of the Fallen",
		"region": "Elyndor",
		"element": "Void",
		"weapon": "greatsword",
		"role": "Heavy Bruiser / Breaker",
		"desc": "A disillusioned commander from Elyndor who defected to save innocent lives.",
		"max_hp": 1280.0,
		"attack": 58.0,
		"skill": "Abyssal Cleave",
		"burst": "Void Execution"
	},
	{
		"id": "mira_solenne",
		"name": "Mira Solenne",
		"title": "Voice of the Hearth",
		"region": "Astra",
		"element": "Aether",
		"weapon": "polearm",
		"role": "Healer / Buffer",
		"desc": "The compassionate healer of Ashvale who carries the hopes of the survivors.",
		"max_hp": 1150.0,
		"attack": 40.0,
		"skill": "Hearth Warmth",
		"burst": "Sanctuary of Light"
	},
	{
		"id": "darius",
		"name": "Darius Ignis",
		"title": "Prince of Embers",
		"region": "Elyndor",
		"element": "Inferno",
		"weapon": "sword",
		"role": "Melee Pyro DPS",
		"desc": "The exiled prince of Elyndor who wields royal dragonfire against the Emperor.",
		"max_hp": 1100.0,
		"attack": 54.0,
		"skill": "Dragon Strike",
		"burst": "Blazing Cataclysm"
	},
	{
		"id": "eldric",
		"name": "Eldric Voss",
		"title": "Dean of Aurelion",
		"region": "Aurelion",
		"element": "Genesis",
		"weapon": "staff",
		"role": "Shield / Geomancer",
		"desc": "The venerable dean of the magic academy who masterminded the barrier defenses.",
		"max_hp": 1350.0,
		"attack": 44.0,
		"skill": "Stone Bulwark",
		"burst": "Terraform Dominion"
	}
]
