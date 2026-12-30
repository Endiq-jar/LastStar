#ifndef LASTSTAR_NATIVE_H
#define LASTSTAR_NATIVE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Packs instance positions, yaw rotations, and scales into 12-float Transform3D arrays
 * formatted for direct assignment to Godot MultiMesh.buffer or GPU vertex instancing.
 *
 * @param positions_xyz   Flat array of [x, y, z] positions (count * 3 floats).
 * @param yaw_rotations   Array of yaw rotations in radians (count floats), or NULL for 0.
 * @param scales          Array of uniform scales (count floats), or NULL for 1.0.
 * @param count           Number of instances.
 * @param out_transforms12 Output buffer for 12 floats per instance (count * 12 floats).
 * @return 0 on success, negative on error.
 */
int32_t laststar_pack_transforms(
    const float* positions_xyz,
    const float* yaw_rotations,
    const float* scales,
    uint32_t count,
    float* out_transforms12
);

/**
 * Performs broadphase frustum culling on N bounding spheres against 6 frustum planes.
 *
 * @param planes_24        6 planes * 4 floats [nx, ny, nz, d] where nx*x + ny*y + nz*z + d >= -r is visible.
 * @param spheres_4n       N bounding spheres * 4 floats [x, y, z, radius].
 * @param count            Number of spheres.
 * @param out_visible_indices Output array receiving indices of visible spheres.
 * @param out_visible_count Output receiving the count of visible indices.
 * @return 0 on success, negative on error.
 */
int32_t laststar_frustum_cull_spheres(
    const float* planes_24,
    const float* spheres_4n,
    uint32_t count,
    int32_t* out_visible_indices,
    uint32_t* out_visible_count
);

/**
 * Computes 2D Fractional Brownian Motion (FbM) gradient noise over a batch of coordinates.
 *
 * @param xs          Array of X coordinates.
 * @param zs          Array of Z coordinates.
 * @param count       Number of coordinates.
 * @param octaves     Number of noise octaves (1..8).
 * @param lacunarity  Frequency multiplier per octave (typically 2.0).
 * @param gain        Amplitude multiplier per octave (typically 0.5).
 * @param freq        Base frequency multiplier (typically 0.01 - 0.05).
 * @param out_heights Output buffer receiving evaluated noise values.
 * @return 0 on success, negative on error.
 */
int32_t laststar_eval_fbm_noise(
    const float* xs,
    const float* zs,
    uint32_t count,
    int32_t octaves,
    float lacunarity,
    float gain,
    float freq,
    float* out_heights
);

/**
 * Queries entity indices within a maximum distance threshold from a center coordinate.
 *
 * @param cx, cy, cz      Center query coordinates.
 * @param max_dist        Maximum distance threshold.
 * @param positions_xyz   Flat array of [x, y, z] entity positions (count * 3 floats).
 * @param count           Number of entities.
 * @param out_indices     Output array receiving indices within max_dist.
 * @param out_count       Output receiving the number of matching entities.
 * @return 0 on success, negative on error.
 */
int32_t laststar_query_nearby(
    float cx, float cy, float cz,
    float max_dist,
    const float* positions_xyz,
    uint32_t count,
    int32_t* out_indices,
    uint32_t* out_count
);

/**
 * Filters grass candidate points rejecting water, steep cliffs, and blocked obstacles.
 *
 * @param xs, zs          Candidate coordinates.
 * @param heights         Terrain heights at coordinates.
 * @param slopes          Terrain slope angles (0.0..1.0) at coordinates.
 * @param blocked         Obstacle occupancy bitmask (0 = free, 1 = blocked).
 * @param count           Number of candidates.
 * @param sea_margin      Minimum height above sea level (typically 0.8..1.2).
 * @param out_keep_indices Output buffer receiving accepted candidate indices.
 * @param out_keep_count   Output receiving count of accepted indices.
 * @return 0 on success, negative on error.
 */
int32_t laststar_filter_grass(
    const float* xs,
    const float* zs,
    const float* heights,
    const float* slopes,
    const int32_t* blocked,
    uint32_t count,
    float sea_margin,
    int32_t* out_keep_indices,
    uint32_t* out_keep_count
);

#ifdef __cplusplus
}
#endif

#endif // LASTSTAR_NATIVE_H
