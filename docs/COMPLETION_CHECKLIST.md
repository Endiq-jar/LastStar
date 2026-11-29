# Last Star continuation checklist

This is a scope and evidence checklist audited on branch `arena/3c8bb012-laststar`. See `REQUIREMENTS_CHECKLIST.md`, `RUST_INTEGRATION.md`, `STORY_OUTLINE.md`, `MODEL_AUDIT.md`, and `VISUAL_OVERHAUL_PROGRESS.md` for full details.

## Implemented & Verified Systems

- [x] **168 Regional Side Quests (`scripts/side_quest_{catalog,node,world}.gd`)**: 12 unique quests per each of 14 regions across 8 gameplay archetypes (`hunt`, `escort`, `collect`, `puzzle`, `rescue`, `delivery`, `recon`, `clear`), prerequisite chaining, non-currency rewards (`item`, `spell_xp`, `bond`, `stat_hp`, `stat_atk`, `stat_light`), persistent `world_consequences` monuments, Journal browser, and preserved 200 existing resident expeditions / 14 leader pickups.
- [x] **9-Companion Roster (`scripts/companion_{catalog,unit}.gd`)**: Ilyra, Neri, Veya, Ember, Volt, Prism, Nox, Delve, and Aster with Bond Ranks 1–5, Gift Awakening at Bond 4+, personal quests & dialogue choices, max-2 active field followers (`Companion_*`) with 12 Pair Synergies, signature Wander spells, ending integration, and `"Companions"` tab in `adventure_menu.gd`.
- [x] **112-Spell Wander Codex & Combat Overhaul**: All 8 categories (`Construct`, `Decoy`, `Spatial`, `Defensive`, `Enhancement`, `Arcane`, `Forbidden`, `Elemental`, 14 authored spells each), Lv.1–30 evolutions, Research combinations, dynamic Light max + natural regen, Parry + Guard Counter, Charged Heavy, Aerial Plunge, Special Finisher, Poise/Stagger, Weak Points, 3-hit Element Adaptation, 4-phase bosses, Resonance Aegis tier mitigation, dark triplanar Hollows, and unique Tier-5 entries 60–79.
- [x] **Visual & HUD Polish**: Feathered cobblestone plazas (`shaders/village_stone.gdshader`), per-region settlement facade trim & courtyard lanterns (`scripts/settlement_stream.gd`), sculpted villager LOD0–2 silhouettes (`scripts/settler.gd`), zero-overlap `BottomCenter`/`ActionCluster` HUD at `1280px` (`scripts/hud.gd`), and resolved `meadow.webp` resource warning in `tests/mesh_check.gd`.
- [x] **Rust GDExtension (`rust/`, `addons/laststar_native/`)**: `LastStarNative` `cdylib` for Linux `x86_64` and Android `arm64-v8a`, wired via `NativeBridge` into `EntityCuller`, `TerrainGenerator`, and `GrassField` with identical GDScript fallback.
- [x] **Backward Compatibility & Finale Gate**: Preserved 25 memory IDs, 100 original Hollow gate for `LastSeal`, 42 interior variants / 20 registered props, weapon/character/resident LOD budgets, and all save dictionary keys.

## Known External Limitation

- [ ] **Renend Studio Vintage Room Pack (`d83c3f837bae4c9aa52fafc476500386`)**: Not included. `tools/download_vintage_room.py` fails in this sandbox because `api.sketchfab.com` is unreachable over the environment network policy and no external archive was supplied. No third-party substitute was claimed.
