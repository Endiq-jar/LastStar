using System;
using System.Runtime.InteropServices;

namespace LastStar.Native
{
    [StructLayout(LayoutKind.Sequential)]
    public struct Vector3
    {
        public float X;
        public float Y;
        public float Z;

        public Vector3(float x, float y, float z)
        {
            X = x;
            Y = y;
            Z = z;
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct Sphere
    {
        public float X;
        public float Y;
        public float Z;
        public float Radius;

        public Sphere(float x, float y, float z, float radius)
        {
            X = x;
            Y = y;
            Z = z;
            Radius = radius;
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct Plane
    {
        public float NormalX;
        public float NormalY;
        public float NormalZ;
        public float Distance;

        public Plane(float nx, float ny, float nz, float d)
        {
            NormalX = nx;
            NormalY = ny;
            NormalZ = nz;
            Distance = d;
        }
    }

    /// <summary>
    /// Type-safe C# bindings to LastStar's high-performance native Rust GDExtension library.
    /// Supports direct memory access, SIMD culling, noise synthesis, and MultiMesh buffer packing.
    /// </summary>
    public static class LastStarNative
    {
        private const string LibraryName = "laststar_native";

        [DllImport(LibraryName, EntryPoint = "laststar_pack_transforms", CallingConvention = CallingConvention.Cdecl)]
        public static extern int PackTransforms(
            [In] Vector3[] positionsXyz,
            [In] float[] yawRotations,
            [In] float[] scales,
            uint count,
            [Out] float[] outTransforms12
        );

        [DllImport(LibraryName, EntryPoint = "laststar_frustum_cull_spheres", CallingConvention = CallingConvention.Cdecl)]
        public static extern int FrustumCullSpheres(
            [In] Plane[] planes24,
            [In] Sphere[] spheres4N,
            uint count,
            [Out] int[] outVisibleIndices,
            out uint outVisibleCount
        );

        [DllImport(LibraryName, EntryPoint = "laststar_eval_fbm_noise", CallingConvention = CallingConvention.Cdecl)]
        public static extern int EvalFbmNoise(
            [In] float[] xs,
            [In] float[] zs,
            uint count,
            int octaves,
            float lacunarity,
            float gain,
            float freq,
            [Out] float[] outHeights
        );

        [DllImport(LibraryName, EntryPoint = "laststar_query_nearby", CallingConvention = CallingConvention.Cdecl)]
        public static extern int QueryNearby(
            float cx, float cy, float cz,
            float maxDist,
            [In] Vector3[] positionsXyz,
            uint count,
            [Out] int[] outIndices,
            out uint outCount
        );

        [DllImport(LibraryName, EntryPoint = "laststar_filter_grass", CallingConvention = CallingConvention.Cdecl)]
        public static extern int FilterGrass(
            [In] float[] xs,
            [In] float[] zs,
            [In] float[] heights,
            [In] float[] slopes,
            [In] int[] blocked,
            uint count,
            float seaMargin,
            [Out] int[] outKeepIndices,
            out uint outKeepCount
        );
    }
}
