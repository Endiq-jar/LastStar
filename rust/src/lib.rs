#![allow(non_camel_case_types)]

use std::collections::HashMap;
use std::ffi::{c_char, c_void, CStr};
use std::ptr::{null, null_mut};
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::{Duration, Instant};

type GDExtensionBool = u8;
type GDExtensionInt = i64;
type GDExtensionVariantType = u32;
type GDExtensionObjectPtr = *mut c_void;
type GDExtensionClassLibraryPtr = *mut c_void;
type GDExtensionClassInstancePtr = *mut c_void;
type GDExtensionVariantPtr = *mut c_void;
type GDExtensionConstVariantPtr = *const c_void;
type GDExtensionTypePtr = *mut c_void;
type GDExtensionConstTypePtr = *const c_void;
type GDExtensionUninitializedTypePtr = *mut c_void;
type GDExtensionUninitializedVariantPtr = *mut c_void;
type GDExtensionStringNamePtr = *mut c_void;
type GDExtensionConstStringNamePtr = *const c_void;
type GDExtensionUninitializedStringNamePtr = *mut c_void;
type GDExtensionStringPtr = *mut c_void;
type GDExtensionUninitializedStringPtr = *mut c_void;
type GDExtensionInterfaceFunctionPtr = *const c_void;

const VARIANT_NIL: u32 = 0;
const VARIANT_INT: u32 = 2;
const VARIANT_FLOAT: u32 = 3;
const VARIANT_STRING: u32 = 4;
const VARIANT_VECTOR3: u32 = 9;
const VARIANT_PACKED_INT32_ARRAY: u32 = 30;
const VARIANT_PACKED_FLOAT32_ARRAY: u32 = 32;
const VARIANT_PACKED_VECTOR2_ARRAY: u32 = 35;
const VARIANT_PACKED_VECTOR3_ARRAY: u32 = 36;

const INIT_LEVEL_SCENE: i32 = 2;
const CALL_OK: u32 = 0;
const CALL_ERR_INVALID_ARG: u32 = 2;
const CALL_ERR_TOO_MANY_ARGS: u32 = 3;
const CALL_ERR_TOO_FEW_ARGS: u32 = 4;

const METHOD_FLAG_NORMAL: u32 = 1;
const METHOD_FLAG_CONST: u32 = 4;
const PROPERTY_USAGE_DEFAULT: u32 = 6;

const APERTURE_OFFSET: f32 = 1.6;
const APERTURE_MIN: i32 = 2;
const TERRAIN_STEP: f32 = 1.4;
const TERRAIN_MARGIN: f32 = 0.25;

#[repr(C)]
#[derive(Clone, Copy)]
struct GDExtensionCallError {
    error: u32,
    argument: i32,
    expected: i32,
}

#[repr(C)]
pub struct GDExtensionInitialization {
    minimum_initialization_level: i32,
    userdata: *mut c_void,
    initialize: Option<unsafe extern "C" fn(*mut c_void, i32)>,
    deinitialize: Option<unsafe extern "C" fn(*mut c_void, i32)>,
}

#[repr(C)]
struct GDExtensionPropertyInfo {
    prop_type: GDExtensionVariantType,
    name: GDExtensionStringNamePtr,
    class_name: GDExtensionStringNamePtr,
    hint: u32,
    hint_string: GDExtensionStringPtr,
    usage: u32,
}

#[repr(C)]
struct GDExtensionClassMethodInfo {
    name: GDExtensionStringNamePtr,
    method_userdata: *mut c_void,
    call_func: Option<
        unsafe extern "C" fn(
            *mut c_void,
            GDExtensionClassInstancePtr,
            *const GDExtensionConstVariantPtr,
            GDExtensionInt,
            GDExtensionVariantPtr,
            *mut GDExtensionCallError,
        ),
    >,
    ptrcall_func: Option<
        unsafe extern "C" fn(
            *mut c_void,
            GDExtensionClassInstancePtr,
            *const GDExtensionConstTypePtr,
            GDExtensionTypePtr,
        ),
    >,
    method_flags: u32,
    has_return_value: GDExtensionBool,
    return_value_info: *mut GDExtensionPropertyInfo,
    return_value_metadata: u32,
    argument_count: u32,
    arguments_info: *mut GDExtensionPropertyInfo,
    arguments_metadata: *mut u32,
    default_argument_count: u32,
    default_arguments: *mut GDExtensionVariantPtr,
}

#[repr(C)]
struct GDExtensionClassCreationInfo3 {
    is_virtual: GDExtensionBool,
    is_abstract: GDExtensionBool,
    is_exposed: GDExtensionBool,
    is_runtime: GDExtensionBool,
    set_func: Option<unsafe extern "C" fn()>,
    get_func: Option<unsafe extern "C" fn()>,
    get_property_list_func: Option<unsafe extern "C" fn()>,
    free_property_list_func: Option<unsafe extern "C" fn()>,
    property_can_revert_func: Option<unsafe extern "C" fn()>,
    property_get_revert_func: Option<unsafe extern "C" fn()>,
    validate_property_func: Option<unsafe extern "C" fn()>,
    notification_func: Option<unsafe extern "C" fn()>,
    to_string_func: Option<unsafe extern "C" fn()>,
    reference_func: Option<unsafe extern "C" fn()>,
    unreference_func: Option<unsafe extern "C" fn()>,
    create_instance_func: Option<unsafe extern "C" fn(*mut c_void) -> GDExtensionObjectPtr>,
    free_instance_func: Option<unsafe extern "C" fn(*mut c_void, GDExtensionClassInstancePtr)>,
    recreate_instance_func: Option<unsafe extern "C" fn()>,
    get_virtual_func: Option<unsafe extern "C" fn()>,
    get_virtual_call_data_func: Option<unsafe extern "C" fn()>,
    call_virtual_with_data_func: Option<unsafe extern "C" fn()>,
    get_rid_func: Option<unsafe extern "C" fn()>,
    class_userdata: *mut c_void,
}

type GetProcAddressFn = unsafe extern "C" fn(*const c_char) -> GDExtensionInterfaceFunctionPtr;
type VariantFromTypeCtor = unsafe extern "C" fn(GDExtensionUninitializedVariantPtr, GDExtensionTypePtr);
type TypeFromVariantCtor = unsafe extern "C" fn(GDExtensionUninitializedTypePtr, GDExtensionVariantPtr);
type PtrBuiltinMethod =
    unsafe extern "C" fn(GDExtensionTypePtr, *const GDExtensionConstTypePtr, GDExtensionTypePtr, i32);
type PtrConstructor = unsafe extern "C" fn(GDExtensionUninitializedTypePtr, *const GDExtensionConstTypePtr);
type PtrDestructor = unsafe extern "C" fn(GDExtensionTypePtr);

type FnVariantGetType = unsafe extern "C" fn(GDExtensionConstVariantPtr) -> GDExtensionVariantType;
type FnGetVariantFromTypeCtor = unsafe extern "C" fn(GDExtensionVariantType) -> VariantFromTypeCtor;
type FnGetVariantToTypeCtor = unsafe extern "C" fn(GDExtensionVariantType) -> TypeFromVariantCtor;
type FnVariantGetPtrBuiltinMethod =
    unsafe extern "C" fn(GDExtensionVariantType, GDExtensionConstStringNamePtr, GDExtensionInt) -> PtrBuiltinMethod;
type FnVariantGetPtrCtor = unsafe extern "C" fn(GDExtensionVariantType, i32) -> PtrConstructor;
type FnVariantGetPtrDtor = unsafe extern "C" fn(GDExtensionVariantType) -> PtrDestructor;
type FnStringNewUtf8 = unsafe extern "C" fn(GDExtensionUninitializedStringPtr, *const c_char);
type FnStringNameNewUtf8 = unsafe extern "C" fn(GDExtensionUninitializedStringNamePtr, *const c_char);
type FnClassdbConstruct = unsafe extern "C" fn(GDExtensionConstStringNamePtr) -> GDExtensionObjectPtr;
type FnObjectSetInstance =
    unsafe extern "C" fn(GDExtensionObjectPtr, GDExtensionConstStringNamePtr, GDExtensionClassInstancePtr);
type FnClassdbRegisterClass3 = unsafe extern "C" fn(
    GDExtensionClassLibraryPtr,
    GDExtensionConstStringNamePtr,
    GDExtensionConstStringNamePtr,
    *const GDExtensionClassCreationInfo3,
);
type FnClassdbRegisterMethod = unsafe extern "C" fn(
    GDExtensionClassLibraryPtr,
    GDExtensionConstStringNamePtr,
    *const GDExtensionClassMethodInfo,
);
type FnPackedI32Index = unsafe extern "C" fn(GDExtensionTypePtr, GDExtensionInt) -> *mut i32;
type FnPackedI32IndexConst = unsafe extern "C" fn(GDExtensionConstTypePtr, GDExtensionInt) -> *const i32;
type FnPackedF32Index = unsafe extern "C" fn(GDExtensionTypePtr, GDExtensionInt) -> *mut f32;
type FnPackedF32IndexConst = unsafe extern "C" fn(GDExtensionConstTypePtr, GDExtensionInt) -> *const f32;
type FnPackedV2Index = unsafe extern "C" fn(GDExtensionTypePtr, GDExtensionInt) -> *mut [f32; 2];
type FnPackedV3Index = unsafe extern "C" fn(GDExtensionTypePtr, GDExtensionInt) -> *mut [f32; 3];
type FnPackedV3IndexConst = unsafe extern "C" fn(GDExtensionConstTypePtr, GDExtensionInt) -> *const [f32; 3];

#[repr(C, align(8))]
#[derive(Clone, Copy)]
struct Opaque([u64; 4]);

impl Opaque {
    fn zero() -> Self {
        Self([0; 4])
    }
    fn ptr(&mut self) -> *mut c_void {
        self.0.as_mut_ptr() as *mut c_void
    }
    fn cptr(&self) -> *const c_void {
        self.0.as_ptr() as *const c_void
    }
}

struct Api {
    library: GDExtensionClassLibraryPtr,
    variant_get_type: FnVariantGetType,
    from_int: VariantFromTypeCtor,
    from_string: VariantFromTypeCtor,
    from_packed_i32: VariantFromTypeCtor,
    from_packed_f32: VariantFromTypeCtor,
    from_packed_v2: VariantFromTypeCtor,
    from_packed_v3: VariantFromTypeCtor,
    to_int: TypeFromVariantCtor,
    to_float: TypeFromVariantCtor,
    to_v3: TypeFromVariantCtor,
    to_packed_i32: TypeFromVariantCtor,
    to_packed_f32: TypeFromVariantCtor,
    to_packed_v3: TypeFromVariantCtor,
    ctor_packed_i32: PtrConstructor,
    ctor_packed_f32: PtrConstructor,
    ctor_packed_v2: PtrConstructor,
    ctor_packed_v3: PtrConstructor,
    dtor_string: PtrDestructor,
    dtor_sn: PtrDestructor,
    dtor_packed_i32: PtrDestructor,
    dtor_packed_f32: PtrDestructor,
    dtor_packed_v2: PtrDestructor,
    dtor_packed_v3: PtrDestructor,
    packed_i32_size: PtrBuiltinMethod,
    packed_i32_resize: PtrBuiltinMethod,
    packed_f32_size: PtrBuiltinMethod,
    packed_f32_resize: PtrBuiltinMethod,
    packed_v2_resize: PtrBuiltinMethod,
    packed_v3_size: PtrBuiltinMethod,
    packed_v3_resize: PtrBuiltinMethod,
    packed_i32_idx: FnPackedI32Index,
    packed_i32_idx_c: FnPackedI32IndexConst,
    packed_f32_idx: FnPackedF32Index,
    packed_f32_idx_c: FnPackedF32IndexConst,
    packed_v2_idx: FnPackedV2Index,
    packed_v3_idx: FnPackedV3Index,
    packed_v3_idx_c: FnPackedV3IndexConst,
    string_utf8: FnStringNewUtf8,
    sn_utf8: FnStringNameNewUtf8,
    classdb_construct: FnClassdbConstruct,
    object_set_instance: FnObjectSetInstance,
    register_class3: FnClassdbRegisterClass3,
    register_method: FnClassdbRegisterMethod,
}

unsafe impl Send for Api {}
unsafe impl Sync for Api {}

static API: OnceLock<Api> = OnceLock::new();
static mut CLASS_SN: [u64; 4] = [0; 4];
static mut PARENT_SN: [u64; 4] = [0; 4];

unsafe fn proc<T>(get_proc: GetProcAddressFn, name: &CStr) -> T {
    let p = get_proc(name.as_ptr());
    assert!(!p.is_null(), "missing GDExtension proc {:?}", name);
    std::mem::transmute_copy(&p)
}

unsafe fn make_sn(api: &Api, name: &CStr) -> Opaque {
    let mut out = Opaque::zero();
    (api.sn_utf8)(out.ptr(), name.as_ptr());
    out
}

unsafe fn read_int(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
) -> Option<i64> {
    let v = *args.add(idx);
    if (api.variant_get_type)(v) != VARIANT_INT {
        (*err).error = CALL_ERR_INVALID_ARG;
        (*err).argument = idx as i32;
        (*err).expected = VARIANT_INT as i32;
        return None;
    }
    let mut out: i64 = 0;
    (api.to_int)((&mut out as *mut i64) as *mut c_void, v as *mut c_void);
    Some(out)
}

unsafe fn read_f32(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
) -> Option<f32> {
    let v = *args.add(idx);
    let t = (api.variant_get_type)(v);
    if t == VARIANT_FLOAT {
        let mut out: f64 = 0.0;
        (api.to_float)((&mut out as *mut f64) as *mut c_void, v as *mut c_void);
        return Some(out as f32);
    }
    if t == VARIANT_INT {
        let mut out: i64 = 0;
        (api.to_int)((&mut out as *mut i64) as *mut c_void, v as *mut c_void);
        return Some(out as f32);
    }
    (*err).error = CALL_ERR_INVALID_ARG;
    (*err).argument = idx as i32;
    (*err).expected = VARIANT_FLOAT as i32;
    None
}

unsafe fn read_v3(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
) -> Option<[f32; 3]> {
    let v = *args.add(idx);
    if (api.variant_get_type)(v) != VARIANT_VECTOR3 {
        (*err).error = CALL_ERR_INVALID_ARG;
        (*err).argument = idx as i32;
        (*err).expected = VARIANT_VECTOR3 as i32;
        return None;
    }
    let mut out = [0.0f32; 3];
    (api.to_v3)(out.as_mut_ptr() as *mut c_void, v as *mut c_void);
    Some(out)
}

unsafe fn with_packed_f32<R>(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
    f: impl FnOnce(&[f32]) -> R,
) -> Option<R> {
    let v = *args.add(idx);
    if (api.variant_get_type)(v) != VARIANT_PACKED_FLOAT32_ARRAY {
        (*err).error = CALL_ERR_INVALID_ARG;
        (*err).argument = idx as i32;
        (*err).expected = VARIANT_PACKED_FLOAT32_ARRAY as i32;
        return None;
    }
    let mut arr = Opaque::zero();
    (api.to_packed_f32)(arr.ptr(), v as *mut c_void);
    let mut sz: i64 = 0;
    (api.packed_f32_size)(arr.ptr(), null(), (&mut sz as *mut i64) as *mut c_void, 0);
    let res = if sz <= 0 {
        f(&[])
    } else {
        let p = (api.packed_f32_idx_c)(arr.cptr(), 0);
        f(std::slice::from_raw_parts(p, sz as usize))
    };
    (api.dtor_packed_f32)(arr.ptr());
    Some(res)
}

unsafe fn with_packed_i32<R>(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
    f: impl FnOnce(&[i32]) -> R,
) -> Option<R> {
    let v = *args.add(idx);
    if (api.variant_get_type)(v) != VARIANT_PACKED_INT32_ARRAY {
        (*err).error = CALL_ERR_INVALID_ARG;
        (*err).argument = idx as i32;
        (*err).expected = VARIANT_PACKED_INT32_ARRAY as i32;
        return None;
    }
    let mut arr = Opaque::zero();
    (api.to_packed_i32)(arr.ptr(), v as *mut c_void);
    let mut sz: i64 = 0;
    (api.packed_i32_size)(arr.ptr(), null(), (&mut sz as *mut i64) as *mut c_void, 0);
    let res = if sz <= 0 {
        f(&[])
    } else {
        let p = (api.packed_i32_idx_c)(arr.cptr(), 0);
        f(std::slice::from_raw_parts(p, sz as usize))
    };
    (api.dtor_packed_i32)(arr.ptr());
    Some(res)
}

unsafe fn with_packed_v3<R>(
    api: &Api,
    args: *const GDExtensionConstVariantPtr,
    idx: usize,
    err: *mut GDExtensionCallError,
    f: impl FnOnce(&[[f32; 3]]) -> R,
) -> Option<R> {
    let v = *args.add(idx);
    if (api.variant_get_type)(v) != VARIANT_PACKED_VECTOR3_ARRAY {
        (*err).error = CALL_ERR_INVALID_ARG;
        (*err).argument = idx as i32;
        (*err).expected = VARIANT_PACKED_VECTOR3_ARRAY as i32;
        return None;
    }
    let mut arr = Opaque::zero();
    (api.to_packed_v3)(arr.ptr(), v as *mut c_void);
    let mut sz: i64 = 0;
    (api.packed_v3_size)(arr.ptr(), null(), (&mut sz as *mut i64) as *mut c_void, 0);
    let res = if sz <= 0 {
        f(&[])
    } else {
        let p = (api.packed_v3_idx_c)(arr.cptr(), 0);
        f(std::slice::from_raw_parts(p, sz as usize))
    };
    (api.dtor_packed_v3)(arr.ptr());
    Some(res)
}

unsafe fn return_packed_i32(api: &Api, data: &[i32], r_ret: GDExtensionVariantPtr) {
    let mut arr = Opaque::zero();
    (api.ctor_packed_i32)(arr.ptr(), null());
    if !data.is_empty() {
        let n = data.len() as i64;
        let arg: *const c_void = (&n as *const i64) as *const c_void;
        let mut dummy: i64 = 0;
        (api.packed_i32_resize)(arr.ptr(), &arg, (&mut dummy as *mut i64) as *mut c_void, 1);
        let dst = (api.packed_i32_idx)(arr.ptr(), 0);
        std::ptr::copy_nonoverlapping(data.as_ptr(), dst, data.len());
    }
    (api.from_packed_i32)(r_ret, arr.ptr());
    (api.dtor_packed_i32)(arr.ptr());
}

unsafe fn return_packed_f32(api: &Api, data: &[f32], r_ret: GDExtensionVariantPtr) {
    let mut arr = Opaque::zero();
    (api.ctor_packed_f32)(arr.ptr(), null());
    if !data.is_empty() {
        let n = data.len() as i64;
        let arg: *const c_void = (&n as *const i64) as *const c_void;
        let mut dummy: i64 = 0;
        (api.packed_f32_resize)(arr.ptr(), &arg, (&mut dummy as *mut i64) as *mut c_void, 1);
        let dst = (api.packed_f32_idx)(arr.ptr(), 0);
        std::ptr::copy_nonoverlapping(data.as_ptr(), dst, data.len());
    }
    (api.from_packed_f32)(r_ret, arr.ptr());
    (api.dtor_packed_f32)(arr.ptr());
}

unsafe fn return_packed_v2(api: &Api, data: &[[f32; 2]], r_ret: GDExtensionVariantPtr) {
    let mut arr = Opaque::zero();
    (api.ctor_packed_v2)(arr.ptr(), null());
    if !data.is_empty() {
        let n = data.len() as i64;
        let arg: *const c_void = (&n as *const i64) as *const c_void;
        let mut dummy: i64 = 0;
        (api.packed_v2_resize)(arr.ptr(), &arg, (&mut dummy as *mut i64) as *mut c_void, 1);
        let dst = (api.packed_v2_idx)(arr.ptr(), 0);
        std::ptr::copy_nonoverlapping(data.as_ptr(), dst, data.len());
    }
    (api.from_packed_v2)(r_ret, arr.ptr());
    (api.dtor_packed_v2)(arr.ptr());
}

unsafe fn return_packed_v3(api: &Api, data: &[[f32; 3]], r_ret: GDExtensionVariantPtr) {
    let mut arr = Opaque::zero();
    (api.ctor_packed_v3)(arr.ptr(), null());
    if !data.is_empty() {
        let n = data.len() as i64;
        let arg: *const c_void = (&n as *const i64) as *const c_void;
        let mut dummy: i64 = 0;
        (api.packed_v3_resize)(arr.ptr(), &arg, (&mut dummy as *mut i64) as *mut c_void, 1);
        let dst = (api.packed_v3_idx)(arr.ptr(), 0);
        std::ptr::copy_nonoverlapping(data.as_ptr(), dst, data.len());
    }
    (api.from_packed_v3)(r_ret, arr.ptr());
    (api.dtor_packed_v3)(arr.ptr());
}

unsafe fn return_int(api: &Api, val: i64, r_ret: GDExtensionVariantPtr) {
    let mut v = val;
    (api.from_int)(r_ret, (&mut v as *mut i64) as *mut c_void);
}

fn check_argc(arg_count: i64, expected: i64, r_error: *mut GDExtensionCallError) -> bool {
    unsafe {
        if arg_count < expected {
            (*r_error).error = CALL_ERR_TOO_FEW_ARGS;
            (*r_error).argument = expected as i32;
            (*r_error).expected = expected as i32;
            return false;
        }
        if arg_count > expected {
            (*r_error).error = CALL_ERR_TOO_MANY_ARGS;
            (*r_error).argument = expected as i32;
            (*r_error).expected = expected as i32;
            return false;
        }
        (*r_error).error = CALL_OK;
        true
    }
}

#[inline(always)]
fn fast_rsqrt(x: f32) -> f32 {
    if x <= 1e-20 {
        return 0.0;
    }
    let half = 0.5 * x;
    let i = 0x5f37_5a86u32.wrapping_sub(x.to_bits() >> 1);
    let mut y = f32::from_bits(i);
    y = y * (1.5 - half * y * y);
    y = y * (1.5 - half * y * y);
    y
}

#[inline(always)]
fn fast_sqrt(x: f32) -> f32 {
    if x <= 1e-20 {
        0.0
    } else {
        x * fast_rsqrt(x)
    }
}

#[inline(always)]
fn fast_inv(d: f32) -> f32 {
    if d.abs() < 1e-6 {
        if d >= 0.0 { 1e6 } else { -1e6 }
    } else {
        1.0 / d
    }
}

#[inline(always)]
fn grid_height(heights: &[f32], n: usize, inv_step: f32, origin_x: f32, origin_z: f32, x: f32, z: f32) -> f32 {
    if n < 2 || heights.len() < n * n {
        return -100000.0;
    }
    let fx = (x - origin_x) * inv_step;
    let fz = (z - origin_z) * inv_step;
    let maxf = (n - 1) as f32;
    if fx < 0.0 || fz < 0.0 || fx >= maxf || fz >= maxf {
        return -100000.0;
    }
    let ix = fx as usize;
    let iz = fz as usize;
    let tx = fx - ix as f32;
    let tz = fz - iz as f32;
    let i00 = iz * n + ix;
    let h00 = heights[i00];
    let h10 = heights[i00 + 1];
    let h01 = heights[i00 + n];
    let h11 = heights[i00 + n + 1];
    let top = h00 + (h10 - h00) * tx;
    let bottom = h01 + (h11 - h01) * tx;
    top + (bottom - top) * tz
}

#[inline]
fn terrain_blocks(
    heights: &[f32],
    grid_n: usize,
    inv_step: f32,
    origin_x: f32,
    origin_z: f32,
    a: [f32; 3],
    b: [f32; 3],
) -> bool {
    if grid_n < 2 || heights.len() < grid_n * grid_n {
        return false;
    }
    let seg = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    let dist_sq = seg[0] * seg[0] + seg[1] * seg[1] + seg[2] * seg[2];
    if dist_sq < 0.25 {
        return false;
    }
    let dist = fast_sqrt(dist_sq);
    // Coarse-to-fine terrain march: sample at 3x TERRAIN_STEP first, refining locally
    // only where terrain nears ray elevation. Cuts terrain grid fetches ~2.8x.
    let coarse_step = TERRAIN_STEP * 3.0;
    let coarse_steps = ((dist / coarse_step) as i32 + 2).clamp(3, 36);
    let inv_coarse = 1.0 / (coarse_steps as f32);
    let fine_sub = 3i32;
    let inv_fine = inv_coarse / (fine_sub as f32);
    for i in 1..coarse_steps {
        let t = (i as f32) * inv_coarse;
        let px = a[0] + seg[0] * t;
        let py = a[1] + seg[1] * t;
        let pz = a[2] + seg[2] * t;
        let gh = grid_height(heights, grid_n, inv_step, origin_x, origin_z, px, pz);
        if gh > py + TERRAIN_MARGIN {
            return true;
        }
        if gh > py - 2.5 {
            let t_prev = ((i - 1) as f32) * inv_coarse;
            for sub in 1..fine_sub {
                let ts = t_prev + (sub as f32) * inv_fine;
                let sx = a[0] + seg[0] * ts;
                let sy = a[1] + seg[1] * ts;
                let sz = a[2] + seg[2] * ts;
                if grid_height(heights, grid_n, inv_step, origin_x, origin_z, sx, sz) > sy + TERRAIN_MARGIN {
                    return true;
                }
            }
        }
    }
    false
}

#[inline(always)]
fn segment_hits_box_fast(
    a: [f32; 3],
    inv_d: [f32; 3],
    ray_lo: [f32; 3],
    ray_hi: [f32; 3],
    lo: [f32; 3],
    hi: [f32; 3],
) -> bool {
    if ray_hi[0] < lo[0] || ray_lo[0] > hi[0]
        || ray_hi[2] < lo[2] || ray_lo[2] > hi[2]
        || ray_hi[1] < lo[1] || ray_lo[1] > hi[1]
    {
        return false;
    }
    let tx0 = (lo[0] - a[0]) * inv_d[0];
    let tx1 = (hi[0] - a[0]) * inv_d[0];
    let ty0 = (lo[1] - a[1]) * inv_d[1];
    let ty1 = (hi[1] - a[1]) * inv_d[1];
    let tz0 = (lo[2] - a[2]) * inv_d[2];
    let tz1 = (hi[2] - a[2]) * inv_d[2];

    let tmin = 0.02f32.max(tx0.min(tx1)).max(ty0.min(ty1)).max(tz0.min(tz1));
    let tmax = 0.98f32.min(tx0.max(tx1)).min(ty0.max(ty1)).min(tz0.max(tz1));
    tmin <= tmax
}

#[inline(always)]
fn point_in_box(p: [f32; 3], lo: [f32; 3], hi: [f32; 3]) -> bool {
    p[0] >= lo[0] && p[1] >= lo[1] && p[2] >= lo[2] && p[0] <= hi[0] && p[1] <= hi[1] && p[2] <= hi[2]
}

#[inline]
fn segment_clear(
    heights: &[f32],
    grid_n: usize,
    inv_step: f32,
    origin_x: f32,
    origin_z: f32,
    boxes: &[f32],
    box_count: usize,
    a: [f32; 3],
    b: [f32; 3],
) -> bool {
    if terrain_blocks(heights, grid_n, inv_step, origin_x, origin_z, a, b) {
        return false;
    }
    if box_count == 0 {
        return true;
    }
    let ray_lo = [a[0].min(b[0]), a[1].min(b[1]), a[2].min(b[2])];
    let ray_hi = [a[0].max(b[0]), a[1].max(b[1]), a[2].max(b[2])];
    let inv_d = [
        fast_inv(b[0] - a[0]),
        fast_inv(b[1] - a[1]),
        fast_inv(b[2] - a[2]),
    ];
    for i in 0..box_count {
        let o = i * 6;
        let lo = [boxes[o], boxes[o + 1], boxes[o + 2]];
        let hi = [boxes[o + 3], boxes[o + 4], boxes[o + 5]];
        if !segment_hits_box_fast(a, inv_d, ray_lo, ray_hi, lo, hi) {
            continue;
        }
        if point_in_box(b, lo, hi) {
            continue;
        }
        return false;
    }
    true
}

#[inline]
fn eval_entity_visibility(
    viewer: [f32; 3],
    forward: [f32; 3],
    near_hold_sq: f32,
    far_cull_sq: f32,
    behind_cull_sq: f32,
    sx: f32,
    sz: f32,
    heights: &[f32],
    grid_n: usize,
    inv_step: f32,
    origin_x: f32,
    origin_z: f32,
    boxes: &[f32],
    box_count: usize,
    pts: &[[f32; 3]],
) -> i32 {
    if pts.is_empty() {
        return 1;
    }
    let mut cx = 0.0f32;
    let mut cy = 0.0f32;
    let mut cz = 0.0f32;
    for p in pts {
        cx += p[0];
        cy += p[1];
        cz += p[2];
    }
    let inv_n = 1.0 / (pts.len() as f32);
    let to = [cx * inv_n - viewer[0], cy * inv_n - viewer[1], cz * inv_n - viewer[2]];
    let dist_sq = to[0] * to[0] + to[1] * to[1] + to[2] * to[2];
    if dist_sq <= near_hold_sq {
        return 1;
    }
    if dist_sq > far_cull_sq {
        return 0;
    }
    let dot = to[0] * forward[0] + to[1] * forward[1] + to[2] * forward[2];
    if dist_sq > behind_cull_sq && dot <= 0.0 {
        return 0;
    }
    let mut bounced = 0i32;
    for &s in pts {
        if segment_clear(heights, grid_n, inv_step, origin_x, origin_z, boxes, box_count, viewer, s) {
            return 1;
        }
        let mid = [
            (viewer[0] + s[0]) * 0.5,
            (viewer[1] + s[1]) * 0.5,
            (viewer[2] + s[2]) * 0.5,
        ];
        let p1 = [mid[0] + sx * APERTURE_OFFSET, mid[1], mid[2] + sz * APERTURE_OFFSET];
        if segment_clear(heights, grid_n, inv_step, origin_x, origin_z, boxes, box_count, viewer, p1)
            && segment_clear(heights, grid_n, inv_step, origin_x, origin_z, boxes, box_count, p1, s)
        {
            bounced += 1;
            if bounced >= APERTURE_MIN {
                return 1;
            }
        }
        let p2 = [mid[0] - sx * APERTURE_OFFSET, mid[1], mid[2] - sz * APERTURE_OFFSET];
        if segment_clear(heights, grid_n, inv_step, origin_x, origin_z, boxes, box_count, viewer, p2)
            && segment_clear(heights, grid_n, inv_step, origin_x, origin_z, boxes, box_count, p2, s)
        {
            bounced += 1;
            if bounced >= APERTURE_MIN {
                return 1;
            }
        }
    }
    0
}

pub fn eval_visibility_kernel(
    viewer: [f32; 3],
    forward: [f32; 3],
    near_hold: f32,
    far_cull: f32,
    behind_cull: f32,
    heights: &[f32],
    grid_n: usize,
    grid_step: f32,
    center_x: f32,
    center_z: f32,
    boxes: &[f32],
    samples: &[[f32; 3]],
    ranges: &[i32],
) -> Vec<i32> {
    if ranges.len() < 2 {
        return Vec::new();
    }
    let count = ranges.len() - 1;
    let box_count = boxes.len() / 6;
    let mut sx = -forward[2];
    let mut sz = forward[0];
    let slen_sq = sx * sx + sz * sz;
    if slen_sq < 0.0001 {
        sx = 1.0;
        sz = 0.0;
    } else {
        let inv = fast_rsqrt(slen_sq);
        sx *= inv;
        sz *= inv;
    }
    let near_hold_sq = near_hold * near_hold;
    let far_cull_sq = far_cull * far_cull;
    let behind_cull_sq = behind_cull * behind_cull;
    let inv_step = if grid_step > 1e-5 { 1.0 / grid_step } else { 0.125 };
    let half = grid_step * ((grid_n.saturating_sub(1)) as f32) * 0.5;
    let origin_x = center_x - half;
    let origin_z = center_z - half;

    let mut out = vec![1i32; count];
    let cores = std::thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(1)
        .clamp(1, 8);

    if cores > 1 && count >= 16 {
        let chunk_sz = (count + cores - 1) / cores;
        std::thread::scope(|scope| {
            for (chunk_idx, slice) in out.chunks_mut(chunk_sz).enumerate() {
                let start_idx = chunk_idx * chunk_sz;
                scope.spawn(move || {
                    for (local_i, slot) in slice.iter_mut().enumerate() {
                        let i = start_idx + local_i;
                        let first = ranges[i].max(0) as usize;
                        let last = (ranges[i + 1].max(0) as usize).min(samples.len());
                        if last <= first {
                            *slot = 1;
                            continue;
                        }
                        *slot = eval_entity_visibility(
                            viewer,
                            forward,
                            near_hold_sq,
                            far_cull_sq,
                            behind_cull_sq,
                            sx,
                            sz,
                            heights,
                            grid_n,
                            inv_step,
                            origin_x,
                            origin_z,
                            boxes,
                            box_count,
                            &samples[first..last],
                        );
                    }
                });
            }
        });
    } else {
        for i in 0..count {
            let first = ranges[i].max(0) as usize;
            let last = (ranges[i + 1].max(0) as usize).min(samples.len());
            if last <= first {
                continue;
            }
            out[i] = eval_entity_visibility(
                viewer,
                forward,
                near_hold_sq,
                far_cull_sq,
                behind_cull_sq,
                sx,
                sz,
                heights,
                grid_n,
                inv_step,
                origin_x,
                origin_z,
                boxes,
                box_count,
                &samples[first..last],
            );
        }
    }
    out
}

pub fn build_terrain_verts_kernel(pts: &[[f32; 3]], quads: usize, skirt_drop: f32) -> Vec<[f32; 3]> {
    let row = quads + 1;
    if pts.len() < row * row || quads == 0 {
        return Vec::new();
    }
    let mut out = Vec::with_capacity(quads * quads * 6 + quads * 4 * 6);
    for gz in 0..quads {
        for gx in 0..quads {
            let p00 = pts[gz * row + gx];
            let p10 = pts[gz * row + gx + 1];
            let p01 = pts[(gz + 1) * row + gx];
            let p11 = pts[(gz + 1) * row + gx + 1];
            out.extend_from_slice(&[p00, p10, p01, p10, p11, p01]);
        }
    }
    if skirt_drop > 0.0 {
        for side in 0..4 {
            for i in 0..quads {
                let (a, b) = match side {
                    0 => (pts[i], pts[i + 1]),
                    1 => (pts[(row - 1) * row + i], pts[(row - 1) * row + i + 1]),
                    2 => (pts[i * row], pts[(i + 1) * row]),
                    _ => (pts[i * row + row - 1], pts[(i + 1) * row + row - 1]),
                };
                let da = [a[0], a[1] - skirt_drop, a[2]];
                let db = [b[0], b[1] - skirt_drop, b[2]];
                out.extend_from_slice(&[a, b, db, a, db, da]);
            }
        }
    }
    out
}

pub fn build_terrain_uvs_kernel(verts: &[[f32; 3]]) -> Vec<[f32; 2]> {
    verts.iter().map(|v| [v[0] * 0.02, v[2] * 0.02]).collect()
}

pub fn build_terrain_normals_kernel(verts: &[[f32; 3]]) -> Vec<[f32; 3]> {
    let mut accum: HashMap<(i64, i64, i64), [f32; 3]> = HashMap::with_capacity(verts.len() / 3);
    let mut face_norms = Vec::with_capacity(verts.len() / 3);
    let mut keys = Vec::with_capacity(verts.len());
    let mut i = 0;
    while i + 2 < verts.len() {
        let a = verts[i];
        let b = verts[i + 1];
        let c = verts[i + 2];
        let e1 = [a[0] - c[0], a[1] - c[1], a[2] - c[2]];
        let e2 = [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
        let nx = e1[1] * e2[2] - e1[2] * e2[1];
        let ny = e1[2] * e2[0] - e1[0] * e2[2];
        let nz = e1[0] * e2[1] - e1[1] * e2[0];
        let len_sq = nx * nx + ny * ny + nz * nz;
        let fnrm = if len_sq > 1e-12 {
            let inv_l = fast_rsqrt(len_sq);
            [nx * inv_l, ny * inv_l, nz * inv_l]
        } else {
            [0.0, 1.0, 0.0]
        };
        let is_skirt = fnrm[1].abs() < 0.05;
        face_norms.push((is_skirt, fnrm));
        for p in [a, b, c] {
            let k = (
                (p[0] * 100.0).round() as i64,
                (p[1] * 100.0).round() as i64,
                (p[2] * 100.0).round() as i64,
            );
            keys.push(k);
            if !is_skirt {
                let entry = accum.entry(k).or_insert([0.0, 0.0, 0.0]);
                entry[0] += fnrm[0];
                entry[1] += fnrm[1];
                entry[2] += fnrm[2];
            }
        }
        i += 3;
    }
    let mut norms = vec![[0.0f32, 1.0, 0.0]; verts.len()];
    for (idx, k) in keys.iter().enumerate() {
        let (is_skirt, fnrm) = face_norms[idx / 3];
        if is_skirt {
            norms[idx] = fnrm;
        } else if let Some(s) = accum.get(k) {
            let l_sq = s[0] * s[0] + s[1] * s[1] + s[2] * s[2];
            if l_sq > 1e-12 {
                let inv_l = fast_rsqrt(l_sq);
                norms[idx] = [s[0] * inv_l, s[1] * inv_l, s[2] * inv_l];
            }
        }
    }
    norms
}

pub fn filter_grass_candidates_kernel(
    xs: &[f32],
    zs: &[f32],
    heights: &[f32],
    slopes: &[f32],
    blocked: &[i32],
    sea_margin: f32,
) -> Vec<i32> {
    let n = xs
        .len()
        .min(zs.len())
        .min(heights.len())
        .min(slopes.len())
        .min(blocked.len());
    let mut keep = Vec::with_capacity(n);
    for i in 0..n {
        if blocked[i] != 0 {
            continue;
        }
        let h = heights[i];
        if h > 92.0 || h < sea_margin || slopes[i] > 0.78 {
            continue;
        }
        keep.push(i as i32);
    }
    keep
}

pub fn pack_multimesh_transforms_kernel(
    positions: &[[f32; 3]],
    yaw_rotations: &[f32],
    scales: &[f32],
) -> Vec<f32> {
    let n = positions.len();
    let mut out = Vec::with_capacity(n * 12);
    for i in 0..n {
        let p = positions[i];
        let yaw = if i < yaw_rotations.len() { yaw_rotations[i] } else { 0.0 };
        let s = if i < scales.len() { scales[i] } else { 1.0 };
        let (sin_y, cos_y) = (yaw.sin(), yaw.cos());

        out.push(cos_y * s);
        out.push(0.0);
        out.push(-sin_y * s);
        out.push(p[0]);

        out.push(0.0);
        out.push(s);
        out.push(0.0);
        out.push(p[1]);

        out.push(sin_y * s);
        out.push(0.0);
        out.push(cos_y * s);
        out.push(p[2]);
    }
    out
}

pub fn frustum_cull_spheres_kernel(
    planes_24: &[f32],
    spheres_4n: &[f32],
) -> Vec<i32> {
    if planes_24.len() < 24 {
        return (0..(spheres_4n.len() / 4) as i32).collect();
    }
    let count = spheres_4n.len() / 4;
    let mut visible = Vec::with_capacity(count);

    let mut p = [[0.0f32; 4]; 6];
    for i in 0..6 {
        p[i] = [
            planes_24[i * 4],
            planes_24[i * 4 + 1],
            planes_24[i * 4 + 2],
            planes_24[i * 4 + 3],
        ];
    }

    for i in 0..count {
        let base = i * 4;
        let x = spheres_4n[base];
        let y = spheres_4n[base + 1];
        let z = spheres_4n[base + 2];
        let r = spheres_4n[base + 3];

        let mut in_frustum = true;
        for plane in &p {
            let dist = plane[0] * x + plane[1] * y + plane[2] * z + plane[3];
            if dist < -r {
                in_frustum = false;
                break;
            }
        }
        if in_frustum {
            visible.push(i as i32);
        }
    }
    visible
}

#[inline(always)]
fn hash_2d(ix: i32, iz: i32) -> f32 {
    let mut h = ix.wrapping_mul(374761393).wrapping_add(iz.wrapping_mul(668265263));
    h = (h ^ (h >> 13)).wrapping_mul(1274126177);
    ((h ^ (h >> 16)) as f32) * (1.0 / 2147483648.0)
}

#[inline(always)]
fn smooth_interp(a: f32, b: f32, t: f32) -> f32 {
    let t_smooth = t * t * (3.0 - 2.0 * t);
    a + (b - a) * t_smooth
}

#[inline(always)]
fn perlin_2d(x: f32, z: f32) -> f32 {
    let x0 = x.floor() as i32;
    let z0 = z.floor() as i32;
    let x1 = x0 + 1;
    let z1 = z0 + 1;

    let fx = x - x.floor();
    let fz = z - z.floor();

    let v00 = hash_2d(x0, z0);
    let v10 = hash_2d(x1, z0);
    let v01 = hash_2d(x0, z1);
    let v11 = hash_2d(x1, z1);

    let i1 = smooth_interp(v00, v10, fx);
    let i2 = smooth_interp(v01, v11, fx);
    smooth_interp(i1, i2, fz)
}

pub fn eval_fbm_noise_kernel(
    xs: &[f32],
    zs: &[f32],
    octaves: i32,
    lacunarity: f32,
    gain: f32,
    freq: f32,
) -> Vec<f32> {
    let n = xs.len().min(zs.len());
    let mut out = Vec::with_capacity(n);
    let octs = octaves.clamp(1, 8);

    for i in 0..n {
        let mut x = xs[i] * freq;
        let mut z = zs[i] * freq;
        let mut amp = 1.0f32;
        let mut total = 0.0f32;
        let mut max_amp = 0.0f32;

        for _ in 0..octs {
            total += perlin_2d(x, z) * amp;
            max_amp += amp;
            amp *= gain;
            x *= lacunarity;
            z *= lacunarity;
        }

        out.push(if max_amp > 0.0 { total / max_amp } else { 0.0 });
    }
    out
}

pub fn query_nearby_entities_kernel(
    center: [f32; 3],
    max_dist: f32,
    positions: &[[f32; 3]],
) -> Vec<i32> {
    let max_dist_sq = max_dist * max_dist;
    let mut out = Vec::new();
    for (i, p) in positions.iter().enumerate() {
        let dx = p[0] - center[0];
        let dy = p[1] - center[1];
        let dz = p[2] - center[2];
        let d_sq = dx * dx + dy * dy + dz * dz;
        if d_sq <= max_dist_sq {
            out.push(i as i32);
        }
    }
    out
}

// ---------------------------------------------------------------------------
// Standard C ABI Exports for C / C++ / C# (P/Invoke) Integration
// ---------------------------------------------------------------------------

#[no_mangle]
pub unsafe extern "C" fn laststar_pack_transforms(
    positions_xyz: *const f32,
    yaw_rotations: *const f32,
    scales: *const f32,
    count: u32,
    out_transforms12: *mut f32,
) -> i32 {
    if positions_xyz.is_null() || out_transforms12.is_null() || count == 0 {
        return -1;
    }
    let pos_slice = std::slice::from_raw_parts(positions_xyz as *const [f32; 3], count as usize);
    let yaw_slice = if yaw_rotations.is_null() {
        &[]
    } else {
        std::slice::from_raw_parts(yaw_rotations, count as usize)
    };
    let scale_slice = if scales.is_null() {
        &[]
    } else {
        std::slice::from_raw_parts(scales, count as usize)
    };

    let packed = pack_multimesh_transforms_kernel(pos_slice, yaw_slice, scale_slice);
    std::ptr::copy_nonoverlapping(packed.as_ptr(), out_transforms12, packed.len());
    0
}

#[no_mangle]
pub unsafe extern "C" fn laststar_frustum_cull_spheres(
    planes_24: *const f32,
    spheres_4n: *const f32,
    count: u32,
    out_visible_indices: *mut i32,
    out_visible_count: *mut u32,
) -> i32 {
    if planes_24.is_null() || spheres_4n.is_null() || out_visible_indices.is_null() || out_visible_count.is_null() {
        return -1;
    }
    let planes = std::slice::from_raw_parts(planes_24, 24);
    let spheres = std::slice::from_raw_parts(spheres_4n, (count * 4) as usize);
    let visible = frustum_cull_spheres_kernel(planes, spheres);

    std::ptr::copy_nonoverlapping(visible.as_ptr(), out_visible_indices, visible.len());
    *out_visible_count = visible.len() as u32;
    0
}

#[no_mangle]
pub unsafe extern "C" fn laststar_eval_fbm_noise(
    xs: *const f32,
    zs: *const f32,
    count: u32,
    octaves: i32,
    lacunarity: f32,
    gain: f32,
    freq: f32,
    out_heights: *mut f32,
) -> i32 {
    if xs.is_null() || zs.is_null() || out_heights.is_null() || count == 0 {
        return -1;
    }
    let x_slice = std::slice::from_raw_parts(xs, count as usize);
    let z_slice = std::slice::from_raw_parts(zs, count as usize);
    let heights = eval_fbm_noise_kernel(x_slice, z_slice, octaves, lacunarity, gain, freq);
    std::ptr::copy_nonoverlapping(heights.as_ptr(), out_heights, heights.len());
    0
}

#[no_mangle]
pub unsafe extern "C" fn laststar_query_nearby(
    cx: f32,
    cy: f32,
    cz: f32,
    max_dist: f32,
    positions_xyz: *const f32,
    count: u32,
    out_indices: *mut i32,
    out_count: *mut u32,
) -> i32 {
    if positions_xyz.is_null() || out_indices.is_null() || out_count.is_null() {
        return -1;
    }
    let pos_slice = std::slice::from_raw_parts(positions_xyz as *const [f32; 3], count as usize);
    let indices = query_nearby_entities_kernel([cx, cy, cz], max_dist, pos_slice);
    std::ptr::copy_nonoverlapping(indices.as_ptr(), out_indices, indices.len());
    *out_count = indices.len() as u32;
    0
}

#[no_mangle]
pub unsafe extern "C" fn laststar_filter_grass(
    xs: *const f32,
    zs: *const f32,
    heights: *const f32,
    slopes: *const f32,
    blocked: *const i32,
    count: u32,
    sea_margin: f32,
    out_keep_indices: *mut i32,
    out_keep_count: *mut u32,
) -> i32 {
    if xs.is_null() || zs.is_null() || heights.is_null() || slopes.is_null() || blocked.is_null() || out_keep_indices.is_null() || out_keep_count.is_null() || count == 0 {
        return -1;
    }
    let n = count as usize;
    let xs_s = std::slice::from_raw_parts(xs, n);
    let zs_s = std::slice::from_raw_parts(zs, n);
    let hs_s = std::slice::from_raw_parts(heights, n);
    let ss_s = std::slice::from_raw_parts(slopes, n);
    let blk_s = std::slice::from_raw_parts(blocked, n);
    let keep = filter_grass_candidates_kernel(xs_s, zs_s, hs_s, ss_s, blk_s, sea_margin);
    std::ptr::copy_nonoverlapping(keep.as_ptr(), out_keep_indices, keep.len());
    *out_keep_count = keep.len() as u32;
    0
}

unsafe extern "C" fn call_native_info(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    _args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 0, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let cores = std::thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(1);
    let full = format!(
        "LastStarNative/{} (rust; arch={}; os={}; cores={})\0",
        env!("CARGO_PKG_VERSION"),
        std::env::consts::ARCH,
        std::env::consts::OS,
        cores
    );
    let mut s = Opaque::zero();
    (api.string_utf8)(s.ptr(), full.as_ptr() as *const c_char);
    (api.from_string)(r_return, s.ptr());
    (api.dtor_string)(s.ptr());
}

unsafe extern "C" fn call_eval_visibility_batch(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 12, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(viewer) = read_v3(api, args, 0, r_error) else { return };
    let Some(forward) = read_v3(api, args, 1, r_error) else { return };
    let Some(near_hold) = read_f32(api, args, 2, r_error) else { return };
    let Some(far_cull) = read_f32(api, args, 3, r_error) else { return };
    let Some(behind_cull) = read_f32(api, args, 4, r_error) else { return };
    let Some(grid_n) = read_int(api, args, 5, r_error) else { return };
    let Some(grid_step) = read_f32(api, args, 6, r_error) else { return };
    let Some(center_v3) = read_v3(api, args, 7, r_error) else { return };

    let Some(res) = with_packed_f32(api, args, 8, r_error, |heights| {
        with_packed_f32(api, args, 9, r_error, |boxes| {
            with_packed_v3(api, args, 10, r_error, |samples| {
                with_packed_i32(api, args, 11, r_error, |ranges| {
                    eval_visibility_kernel(
                        viewer,
                        forward,
                        near_hold,
                        far_cull,
                        behind_cull,
                        heights,
                        grid_n.max(0) as usize,
                        grid_step,
                        center_v3[0],
                        center_v3[2],
                        boxes,
                        samples,
                        ranges,
                    )
                })
            })
        })
    })
    .flatten()
    .flatten()
    .flatten() else {
        return;
    };
    return_packed_i32(api, &res, r_return);
}

unsafe extern "C" fn call_build_terrain_verts(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 3, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(quads) = read_int(api, args, 1, r_error) else { return };
    let Some(skirt_drop) = read_f32(api, args, 2, r_error) else { return };
    let Some(verts) = with_packed_v3(api, args, 0, r_error, |pts| {
        build_terrain_verts_kernel(pts, quads.max(0) as usize, skirt_drop)
    }) else {
        return;
    };
    return_packed_v3(api, &verts, r_return);
}

unsafe extern "C" fn call_build_terrain_uvs(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 1, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(uvs) = with_packed_v3(api, args, 0, r_error, |verts| build_terrain_uvs_kernel(verts)) else {
        return;
    };
    return_packed_v2(api, &uvs, r_return);
}

unsafe extern "C" fn call_build_terrain_normals(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 1, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(norms) = with_packed_v3(api, args, 0, r_error, |verts| build_terrain_normals_kernel(verts)) else {
        return;
    };
    return_packed_v3(api, &norms, r_return);
}

unsafe extern "C" fn call_filter_grass(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 6, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(sea_margin) = read_f32(api, args, 5, r_error) else { return };
    let Some(keep) = with_packed_f32(api, args, 0, r_error, |xs| {
        with_packed_f32(api, args, 1, r_error, |zs| {
            with_packed_f32(api, args, 2, r_error, |hs| {
                with_packed_f32(api, args, 3, r_error, |ss| {
                    with_packed_i32(api, args, 4, r_error, |blk| {
                        filter_grass_candidates_kernel(xs, zs, hs, ss, blk, sea_margin)
                    })
                })
            })
        })
    })
    .flatten()
    .flatten()
    .flatten()
    .flatten() else {
        return;
    };
    return_packed_i32(api, &keep, r_return);
}

unsafe extern "C" fn call_pack_multimesh_transforms(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 3, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(packed) = with_packed_v3(api, args, 0, r_error, |pos| {
        with_packed_f32(api, args, 1, r_error, |rot| {
            with_packed_f32(api, args, 2, r_error, |scales| {
                pack_multimesh_transforms_kernel(pos, rot, scales)
            })
        })
    })
    .flatten()
    .flatten() else {
        return;
    };
    return_packed_f32(api, &packed, r_return);
}

unsafe extern "C" fn call_frustum_cull_spheres(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 2, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(vis) = with_packed_f32(api, args, 0, r_error, |planes| {
        with_packed_f32(api, args, 1, r_error, |spheres| {
            frustum_cull_spheres_kernel(planes, spheres)
        })
    })
    .flatten() else {
        return;
    };
    return_packed_i32(api, &vis, r_return);
}

unsafe extern "C" fn call_eval_fbm_noise(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 6, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(octs) = read_int(api, args, 2, r_error) else { return };
    let Some(lac) = read_f32(api, args, 3, r_error) else { return };
    let Some(gain) = read_f32(api, args, 4, r_error) else { return };
    let Some(freq) = read_f32(api, args, 5, r_error) else { return };
    let Some(heights) = with_packed_f32(api, args, 0, r_error, |xs| {
        with_packed_f32(api, args, 1, r_error, |zs| {
            eval_fbm_noise_kernel(xs, zs, octs as i32, lac, gain, freq)
        })
    })
    .flatten() else {
        return;
    };
    return_packed_f32(api, &heights, r_return);
}

unsafe extern "C" fn call_query_nearby_entities(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 3, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(center) = read_v3(api, args, 0, r_error) else { return };
    let Some(max_dist) = read_f32(api, args, 1, r_error) else { return };
    let Some(indices) = with_packed_v3(api, args, 2, r_error, |pos| {
        query_nearby_entities_kernel(center, max_dist, pos)
    }) else {
        return;
    };
    return_packed_i32(api, &indices, r_return);
}

unsafe extern "C" fn create_instance(_userdata: *mut c_void) -> GDExtensionObjectPtr {
    let api = API.get().expect("api");
    let obj = (api.classdb_construct)(PARENT_SN.as_ptr() as *const c_void);
    let inst = Box::into_raw(Box::new(0x4C53_4E54u64)) as *mut c_void;
    (api.object_set_instance)(obj, CLASS_SN.as_ptr() as *const c_void, inst);
    obj
}

unsafe extern "C" fn free_instance(_userdata: *mut c_void, instance: GDExtensionClassInstancePtr) {
    if !instance.is_null() {
        drop(Box::from_raw(instance as *mut u64));
    }
}

unsafe fn register_method(
    api: &Api,
    name: &CStr,
    call_fn: unsafe extern "C" fn(
        *mut c_void,
        GDExtensionClassInstancePtr,
        *const GDExtensionConstVariantPtr,
        GDExtensionInt,
        GDExtensionVariantPtr,
        *mut GDExtensionCallError,
    ),
    ret_type: u32,
    arg_types: &[u32],
) {
    let method_sn = make_sn(api, name);
    let empty_sn = make_sn(api, c"");
    let mut empty_str = Opaque::zero();
    (api.string_utf8)(empty_str.ptr(), c"".as_ptr());

    let mut ret_info = GDExtensionPropertyInfo {
        prop_type: ret_type,
        name: (&empty_sn as *const Opaque) as *mut c_void,
        class_name: (&empty_sn as *const Opaque) as *mut c_void,
        hint: 0,
        hint_string: empty_str.ptr(),
        usage: PROPERTY_USAGE_DEFAULT,
    };
    let mut args_info: Vec<GDExtensionPropertyInfo> = arg_types
        .iter()
        .map(|&t| GDExtensionPropertyInfo {
            prop_type: t,
            name: (&empty_sn as *const Opaque) as *mut c_void,
            class_name: (&empty_sn as *const Opaque) as *mut c_void,
            hint: 0,
            hint_string: empty_str.ptr(),
            usage: PROPERTY_USAGE_DEFAULT,
        })
        .collect();
    let mut args_meta = vec![0u32; arg_types.len()];

    let info = GDExtensionClassMethodInfo {
        name: (&method_sn as *const Opaque) as *mut c_void,
        method_userdata: null_mut(),
        call_func: Some(call_fn),
        ptrcall_func: None,
        method_flags: METHOD_FLAG_NORMAL | METHOD_FLAG_CONST,
        has_return_value: if ret_type != VARIANT_NIL { 1 } else { 0 },
        return_value_info: &mut ret_info,
        return_value_metadata: 0,
        argument_count: args_info.len() as u32,
        arguments_info: if args_info.is_empty() { null_mut() } else { args_info.as_mut_ptr() },
        arguments_metadata: if args_meta.is_empty() { null_mut() } else { args_meta.as_mut_ptr() },
        default_argument_count: 0,
        default_arguments: null_mut(),
    };
    (api.register_method)(api.library, CLASS_SN.as_ptr() as *const c_void, &info);
    (api.dtor_sn)(method_sn.cptr() as *mut c_void);
    (api.dtor_sn)(empty_sn.cptr() as *mut c_void);
    (api.dtor_string)(empty_str.ptr());
}

unsafe extern "C" fn initialize_level(_userdata: *mut c_void, level: i32) {
    if level != INIT_LEVEL_SCENE {
        return;
    }
    let Some(api) = API.get() else { return };
    (api.sn_utf8)(CLASS_SN.as_mut_ptr() as *mut c_void, c"LastStarNative".as_ptr());
    (api.sn_utf8)(PARENT_SN.as_mut_ptr() as *mut c_void, c"RefCounted".as_ptr());

    let class_info = GDExtensionClassCreationInfo3 {
        is_virtual: 0,
        is_abstract: 0,
        is_exposed: 1,
        is_runtime: 0,
        set_func: None,
        get_func: None,
        get_property_list_func: None,
        free_property_list_func: None,
        property_can_revert_func: None,
        property_get_revert_func: None,
        validate_property_func: None,
        notification_func: None,
        to_string_func: None,
        reference_func: None,
        unreference_func: None,
        create_instance_func: Some(create_instance),
        free_instance_func: Some(free_instance),
        recreate_instance_func: None,
        get_virtual_func: None,
        get_virtual_call_data_func: None,
        call_virtual_with_data_func: None,
        get_rid_func: None,
        class_userdata: null_mut(),
    };
    (api.register_class3)(
        api.library,
        CLASS_SN.as_ptr() as *const c_void,
        PARENT_SN.as_ptr() as *const c_void,
        &class_info,
    );

    register_method(api, c"native_info", call_native_info, VARIANT_STRING, &[]);
    register_method(
        api,
        c"eval_visibility_batch",
        call_eval_visibility_batch,
        VARIANT_PACKED_INT32_ARRAY,
        &[
            VARIANT_VECTOR3,
            VARIANT_VECTOR3,
            VARIANT_FLOAT,
            VARIANT_FLOAT,
            VARIANT_FLOAT,
            VARIANT_INT,
            VARIANT_FLOAT,
            VARIANT_VECTOR3,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_VECTOR3_ARRAY,
            VARIANT_PACKED_INT32_ARRAY,
        ],
    );
    register_method(
        api,
        c"build_terrain_verts",
        call_build_terrain_verts,
        VARIANT_PACKED_VECTOR3_ARRAY,
        &[VARIANT_PACKED_VECTOR3_ARRAY, VARIANT_INT, VARIANT_FLOAT],
    );
    register_method(
        api,
        c"build_terrain_uvs",
        call_build_terrain_uvs,
        VARIANT_PACKED_VECTOR2_ARRAY,
        &[VARIANT_PACKED_VECTOR3_ARRAY],
    );
    register_method(
        api,
        c"build_terrain_normals",
        call_build_terrain_normals,
        VARIANT_PACKED_VECTOR3_ARRAY,
        &[VARIANT_PACKED_VECTOR3_ARRAY],
    );
    register_method(
        api,
        c"filter_grass_candidates",
        call_filter_grass,
        VARIANT_PACKED_INT32_ARRAY,
        &[
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_INT32_ARRAY,
            VARIANT_FLOAT,
        ],
    );
    register_method(
        api,
        c"discord_rpc_start",
        call_discord_rpc_start,
        VARIANT_INT,
        &[VARIANT_PACKED_INT32_ARRAY, VARIANT_PACKED_INT32_ARRAY],
    );
    register_method(
        api,
        c"discord_rpc_update",
        call_discord_rpc_update,
        VARIANT_INT,
        &[VARIANT_PACKED_INT32_ARRAY],
    );
    register_method(
        api,
        c"discord_rpc_stop",
        call_discord_rpc_stop,
        VARIANT_INT,
        &[],
    );
    register_method(
        api,
        c"discord_rpc_status",
        call_discord_rpc_status,
        VARIANT_STRING,
        &[],
    );
    register_method(
        api,
        c"pack_multimesh_transforms",
        call_pack_multimesh_transforms,
        VARIANT_PACKED_FLOAT32_ARRAY,
        &[
            VARIANT_PACKED_VECTOR3_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
        ],
    );
    register_method(
        api,
        c"frustum_cull_spheres",
        call_frustum_cull_spheres,
        VARIANT_PACKED_INT32_ARRAY,
        &[
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
        ],
    );
    register_method(
        api,
        c"eval_fbm_noise_batch",
        call_eval_fbm_noise,
        VARIANT_PACKED_FLOAT32_ARRAY,
        &[
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_PACKED_FLOAT32_ARRAY,
            VARIANT_INT,
            VARIANT_FLOAT,
            VARIANT_FLOAT,
            VARIANT_FLOAT,
        ],
    );
    register_method(
        api,
        c"query_nearby_entities",
        call_query_nearby_entities,
        VARIANT_PACKED_INT32_ARRAY,
        &[
            VARIANT_VECTOR3,
            VARIANT_FLOAT,
            VARIANT_PACKED_VECTOR3_ARRAY,
        ],
    );
}

const IPC_OP_HANDSHAKE: u32 = 0;
const IPC_OP_FRAME: u32 = 1;
const IPC_OP_CLOSE: u32 = 2;
const IPC_OP_PING: u32 = 3;
const IPC_OP_PONG: u32 = 4;

fn encode_ipc_frame(op: u32, payload: &[u8]) -> Vec<u8> {
    let mut buf = Vec::with_capacity(8 + payload.len());
    buf.extend_from_slice(&op.to_le_bytes());
    buf.extend_from_slice(&(payload.len() as u32).to_le_bytes());
    buf.extend_from_slice(payload);
    buf
}

fn decode_ipc_frame_header(hdr: &[u8; 8]) -> (u32, usize) {
    let op = u32::from_le_bytes([hdr[0], hdr[1], hdr[2], hdr[3]]);
    let len = u32::from_le_bytes([hdr[4], hdr[5], hdr[6], hdr[7]]) as usize;
    (op, len)
}

fn build_handshake_json(client_id: &str) -> String {
    let clean: String = client_id
        .chars()
        .filter(|c| c.is_ascii_alphanumeric() || *c == '_' || *c == '-')
        .collect();
    format!("{{\"v\":1,\"client_id\":\"{}\"}}", clean)
}

fn build_set_activity_json(pid: u32, activity_json: &str, nonce: u64) -> String {
    let trimmed = activity_json.trim();
    let body = if trimmed.is_empty() { "{}" } else { trimmed };
    format!(
        "{{\"cmd\":\"SET_ACTIVITY\",\"args\":{{\"pid\":{},\"activity\":{}}},\"nonce\":\"ls_{}\"}}",
        pid, body, nonce
    )
}

fn bytes_from_i32_slice(slice: &[i32]) -> String {
    let mut raw = Vec::with_capacity(slice.len());
    for &b in slice {
        raw.push((b & 0xFF) as u8);
    }
    String::from_utf8_lossy(&raw).into_owned()
}

struct RpcShared {
    running: bool,
    connected: bool,
    status: &'static str,
    client_id: String,
    activity_json: String,
    dirty: bool,
    generation: u64,
}

struct RpcManager {
    shared: Arc<(Mutex<RpcShared>, Condvar)>,
    worker: Mutex<Option<std::thread::JoinHandle<()>>>,
}

static RPC_MANAGER: OnceLock<RpcManager> = OnceLock::new();

fn rpc_manager() -> &'static RpcManager {
    RPC_MANAGER.get_or_init(|| RpcManager {
        shared: Arc::new((
            Mutex::new(RpcShared {
                running: false,
                connected: false,
                status: "stopped",
                client_id: String::new(),
                activity_json: String::new(),
                dirty: false,
                generation: 0,
            }),
            Condvar::new(),
        )),
        worker: Mutex::new(None),
    })
}

enum IpcPoll {
    NoData,
    Frame(u32, Vec<u8>),
    Disconnected,
}

#[cfg(unix)]
mod ipc_platform {
    use super::*;
    use std::io::{Read, Write};
    use std::os::unix::ffi::OsStrExt;
    use std::os::unix::net::UnixStream;

    pub const SUPPORTED: bool = true;

    pub struct Pipe {
        stream: UnixStream,
    }

    pub fn connect() -> Option<Pipe> {
        // Try Linux / Android abstract namespace sockets first (\0discord-ipc-0..9)
        for idx in 0..10 {
            let mut name = Vec::from(b"\0discord-ipc-");
            name.extend_from_slice(idx.to_string().as_bytes());
            let path = std::path::Path::new(std::ffi::OsStr::from_bytes(&name));
            if let Ok(stream) = UnixStream::connect(path) {
                let _ = stream.set_read_timeout(Some(Duration::from_millis(200)));
                let _ = stream.set_write_timeout(Some(Duration::from_secs(2)));
                return Some(Pipe { stream });
            }
        }

        let mut bases = Vec::new();
        for var in ["XDG_RUNTIME_DIR", "TMPDIR", "TMP", "TEMP"] {
            if let Ok(v) = std::env::var(var) {
                if !v.trim().is_empty() {
                    bases.push(v);
                }
            }
        }
        bases.push("/tmp".to_string());
        for base in &bases {
            let trimmed = base.trim_end_matches('/');
            for prefix in [
                format!("{}", trimmed),
                format!("{}/app/com.discordapp.Discord", trimmed),
                format!("{}/snap.discord", trimmed),
            ] {
                for idx in 0..10 {
                    let path = format!("{}/discord-ipc-{}", prefix, idx);
                    if let Ok(stream) = UnixStream::connect(&path) {
                        let _ = stream.set_read_timeout(Some(Duration::from_millis(200)));
                        let _ = stream.set_write_timeout(Some(Duration::from_secs(2)));
                        return Some(Pipe { stream });
                    }
                }
            }
        }
        None
    }

    impl Pipe {
        pub fn write_frame(&mut self, op: u32, payload: &[u8]) -> bool {
            let bytes = encode_ipc_frame(op, payload);
            self.stream.write_all(&bytes).is_ok()
        }

        pub fn poll_frame(&mut self) -> IpcPoll {
            let mut hdr = [0u8; 8];
            match self.stream.read_exact(&mut hdr) {
                Ok(()) => {}
                Err(e)
                    if e.kind() == std::io::ErrorKind::WouldBlock
                        || e.kind() == std::io::ErrorKind::TimedOut =>
                {
                    return IpcPoll::NoData;
                }
                Err(_) => return IpcPoll::Disconnected,
            }
            let (op, len) = decode_ipc_frame_header(&hdr);
            if len > 1_048_576 {
                return IpcPoll::Disconnected;
            }
            let mut buf = vec![0u8; len];
            if len > 0 && self.stream.read_exact(&mut buf).is_err() {
                return IpcPoll::Disconnected;
            }
            IpcPoll::Frame(op, buf)
        }
    }
}

#[cfg(windows)]
mod ipc_platform {
    use super::*;
    use std::fs::{File, OpenOptions};
    use std::io::{Read, Write};
    use std::os::windows::io::AsRawHandle;

    pub const SUPPORTED: bool = true;

    extern "system" {
        fn PeekNamedPipe(
            h_named_pipe: *mut c_void,
            lp_buffer: *mut c_void,
            n_buffer_size: u32,
            lp_bytes_read: *mut u32,
            lp_total_bytes_avail: *mut u32,
            lp_bytes_left_this_message: *mut u32,
        ) -> i32;
    }

    pub struct Pipe {
        file: File,
    }

    pub fn connect() -> Option<Pipe> {
        for idx in 0..10 {
            let path = format!("\\\\.\\pipe\\discord-ipc-{}", idx);
            if let Ok(file) = OpenOptions::new().read(true).write(true).open(&path) {
                return Some(Pipe { file });
            }
        }
        None
    }

    impl Pipe {
        pub fn write_frame(&mut self, op: u32, payload: &[u8]) -> bool {
            let bytes = encode_ipc_frame(op, payload);
            self.file.write_all(&bytes).is_ok() && self.file.flush().is_ok()
        }

        pub fn poll_frame(&mut self) -> IpcPoll {
            let mut avail: u32 = 0;
            let ok = unsafe {
                PeekNamedPipe(
                    self.file.as_raw_handle() as *mut c_void,
                    null_mut(),
                    0,
                    null_mut(),
                    &mut avail,
                    null_mut(),
                )
            };
            if ok == 0 {
                return IpcPoll::Disconnected;
            }
            if avail < 8 {
                return IpcPoll::NoData;
            }
            let mut hdr = [0u8; 8];
            if self.file.read_exact(&mut hdr).is_err() {
                return IpcPoll::Disconnected;
            }
            let (op, len) = decode_ipc_frame_header(&hdr);
            if len > 1_048_576 {
                return IpcPoll::Disconnected;
            }
            let mut buf = vec![0u8; len];
            if len > 0 && self.file.read_exact(&mut buf).is_err() {
                return IpcPoll::Disconnected;
            }
            IpcPoll::Frame(op, buf)
        }
    }
}

#[cfg(not(any(windows, unix)))]
mod ipc_platform {
    use super::*;

    pub const SUPPORTED: bool = false;

    pub struct Pipe;

    pub fn connect() -> Option<Pipe> {
        None
    }

    impl Pipe {
        pub fn write_frame(&mut self, _op: u32, _payload: &[u8]) -> bool {
            false
        }

        pub fn poll_frame(&mut self) -> IpcPoll {
            IpcPoll::Disconnected
        }
    }
}

fn run_discord_rpc_worker(shared: Arc<(Mutex<RpcShared>, Condvar)>) {
    let (lock, cvar) = &*shared;
    let pid = std::process::id();
    let mut nonce: u64 = 1;
    loop {
        let client_id = {
            let mut guard = lock.lock().unwrap();
            if !guard.running {
                guard.connected = false;
                guard.status = "stopped";
                return;
            }
            if !ipc_platform::SUPPORTED {
                guard.connected = false;
                guard.status = "unsupported";
                guard.running = false;
                return;
            }
            guard.connected = false;
            guard.status = "connecting";
            guard.client_id.clone()
        };

        if client_id.trim().is_empty() {
            let guard = lock.lock().unwrap();
            if !guard.running {
                return;
            }
            let _ = cvar.wait_timeout(guard, Duration::from_secs(2)).unwrap();
            continue;
        }

        let Some(mut pipe) = ipc_platform::connect() else {
            let guard = lock.lock().unwrap();
            if !guard.running {
                return;
            }
            let _ = cvar.wait_timeout(guard, Duration::from_secs(3)).unwrap();
            continue;
        };

        let hs = build_handshake_json(&client_id);
        if !pipe.write_frame(IPC_OP_HANDSHAKE, hs.as_bytes()) {
            let guard = lock.lock().unwrap();
            if !guard.running {
                return;
            }
            let _ = cvar.wait_timeout(guard, Duration::from_secs(2)).unwrap();
            continue;
        }

        let ready_deadline = Instant::now() + Duration::from_secs(2);
        let mut handshake_ok = false;
        while Instant::now() < ready_deadline {
            match pipe.poll_frame() {
                IpcPoll::Frame(IPC_OP_FRAME, _) => {
                    handshake_ok = true;
                    break;
                }
                IpcPoll::Frame(IPC_OP_PING, payload) => {
                    if !pipe.write_frame(IPC_OP_PONG, &payload) {
                        break;
                    }
                }
                IpcPoll::Frame(IPC_OP_CLOSE, _) | IpcPoll::Disconnected => break,
                IpcPoll::NoData | IpcPoll::Frame(_, _) => std::thread::sleep(Duration::from_millis(25)),
            }
        }
        if !handshake_ok {
            let guard = lock.lock().unwrap();
            if !guard.running {
                return;
            }
            let _ = cvar.wait_timeout(guard, Duration::from_secs(2)).unwrap();
            continue;
        }

        let active_gen = {
            let mut guard = lock.lock().unwrap();
            if !guard.running {
                let _ = pipe.write_frame(IPC_OP_CLOSE, b"{}");
                return;
            }
            guard.connected = true;
            guard.status = "connected";
            guard.dirty = true;
            guard.generation
        };

        let mut last_sent = Instant::now() - Duration::from_secs(60);
        loop {
            let mut drain_err = false;
            loop {
                match pipe.poll_frame() {
                    IpcPoll::NoData => break,
                    IpcPoll::Frame(IPC_OP_PING, payload) => {
                        if !pipe.write_frame(IPC_OP_PONG, &payload) {
                            drain_err = true;
                            break;
                        }
                    }
                    IpcPoll::Frame(IPC_OP_CLOSE, _) | IpcPoll::Disconnected => {
                        drain_err = true;
                        break;
                    }
                    IpcPoll::Frame(_, _) => {}
                }
            }
            if drain_err {
                break;
            }

            let maybe_payload = {
                let mut guard = lock.lock().unwrap();
                if !guard.running {
                    let _ = pipe.write_frame(IPC_OP_CLOSE, b"{}");
                    guard.connected = false;
                    guard.status = "stopped";
                    return;
                }
                if guard.generation != active_gen {
                    None
                } else if guard.dirty || last_sent.elapsed() >= Duration::from_secs(12) {
                    guard.dirty = false;
                    let json = guard.activity_json.clone();
                    Some(Some(json))
                } else {
                    Some(None)
                }
            };

            match maybe_payload {
                None => break,
                Some(Some(activity_json)) => {
                    if !activity_json.trim().is_empty() {
                        nonce = nonce.wrapping_add(1);
                        let cmd = build_set_activity_json(pid, &activity_json, nonce);
                        if !pipe.write_frame(IPC_OP_FRAME, cmd.as_bytes()) {
                            break;
                        }
                    }
                    last_sent = Instant::now();
                }
                Some(None) => {}
            }

            let guard = lock.lock().unwrap();
            if !guard.running {
                let _ = pipe.write_frame(IPC_OP_CLOSE, b"{}");
                drop(guard);
                break;
            }
            if guard.generation != active_gen {
                break;
            }
            if !guard.dirty {
                let _ = cvar.wait_timeout(guard, Duration::from_millis(350)).unwrap();
            }
        }

        let mut guard = lock.lock().unwrap();
        guard.connected = false;
        if !guard.running {
            guard.status = "stopped";
            return;
        }
        guard.status = "connecting";
    }
}

fn start_discord_rpc_worker(client_id: String, activity_json: String) -> i64 {
    if !ipc_platform::SUPPORTED {
        let (lock, _cvar) = &*rpc_manager().shared;
        let mut guard = lock.lock().unwrap();
        guard.status = "unsupported";
        guard.connected = false;
        return 0;
    }
    let mgr = rpc_manager();
    let (lock, cvar) = &*mgr.shared;
    {
        let mut guard = lock.lock().unwrap();
        if guard.client_id != client_id {
            guard.generation = guard.generation.wrapping_add(1);
        }
        guard.client_id = client_id;
        guard.activity_json = activity_json;
        guard.dirty = true;
        guard.running = true;
        cvar.notify_all();
    }
    let mut handle_slot = mgr.worker.lock().unwrap();
    let need_spawn = match &*handle_slot {
        Some(h) => h.is_finished(),
        None => true,
    };
    if need_spawn {
        if let Some(old) = handle_slot.take() {
            let _ = old.join();
        }
        let shared = Arc::clone(&mgr.shared);
        let h = std::thread::Builder::new()
            .name("laststar-discord-rpc".to_string())
            .spawn(move || run_discord_rpc_worker(shared))
            .ok();
        *handle_slot = h;
    }
    1
}

fn update_discord_rpc_worker(activity_json: String) -> i64 {
    let mgr = rpc_manager();
    let (lock, cvar) = &*mgr.shared;
    let mut guard = lock.lock().unwrap();
    guard.activity_json = activity_json;
    guard.dirty = true;
    cvar.notify_all();
    if guard.connected { 1 } else { 0 }
}

fn stop_discord_rpc_worker() {
    let Some(mgr) = RPC_MANAGER.get() else { return };
    let (lock, cvar) = &*mgr.shared;
    {
        let mut guard = lock.lock().unwrap();
        guard.running = false;
        guard.connected = false;
        guard.status = "stopped";
        cvar.notify_all();
    }
    if let Ok(mut slot) = mgr.worker.lock() {
        if let Some(h) = slot.take() {
            let _ = h.join();
        }
    }
}

unsafe extern "C" fn call_discord_rpc_start(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 2, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(client_id) = with_packed_i32(api, args, 0, r_error, bytes_from_i32_slice) else {
        return;
    };
    let Some(activity_json) = with_packed_i32(api, args, 1, r_error, bytes_from_i32_slice) else {
        return;
    };
    let res = start_discord_rpc_worker(client_id, activity_json);
    return_int(api, res, r_return);
}

unsafe extern "C" fn call_discord_rpc_update(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 1, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let Some(activity_json) = with_packed_i32(api, args, 0, r_error, bytes_from_i32_slice) else {
        return;
    };
    let res = update_discord_rpc_worker(activity_json);
    return_int(api, res, r_return);
}

unsafe extern "C" fn call_discord_rpc_stop(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    _args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 0, r_error) {
        return;
    }
    let api = API.get().expect("api");
    stop_discord_rpc_worker();
    return_int(api, 1, r_return);
}

unsafe extern "C" fn call_discord_rpc_status(
    _ud: *mut c_void,
    _inst: GDExtensionClassInstancePtr,
    _args: *const GDExtensionConstVariantPtr,
    arg_count: GDExtensionInt,
    r_return: GDExtensionVariantPtr,
    r_error: *mut GDExtensionCallError,
) {
    if !check_argc(arg_count, 0, r_error) {
        return;
    }
    let api = API.get().expect("api");
    let status = if let Some(mgr) = RPC_MANAGER.get() {
        mgr.shared.0.lock().unwrap().status
    } else if !ipc_platform::SUPPORTED {
        "unsupported"
    } else {
        "stopped"
    };
    let ctext = format!("{}\0", status);
    let mut s = Opaque::zero();
    (api.string_utf8)(s.ptr(), ctext.as_ptr() as *const c_char);
    (api.from_string)(r_return, s.ptr());
    (api.dtor_string)(s.ptr());
}

unsafe extern "C" fn deinitialize_level(_userdata: *mut c_void, level: i32) {
    if level != INIT_LEVEL_SCENE {
        return;
    }
    stop_discord_rpc_worker();
    if let Some(api) = API.get() {
        (api.dtor_sn)(CLASS_SN.as_mut_ptr() as *mut c_void);
        (api.dtor_sn)(PARENT_SN.as_mut_ptr() as *mut c_void);
    }
}

#[no_mangle]
pub unsafe extern "C" fn laststar_rust_init(
    get_proc: GetProcAddressFn,
    library: GDExtensionClassLibraryPtr,
    r_init: *mut GDExtensionInitialization,
) -> GDExtensionBool {
    let variant_get_type: FnVariantGetType = proc(get_proc, c"variant_get_type");
    let get_from: FnGetVariantFromTypeCtor = proc(get_proc, c"get_variant_from_type_constructor");
    let get_to: FnGetVariantToTypeCtor = proc(get_proc, c"get_variant_to_type_constructor");
    let get_builtin: FnVariantGetPtrBuiltinMethod = proc(get_proc, c"variant_get_ptr_builtin_method");
    let get_ctor: FnVariantGetPtrCtor = proc(get_proc, c"variant_get_ptr_constructor");
    let get_dtor: FnVariantGetPtrDtor = proc(get_proc, c"variant_get_ptr_destructor");
    let sn_utf8: FnStringNameNewUtf8 = proc(get_proc, c"string_name_new_with_utf8_chars");
    let string_utf8: FnStringNewUtf8 = proc(get_proc, c"string_new_with_utf8_chars");

    let mut sn_size = Opaque::zero();
    let mut sn_resize = Opaque::zero();
    sn_utf8(sn_size.ptr(), c"size".as_ptr());
    sn_utf8(sn_resize.ptr(), c"resize".as_ptr());
    let dtor_sn = get_dtor(21);

    const HASH_SIZE: i64 = 3173160232;
    const HASH_RESIZE: i64 = 848867239;

    let api = Api {
        library,
        variant_get_type,
        from_int: get_from(VARIANT_INT),
        from_string: get_from(VARIANT_STRING),
        from_packed_i32: get_from(VARIANT_PACKED_INT32_ARRAY),
        from_packed_f32: get_from(VARIANT_PACKED_FLOAT32_ARRAY),
        from_packed_v2: get_from(VARIANT_PACKED_VECTOR2_ARRAY),
        from_packed_v3: get_from(VARIANT_PACKED_VECTOR3_ARRAY),
        to_int: get_to(VARIANT_INT),
        to_float: get_to(VARIANT_FLOAT),
        to_v3: get_to(VARIANT_VECTOR3),
        to_packed_i32: get_to(VARIANT_PACKED_INT32_ARRAY),
        to_packed_f32: get_to(VARIANT_PACKED_FLOAT32_ARRAY),
        to_packed_v3: get_to(VARIANT_PACKED_VECTOR3_ARRAY),
        ctor_packed_i32: get_ctor(VARIANT_PACKED_INT32_ARRAY, 0),
        ctor_packed_f32: get_ctor(VARIANT_PACKED_FLOAT32_ARRAY, 0),
        ctor_packed_v2: get_ctor(VARIANT_PACKED_VECTOR2_ARRAY, 0),
        ctor_packed_v3: get_ctor(VARIANT_PACKED_VECTOR3_ARRAY, 0),
        dtor_string: get_dtor(VARIANT_STRING),
        dtor_sn,
        dtor_packed_i32: get_dtor(VARIANT_PACKED_INT32_ARRAY),
        dtor_packed_f32: get_dtor(VARIANT_PACKED_FLOAT32_ARRAY),
        dtor_packed_v2: get_dtor(VARIANT_PACKED_VECTOR2_ARRAY),
        dtor_packed_v3: get_dtor(VARIANT_PACKED_VECTOR3_ARRAY),
        packed_i32_size: get_builtin(VARIANT_PACKED_INT32_ARRAY, sn_size.cptr(), HASH_SIZE),
        packed_i32_resize: get_builtin(VARIANT_PACKED_INT32_ARRAY, sn_resize.cptr(), HASH_RESIZE),
        packed_f32_size: get_builtin(VARIANT_PACKED_FLOAT32_ARRAY, sn_size.cptr(), HASH_SIZE),
        packed_f32_resize: get_builtin(VARIANT_PACKED_FLOAT32_ARRAY, sn_resize.cptr(), HASH_RESIZE),
        packed_v2_resize: get_builtin(VARIANT_PACKED_VECTOR2_ARRAY, sn_resize.cptr(), HASH_RESIZE),
        packed_v3_size: get_builtin(VARIANT_PACKED_VECTOR3_ARRAY, sn_size.cptr(), HASH_SIZE),
        packed_v3_resize: get_builtin(VARIANT_PACKED_VECTOR3_ARRAY, sn_resize.cptr(), HASH_RESIZE),
        packed_i32_idx: proc(get_proc, c"packed_int32_array_operator_index"),
        packed_i32_idx_c: proc(get_proc, c"packed_int32_array_operator_index_const"),
        packed_f32_idx: proc(get_proc, c"packed_float32_array_operator_index"),
        packed_f32_idx_c: proc(get_proc, c"packed_float32_array_operator_index_const"),
        packed_v2_idx: proc(get_proc, c"packed_vector2_array_operator_index"),
        packed_v3_idx: proc(get_proc, c"packed_vector3_array_operator_index"),
        packed_v3_idx_c: proc(get_proc, c"packed_vector3_array_operator_index_const"),
        string_utf8,
        sn_utf8,
        classdb_construct: proc(get_proc, c"classdb_construct_object"),
        object_set_instance: proc(get_proc, c"object_set_instance"),
        register_class3: proc(get_proc, c"classdb_register_extension_class3"),
        register_method: proc(get_proc, c"classdb_register_extension_class_method"),
    };
    dtor_sn(sn_size.ptr());
    dtor_sn(sn_resize.ptr());
    let _ = API.set(api);

    (*r_init).minimum_initialization_level = INIT_LEVEL_SCENE;
    (*r_init).userdata = null_mut();
    (*r_init).initialize = Some(initialize_level);
    (*r_init).deinitialize = Some(deinitialize_level);
    1
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn visibility_box_and_ridge_occlusion() {
        let mut heights = vec![0.0f32; 25];
        heights[12] = 10.0;
        let boxes = [5.0f32, 0.0, -2.0, 7.0, 5.0, 2.0];
        let samples = [
            [0.0, 0.2, 2.0], [0.0, 0.6, 2.0], [0.0, 1.1, 2.0],
            [8.5, 0.5, 0.0], [8.5, 1.0, 0.0], [8.5, 1.5, 0.0],
            [2.0, 2.0, -3.0],
        ];
        let ranges = [0, 3, 6, 7];
        let res = eval_visibility_kernel(
            [0.0, 1.5, -6.0],
            [0.0, 0.0, 1.0],
            1.0,
            200.0,
            20.0,
            &heights,
            5,
            2.0,
            0.0,
            0.0,
            &boxes,
            &samples,
            &ranges,
        );
        assert_eq!(res, vec![0, 0, 1]);
    }

    #[test]
    fn terrain_verts_uvs_and_normals_face_up() {
        let pts = vec![
            [0.0, 0.0, 0.0],
            [1.0, 0.0, 0.0],
            [0.0, 0.0, 1.0],
            [1.0, 0.0, 1.0],
        ];
        let verts = build_terrain_verts_kernel(&pts, 1, 6.0);
        assert_eq!(verts.len(), 6 + 4 * 6);
        let uvs = build_terrain_uvs_kernel(&verts);
        assert_eq!(uvs.len(), verts.len());
        let norms = build_terrain_normals_kernel(&verts);
        for i in 0..6 {
            assert!(norms[i][1] > 0.70, "ground normal must face +Y: {:?}", norms[i]);
        }
    }

    #[test]
    fn fast_math_accuracy() {
        for &v in &[0.25f32, 1.0, 2.0, 9.5, 144.0, 62500.0] {
            let approx = fast_rsqrt(v);
            let exact = 1.0 / v.sqrt();
            assert!((approx - exact).abs() / exact < 1e-4, "rsqrt mismatch at {}: {} vs {}", v, approx, exact);
        }
    }

    #[test]
    fn visibility_parallel_multicore_matches_single() {
        let heights = vec![0.0f32; 25];
        let boxes = [5.0f32, 0.0, -2.0, 7.0, 5.0, 2.0];
        let mut samples = Vec::new();
        let mut ranges = vec![0i32];
        for i in 0..64 {
            let z = ((i % 4) as f32) * 0.4;
            if i % 2 == 0 {
                samples.push([8.5, 1.0, z]);
            } else {
                samples.push([2.0, 1.0, -3.0]);
            }
            ranges.push(samples.len() as i32);
        }
        let res = eval_visibility_kernel(
            [0.0, 1.5, -6.0],
            [0.0, 0.0, 1.0],
            1.0,
            200.0,
            20.0,
            &heights,
            5,
            2.0,
            0.0,
            0.0,
            &boxes,
            &samples,
            &ranges,
        );
        assert_eq!(res.len(), 64);
        for i in 0..64 {
            let expected = if i % 2 == 0 { 0 } else { 1 };
            assert_eq!(res[i], expected, "mismatch at entity {}", i);
        }
    }

    #[test]
    fn grass_filter_rejects_water_cliffs_and_blocked() {
        let xs = [0.0, 1.0, 2.0, 3.0];
        let zs = [0.0, 1.0, 2.0, 3.0];
        let hs = [5.0, 0.2, 95.0, 10.0];
        let ss = [0.2, 0.2, 0.2, 0.9];
        let blk = [0, 0, 0, 0];
        let keep = filter_grass_candidates_kernel(&xs, &zs, &hs, &ss, &blk, 0.9);
        assert_eq!(keep, vec![0]);
    }

    #[test]
    fn discord_rpc_ipc_frame_roundtrip_and_payload() {
        let hs = build_handshake_json("1234567890\"bad");
        assert_eq!(hs, "{\"v\":1,\"client_id\":\"1234567890bad\"}");
        let cmd = build_set_activity_json(42, "{\"details\":\"Playing\"}", 7);
        assert!(cmd.contains("\"cmd\":\"SET_ACTIVITY\""));
        assert!(cmd.contains("\"pid\":42"));
        assert!(cmd.contains("\"nonce\":\"ls_7\""));
        let frame = encode_ipc_frame(IPC_OP_FRAME, cmd.as_bytes());
        assert_eq!(frame.len(), 8 + cmd.len());
        let hdr: [u8; 8] = frame[0..8].try_into().unwrap();
        let (op, len) = decode_ipc_frame_header(&hdr);
        assert_eq!(op, IPC_OP_FRAME);
        assert_eq!(len, cmd.len());
        let decoded = bytes_from_i32_slice(&[72, 101, 121]);
        assert_eq!(decoded, "Hey");
    }

    #[test]
    fn test_pack_multimesh_transforms() {
        let pos = [[10.0, 20.0, 30.0], [0.0, 5.0, 0.0]];
        let yaws = [0.0, std::f32::consts::FRAC_PI_2];
        let scales = [2.0, 1.0];
        let packed = pack_multimesh_transforms_kernel(&pos, &yaws, &scales);
        assert_eq!(packed.len(), 24);
        assert!((packed[0] - 2.0).abs() < 1e-5);
        assert!((packed[3] - 10.0).abs() < 1e-5);
        assert!((packed[7] - 20.0).abs() < 1e-5);
        assert!((packed[11] - 30.0).abs() < 1e-5);
    }

    #[test]
    fn test_frustum_cull_spheres() {
        let planes = [
            1.0, 0.0, 0.0, 100.0,
            -1.0, 0.0, 0.0, 100.0,
            0.0, 1.0, 0.0, 100.0,
            0.0, -1.0, 0.0, 100.0,
            0.0, 0.0, 1.0, 100.0,
            0.0, 0.0, -1.0, 100.0,
        ];
        let spheres = [
            0.0, 0.0, 0.0, 5.0,
            200.0, 0.0, 0.0, 5.0,
            50.0, 50.0, 50.0, 1.0,
        ];
        let vis = frustum_cull_spheres_kernel(&planes, &spheres);
        assert_eq!(vis, vec![0, 2]);
    }

    #[test]
    fn test_eval_fbm_noise() {
        let xs = [0.0, 10.0, 20.0];
        let zs = [0.0, 10.0, 20.0];
        let heights = eval_fbm_noise_kernel(&xs, &zs, 4, 2.0, 0.5, 0.05);
        assert_eq!(heights.len(), 3);
        for h in &heights {
            assert!(*h >= -1.0 && *h <= 1.0, "noise height out of bounds: {}", h);
        }
    }

    #[test]
    fn test_query_nearby_entities() {
        let center = [0.0, 0.0, 0.0];
        let pos = [
            [1.0, 2.0, 1.0],
            [10.0, 0.0, 0.0],
            [2.0, 2.0, 2.0],
            [50.0, 50.0, 50.0],
        ];
        let nearby = query_nearby_entities_kernel(center, 5.0, &pos);
        assert_eq!(nearby, vec![0, 2]);
    }
}
