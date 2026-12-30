/**
 * Sample C application demonstrating interoperability with the LastStar native library.
 */
#include "../include/laststar_native.h"
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    float positions[6] = { 10.0f, 20.0f, 30.0f, 0.0f, 5.0f, 0.0f };
    float yaws[2] = { 0.0f, 1.5707963f };
    float scales[2] = { 2.0f, 1.0f };
    float transforms[24] = { 0 };

    int32_t res = laststar_pack_transforms(positions, yaws, scales, 2, transforms);
    if (res == 0) {
        printf("Successfully packed 2 MultiMesh transforms via native C ABI.\n");
        printf("Instance 0 Origin: (%.1f, %.1f, %.1f)\n", transforms[3], transforms[7], transforms[11]);
    }

    float planes[24] = {
        1.0f, 0.0f, 0.0f, 100.0f,
        -1.0f, 0.0f, 0.0f, 100.0f,
        0.0f, 1.0f, 0.0f, 100.0f,
        0.0f, -1.0f, 0.0f, 100.0f,
        0.0f, 0.0f, 1.0f, 100.0f,
        0.0f, 0.0f, -1.0f, 100.0f
    };
    float spheres[8] = {
        0.0f, 0.0f, 0.0f, 5.0f,
        250.0f, 0.0f, 0.0f, 5.0f
    };
    int32_t visible[2] = { 0 };
    uint32_t visible_count = 0;

    res = laststar_frustum_cull_spheres(planes, spheres, 2, visible, &visible_count);
    if (res == 0) {
        printf("Native Frustum Culling: %u of 2 spheres visible.\n", visible_count);
    }

    return 0;
}
