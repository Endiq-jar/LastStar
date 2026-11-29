# Rust GDExtension Integration (`LastStarNative`)

LastStar uses a **zero-dependency pure-Rust GDExtension** (`rust/Cargo.toml`, `rust/src/lib.rs`) compiled as a dynamic `cdylib` (`laststar_native`) and loaded via Godot 4.3's `addons/laststar_native/laststar_native.gdextension`.

## Why Zero-Dependency Rust (`gdextension_interface` ABI)?
- **Offline & CI reproducible**: `rust/Cargo.toml` requires zero `crates.io` dependencies (`[dependencies]` is empty), so `cargo test` and `cargo build --release` never fail on air-gapped or rate-limited environments.
- **Direct Godot 4.3 ABI**: `laststar_rust_init` binds directly to Godot 4.3 `GDExtensionInterface` proc addresses (`classdb_register_extension_class3`, `classdb_register_extension_class_method`, `Packed*Array` zero-copy index operators) and registers the `LastStarNative` (`RefCounted`) class at `GDEXTENSION_INITIALIZATION_SCENE`.
- **Transparent GDScript Fallback**: Every caller goes through `scripts/performance/native_bridge.gd`, which checks `ClassDB.class_exists(&"LastStarNative")` once on startup and transparently falls back to GDScript if the current platform does not ship a native `.so` (e.g. Windows cross-exports or editor runs prior to compiling).

## Exposed Native Kernels
| Method | Used By | Responsibility |
| --- | --- | --- |
| `native_info()` | `performance_monitor.gd`, `entity_culler.gd` | Reports crate version, CPU architecture, and OS target |
| `eval_visibility_batch(...)` | `entity_culler.gd` (`_run_probe`) | Path-traced primary + 2-leg secondary occlusion probe against terrain height grid & structural AABBs |
| `build_terrain_verts(...)` | `terrain_generator.gd` (`_build_near`) | Builds triangulated tile mesh + 6 m edge skirts from sampled height grid |
| `build_terrain_uvs(...)` | `terrain_generator.gd` (`_build_near`) | Computes world-planar UVs (`0.02 * xz`) |
| `build_terrain_normals(...)` | `terrain_generator.gd` (`_build_near`) | Computes smooth ground normals while isolating vertical skirt normals |
| `filter_grass_candidates(...)` | `grass_field.gd` (`_build_chunk`) | Filters jittered grass placement candidates against slope, elevation, water, and path masks |

## Building Locally
Linux `x86_64`:
```bash
cargo test --manifest-path rust/Cargo.toml
cargo build --manifest-path rust/Cargo.toml --release
mkdir -p addons/laststar_native/bin
cp rust/target/release/liblaststar_native.so addons/laststar_native/bin/liblaststar_native.linux.x86_64.so
```

Android `arm64-v8a` (requires Android NDK 23+):
```bash
rustup target add aarch64-linux-android
export NDK_BIN="$ANDROID_SDK_ROOT/ndk/23.2.8568313/toolchains/llvm/prebuilt/linux-x86_64/bin"
CC_aarch64_linux_android="$NDK_BIN/aarch64-linux-android21-clang" \
CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER="$NDK_BIN/aarch64-linux-android21-clang" \
  cargo build --manifest-path rust/Cargo.toml --release --target aarch64-linux-android
cp rust/target/aarch64-linux-android/release/liblaststar_native.so addons/laststar_native/bin/liblaststar_native.android.arm64.so
```

## Export Packaging
`export_presets.cfg` includes `rust/*` in `exclude_filter` so Rust sources and intermediate build files are omitted from exported `.pck`/`.apk` packages, while Godot bundles the compiled `.so` artifacts declared in `addons/laststar_native/laststar_native.gdextension`.
