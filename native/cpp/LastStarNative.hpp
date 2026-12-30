#ifndef LASTSTAR_NATIVE_HPP
#define LASTSTAR_NATIVE_HPP

#include "../include/laststar_native.h"
#include <vector>
#include <array>
#include <cmath>

namespace LastStar {

struct Vector3 {
    float x{0.0f}, y{0.0f}, z{0.0f};
};

struct Sphere {
    float x{0.0f}, y{0.0f}, z{0.0f}, radius{1.0f};
};

struct Plane {
    float normal_x{0.0f}, normal_y{1.0f}, normal_z{0.0f}, distance{0.0f};
};

class NativeKernel {
public:
    static std::vector<float> PackMultiMeshTransforms(
        const std::vector<Vector3>& positions,
        const std::vector<float>& yaw_rotations,
        const std::vector<float>& scales
    ) {
        if (positions.empty()) return {};
        std::vector<float> out(positions.size() * 12);
        laststar_pack_transforms(
            reinterpret_cast<const float*>(positions.data()),
            yaw_rotations.empty() ? nullptr : yaw_rotations.data(),
            scales.empty() ? nullptr : scales.data(),
            static_cast<uint32_t>(positions.size()),
            out.data()
        );
        return out;
    }

    static std::vector<int32_t> FrustumCullSpheres(
        const std::array<Plane, 6>& planes,
        const std::vector<Sphere>& spheres
    ) {
        if (spheres.empty()) return {};
        std::vector<int32_t> out(spheres.size());
        uint32_t visible_count = 0;
        laststar_frustum_cull_spheres(
            reinterpret_cast<const float*>(planes.data()),
            reinterpret_cast<const float*>(spheres.data()),
            static_cast<uint32_t>(spheres.size()),
            out.data(),
            &visible_count
        );
        out.resize(visible_count);
        return out;
    }

    static std::vector<float> EvalFbmNoise(
        const std::vector<float>& xs,
        const std::vector<float>& zs,
        int32_t octaves = 4,
        float lacunarity = 2.0f,
        float gain = 0.5f,
        float freq = 0.02f
    ) {
        size_t n = std::min(xs.size(), zs.size());
        if (n == 0) return {};
        std::vector<float> out(n);
        laststar_eval_fbm_noise(
            xs.data(),
            zs.data(),
            static_cast<uint32_t>(n),
            octaves,
            lacunarity,
            gain,
            freq,
            out.data()
        );
        return out;
    }

    static std::vector<int32_t> QueryNearby(
        const Vector3& center,
        float max_dist,
        const std::vector<Vector3>& positions
    ) {
        if (positions.empty()) return {};
        std::vector<int32_t> out(positions.size());
        uint32_t count = 0;
        laststar_query_nearby(
            center.x, center.y, center.z,
            max_dist,
            reinterpret_cast<const float*>(positions.data()),
            static_cast<uint32_t>(positions.size()),
            out.data(),
            &count
        );
        out.resize(count);
        return out;
    }
};

} // namespace LastStar

#endif // LASTSTAR_NATIVE_HPP
