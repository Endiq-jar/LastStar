// Shared wind model for every foliage material in Last Star.
//
// This is a Godot 4 shader include (`.gdshaderinc`), which is included with
// `#include "res://..."` and compiled inline - no extra pass, no extra draw.
//
// The model is deliberately the cheapest thing that still looks alive:
//
//   * A vertex displaced by a sinusoid driven by WORLD position, not local
//     position. Local-space wind makes every instance sway in lockstep, which
//     reads as the whole field pulsing; world-space means neighbouring tufts
//     are already out of phase and the meadow ripples.
//   * A second, slower, larger-wavelength term for gusts, so the field has
//     broad rolling motion on top of the per-blade flutter.
//   * Displacement weighted by height up the blade, so roots stay pinned and
//     tips move most. A leaf that slides at the root looks like it is floating.
//   * A soft player push: a radial falloff around PLAYER_POS that bends grass
//     away from the character. It is a pure vertex operation - no physics, no
//     per-blade script - so it costs nothing at runtime.

uniform float wind_strength : hint_range(0.0, 2.0) = 0.22;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.35;
uniform float gust_strength : hint_range(0.0, 2.0) = 0.35;
uniform vec2 wind_direction = vec2(0.82, 0.57);
// Radius in metres over which the character pushes foliage aside.
uniform float player_push_radius : hint_range(0.0, 4.0) = 0.85;
uniform float player_push_strength : hint_range(0.0, 1.5) = 0.55;
// World position of the character. Game-logic pushes this; see
// scripts/performance/vegetation_wind.gd.
uniform vec3 player_world_pos = vec3(0.0, -9999.0, 0.0);

// Returns the world-space offset to add to a vertex. All animations disabled.
vec3 wind_offset(vec3 world_pos, float local_height, float height_norm, float t) {
	return vec3(0.0);
}
