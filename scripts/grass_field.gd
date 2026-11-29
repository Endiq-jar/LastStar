extends Node3D

const NativeBridge := preload("res://scripts/performance/native_bridge.gd")
## A carpet of grass over the entire valley.
##
## Grass "everywhere" cannot mean one MultiMesh with a million instances: the
## vertex cost alone would melt a Helio P95, and the GPU would rasterise blades
## behind the camera. Instead the world is cut into square chunks and only the
## chunks around the player are built, at a density that falls off with distance:
##
##   near  (0 - 26 m)   dense, full blade height, catches the light
##   mid   (26 - 70 m)  half density, slightly taller so bare ground never shows
##   far   (70 - 130 m) sparse, cheap - reads as distant meadow texture
##
## The tuft is a painted card again: one upright camera-facing alpha-cut quad, 2 triangles an
## instance, drawn from assets/grass/tuft.webp (hand-painted; see below).
##
## It spent a while as real geometry from the nature pack, at 64 triangles a
## tuft. That looked right and cost the earth: the meadow is stamped tens of
## thousands of times, so it alone was ~1.9M of the frame's 4.4M triangles. The
## card is 16x cheaper for a silhouette the eye reads the same way past about
## 15 m, which is where almost all of the field is. The 3D tuft is still in
## NaturePack.clump() if a close-up ever wants it.
##
## There is no wind, at the owner's request: the shader has no TIME in it and the
## blades do not move. What the shader does keep is everything about *not*
## drawing - the behind-camera collapse, the clearing around the character, the
## distance fade, the dissolve at the streaming edge.
##
## Chunks are recycled as the player walks, so walking 5 km never grows the
## instance count. One draw call per chunk.

## The painted tuft, at the proportions that card is drawn at.
##
## The sheet is a 1:1 tuft - a fountain about as wide as it is tall - so the card
## is close to square. Stretching it wide squashed the blades into ribbons;
## stretching it tall made it a reedy clump.
##
## This is the old painted grass's own quad: it was BLADE_W 0.62 by BLADE_H 0.56,
## scaled 1.15 across and 1.30 up, so 0.713 x 0.728 m. The same paint at the same
## proportions lands on the same silhouette, which is the whole point of using the
## old card. The field is denser now than it was then, so this is 0.71 x 0.73
## rather than the 1.3 m footprint that read as gaps between tufts.
const CARD_WIDTH := 0.52
const CARD_HEIGHT := 0.54

const CHUNK_SIZE := 26.0          ## metres per chunk
## Radius in chunks (156 m). Near chunks are prioritised and the outer ring
## uses fewer instances so it remains affordable on mobile.
const VIEW_CHUNKS := 6
## Instances per 26 m chunk before quality scaling. One two-triangle
## camera-facing card per tuft; density decreases with distance.
const BLADES_NEAR := 4500        ## instances in a chunk adjacent to the player
const BLADES_MID := 1800
const BLADES_FAR := 300
## Hard cap on live chunks. Must be at least (2*VIEW_CHUNKS+1)^2 or the field
## silently stops growing: the cap was written for a radius of 5 and stayed at 81
## when the radius became 7, which needs 225. Without this the outer ring would
## simply never be built and the "grass everywhere" change would do nothing past
## 130 m while looking correct in the code.
const MAX_CHUNKS := 225
## Metres above water level where grass starts. 2.4 left a bare sand ring round
## every shore; 0.9 keeps blades out of the water but lets the meadow reach it.
const SEA_MARGIN := 0.9

## Tuft height matters more than it looks: the player is 1.8 m tall and the
## camera sits 4.2 m back at 2 m up, so a tuft that reaches her chest hides her
## completely. The scale range in _build_chunk keeps the meadow at knee height.

signal chunk_built(count: int)

var _terrain: Node
var _player: Node3D
var _chunks: Dictionary = {}       ## Vector2i -> MultiMeshInstance3D
var _pending: Array[Vector2i] = []
var _blade_mesh: Mesh
var _material: ShaderMaterial
var _last_center := Vector2i(9999, 9999)
var _last_camera_forward := Vector2.ZERO
var _camera_check := 0.0
var _build_budget := 1             ## chunks built per frame, to avoid hitches
## Multiplies every tier's instance count. This is the real density control.
##
## set_density_scale() used to write _build_budget and nothing else, so the
## "density" setting only changed how many chunks were streamed per frame - the
## blade counts were identical at every tier. A phone that dropped to
## Performance therefore grew the same meadow as a desktop, which is exactly
## backwards, and the quality menu's promise was never wired to anything.
var _density := 1.0
## Diagnostics: why blades were rejected, so a density regression is explainable
## instead of a mystery number.
var _rej_water := 0
var _rej_height := 0
var _rej_slope := 0
var _tried := 0


func setup(terrain: Node, player: Node3D) -> void:
	_terrain = terrain
	_player = player
	name = "GrassField"
	_build_resources()
	_refresh(false)


func _build_resources() -> void:
	_blade_mesh = _build_tuft_mesh()
	if _blade_mesh == null:
		push_warning("LastStar: could not build the grass card - the meadow will be empty")
		return

	var shader := load("res://shaders/terrain/grass_card.gdshader")
	if shader == null:
		push_warning("LastStar: grass shader missing - grass will look flat")
		return
	_material = ShaderMaterial.new()
	_material.shader = shader
	var sheet := load("res://assets/grass/tuft.webp")
	# Log what the import produced, at load time.
	#
	# A card whose alpha did not survive importing draws as a plain rectangle, and
	# that is indistinguishable from a shader fault in a screenshot. Printing the
	# decoded format and a few alpha values here settles which it is, on the one
	# run where it happens.
	# Only the two things every Texture2D is guaranteed to answer: size, and the
	# pixels of the file behind it. There is deliberately no get_format() here -
	# that method lives on Image, not on CompressedTexture2D, which is what this
	# .webp actually imports as, and asking for it was a runtime error that failed
	# the boot step. A texture's storage format is also the importer's business,
	# not this diagnostic's: what matters is whether the card cuts out.
	if sheet is Texture2D:
		print("GRASS_SHEET %dx%d alpha(top/mid/bottom)=%s" % [
			(sheet as Texture2D).get_width(), (sheet as Texture2D).get_height(),
			_alpha_from_source()])
	if sheet is Texture2D:
		_material.set_shader_parameter("blade_tex", sheet)
	else:
		push_warning("LastStar: assets/grass/tuft.webp missing - it is hand-painted and committed; "
			+ "restore it from git, the generator does not draw it")
	_material.set_shader_parameter("card_height", CARD_HEIGHT)


## A single camera-facing card with its origin at the root. The vertical
## texture coordinate follows the image: V=0 at the tips and V=1 at the base.
func _build_tuft_mesh() -> ArrayMesh:
	# One upright card: the shader turns it towards the camera around the Y
	# axis. This avoids visible crossed planes and halves the triangle count.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := CARD_WIDTH * 0.5
	_add_quad(st, Vector3(-half, 0.0, 0.0), Vector3(half, 0.0, 0.0), Vector3.FORWARD)
	st.index()
	return st.commit()


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, normal: Vector3) -> void:
	var up := Vector3(0.0, CARD_HEIGHT, 0.0)
	var verts := PackedVector3Array([a, b, b + up, a, b + up, a + up])
	# Images have their top row at V=0. The painted tuft's roots are at the
	# bottom of the image, so ground vertices must sample V=1, not V=0.
	var uvs := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0),
		Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)])
	for i in range(6):
		st.set_uv(uvs[i])
		st.set_normal(normal)
		st.add_vertex(verts[i])


func _process(delta: float) -> void:
	if _player == null or _terrain == null:
		return
	# Push the camera position for the near-blade cull. The shader cannot read a
	# camera built-in in its vertex stage (those are fragment-only and using one
	# is a compile error that silently white-materials the whole field), so the
	# value comes from here.
	_push_view_params()
	var center := _chunk_of(_player.global_position)
	if center != _last_center:
		_last_center = center
		_queue_around(center)
	# Chunks previously skipped behind the camera need a retry when turning.
	_camera_check += delta
	if _camera_check >= 0.5:
		_camera_check = 0.0
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var direction := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
			if _last_camera_forward == Vector2.ZERO or direction.dot(_last_camera_forward) < 0.92:
				_last_camera_forward = direction
				_queue_around(center)
	# Build a few chunks per frame so streaming never causes a visible hitch.
	var built := 0
	while built < _build_budget and not _pending.is_empty():
		var key: Vector2i = _pending.pop_front()
		if not _chunks.has(key):
			_build_chunk(key)
			built += 1


func _refresh(force: bool) -> void:
	if _player == null:
		return
	_last_center = _chunk_of(_player.global_position)
	_queue_around(_last_center)
	if force:
		# Fill the ring in one go at startup. It is ~70k instance transforms,
		# which is a few milliseconds of CPU - far better spent once than
		# spread over 30 frames that visibly pop chunks in.
		var guard := 0
		while not _pending.is_empty() and guard < MAX_CHUNKS * 2:
			_build_chunk(_pending.pop_front())
			guard += 1


func _chunk_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK_SIZE), floori(p.z / CHUNK_SIZE))


func _tier_for_chunk(key: Vector2i, center: Vector2i) -> int:
	var dist := Vector2(key - center).length()
	return 0 if dist <= 1.5 else (1 if dist <= 3.0 else 2)


func _queue_around(center: Vector2i) -> void:
	# A chunk's density is selected when it is built. When the player moves,
	# replace batches that crossed a density boundary, including far -> near.
	for key in _chunks.keys():
		var d: Vector2i = key - center
		var node: MultiMeshInstance3D = _chunks[key]
		if Vector2(d).length() > float(VIEW_CHUNKS) + 1.5 or int(node.get_meta("grass_tier", -1)) != _tier_for_chunk(key, center):
			if is_instance_valid(node):
				node.queue_free()
			_chunks.erase(key)
	_pending.clear()
	for dz in range(-VIEW_CHUNKS, VIEW_CHUNKS + 1):
		for dx in range(-VIEW_CHUNKS, VIEW_CHUNKS + 1):
			var key := center + Vector2i(dx, dz)
			if Vector2(dx, dz).length() > float(VIEW_CHUNKS) + 0.25:
				continue
			if not _chunks.has(key) and not _behind_camera(key):
				_pending.append(key)
	_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())


## True when a chunk lies entirely behind the camera and so cannot draw.
##
## The shader culls per instance, which is what removes blades behind the lens
## from an already-built chunk. This is the cheaper filter one level up: a chunk
## that is entirely behind the camera should never be *built* in the first
## place. The player walks forward, so a third of the ring is queued, built,
## uploaded and then culled every time they move - paying full CPU cost for
## geometry that provably contributes nothing.
##
## Conservative by SIGHT_CULL_MARGIN: a chunk is only skipped if the whole of
## it is behind a plane pushed that far back, so a chunk the camera can still
## see at the edge of a wide FOV - or that holds the character in view when the
## camera swings - is always built. False negatives cost a chunk that gets built
## and culled later; false positives would be a hole in the meadow, so the test
## errs toward building.
const SIGHT_CULL_MARGIN := 34.0


func _behind_camera(key: Vector2i) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var fwd := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
	var c := Vector2((float(key.x) + 0.5) * CHUNK_SIZE,
		(float(key.y) + 0.5) * CHUNK_SIZE)
	# Half-diagonal of a chunk, so the test covers every corner of it.
	var reach := CHUNK_SIZE * 0.7072
	return (c - Vector2(cam.global_position.x, cam.global_position.z)).dot(fwd) < -(reach + SIGHT_CULL_MARGIN)


func _build_chunk(key: Vector2i) -> void:
	if _terrain == null:
		return
	if _chunks.size() >= MAX_CHUNKS:
		return
	if _behind_camera(key):
		return
	# Distance is measured from where the player is *now*: chunks are queued in
	# batches and the player keeps moving while they are built.
	var center := _chunk_of(_player.global_position) if _player != null else _last_center
	var d := key - center
	var dist := Vector2(d).length()
	var tier := _tier_for_chunk(key, center)
	var count := BLADES_FAR
	if dist <= 1.5:
		count = BLADES_NEAR
	elif dist <= 3.0:
		count = BLADES_MID

	var rng := RandomNumberGenerator.new()
	# Deterministic per chunk: the meadow looks the same every time you return.
	rng.seed = hash(Vector2i(key.x * 73856093, key.y * 19349663))

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _blade_mesh
	var xform := Transform3D()
	# Fill first into an array, then set instance_count once: shrinking a live
	# MultiMesh is cheap, growing it reallocates the buffer.
	var made: Array[Transform3D] = []
	var origin_x := float(key.x) * CHUNK_SIZE
	var origin_z := float(key.y) * CHUNK_SIZE
	# Taller blades further away hide the reduced density without turning the
	# mid ring into reeds.
	# Capped lower than it was (0.22 -> 0.14): the far tiers are down to 220
	# cards a chunk, and stretching those by a fifth was the last version's way
	# of hiding it, which turns the outer ring into reeds.
	var height_scale := 1.0 + clampf(float(dist) * 0.030, 0.0, 0.14)
	# Keep the original static tuft in meadows; thin it on snow, tidal flats
	# and dry savanna instead of painting a new or animated grass asset.
	var biome_density := 1.0
	if _terrain.has_method("biome_at"):
		var biome: String = _terrain.biome_at(origin_x + CHUNK_SIZE * 0.5, origin_z + CHUNK_SIZE * 0.5)
		match biome:
			"snow": biome_density = 0.03
			"tidal": biome_density = 0.15
			"savanna": biome_density = 0.20
			"taiga": biome_density = 0.40
			"fantasy": biome_density = 0.45
	count = maxi(1, int(round(float(count) * _density * biome_density)))
	# Placement is a jittered grid, not random points and not tufts.
	#
	# Two earlier versions of this loop, and why both were wrong at carpet density:
	#
	#   * Independent uniform random points, which is a Poisson process: clumpy by
	#     nature, with patches of bare ground between clumps that no amount of
	#     instance count removes (it only shrinks them).
	#   * Tuft centres with 3-7 cards clustered on each, which multiplies that
	#     clumpiness on purpose. It was the right call at 2.2 cards/m2, where the
	#     job was to make a sparse scatter look intentional; at 9 cards/m2 the job
	#     is the opposite - cover the ground evenly - and clustering makes the
	#     coverage worse while *also* throwing away most of the cards, because a
	#     tuft whose centre lands in water loses all of its cards instead of one.
	#
	# A jittered grid is the standard answer: one candidate per cell, displaced by
	# less than half a cell, which covers the ground evenly and still has no
	# visible rows. Each card is independent, so a rejection costs one card.
	var per_side := maxi(1, int(ceil(sqrt(float(count)))))
	var cell := CHUNK_SIZE / float(per_side)
	var total := per_side * per_side
	if NativeBridge.is_available() and total > 0:
		var xs := PackedFloat32Array()
		var zs := PackedFloat32Array()
		var hs := PackedFloat32Array()
		var slopes := PackedFloat32Array()
		var blocked := PackedInt32Array()
		var s2s := PackedFloat32Array()
		var yaws := PackedFloat32Array()
		var tilts := PackedFloat32Array()
		xs.resize(total)
		zs.resize(total)
		hs.resize(total)
		slopes.resize(total)
		blocked.resize(total)
		s2s.resize(total)
		yaws.resize(total)
		tilts.resize(total)
		var idx := 0
		for gz in range(per_side):
			for gx in range(per_side):
				_tried += 1
				var x := origin_x + (float(gx) + rng.randf()) * cell
				var z := origin_z + (float(gz) + rng.randf()) * cell
				var is_blk: bool = (_terrain.has_method("is_path") and bool(_terrain.is_path(x, z))) \
					or (_terrain.has_method("is_village_ground") and bool(_terrain.is_village_ground(x, z)))
				var h: float = _terrain.surface_height_at(x, z) if _terrain.has_method("surface_height_at") \
					else _terrain.get_height_at(x, z)
				var slp: float = float(_terrain.get_slope_at(x, z))
				var water: bool = bool(_terrain.is_underwater(x, z))
				if h > 92.0:
					_rej_height += 1
				elif slp > 0.78:
					_rej_slope += 1
				elif water or h < SEA_MARGIN:
					_rej_water += 1
				if is_blk or water:
					blocked[idx] = 1
				xs[idx] = x
				zs[idx] = z
				hs[idx] = h
				slopes[idx] = slp
				s2s[idx] = rng.randf_range(0.80, 1.20) * height_scale
				yaws[idx] = rng.randf() * TAU
				tilts[idx] = rng.randf_range(-0.10, 0.10)
				idx += 1
		var kept := NativeBridge.filter_grass_candidates(xs, zs, hs, slopes, blocked, SEA_MARGIN)
		for k in kept:
			var s2 := s2s[k]
			var yaw := yaws[k]
			var tilt := tilts[k]
			var basis := Basis(Vector3.UP, yaw)
			basis = basis * Basis(Vector3(cos(yaw), 0.0, sin(yaw)), tilt)
			basis = basis.scaled(Vector3(s2, s2, s2))
			made.append(Transform3D(basis, Vector3(xs[k], hs[k] - 0.02, zs[k])))
	else:
		for gz in range(per_side):
			for gx in range(per_side):
				_tried += 1
				var x := origin_x + (float(gx) + rng.randf()) * cell
				var z := origin_z + (float(gz) + rng.randf()) * cell
				if (_terrain.has_method("is_path") and _terrain.is_path(x, z)) or (_terrain.has_method("is_village_ground") and _terrain.is_village_ground(x, z)):
					continue
				# surface_height_at(), not get_height_at(): the grass has to sit on the
				# bumpy mesh the camera actually sees, not on the smooth analytic field
				# the collision uses. Those differ by up to the sagitta of a 3 m triangle,
				# which is exactly enough for a tuft to hover with air under it.
				var h: float = _terrain.surface_height_at(x, z) if _terrain.has_method("surface_height_at") \
					else _terrain.get_height_at(x, z)
				# Grass grows on gentle ground above the shoreline, not on cliffs and
				# not on the high rock/snow bands. 92 m is where the terrain shader's
				# own rock blend takes over, so the two agree instead of leaving a gap.
				if h > 92.0:
					_rej_height += 1
					continue
				# 0.78 (~38 degrees) keeps blades off cliffs and scree without
				# stopping the meadow wherever the ground starts to rise.
				if _terrain.get_slope_at(x, z) > 0.78:
					_rej_slope += 1
					continue
				# Actual water, not a circle around it, plus a dry margin so blades do
				# not poke through the surface.
				if _terrain.is_underwater(x, z) or h < SEA_MARGIN:
					_rej_water += 1
					continue
				# Every card is the same size and the same kind of card, so the only
				# variation is height, yaw and a small tilt. No per-cluster bias: at
				# this density the field is read as a surface, and any per-cluster
				# structure in it reads as polka dots.
				var s2 := rng.randf_range(0.80, 1.20) * height_scale
				var yaw := rng.randf() * TAU
				var tilt := rng.randf_range(-0.10, 0.10)
				var basis := Basis(Vector3.UP, yaw)
				basis = basis * Basis(Vector3(cos(yaw), 0.0, sin(yaw)), tilt)
				basis = basis.scaled(Vector3(s2, s2, s2))
				# The card's origin is at its root, so it goes straight on the ground.
				# The 2 cm sink hides the seam where the lowest blades meet the terrain.
				made.append(Transform3D(basis, Vector3(x, h - 0.02, z)))
	if made.is_empty():
		return
	multimesh.instance_count = made.size()
	for i in range(made.size()):
		multimesh.set_instance_transform(i, made[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Grass_%d_%d" % [key.x, key.y]
	mmi.multimesh = multimesh
	mmi.set_meta("grass_tier", tier)
	if _material != null:
		_push_view_params()
		mmi.material_override = _material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 150.0
	add_child(mmi)
	_chunks[key] = mmi
	chunk_built.emit(made.size())


func _push_view_params() -> void:
	## Hand the camera and character positions to the grass shader.
	##
	## Called from both _process and _build_chunk: chunks are built in a burst at
	## startup (fill-the-ring), and those builds happen before the first _process,
	## so relying on the per-frame push alone left the very first chunks drawing
	## with the default uniforms - grass growing through the character.
	if _material == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_material.set_shader_parameter("cam_origin", cam.global_position)
		# Forward is -Z of the camera basis. Handed to the shader as a uniform
		# because the camera built-ins are fragment-stage only, and the vertex
		# stage is where the behind-camera cull has to happen.
		_material.set_shader_parameter("cam_forward", -cam.global_basis.z)
	if _player != null:
		_material.set_shader_parameter("view_origin", _player.global_position)
	if _player != null:
		# The player node's origin is at her feet; lift the clearing centre to her
		# waist so the smoothstep removes grass around her body, not below it.
		_material.set_shader_parameter("player_origin", _player.global_position + Vector3(0, 0.9, 0))
		# 1.6 m carved a 3.2 m circle of bare ground around her feet, which is the
		# naked ring the character appears to be standing in the middle of. Only
		# the character of the clearing is needed - enough that blades do not grow
		# through her - and 0.95 m still leaves her boots and shins clear.
		_material.set_shader_parameter("player_clear", 0.95)


## Total live blades, for the performance tuner and the probe.
func blade_count() -> int:
	var total := 0
	for key in _chunks:
		var node: MultiMeshInstance3D = _chunks[key]
		if is_instance_valid(node) and node.multimesh != null:
			total += node.multimesh.instance_count
	return total


func chunk_count() -> int:
	return _chunks.size()


## What the meadow's card actually is once the engine has imported it.
##
## Written after a frame in which every card drew as a plain green rectangle:
## alpha-scissor had stopped cutting anything out, and there is no way to tell
## from a screenshot whether the texture failed to import, arrived without an
## alpha channel, or was never bound to the sampler at all. This reports all
## three, because they have completely different fixes.
func card_report() -> String:
	if _material == null:
		return "material=NULL"
	var bound = _material.get_shader_parameter("blade_tex")
	if not (bound is Texture2D):
		return "blade_tex=UNBOUND"
	var tex: Texture2D = bound
	var out := "%dx%d (%s)" % [tex.get_width(), tex.get_height(),
		tex.get_class()]

	# Read the pixels back from the SOURCE FILE, not from tex.get_image().
	#
	# get_image() on an imported texture returns an image in the format the
	# importer chose, and with VRAM compression on (project.godot sets
	# import_etc2_astc) that is a block-compressed format Image.get_pixel()
	# cannot read - it errors per pixel and yields nothing. This function then
	# returned a string with the alpha column silently missing, which the probe
	# reported as an empty line for three builds.
	#
	# The question being asked is "did the alpha survive the import", and the
	# file on disk answers it directly and without a GPU. What the *importer*
	# does with it is a separate check, and the width/height above already
	# proves the resource loaded at the size it should.
	var alpha_col := _alpha_from_source()
	# Never return just the size line: a report with fields silently missing is
	# what made this useless for three builds.
	if alpha_col.is_empty():
		return out + " alpha=UNREADABLE"
	return out + " alpha(top/mid/bottom)=%s" % alpha_col


## Alpha at three points down the middle of the card, read from the committed
## asset with the engine's own image loader.
##
## Encoding-agnostic on purpose: it goes through Image.load_from_file(), so the
## same code answers for a .webp, a .png or anything else Godot can decode, and
## it does not care what the importer did to the texture.
func _alpha_from_source() -> String:
	# Static, not a method on an instance: Image.load_from_file() is declared
	# static in Godot 4, and calling it on an instance is a compile error - which
	# here is not a local failure, because world.gd preloads this script and
	# cannot compile if it does not. That surfaced as "Nonexistent function
	# 'setup' in base 'Node3D'", three layers away from the actual mistake.
	var img := Image.load_from_file("res://assets/grass/tuft.webp")
	if img == null or img.is_empty():
		return "SOURCE-UNREADABLE"
	return _alpha_down_column(img)


## Alpha at three points down the middle of the card, as "top/mid/bottom".
##
## The rows are fractions of the image, not pixel numbers. They were 8/128/248,
## which was right for a 256 px sheet and an out-of-bounds read the moment the
## card was re-encoded 226 px tall - and get_pixel() on an out-of-range row is a
## hard error that fails the boot step, so a *diagnostic* took the build down.
## Anything that indexes into a texture has to derive its indices from the image.
func _alpha_down_column(img: Image) -> String:
	var h := img.get_height()
	var x := img.get_width() / 2
	var samples: Array[String] = []
	for frac in [0.03, 0.5, 0.97]:
		var y := clampi(int(frac * float(h)), 0, h - 1)
		samples.append("%.2f" % img.get_pixel(x, y).a)
	return "/".join(samples)


func diagnostics() -> String:
	# `_tier_counts` used to hold one key per density constant, written by the
	# builder. When the constants changed the keys were stale and this reported
	# 0/0/0 on a field of 276,811 blades - a diagnostic that always reads zero is
	# worse than none, because it looks like nothing is being placed.
	#
	# The live count is the MultiMeshes themselves now, so it cannot drift: the
	# tier a chunk belongs to is derived from its position, and its card count is
	# read off the instance buffer rather than remembered from a constant.
	var near := 0
	var mid := 0
	var far := 0
	for key in _chunks.keys():
		var d := (key as Vector2i) - _last_center
		var dist := Vector2(d).length()
		if dist <= 1.5:
			near += 1
		elif dist <= 3.0:
			mid += 1
		else:
			far += 1
	var placed := blade_count()
	return "tried=%d placed=%d chunks=%d water=%d height=%d slope=%d tiers(near/mid/far)=%d/%d/%d" % [
		_tried, placed, _chunks.size(), _rej_water, _rej_height, _rej_slope,
		near, mid, far]



func focus_at(point: Vector3) -> void:
	## Re-centre the field on an arbitrary point instead of the player.
	##
	## The field normally follows the player, which is right in play and wrong for
	## the beauty screenshot: that camera stands tens of metres away, outside the
	## ring, so its foreground has no grass at all. Rebuilding around the vantage
	## makes the screenshot show the world as it actually appears.
	if _terrain == null:
		return
	var center := _chunk_of(point)
	_last_center = center
	for key in _chunks.keys():
		var node: MultiMeshInstance3D = _chunks[key]
		if is_instance_valid(node):
			node.queue_free()
	_chunks.clear()
	_pending.clear()
	_queue_around(center)
	var guard := 0
	while not _pending.is_empty() and guard < MAX_CHUNKS * 2:
		_build_chunk(_pending.pop_front())
		guard += 1


func set_density_scale(scale: float) -> void:
	## Rebuild existing chunks gradually when the quality setting changes.
	visible = scale > 0.01
	if is_equal_approx(scale, _density):
		return
	_density = scale
	if _player != null:
		for node in _chunks.values():
			if is_instance_valid(node):
				node.queue_free()
		_chunks.clear()
		_last_center = _chunk_of(_player.global_position)
		_queue_around(_last_center)
