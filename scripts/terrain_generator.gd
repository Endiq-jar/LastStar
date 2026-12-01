extends Node3D
## A 10 km world, streamed around the player.
##
## The valley used to be one 900 m mesh with a rim of mountains at 300 m, which
## is a bowl: however far you walk, the wall is always just there. This is the
## same landscape at ten kilometres across, with the mountains moved out to 2.4 km
## and a sea bay in the south-east that the river runs into.
##
## Nothing about that scale is affordable as one mesh. 10 km at the old 3.1 m
## tessellation is ten million vertices, and one mesh that big can never be
## frustum-culled anyway. So the ground is drawn in three layers, all sampled from
## the same analytic height function:
##
##   near  96 m tiles, 4 m quads, a 480 m window around the player   (~29k tris)
##   mid   672 m tiles, 32 m quads, a 4.7 km window around the player (~43k tris)
##   far   one static shell over the whole map at 160 m cells          (~8k tris)
##
## The mid tiles leave a hole exactly the shape of the near window (both are
## aligned to 32 m, so the hole has clean edges) and the near tiles drop a skirt
## over their own edges so the coarse/fine seam cannot show sky through it. The
## far shell is sunk 10 m so it never z-fights with anything above it; from the
## valley floor it is only visible past the mid window, which is past the
## mountains.
##
## get_height_at() remains the single authority for the world's shape - physics,
## prop placement, grass and the culler all call it - so the three layers can
## never disagree about where the ground is.

## The whole map, metres across. The playable core is the middle half of it.
const BIOMES := preload("res://scripts/biome_regions.gd")
const NativeBridge := preload("res://scripts/performance/native_bridge.gd")
const SETTLEMENTS := preload("res://scripts/settlement_data.gd")
const BATCHER := preload("res://scripts/performance/immediate_batcher.gd")
const VILLAGE_FLAT_HALF_SIZE := SETTLEMENTS.PAVING_HALF_SIZE + SETTLEMENTS.FLAT_MARGIN
const VILLAGE_BLEND_HALF_SIZE := VILLAGE_FLAT_HALF_SIZE + SETTLEMENTS.TERRAIN_BLEND_WIDTH
const VILLAGE_INDEX_CELL := 256.0
const NO_VILLAGE_PADS := []
const WORLD_SIZE := 10000.0
const SEA_LEVEL := 1.2

## Shared world features (Game mirrors these for other scripts).
const LAKE_CENTER := Vector2(190.0, 210.0)
const LAKE_RADIUS := 105.0
## Standing water away from the lake and the sea: x, z, radius.
const PONDS := [
	Vector3(-360.0, 300.0, 34.0),
	Vector3(520.0, -260.0, 26.0),
	Vector3(-150.0, -520.0, 30.0),
	Vector3(760.0, 480.0, 40.0),
	Vector3(-640.0, -140.0, 22.0),
	Vector3(240.0, 640.0, 30.0),
]
## The river runs roughly north to south with a meander, from the mountains,
## past the lake, out through the south-east bay. Its depth is a flat bed just
## under the waterline, so it reads as a channel rather than a canyon.
## Half-width of the river channel. The carve is flat over the inner 45% of it
## and eases out over the rest, so this is the bank-to-bank reach.
const RIVER_REACH := 26.0

const NEAR_TILE := 96.0
const NEAR_QUADS := 24
## Tiles out from the player's tile: 2 gives a 5 x 5 window, 480 m across.
const NEAR_RING := 2
const MID_TILE := 672.0
const MID_QUADS := 21
const MID_RING := 3
const FAR_CELL := 160.0
const FAR_CELLS := 63
## How far the static shell is sunk below the analytic surface, so the streamed
## layers always win the depth test against it.
const FAR_SINK := 10.0
## Collision is a patch that follows the player rather than a shape covering the
## map: a concave shape over 10 km at this resolution is tens of millions of
## triangles, and none of it is anywhere the player is.
const COLLIDE_SPAN := 224.0
const COLLIDE_STEP := 4.0
const LAKE_DEPTH := 9.8
const POND_DEPTH := 5.6
const RIVER_DEPTH := 6.4
const WATER_SURFACE_OFFSET := 0.35

## Extra high-frequency surface detail, metres. The analytic height function is
## smooth on purpose; both rendered Near tiles and the 4 m collision patch share
## _surface_point() so physics and visuals agree down to every triangle.
const SURFACE_DETAIL := 0.22
const NOISE_SEED := 20261109

## How far the player must walk before the layers are refreshed, and how many
## tiles may be built per frame so a refresh never shows as a hitch.
const MOVE_REFRESH := 48.0
const NEAR_BUILDS_PER_FRAME := 2
const MID_BUILDS_PER_FRAME := 1

# Stable pads are resolved against the unmodified terrain before any mesh or
# collision is built. The same centers are used by the settlement streamer.
var _village_pads: Array[Dictionary] = []
var _village_cells: Dictionary = {}
var height_noise: FastNoiseLite
var ridge_noise: FastNoiseLite
var detail_noise: FastNoiseLite
## Small-scale surface bump shared across Near visual tiles and the 4 m collision
## patch so steep slopes and crests never bury or launch the player.
var surface_noise: FastNoiseLite

var _material: ShaderMaterial
var _body: StaticBody3D
var _far: MeshInstance3D
var _near: Dictionary = {}          ## Vector2i -> MeshInstance3D
var _mid: Dictionary = {}           ## Vector2i -> MeshInstance3D
var _pending_near: Array[Vector2i] = []
var _pending_mid: Array[Vector2i] = []
var _near_center := Vector2i(999999, 999999)
var _mid_center := Vector2i(999999, 999999)
var _built_at := Vector2(1e9, 1e9)
var _collide_at := Vector2(1e9, 1e9)
var _collide_faces := PackedVector3Array()
var _collide_pts := PackedVector3Array()
var _near_pts := PackedVector3Array()
var _buf := BATCHER.ImmediateBuffer.new()
var _player: Node3D
## Timing of the latest main-thread chunk build, exposed to the debug overlay.
var last_chunk_ms := 0.0


func _ready() -> void:
	add_to_group("terrain")
	_setup_noise()
	_setup_village_pads()
	_material = _terrain_material()
	_build_far_shell()

	_body = StaticBody3D.new()
	_body.name = "TerrainBody"
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.name = "TerrainCollision"
	_body.add_child(shape)
	add_child(_body)
	_rebuild_collision(Vector2.ZERO)

	_refresh(Vector2.ZERO, true)

	# Mirror the world layout so other systems (water, enemies, HUD compass) agree
	# on it instead of each hard-coding a lake.
	Game.water_level = SEA_LEVEL
	Game.lake_center = LAKE_CENTER
	Game.lake_radius = LAKE_RADIUS
	Game.world_size = WORLD_SIZE


func _setup_noise() -> void:
	height_noise = FastNoiseLite.new()
	height_noise.seed = NOISE_SEED
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = 0.0021
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 5
	height_noise.fractal_gain = 0.48
	height_noise.fractal_lacunarity = 2.05

	ridge_noise = FastNoiseLite.new()
	ridge_noise.seed = NOISE_SEED + 91
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.frequency = 0.0045
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge_noise.fractal_octaves = 4

	detail_noise = FastNoiseLite.new()
	detail_noise.seed = NOISE_SEED + 17
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 0.018
	detail_noise.fractal_octaves = 4
	detail_noise.fractal_gain = 0.42

	surface_noise = FastNoiseLite.new()
	surface_noise.seed = NOISE_SEED + 41
	surface_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	surface_noise.frequency = 0.16
	surface_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	surface_noise.fractal_octaves = 3
	surface_noise.fractal_gain = 0.5


func _setup_village_pads() -> void:
	var pads: Array[Dictionary] = []
	for site in SETTLEMENTS.SITES:
		var origin: Vector2 = site["pos"]
		var center: Vector2 = SETTLEMENTS.resolve_site(origin, Callable(self, "surface_height_at"), Callable(self, "is_underwater"))
		var level := surface_height_at(center.x, center.y)
		pads.append({"origin": origin, "center": center, "height": level})
	_village_pads = pads
	# Index each blend square into every grid cell it overlaps. Most terrain
	# samples are far from villages and now examine no pads rather than all 14.
	# Append in site order so overlapping pads retain the original precedence.
	_village_cells.clear()
	for pad in _village_pads:
		var center: Vector2 = pad["center"]
		var min_x := floori((center.x - VILLAGE_BLEND_HALF_SIZE) / VILLAGE_INDEX_CELL)
		var max_x := floori((center.x + VILLAGE_BLEND_HALF_SIZE) / VILLAGE_INDEX_CELL)
		var min_z := floori((center.y - VILLAGE_BLEND_HALF_SIZE) / VILLAGE_INDEX_CELL)
		var max_z := floori((center.y + VILLAGE_BLEND_HALF_SIZE) / VILLAGE_INDEX_CELL)
		for z in range(min_z, max_z + 1):
			for x in range(min_x, max_x + 1):
				var key := Vector2i(x, z)
				if not _village_cells.has(key): _village_cells[key] = []
				_village_cells[key].append(pad)


func _nearby_village_pads(x: float, z: float) -> Array:
	var key := Vector2i(floori(x / VILLAGE_INDEX_CELL), floori(z / VILLAGE_INDEX_CELL))
	return _village_cells.get(key, NO_VILLAGE_PADS)


func village_site_position(origin: Vector2) -> Vector2:
	for pad in _village_pads:
		if pad["origin"] == origin: return pad["center"]
	return origin


func _village_blend(x: float, z: float, pad: Dictionary) -> float:
	var center: Vector2 = pad["center"]
	var distance := maxf(absf(x - center.x), absf(z - center.y))
	if distance >= VILLAGE_BLEND_HALF_SIZE: return 0.0
	return 1.0 - smoothstep(VILLAGE_FLAT_HALF_SIZE, VILLAGE_BLEND_HALF_SIZE, distance)


func is_village_ground(x: float, z: float) -> bool:
	for pad in _nearby_village_pads(x, z):
		var center: Vector2 = pad["center"]
		# Suppress visual bumps and scattered vegetation over the whole flat
		# core, not just the paving: mesh interpolation at its edges samples
		# vertices outside the stone square.
		if maxf(absf(x - center.x), absf(z - center.y)) <= VILLAGE_FLAT_HALF_SIZE: return true
	return false


# --------------------------------------------------------------------------
# the world's shape
# --------------------------------------------------------------------------

## The river's centre line: a meander in x as a function of z. Cheap on purpose -
## every terrain sample runs this, and a polyline with a hundred segments would be
## a hundred distance tests per sample.
func river_x(z: float) -> float:
	return 150.0 * sin(z * 0.0016) + 80.0 * sin(z * 0.0041 + 1.1) + 60.0


## Pull a height down to a flat bed inside `radius`, with crisp shoreline banks.
func _carve(h: float, dist: float, radius: float, bed: float) -> float:
	if dist >= radius:
		return h
	var w := 1.0 - smoothstep(radius * 0.55, radius, dist)
	return lerpf(h, bed, w)


## World height. Everything in the game that needs ground height calls this.
func get_height_at(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var base := height_noise.get_noise_2d(x, z) * 46.0
	var ridge := absf(ridge_noise.get_noise_2d(x, z)) * 30.0
	var detail := detail_noise.get_noise_2d(x, z) * 3.0

	# Which side of the map the sea is on. +1 points south-east; the mountains
	# stand down on that side so the bay has an opening.
	var sea_side := 0.0
	if r > 0.5:
		sea_side = (x * 0.72 + z * 0.69) / r
	var sea_blend := smoothstep(-0.20, 0.60, sea_side)

	# Mountains at the edge of the world, 2.1-3.3 km out - far enough that the
	# valley reads as a landscape rather than a bowl, and tall enough to be a
	# horizon. The base noise is +-46 m, so the range has to be well over 100 m
	# before it survives a low noise sample: at 110 m the far rim was a 106 m
	# hill that read as "the map just ends". 200 m clears the 130 m floor even
	# when both noise octaves come out low, so the ridge is guaranteed rather
	# than usually there.
	var mount := smoothstep(2000.0, 3200.0, r) * (200.0 + ridge * 2.6)
	mount *= 1.0 - 0.85 * sea_blend

	# A gently terraced meadow at spawn, so the opening view is not a hillside.
	var spawn_d := Vector2(x, z).length()
	var meadow := (1.0 - smoothstep(30.0, 130.0, spawn_d)) * 6.0

	var h := base * smoothstep(0.0, 24.0, r) + ridge * smoothstep(0.0, 40.0, r)
	h += detail + mount + meadow + SEA_LEVEL + 12.0

	# The sea itself: past the shoreline the land keeps falling away, so the coast
	# is wherever the noise happens to cross the waterline. Islands and cliffs come
	# out of that for free.
	var sea := smoothstep(1300.0, 2700.0, r) * sea_blend
	if sea > 0.0:
		h -= sea * 62.0

	# Deep basins for standing and flowing water so players wade at shores and swim
	# across open water instead of walking across a shallow puddle floor.
	h = _carve(h, Vector2(x, z).distance_to(LAKE_CENTER), LAKE_RADIUS, SEA_LEVEL - LAKE_DEPTH)
	for pond in PONDS:
		h = _carve(h, Vector2(x, z).distance_to(Vector2(pond.x, pond.y)), pond.z, SEA_LEVEL - POND_DEPTH)
	if absf(z) < 3400.0:
		h = _carve(h, absf(x - river_x(z)), RIVER_REACH, SEA_LEVEL - RIVER_DEPTH)
	var max_blend := 0.0
	var target_h := h
	for pad in _nearby_village_pads(x, z):
		var blend := _village_blend(x, z, pad)
		if blend > max_blend:
			max_blend = blend
			target_h = float(pad["height"])
	if max_blend > 0.0:
		h = lerpf(h, target_h, max_blend)
	return h


## A rendered vertex position: the collision height plus the small-scale bump.
##
## Only the visual mesh uses this. Physics and the player resolve against
## get_height_at(), so the bump is cosmetic and can never desync a collision
## query - see surface_height_at() for how scattered props still land on it.
func _surface_point(x: float, z: float) -> Vector3:
	var height := get_height_at(x, z)
	var bump := surface_noise.get_noise_2d(x, z) * SURFACE_DETAIL
	# Fade the bump out under the waterline so the beds stay smooth.
	if height < SEA_LEVEL + 1.0 or is_village_ground(x, z):
		bump = 0.0
	return Vector3(x, height + bump, z)


## The height of the RENDERED surface at a point, i.e. the bumpy mesh the player
## is looking at - not the smooth analytic field the collision mesh uses.
##
## Defined on the near layer's 4 m grid, which is where anything placed by hand
## ends up standing. Reconstructed with the same four corner samples and the same
## diagonal split the near tiles use, so a prop placed with this sits exactly on
## the ground under the camera.
func surface_height_at(x: float, z: float) -> float:
	var step := NEAR_TILE / float(NEAR_QUADS)
	var gx := floorf(x / step)
	var gz := floorf(z / step)
	var x0 := gx * step
	var z0 := gz * step
	var x1 := x0 + step
	var z1 := z0 + step
	var fx := clampf((x - x0) / step, 0.0, 1.0)
	var fz := clampf((z - z0) / step, 0.0, 1.0)
	var h00 := _surface_point(x0, z0).y
	var h10 := _surface_point(x1, z0).y
	var h01 := _surface_point(x0, z1).y
	var h11 := _surface_point(x1, z1).y
	# Triangles are (p00,p10,p01) and (p10,p11,p01): the split runs from the
	# p10 corner to the p01 corner, so fx + fz <= 1 is the first triangle.
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func biome_at(x: float, z: float) -> String:
	return BIOMES.biome_at(Vector2(x, z))


## Matches terrain_anime.gdshader: a winding path runs north/south near spawn.
## Grass avoids its center; the shader softly blends the edges into the meadow.
func is_path(x: float, z: float) -> bool:
	return absf(x - (18.0 + 10.0 * sin(z * 0.012))) < 3.9


## Steepness at a point, as a true gradient: metres of rise per metre of run.
func get_slope_at(x: float, z: float) -> float:
	const SAMPLE := 3.0
	var dx := get_height_at(x + 1.5, z) - get_height_at(x - 1.5, z)
	var dz := get_height_at(x, z + 1.5) - get_height_at(x, z - 1.5)
	return sqrt(dx * dx + dz * dz) / SAMPLE


func is_underwater(x: float, z: float) -> bool:
	return get_height_at(x, z) < SEA_LEVEL + WATER_SURFACE_OFFSET


func water_surface_height() -> float:
	return SEA_LEVEL + WATER_SURFACE_OFFSET


## Turn an arbitrary point into one that is guaranteed to be above the ground.
func ground_point(x: float, z: float, clearance: float = 1.5) -> Vector3:
	return Vector3(x, surface_height_at(x, z) + clearance, z)


# --------------------------------------------------------------------------
# streaming
# --------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		var found := get_tree().get_first_node_in_group("player")
		if found is Node3D:
			_player = found as Node3D
	if _player != null:
		var p := _player.global_position
		if Vector2(p.x - _built_at.x, p.z - _built_at.y).length() > MOVE_REFRESH:
			_refresh(Vector2(p.x, p.z), false)
		if Vector2(p.x - _collide_at.x, p.z - _collide_at.y).length() > COLLIDE_SPAN * 0.25:
			_rebuild_collision(Vector2(p.x, p.z))
	_drain_queue()


func _refresh(pos: Vector2, immediate: bool) -> void:
	_built_at = pos
	var nc := Vector2i(floori(pos.x / NEAR_TILE), floori(pos.y / NEAR_TILE))
	if nc != _near_center:
		_near_center = nc
		_queue_near(nc)
		# The mid tiles carry a hole the shape of the near window, so moving the
		# window invalidates the few mid tiles it overlaps.
		_queue_mid_over_window()
	var mc := Vector2i(floori(pos.x / MID_TILE), floori(pos.y / MID_TILE))
	if mc != _mid_center:
		_mid_center = mc
		_queue_mid(mc)
	if immediate:
		while not _pending_near.is_empty():
			_build_near(_pending_near.pop_front())
		while not _pending_mid.is_empty():
			_build_mid(_pending_mid.pop_front())


func _queue_near(center: Vector2i) -> void:
	_pending_near.clear()
	for dz in range(-NEAR_RING, NEAR_RING + 1):
		for dx in range(-NEAR_RING, NEAR_RING + 1):
			var key := center + Vector2i(dx, dz)
			if not _near.has(key):
				_pending_near.append(key)
	for key in _near.keys():
		var d: Vector2i = key - center
		if absi(d.x) > NEAR_RING or absi(d.y) > NEAR_RING:
			var node: MeshInstance3D = _near[key]
			if is_instance_valid(node):
				if node.get_parent() == self:
					remove_child(node)
				node.queue_free()
			_near.erase(key)


func _queue_mid(center: Vector2i) -> void:
	_pending_mid.clear()
	for dz in range(-MID_RING, MID_RING + 1):
		for dx in range(-MID_RING, MID_RING + 1):
			var key := center + Vector2i(dx, dz)
			if not _mid.has(key):
				_pending_mid.append(key)
	for key in _mid.keys():
		var d: Vector2i = key - center
		if absi(d.x) > MID_RING or absi(d.y) > MID_RING:
			var node: MeshInstance3D = _mid[key]
			if is_instance_valid(node):
				if node.get_parent() == self:
					remove_child(node)
				node.queue_free()
			_mid.erase(key)


## Mid tiles overlapped by the near window have to be rebuilt when the window
## moves: their hole is cut to its exact edge.
func _queue_mid_over_window() -> void:
	var half := (float(NEAR_RING) + 0.5) * NEAR_TILE
	var lo := Vector2(float(_near_center.x) * NEAR_TILE - half, float(_near_center.y) * NEAR_TILE - half)
	var hi := lo + Vector2(half * 2.0, half * 2.0)
	var mlo := Vector2i(floori(lo.x / MID_TILE), floori(lo.y / MID_TILE))
	var mhi := Vector2i(floori(hi.x / MID_TILE), floori(hi.y / MID_TILE))
	for mz in range(mlo.y, mhi.y + 1):
		for mx in range(mlo.x, mhi.x + 1):
			var key := Vector2i(mx, mz)
			if not _mid.has(key):
				continue
			var node: MeshInstance3D = _mid[key]
			if is_instance_valid(node):
				if node.get_parent() == self:
					remove_child(node)
				node.queue_free()
			_mid.erase(key)
			if absi(mx - _mid_center.x) <= MID_RING and absi(mz - _mid_center.y) <= MID_RING:
				if not _pending_mid.has(key):
					_pending_mid.append(key)


func _drain_queue() -> void:
	# Reorder only pending work, not the resident window or collision patch.
	# A short velocity lookahead builds tiles in the direction of travel first.
	if _player is CharacterBody3D and not _pending_near.is_empty():
		var p := _player.global_position
		var v: Vector3 = (_player as CharacterBody3D).velocity
		var ahead := Vector2(p.x, p.z) + Vector2(v.x, v.z).limit_length(25.0) * 2.0
		_pending_near.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var pa := (Vector2(a) + Vector2(0.5, 0.5)) * NEAR_TILE
			var pb := (Vector2(b) + Vector2(0.5, 0.5)) * NEAR_TILE
			return pa.distance_squared_to(ahead) < pb.distance_squared_to(ahead))
	var built := 0
	while built < NEAR_BUILDS_PER_FRAME and not _pending_near.is_empty():
		var started := Time.get_ticks_usec()
		_build_near(_pending_near.pop_front())
		last_chunk_ms = float(Time.get_ticks_usec() - started) / 1000.0
		built += 1
	built = 0
	while built < MID_BUILDS_PER_FRAME and not _pending_mid.is_empty():
		var started := Time.get_ticks_usec()
		_build_mid(_pending_mid.pop_front())
		last_chunk_ms = float(Time.get_ticks_usec() - started) / 1000.0
		built += 1


# --------------------------------------------------------------------------
# mesh building
# --------------------------------------------------------------------------

## Half-width of the hole the near window cuts in the mid layer.
func _near_window_half() -> float:
	return (float(NEAR_RING) + 0.5) * NEAR_TILE


func _build_near(key: Vector2i) -> void:
	if _near.has(key):
		return
	var step := NEAR_TILE / float(NEAR_QUADS)
	var x0 := float(key.x) * NEAR_TILE
	var z0 := float(key.y) * NEAR_TILE
	var pts_len := (NEAR_QUADS + 1) * (NEAR_QUADS + 1)
	if _near_pts.size() != pts_len:
		_near_pts.resize(pts_len)
	for gz in range(NEAR_QUADS + 1):
		for gx in range(NEAR_QUADS + 1):
			_near_pts[gz * (NEAR_QUADS + 1) + gx] = _surface_point(x0 + gx * step, z0 + gz * step)
	var near_mesh: Mesh = NativeBridge.build_terrain_array_mesh(_near_pts, NEAR_QUADS, 6.0)
	if near_mesh == null:
		var row := NEAR_QUADS + 1
		_buf.begin(true, true, false, row * row + NEAR_QUADS * 16, NEAR_QUADS * NEAR_QUADS * 6 + NEAR_QUADS * 24)
		for gz in range(row):
			for gx in range(row):
				var vp := _near_pts[gz * row + gx]
				_buf.push_vertex(vp, Vector3.UP, Vector2(vp.x, vp.z) * 0.02)
		for gz in range(NEAR_QUADS):
			for gx in range(NEAR_QUADS):
				var i00 := gz * row + gx
				var i10 := i00 + 1
				var i01 := i00 + row
				var i11 := i01 + 1
				_buf.add_quad_indices(i00, i10, i01, i11)
		_add_skirts(_buf, _near_pts, row)
		_buf.generate_smooth_normals(true)
		near_mesh = _buf.commit()

	var mi := MeshInstance3D.new()
	mi.name = "Near_%d_%d" % [key.x, key.y]
	mi.mesh = near_mesh
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	_near[key] = mi


## Four walls, one per edge, hanging below the tile.
func _add_skirts(buf: BATCHER.ImmediateBuffer, pts: PackedVector3Array, row: int) -> void:
	const DROP := 6.0
	for side in range(4):
		for i in range(NEAR_QUADS):
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			match side:
				0:
					a = pts[i]
					b = pts[i + 1]
				1:
					a = pts[(row - 1) * row + i]
					b = pts[(row - 1) * row + i + 1]
				2:
					a = pts[i * row]
					b = pts[(i + 1) * row]
				_:
					a = pts[i * row + row - 1]
					b = pts[(i + 1) * row + row - 1]
			var down := Vector3(0.0, -DROP, 0.0)
			var ad := a + down
			var bd := b + down
			var n := (a - bd).cross(a - b)
			var nl := n.length_squared()
			n = (n / sqrt(nl)) if nl > 1e-10 else Vector3.FORWARD
			buf.add_quad_indexed(a, b, bd, ad, n, Vector2(a.x, a.z) * 0.02, Vector2(b.x, b.z) * 0.02, Vector2(bd.x, bd.z) * 0.02, Vector2(ad.x, ad.z) * 0.02)


# Neighbouring quads share their corner positions. Sample each grid point once
# instead of recomputing the same terrain and noise four times per interior point.
func _sample_grid(origin: Vector2, step: float, quads: int, visual: bool, sink: float = 0.0) -> PackedVector3Array:
	var row := quads + 1
	var points := PackedVector3Array()
	points.resize(row * row)
	for gz in range(row):
		for gx in range(row):
			var x := origin.x + gx * step
			var z := origin.y + gz * step
			points[gz * row + gx] = _surface_point(x, z) if visual else Vector3(x, get_height_at(x, z) - sink, z)
	return points


func _build_mid(key: Vector2i) -> void:
	if _mid.has(key):
		return
	var step := MID_TILE / float(MID_QUADS)
	var x0 := float(key.x) * MID_TILE
	var z0 := float(key.y) * MID_TILE
	# The near window's footprint, in world space, so quads under it are left out.
	var half := _near_window_half()
	var wlo := Vector2(float(_near_center.x) * NEAR_TILE - half, float(_near_center.y) * NEAR_TILE - half)
	var whi := wlo + Vector2(half * 2.0, half * 2.0)

	var points := _sample_grid(Vector2(x0, z0), step, MID_QUADS, true)
	var row := MID_QUADS + 1
	_buf.begin(true, true, false, row * row, MID_QUADS * MID_QUADS * 6)
	for gz in range(row):
		for gx in range(row):
			var vp := points[gz * row + gx]
			_buf.push_vertex(vp, Vector3.UP, Vector2(vp.x, vp.z) * 0.02)
	var quads := 0
	for gz in range(MID_QUADS):
		for gx in range(MID_QUADS):
			var cx := x0 + (gx + 0.5) * step
			var cz := z0 + (gz + 0.5) * step
			if cx > wlo.x and cx < whi.x and cz > wlo.y and cz < whi.y:
				continue
			var i00 := gz * row + gx
			var i10 := i00 + 1
			var i01 := i00 + row
			var i11 := i01 + 1
			_buf.add_quad_indices(i00, i10, i01, i11)
			quads += 1
	if quads == 0:
		return
	_buf.generate_smooth_normals(false)
	var mi := MeshInstance3D.new()
	mi.name = "Mid_%d_%d" % [key.x, key.y]
	mi.mesh = _buf.commit()
	mi.material_override = _material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	_mid[key] = mi


## One static shell over the whole map. Coarse enough to be a rounding error in
## the triangle budget and always behind everything the streamed layers draw.
func _build_far_shell() -> void:
	var half := FAR_CELL * float(FAR_CELLS) * 0.5
	var points := _sample_grid(Vector2(-half, -half), FAR_CELL, FAR_CELLS, false, FAR_SINK)
	var row := FAR_CELLS + 1
	_buf.begin(true, true, false, row * row, FAR_CELLS * FAR_CELLS * 6)
	for gz in range(row):
		for gx in range(row):
			var vp := points[gz * row + gx]
			_buf.push_vertex(vp, Vector3.UP, Vector2(vp.x, vp.z) * 0.02)
	for gz in range(FAR_CELLS):
		for gx in range(FAR_CELLS):
			var i00 := gz * row + gx
			var i10 := i00 + 1
			var i01 := i00 + row
			var i11 := i01 + 1
			_buf.add_quad_indices(i00, i10, i01, i11)
	_buf.generate_smooth_normals(false)
	_far = MeshInstance3D.new()
	_far.name = "FarShell"
	_far.mesh = _buf.commit()
	_far.material_override = _material
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_far)


## A concave collision patch around the player matching the 4 m rendered Near
## mesh vertex-for-vertex and diagonal-for-diagonal. Built straight into a
## reused PackedVector3Array (no SurfaceTool / ArrayMesh overhead) so mobile
## CPUs rebuild seamlessly without stutters, sinking, or slope seams.
func _rebuild_collision(at: Vector2) -> void:
	if _body == null:
		return
	var snap := COLLIDE_STEP * 8.0
	var cx := snappedf(at.x, snap)
	var cz := snappedf(at.y, snap)
	_collide_at = Vector2(cx, cz)
	var half := COLLIDE_SPAN * 0.5
	var n := int(COLLIDE_SPAN / COLLIDE_STEP)
	var row := n + 1
	var pts_len := row * row
	if _collide_pts.size() != pts_len:
		_collide_pts.resize(pts_len)
	var ox := cx - half
	var oz := cz - half
	for gz in range(row):
		var z := oz + float(gz) * COLLIDE_STEP
		var row_off := gz * row
		for gx in range(row):
			_collide_pts[row_off + gx] = _surface_point(ox + float(gx) * COLLIDE_STEP, z)

	var face_count := n * n * 6
	if _collide_faces.size() != face_count:
		_collide_faces.resize(face_count)
	var write_idx := 0
	for gz in range(n):
		var r0 := gz * row
		var r1 := r0 + row
		for gx in range(n):
			var p00 := _collide_pts[r0 + gx]
			var p10 := _collide_pts[r0 + gx + 1]
			var p01 := _collide_pts[r1 + gx]
			var p11 := _collide_pts[r1 + gx + 1]
			_collide_faces[write_idx] = p00
			_collide_faces[write_idx + 1] = p10
			_collide_faces[write_idx + 2] = p01
			_collide_faces[write_idx + 3] = p10
			_collide_faces[write_idx + 4] = p11
			_collide_faces[write_idx + 5] = p01
			write_idx += 6

	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_collide_faces)
	shape.set_backface_collision_enabled(true)
	for child in _body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).shape = shape
			return
	var col := CollisionShape3D.new()
	col.name = "TerrainCollision"
	col.shape = shape
	_body.add_child(col)


# --------------------------------------------------------------------------
# material and diagnostics
# --------------------------------------------------------------------------

## Load a terrain texture, falling back to procedural noise if the file is
## missing so the world still builds in a stripped checkout.
func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t := load(path)
		if t is Texture2D:
			return t as Texture2D
	push_warning("LastStar: missing terrain texture " + path)
	return _make_noise_tex(101, 0.055, 512)


func _make_noise_tex(seed_v: int, freq: float, size: int, as_normal: bool = false, bump: float = 8.0) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.fractal_gain = 0.5
	var t := NoiseTexture2D.new()
	t.noise = n
	t.width = size
	t.height = size
	t.seamless = true
	t.generate_mipmaps = true
	if as_normal:
		t.as_normal_map = true
		t.bump_strength = bump
	return t


func _terrain_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain/terrain_anime.gdshader")
	m.set_shader_parameter("meadow_tex", _load_tex("res://textures/terrain/meadow.webp"))
	m.set_shader_parameter("path_tex", _load_tex("res://textures/terrain/path.webp"))
	m.set_shader_parameter("rock_tex", _load_tex("res://textures/terrain/rock.webp"))
	m.set_shader_parameter("sand_tex", _load_tex("res://textures/terrain/sand.webp"))
	m.set_shader_parameter("macro_tex", _load_tex("res://textures/terrain/macro.webp"))
	m.set_shader_parameter("water_level", SEA_LEVEL)
	for region_name in BIOMES.REGIONS:
		m.set_shader_parameter("region_" + str(region_name), BIOMES.REGIONS[region_name])
	# The mountains reach ~210 m now, not the old rim's ~130, so the rock and snow
	# bands move up with them or every peak would come out entirely white.
	m.set_shader_parameter("rock_height", 90.0)
	m.set_shader_parameter("snow_height", 150.0)
	m.set_shader_parameter("uv_scale", 0.13)
	m.set_shader_parameter("macro_scale", 0.0045)
	return m


## Counts for the probe: what is actually in the scene, not what was intended.
func census() -> String:
	var near_tris := 0
	for key in _near:
		var node: MeshInstance3D = _near[key]
		if is_instance_valid(node) and node.mesh != null:
			near_tris += _surface_triangle_count(node.mesh)
	var mid_tris := 0
	for key in _mid:
		var node: MeshInstance3D = _mid[key]
		if is_instance_valid(node) and node.mesh != null:
			mid_tris += _surface_triangle_count(node.mesh)
	return "near=%d tiles/%d tris mid=%d tiles/%d tris far=%dm cells near_window=%.0fm" % [
		_near.size(), near_tris, _mid.size(), mid_tris,
		int(FAR_CELL), _near_window_half() * 2.0]


func _surface_triangle_count(mesh: Mesh) -> int:
	## SurfaceTool tiles are unindexed, but imported meshes may be indexed.
	var arrays := mesh.surface_get_arrays(0)
	var indices = arrays[Mesh.ARRAY_INDEX]
	if indices != null:
		return int(indices.size() / 3)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	return int(vertices.size() / 3)
