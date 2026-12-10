extends CharacterBody3D
## Anime action-RPG player: snappy movement, sprint stamina, double jump,
## Genshin-style gliding with a wind-drawn wing pair, elemental skill/burst,
## party switching and a diving plunge attack.

const CharacterBuilder := preload("res://scripts/character_builder.gd")
const FX := preload("res://scripts/fx.gd")
const SpellEffects := preload("res://scripts/spell_effects.gd")

const WALK_SPEED := 6.4
const SPRINT_SPEED := 10.8
const GLIDE_SPEED := 8.4
const SWIM_SPEED := 5.2
const FAST_SWIM_SPEED := 7.6
const JUMP_VELOCITY := 8.6
const DOUBLE_JUMP_VELOCITY := 7.4
const GLIDE_FALL := -2.0
const GRAVITY_SCALE := 1.35
const TURN_SPEED := 13.0
## Camera distance and aim height.
##
## The camera used to sit 4.2 m back at 2.05 m with a -0.18 rad pitch, which is
## nearly level with the meadow. In a field of upright grass that put every tuft
## between the lens and the character: she rendered correctly (the probe reported
## her head on screen) but the blades in front of her covered her completely.
## Genshin's own camera looks down at roughly 20 degrees from slightly further
## back, which clears the grass and shows the ground she is standing on.
const CAM_DISTANCE := 3.9
## Chest height on a 1.8 m character. The frame is centred here, which leaves the
## full body in view above the HUD band at the bottom of the screen.
const CAM_HEIGHT := 1.45
## Extra camera pitch, in radians, applied on top of the player's own look angle.
##
## Sign is easy to get backwards and I did. The camera inherits the spring arm's
## orientation and the arm hangs behind and above the pivot, so a POSITIVE x
## rotation pitches the camera UP and moves the subject DOWN the frame. An "aim
## lift" of 1.05 m therefore pushed the character off the bottom of the screen
## instead of up it. Negative tilts the lens down, centring the frame a little
## below the pivot, which is what puts a chest-height pivot comfortably inside the
## play area rather than behind the HUD's action bar.
const CAM_AIM_DROP := -0.16
const CAM_SHOULDER := 0.45
const MOUSE_SENS := 0.0026
const STICK_SENS := 2.4
const SPRINT_DRAIN := 20.0
const GLIDE_DRAIN := 3.0
const SWIM_DRAIN := 12.0
const STAMINA_REGEN := 22.0

var rig: Dictionary = {}
var element_id: int = 0

var _yaw: float = 0.0
var _target_yaw: float = 0.0
var _spin_macro_held: bool = false
## Look-down angle. -0.18 rad is roughly 10 degrees: enough to see the ground the
## character stands on and to clear the grass, without swinging the camera so high
## that she drops to the bottom of the frame. Pitching the pivot further rotates
## the whole spring arm upward, so the character slides down the screen along with
## it - the fix for "the grass hides her" was the cull radius, not the angle.
var _pitch: float = -0.18
var _target_pitch: float = -0.18
var _pivot: Node3D
var _spring: SpringArm3D
var _contact_shadow: MeshInstance3D
var _contact_shadow_base_y := 0.045
var _camera: Camera3D
var _double_jump_used := false
var _gliding := false
var _swimming := false
var _wading := false
var _swim_ripple_timer := 0.0
var _terrain_cache: Node
var _anim_phase := 0.0
var _idle_time := 0.0
var _stamina_regen_hold := 0.0
## The character's spellbook (scripts/wander.gd). Created once and shared with
## the HUD so the wheel and the caster always agree on slots and cooldowns.
var wander: Wander

## How far above the surface a snapped body starts. The physics engine treats a
## body that begins a frame intersecting geometry as "already handled" and can
## slide it straight through the mesh.
const SPAWN_CLEARANCE := 1.6
## Height of the character's soles in her own local space. Derived from
## CharacterBuilder: leg origin 0.80, boot centre -0.55 from that, boot 0.40 tall,
## so the sole is 0.80 - 0.55 - 0.20 = 0.05. The collision capsule's bottom is
## pinned to this value so she stands ON the ground rather than 3 cm above it.
const CHARACTER_SOLE_Y := 0.05

var _dodge_time := 0.0
var _dodge_cooldown := 0.0
var _dodge_direction := Vector3.ZERO
var _parry_time := 0.0
var _parry_cooldown := 0.0
var _guard_counter_time := 0.0
var _heavy_charging := false
var _heavy_charge_time := 0.0
var _attack_cd := 0.0
var _skill_cd := 0.0
var _attack_combo := 0
var _combo_reset := 0.0
var _diving := false
var _plunge_start_y := 0.0
var _spawn_origin := Vector3.ZERO
var _trail_timer := 0.0

signal skill_used(element: int, position: Vector3, power: float)
signal burst_used(element: int, position: Vector3, power: float)


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	# Collide with the world layer only. Layer 4 is used by pickups/waypoints;
	# including it here made the body snag on trigger volumes.
	collision_mask = 1
	# Steep mountain traversal: allow climbing up to 62 deg slopes smoothly,
	# stay snapped over crests, and maintain safe capsule margin on low-FPS frames.
	self.floor_max_angle = deg_to_rad(62.0)
	self.floor_snap_length = 0.45
	self.floor_stop_on_slope = true
	self.floor_constant_speed = true
	self.safe_margin = 0.03
	self.max_slides = 6
	_spawn_origin = global_position
	# Snap onto the actual ground, deferred: the physics space is not queryable
	# until the body has entered the tree and a physics frame has run. The world
	# only knows the analytic terrain height, which can sit slightly below the
	# collision mesh - spawning under it means falling through the world forever.
	_snap_to_ground.call_deferred(global_position)
	# Camera first: it is the one node the scene cannot do without. The rig and
	# the rest of the wiring come after, so a problem dressing the character can
	# never leave the player (and the viewport) without a camera.
	_build_camera()
	_build_rig()
	_make_wander()
	Game.respawned.connect(_on_respawn)
	Game.spell_cast.connect(_on_spell_cast)
	Game.character_changed.connect(_on_character_changed)
	Game.collection_changed.connect(_update_equipment)
	Game.game_won.connect(_on_game_won)
	Game.sensor_vision_toggled.connect(_on_sensor_vision_toggled)
	if not Game.is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().process_frame


func _make_wander() -> void:
	wander = Wander.new()
	wander.restore(Game.wander_levels, Game.wander_slots)
	Game.wander = wander
	wander.progress_changed.connect(Game.save_wander)


func _build_rig() -> void:
	var data: Dictionary = Game.character()
	rig = CharacterBuilder.build(self, data)
	element_id = int(data["element_id"])

	# The capsule is the body's floor, and it has to be the SAME floor as her soles.
	#
	# A CapsuleShape3D's `height` is its total height including both caps, so a
	# 1.72 capsule centred at y=0.88 puts its bottom at 0.88 - 0.86 = 0.02. Her
	# soles are at 0.05 (leg at 0.80, boot at -0.55, boot 0.40 tall). The two never
	# agreed, and rather than subtract 3 cm the number was eyeballed - the
	# character has been resting on her ankles ever since, which is the floating
	# step visible in every gameplay frame.
	#
	# Solved instead of guessed: the capsule is placed so its lowest point is
	# exactly CHARACTER_SOLE_Y.
	const CAPSULE_RADIUS := 0.32
	const CAPSULE_HEIGHT := 1.72
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = CAPSULE_HEIGHT
	col.shape = shape
	col.position.y = CHARACTER_SOLE_Y + CAPSULE_HEIGHT * 0.5
	add_child(col)

	_build_contact_shadow()


## A soft blob shadow under her feet.
##
## Measured cause: the probe reports a sole-to-ground gap of -0.07 m, i.e. she is
## already slightly INTO the ground, and she still reads as hovering. The float is
## not a placement error, it is the absence of a contact shadow - a character with
## no shadow cue under her feet separates from the ground no matter how precisely
## she is placed on it. That is why four earlier attempts at moving her up and
## down never changed the impression.
##
## This replaces shadow-map casting for the character. A real cast shadow at the
## compatibility renderer's resolution is a spiky, acne-ridden blob that looks
## worse than none; a gradient decal is smooth, costs one quad, and is the
## standard solution in this art style.
func _build_contact_shadow() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.45, 1.45)
	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "ContactShadow"
	_contact_shadow.mesh = quad
	# NO rotation. PlaneMesh in Godot 4 lies in the XZ plane facing +Y already, so
	# the -90 degrees about X that "seems obviously right" for a ground decal stands
	# it bolt upright - edge-on to the camera, a one-pixel line, invisible. That is
	# why the blob never appeared in a single frame after I added it.
	_contact_shadow.position.y = 0.045
	# Alpha blend, NOT multiply.
	#
	# BLEND_MODE_MUL multiplies dst by the source COLOUR and ignores alpha
	# entirely, so the soft radial texture I generated was ignored and the quad
	# rendered as a solid black rectangle on the ground - a far worse artefact
	# than the missing shadow it was meant to replace. Alpha blending with a
	# black albedo and a radial alpha is what gives the soft blob.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.06, 0.07, 0.09, 1.0)
	mat.albedo_texture = _shadow_texture()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# The texture carries the falloff in RGB and the strength in A; multiplying
	# the albedo by it keeps the blob dark without it going opaque at the rim.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_contact_shadow.material_override = mat
	# It is decoration: never let it write depth or be picked up by the probe's
	# "what is near the camera" pass as a suspicious unshaded object.
	_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_contact_shadow)
	# Remember the resting height; _process keeps the blob on the ground beneath
	# her rather than at a fixed offset in her own space, so it does not sink into
	# a slope or hover over a crest.
	_contact_shadow_base_y = _contact_shadow.position.y


func _shadow_texture() -> Texture2D:
	## A radial falloff, soft at the rim and darkest at the centre, generated once.
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var uv := Vector2(float(x) + 0.5, float(y) + 0.5) / float(size) * 2.0 - Vector2.ONE
			var d := clampf(uv.length(), 0.0, 1.0)
			# Smooth, and never fully black: a hard black disc reads as a hole.
			# Dark at the middle, transparent at the rim. Both the colour and the
			# alpha carry the falloff so the blob is a shadow rather than a
			# darkening decal.
			var t := 1.0 - smoothstep(0.0, 1.0, d)
			var a := t * t * 0.85
			img.set_pixel(x, y, Color(0.05, 0.06, 0.08, a))
	return ImageTexture.create_from_image(img)


func _build_camera() -> void:
	_pivot = Node3D.new()
	_pivot.name = "CameraPivot"
	# The pivot is the point the camera orbits and the point the frame is centred
	# on, so it sits at chest height rather than above the head.
	_pivot.position = Vector3(0, CAM_HEIGHT, 0)
	add_child(_pivot)

	_spring = SpringArm3D.new()
	_spring.spring_length = CAM_DISTANCE
	# A generous margin keeps the near plane out of the hillside; without it the
	# arm stops flush against the ground and the camera clips inside.
	_spring.margin = 0.55
	# Only the world layer. The player itself is on layer 2, so the arm can never
	# collide with the character and jam the camera inside its own head.
	_spring.collision_mask = 1
	_spring.add_excluded_object(get_rid())
	# Horizontal shoulder offset only. Any vertical offset here is applied along the
	# *rotated* arm, so it shifts the camera and the character moves down the frame
	# by the same amount - which is how the character ended up behind the HUD's
	# action bar with her head at 66% of screen height.
	_spring.position = Vector3(CAM_SHOULDER, 0.0, 0)
	_pivot.add_child(_spring)

	_camera = Camera3D.new()
	_camera.rotation_degrees = Vector3(rad_to_deg(CAM_AIM_DROP), 0.0, 0.0)
	# 54 degrees. At 62 with a 5 m arm the character occupied about 6% of the frame
	# height and read as a speck on the hillside; a tighter lens at a closer
	# distance is how third-person games make the character legible without
	# cropping the landscape.
	_camera.fov = 54.0
	_camera.near = 0.05
	# Long enough to see the far ridge (3.2 km) and the far shell behind it. The
	# streamed tiles only reach 4.7 km, so this is where the world stops anyway.
	_camera.far = 4200.0
	_camera.current = true
	_spring.add_child(_camera)


func _update_contact_shadow() -> void:
	## Keep the blob on the ground under her feet.
	if _contact_shadow == null:
		return
	_contact_shadow.visible = not Game.in_final_dungeon and not _swimming
	if Game.in_final_dungeon or _swimming:
		return
	var terr := _terrain()
	if terr == null or not terr.has_method("surface_height_at"):
		return
	var ground: float = terr.surface_height_at(global_position.x, global_position.z)
	var offset: float = ground - global_position.y + _contact_shadow_base_y
	_contact_shadow.position.y = offset
	var air: float = maxf(0.0, global_position.y - ground)
	var mat := _contact_shadow.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color.a = clampf(1.0 - air * 0.5, 0.0, 1.0)


## How high the spring arm may be lifted when it is crushed against terrain.
## About one character height: enough to clear a slope, small enough that the
## view is still recognisably the authored third-person camera.
## The cap has to exceed the worst burial, not the typical one. The measured
## frame had the lens 2.97 m under the surface; at a 2.4 m cap the lift could not
## reach it and the camera stayed 2.59 m down, still inside the hill. A limit
## that cannot reach the failure it exists for is not a safety margin.
const CAM_LIFT_MAX := 4.5
## Minimum height the lens should keep above the ground beneath it.
##
## The camera hangs behind and above the pivot, so on flat ground it clears the
## terrain comfortably. On a slope it does not: with the arm at full extension
## behind a player standing on a hillside, the lens can be several metres inside
## the hill it is looking out of.
const CAM_CLEARANCE := 0.75
var _arm_lift := 0.0
## Last computed lift target, for the probe to compare against what was applied.
var _arm_want := 0.0


func _update_camera_occlusion(delta: float) -> void:
	## When a wall or the terrain pushes the spring arm right up against the
	## character, the camera ends up inside the model and the screen reads as a
	## flat dark shape. Cull the character in that case so the world stays
	## visible - the standard third-person fix.
	var vis := _visual_node()
	if vis == null or _spring == null:
		return
	# SpringArm3D.get_hit_length() returns 0.0 when the arm HITS NOTHING - it is not
	# "the current arm length", it is "the length at which something was hit". The
	# earlier check therefore hid the character in every open field, which is why she
	# rendered as a pair of boots: the only meshes that survived were the ones drawn
	# before the visibility change took effect on screen.
	#
	# Treat a zero hit length as "nothing in the way" (full length) and only cull
	# when the arm has genuinely been shortened to a fraction of its length.
	var hit := _spring.get_hit_length()
	var arm_len := hit if hit > 0.001 else CAM_DISTANCE
	vis.visible = arm_len > CAM_DISTANCE * 0.45

	# Lift the arm when it has been crushed against terrain.
	#
	# A spring arm can only shorten along its own direction, so when the player
	# stands on a slope with her back to the hill the arm has nowhere to go: it
	# collapses to a few tens of centimetres, the camera ends up inside the
	# hillside, and the bottom of the frame becomes an unlit slab of terrain
	# filling half the screen with nothing in it. The rendered probe caught it
	# exactly - camera y 23.58, the ground 6 m in front of it at y 26.51 - so the
	# camera was three metres underground looking out of the hill.
	#
	# Shortening alone cannot fix that, because the geometry is in the way, not
	# the distance. Raising the arm changes what is in the way: the sightline
	# climbs over the slope instead of grating along it. It is applied smoothly
	# and only in proportion to how crushed the arm already is, so an open field
	# keeps the authored camera exactly and nothing pops.
	# The lift cannot key off the arm being *crushed*, which was my first
	# attempt and it did nothing: measured hit_len=3.90 on the frame the camera
	# was three metres underground, because a spring arm only reports a hit that
	# lies inside its own sweep. Grass, slopes and the hill behind the player are
	# simply not in that line, so the arm stays at full length and the camera is
	# buried with no signal that anything is wrong.
	#
	# What the camera actually needs is ground clearance - a separate question
	# from whether something is between it and the player. Ask the terrain
	# directly: how far is the lens above the surface beneath it?
	#
	# Measure against the *un-lifted* camera, not the current one. Keying the
	# correction off the camera's actual height makes it a fixed point: each frame
	# it lifts part of the way, then re-measures a camera that has already been
	# lifted and finds a smaller error. It converges to half the needed lift and
	# stops - the measured lift was 0.36 with a 2.97 m burial, and raising the cap
	# from 2.4 to 4.5 changed it by exactly nothing, because the cap was never what
	# was binding.
	var want_lift := 0.0
	var terr := _terrain()
	if terr != null and terr.has_method("surface_height_at"):
		var gx := _camera.global_position.x
		var gz := _camera.global_position.z
		var ground: float = terr.surface_height_at(gx, gz)
		var base_y := _camera.global_position.y - _arm_lift
		var clearance := base_y - ground
		want_lift = clampf(CAM_CLEARANCE - clearance, 0.0, CAM_LIFT_MAX)
		# A surface can also be between the lens and the pivot without the lens
		# being under it; the crushed-arm case is still worth lifting for.
		var crush := clampf(1.0 - arm_len / maxf(CAM_DISTANCE, 0.001), 0.0, 1.0)
		want_lift = maxf(want_lift, crush * crush * CAM_LIFT_MAX * 0.6)
	# A lens inside the terrain is a hard failure, not a camera preference - the
	# frame is a slab of unlit rock with the level missing behind it. Easing into
	# that correction over a second is the wrong trade, so while the lens is
	# actually underground it snaps, and only shallow corrections are smoothed.
	# The measured run had a 2.97 m burial and the eased version had reached 0.58 m
	# by capture time.
	var rate := 26.0 if want_lift > _arm_lift + 0.5 else 6.0
	_arm_lift = lerpf(_arm_lift, want_lift, 1.0 - exp(-rate * delta))
	_spring.position.y = _arm_lift
	_arm_want = want_lift


func _visual_node() -> Node3D:
	if rig.is_empty():
		return null
	var n := rig.get("visual") as Node3D
	return n if is_instance_valid(n) else null


func _rig_part(key: String) -> Node3D:
	if rig.is_empty():
		return null
	var n := rig.get(key) as Node3D
	return n if is_instance_valid(n) else null


func _apply_rig_colors() -> void:
	# Character switched: rebuild the visual completely so hair/outfit/weapon
	# match the new party member.
	var old := _visual_node()
	if old and is_instance_valid(old):
		# Free the name immediately: a queued child otherwise causes the replacement
		# Visual to be auto-renamed until the end of the frame.
		remove_child(old)
		old.queue_free()
	var data: Dictionary = Game.character()
	rig = CharacterBuilder.build(self, data)
	element_id = int(data["element_id"])


func _update_equipment() -> void:
	var pack := _rig_part("backpack")
	if pack != null:
		pack.visible = Game.equipped_backpack > 0


func _on_sensor_vision_toggled(active: bool) -> void:
	if active and is_inside_tree():
		FX.sensor_pulse(get_parent(), global_position)


func _on_character_changed(_index: int) -> void:
	_apply_rig_colors()
	_trigger_intro_skill()


func _trigger_intro_skill() -> void:
	var c: Dictionary = Game.character()
	var elem_id: int = int(c.get("element_id", 0))
	var elem_name: String = str(c.get("element", "Anemo"))
	var elem_col: Color = c.get("color", Color(0.3, 0.9, 0.7))

	FX.ring_burst(get_parent(), global_position + Vector3(0, 0.5, 0), elem_col, 4.2)
	FX.sparkle(get_parent(), global_position + Vector3(0, 1.0, 0), elem_col, 2.5)

	var vis: Node3D = rig.get("visual") as Node3D
	if vis != null:
		var tw_rig := create_tween()
		tw_rig.tween_property(vis, "scale", Vector3(1.15, 0.85, 1.15), 0.08)
		tw_rig.tween_property(vis, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var intro_names := {
		0: "Tempest Sweep",
		1: "Ignition Burst",
		2: "Lightning Step"
	}
	var skill_title: String = intro_names.get(elem_id, "Concerto Burst")
	Game.toast.emit("✦ INTRO SKILL: %s (%s) ✦" % [skill_title, elem_name])
	_play_sfx("play_switch")

	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node3D and is_instance_valid(enemy):
			var en := enemy as Node3D
			var d := global_position.distance_to(en.global_position)
			if d < 6.5 and en.has_method("take_hit"):
				var dir: Vector3 = (en.global_position - global_position).normalized()
				if elem_id == 0:
					dir = -dir * 0.4
				var pwr := 38.0 * Game.attack_power() / 20.0
				if en.has_method("take_stagger"):
					en.call("take_stagger", 25.0)
				en.call("take_hit", pwr, elem_id, dir)


func _snap_to_ground(at: Vector3) -> void:
	## Put the body safely ABOVE the ground at `at`.
	##
	## Two independent sources of truth, because falling through the world is
	## the single most disruptive bug this game can have:
	##   1. the analytic height field (exact, always available, never queries
	##      physics), used to hard-correct any position that ends up below it;
	##   2. a long raycast against the real collision mesh, used when it works.
	## A body must never be placed *on* the surface: the physics engine requires
	## clearance or it starts the frame already overlapping and slides through.
	if not is_inside_tree() or get_world_3d() == null:
		return
	velocity = Vector3.ZERO
	var best := at
	best.y = at.y + SPAWN_CLEARANCE

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(
			Vector3(at.x, at.y + 220.0, at.z),
			Vector3(at.x, at.y - 220.0, at.z), 1)
		query.hit_from_inside = false
		query.hit_back_faces = true
		query.exclude = [get_rid()]
		query.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			best = hit["position"] + Vector3(0.0, SPAWN_CLEARANCE, 0.0)

	# Final authority: never end up under the terrain, whatever the ray said.
	var terrain := _terrain()
	if terrain != null:
		var ground_y: float = float(terrain.call("surface_height_at", best.x, best.z)) if terrain.has_method("surface_height_at") else float(terrain.call("get_height_at", best.x, best.z))
		if best.y < ground_y + SPAWN_CLEARANCE:
			best.y = ground_y + SPAWN_CLEARANCE

	global_position = best


func _guard_world_bounds() -> void:
	## Exact 4 m surface floor safety guard without skyward teleports.
	if Game.in_final_dungeon or global_position.y >= 400.0:
		return
	var terrain := _terrain()
	if terrain == null:
		return
	const FLOOR_FORGIVENESS := 0.12
	var ground_y: float = float(terrain.call("surface_height_at", global_position.x, global_position.z)) if terrain.has_method("surface_height_at") else float(terrain.call("get_height_at", global_position.x, global_position.z))
	if global_position.y < ground_y - FLOOR_FORGIVENESS:
		global_position.y = ground_y + 0.02
		velocity.y = maxf(velocity.y, 0.0)
		_diving = false


func _terrain() -> Node:
	if _terrain_cache != null and is_instance_valid(_terrain_cache):
		return _terrain_cache
	var parent := get_parent()
	if parent == null:
		return null
	var t := parent.get_node_or_null("Terrain")
	if t != null and t.has_method("get_height_at"):
		_terrain_cache = t
		return t
	return null


func _on_respawn() -> void:
	var target: Vector3 = Game.checkpoint if Game.has_checkpoint else _spawn_origin
	# Land ON the ground at the checkpoint, not at the stored (possibly
	# underground) coordinate - otherwise respawning drops you through the world
	# again and the player loops forever at the bottom of the map.
	_snap_to_ground(target)
	_gliding = false
	_swimming = false
	_wading = false


func _on_game_won() -> void:
	set_process_input(false)


func _input(event: InputEvent) -> void:
	## Touch camera orbit is handled here (before the GUI) so drags that start
	## on top of HUD buttons still rotate the camera.
	if Game.is_paused or Game.has_won or Game.is_cutscene_playing:
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.position.x > get_viewport().get_visible_rect().size.x * 0.40:
			_target_yaw -= drag.relative.x * MOUSE_SENS * STICK_SENS * Game.camera_sensitivity
			_target_pitch -= drag.relative.y * MOUSE_SENS * STICK_SENS * Game.camera_sensitivity
			_target_pitch = clampf(_target_pitch, -1.15, 0.62)


func _unhandled_input(event: InputEvent) -> void:
	if Game.is_paused or Game.has_won:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_target_yaw -= event.relative.x * MOUSE_SENS * Game.camera_sensitivity
		_target_pitch -= event.relative.y * MOUSE_SENS * Game.camera_sensitivity
		_target_pitch = clampf(_target_pitch, -1.15, 0.62)

	if event is InputEventKey and event.keycode == KEY_T and not event.echo:
		if Game.bettergi_spin_assist:
			_spin_macro_held = event.pressed

	if event.is_action_pressed("party_next"):
		Game.next_character()
	if _is_world_attack_input(event):
		combat_action("attack")
	if event.is_action_pressed("dodge"):
		combat_action("dodge")
	if event.is_action_pressed("parry"):
		combat_action("parry")
	if event.is_action_pressed("heavy_attack"):
		_heavy_charging = true
		_heavy_charge_time = 0.0
	if event.is_action_released("heavy_attack") and _heavy_charging:
		_heavy_charging = false
		if _heavy_charge_time >= 0.35:
			combat_action("charged_attack")
		else:
			combat_action("heavy_attack")
	if event.is_action_pressed("skill"):
		combat_action("skill")
	if event.is_action_pressed("burst"):
		combat_action("burst")


func _is_world_attack_input(event: InputEvent) -> bool:
	# Godot converts a finger tap into a left mouse click for the UI. That
	# synthetic click must not also trigger a world attack on every touch.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return false
	return event.is_action_pressed("attack")


func combat_action(action: String) -> void:
	if Game.is_paused or Game.has_won or Game.is_cutscene_playing:
		return
	match action:
		"attack":
			if _gliding or (not is_on_floor() and not _swimming):
				_gliding = false
				if not _diving:
					_plunge_start_y = global_position.y
				_diving = true
				velocity.y = -32.0
			elif not _swimming:
				_do_attack()
		"dodge":
			_dodge()
		"parry":
			_parry()
		"heavy_attack":
			_do_attack(true, 0.0)
		"charged_attack":
			_do_attack(true, clampf(_heavy_charge_time, 0.4, 0.85))
		"finisher":
			_do_finisher()
		"skill":
			_do_skill()
		"burst":
			_do_burst()


func _physics_process(delta: float) -> void:
	if Game.is_paused:
		return

	var controllers := Input.get_connected_joypads()
	if not controllers.is_empty():
		var look := Vector2(Input.get_joy_axis(controllers[0], JOY_AXIS_RIGHT_X), Input.get_joy_axis(controllers[0], JOY_AXIS_RIGHT_Y))
		if look.length() > 0.2:
			_target_yaw -= look.x * 2.3 * Game.camera_sensitivity * delta
			_target_pitch = clampf(_target_pitch - look.y * 2.3 * Game.camera_sensitivity * delta, -1.15, 0.62)
	if _spin_macro_held and Game.bettergi_spin_assist:
		_target_yaw += 18.0 * delta
	_dodge_time = maxf(0.0, _dodge_time - delta)
	_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	_parry_time = maxf(0.0, _parry_time - delta)
	_parry_cooldown = maxf(0.0, _parry_cooldown - delta)
	_guard_counter_time = maxf(0.0, _guard_counter_time - delta)
	if _heavy_charging:
		_heavy_charge_time += delta
		if _heavy_charge_time >= 0.85:
			_heavy_charging = false
			combat_action("charged_attack")
	_yaw = lerp_angle(_yaw, _target_yaw, 1.0 - exp(-16.0 * delta))
	_pitch = lerpf(_pitch, _target_pitch, 1.0 - exp(-16.0 * delta))
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_update_camera_occlusion(delta)
	_update_contact_shadow()

	_attack_cd = maxf(0.0, _attack_cd - delta * Game.haste_buff_mult * Game.companion_haste_bonus())
	_skill_cd = maxf(0.0, _skill_cd - delta * Game.haste_buff_mult * Game.companion_haste_bonus())
	Game.tick_combat_buffs(delta)
	if wander != null:
		wander.tick(delta, Game.haste_buff_mult * Game.companion_haste_bonus())
	_combo_reset = maxf(0.0, _combo_reset - delta)
	if _combo_reset <= 0.0:
		_attack_combo = 0

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Game.touch_active and Game.touch_move.length() > 0.05:
		input_dir = Game.touch_move
	if Game.is_cutscene_playing:
		input_dir = Vector2.ZERO

	var on_floor := is_on_floor()
	if on_floor:
		_double_jump_used = false
		_diving = false
		if _gliding:
			_gliding = false

	# --- water detection (wading vs deep swimming) -------------------------
	var prev_swimming := _swimming
	_swimming = false
	_wading = false
	var water_y := Game.water_level + 0.35
	var water_bed_y := -9999.0
	var basin_depth := 0.0
	if not Game.in_final_dungeon and global_position.y < 400.0:
		var terrain := _terrain()
		if terrain != null:
			if terrain.has_method("water_surface_height"):
				water_y = float(terrain.call("water_surface_height"))
			water_bed_y = float(terrain.call("surface_height_at", global_position.x, global_position.z)) if terrain.has_method("surface_height_at") else float(terrain.call("get_height_at", global_position.x, global_position.z))
			basin_depth = water_y - water_bed_y
			var submersion := water_y - global_position.y
			if basin_depth >= 1.15 and submersion >= 0.92:
				_swimming = true
				_gliding = false
				_diving = false
				_double_jump_used = false
				if not prev_swimming:
					FX.ring_burst(get_parent(), Vector3(global_position.x, water_y + 0.03, global_position.z), Color(0.75, 0.95, 1.0), 1.15)
			elif basin_depth >= 0.14 and submersion >= 0.12:
				_wading = true

	# --- gravity + glide + buoyancy --------------------------------------
	if _swimming:
		var target_swim_y := water_y - 1.12
		velocity.y = clampf((target_swim_y - global_position.y) * 9.0, -5.0, 6.5)
	elif not on_floor:
		var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * GRAVITY_SCALE
		velocity.y -= g * delta
		if _gliding:
			velocity.y = maxf(velocity.y, GLIDE_FALL)
		else:
			velocity.y = maxf(velocity.y, -34.0)

	# --- jump / glide / swim-exit ----------------------------------------
	if Input.is_action_just_pressed("jump"):
		if _swimming:
			if basin_depth < 1.95:
				_swimming = false
				velocity.y = JUMP_VELOCITY * 0.92
				FX.ring_burst(get_parent(), Vector3(global_position.x, water_y + 0.03, global_position.z), Color(0.80, 0.96, 1.0), 1.0)
			else:
				velocity.y = 3.2
		elif on_floor:
			velocity.y = JUMP_VELOCITY
			FX.dust_puff(get_parent(), global_position, Color(0.92, 0.96, 1.0, 0.6))
		elif not _double_jump_used and not _gliding:
			velocity.y = DOUBLE_JUMP_VELOCITY
			_double_jump_used = true
			FX.ring_burst(get_parent(), global_position + Vector3(0, 0.6, 0), Color(0.7, 0.95, 1.0), 1.2)
		elif not _gliding and velocity.y < 1.0:
			_gliding = true

	# Hold jump in the air to open the wings.
	if not on_floor and not _swimming and not _gliding and Input.is_action_pressed("jump") and velocity.y < -3.0 and not _double_jump_used:
		_gliding = true

	if _diving and on_floor:
		_diving = false
		_plunge_impact()

	# --- movement ---------------------------------------------------------
	var sprinting := false
	var speed := WALK_SPEED * Game.speed_buff_mult * Game.companion_speed_bonus()
	if _swimming:
		sprinting = Input.is_action_pressed("sprint") and input_dir.length() > 0.1
		if sprinting and Game.stamina > 0.5:
			speed = FAST_SWIM_SPEED * Game.speed_buff_mult * Game.companion_speed_bonus()
			Game.drain_stamina(SWIM_DRAIN * delta)
			_stamina_regen_hold = 0.9
		else:
			sprinting = false
			speed = (SWIM_SPEED if Game.stamina > 0.5 else SWIM_SPEED * 0.6) * Game.speed_buff_mult * Game.companion_speed_bonus()
			_stamina_regen_hold = maxf(0.0, _stamina_regen_hold - delta)
			if _stamina_regen_hold <= 0.0 and Game.stamina < Game.MAX_STAMINA:
				Game.add_stamina(STAMINA_REGEN * 0.45 * delta)
	elif _gliding:
		speed = GLIDE_SPEED * Game.speed_buff_mult * Game.companion_speed_bonus()
		if Game.stamina > 0.0:
			Game.drain_stamina(GLIDE_DRAIN * delta)
			_stamina_regen_hold = 1.1
		else:
			_gliding = false
	else:
		sprinting = Input.is_action_pressed("sprint") and input_dir.length() > 0.1 and on_floor
		if sprinting and Game.stamina > 0.5:
			speed = SPRINT_SPEED * Game.speed_buff_mult * Game.companion_speed_bonus()
			Game.drain_stamina(SPRINT_DRAIN * delta)
			_stamina_regen_hold = 0.8
		else:
			sprinting = false
			_stamina_regen_hold = maxf(0.0, _stamina_regen_hold - delta)
			if _stamina_regen_hold <= 0.0 and Game.stamina < Game.MAX_STAMINA:
				Game.add_stamina(STAMINA_REGEN * delta)
		if _wading:
			speed *= 0.88

	var cam_basis := Basis.from_euler(Vector3(0, _yaw, 0))
	var move := (cam_basis * Vector3(input_dir.x, 0.0, input_dir.y))
	if move.length() > 1.0:
		move = move.normalized()

	var accel := 18.0 if on_floor else (9.5 if _swimming else (5.0 if _gliding else 3.2))
	if move.length() > 0.02:
		velocity.x = move_toward(velocity.x, move.x * speed, accel * delta * speed)
		velocity.z = move_toward(velocity.z, move.z * speed, accel * delta * speed)
		var target_face := atan2(-move.x, -move.z)
		var vis := _visual_node()
		if vis != null:
			vis.rotation.y = lerp_angle(vis.rotation.y, target_face, TURN_SPEED * delta)
	else:
		var drag := 20.0 if on_floor else (8.0 if _swimming else 1.4)
		velocity.x = move_toward(velocity.x, 0.0, drag * delta * speed)
		velocity.z = move_toward(velocity.z, 0.0, drag * delta * speed)

	if _dodge_time > 0.0 and not _swimming:
		velocity.x = _dodge_direction.x * 13.0
		velocity.z = _dodge_direction.z * 13.0
	move_and_slide()

	_guard_world_bounds()

	# Falling out of the world? Return to the checkpoint.
	if Game.in_final_dungeon and global_position.y < -260.0:
		Game._on_party_down()
	elif not Game.in_final_dungeon and global_position.y < -60.0:
		_on_respawn()

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_update_animation(delta, horiz_speed, on_floor, sprinting)

	# Water ripples while swimming or wading.
	if (_swimming or _wading) and horiz_speed > 0.5:
		_swim_ripple_timer -= delta
		if _swim_ripple_timer <= 0.0:
			_swim_ripple_timer = 0.42 if _swimming else 0.52
			FX.ring_burst(get_parent(), Vector3(global_position.x, water_y + 0.03, global_position.z), Color(0.76, 0.96, 1.0), 0.72)

	# Elemental trail while sprinting/gliding.
	_trail_timer -= delta
	if _trail_timer <= 0.0 and (sprinting or _gliding) and not _swimming:
		_trail_timer = 0.22 if sprinting else 0.14
		FX.sparkle(get_parent(), global_position + Vector3(0, 0.9, 0), Game.character()["color"])


func _update_animation(delta: float, speed: float, on_floor: bool, sprinting: bool) -> void:
	var arm_l := _rig_part("arm_l")
	var arm_r := _rig_part("arm_r")
	var leg_l := _rig_part("leg_l")
	var leg_r := _rig_part("leg_r")
	var torso := _rig_part("torso")
	var wings := _rig_part("wings")
	# Cheap joint-like secondary motion on hanging cloth and backpack. This is
	# intentionally not a collision-based cloth simulation.
	var follow := 1.0 - exp(-7.0 * delta)
	var swing_target := clampf(speed * 0.045 + absf(velocity.y) * 0.012, 0.0, 0.45)
	var cape_root := _rig_part("cape_root")
	if cape_root != null:
		cape_root.rotation.x = lerpf(cape_root.rotation.x, -swing_target, follow)
	var pack := _rig_part("backpack")
	if pack != null:
		pack.rotation.x = lerpf(pack.rotation.x, -swing_target * 0.35, follow)
	for panel in rig.get("cloth_panels", []):
		if is_instance_valid(panel):
			panel.rotation.x = lerpf(panel.rotation.x, swing_target * 0.35, follow)

	if torso == null or arm_l == null or arm_r == null or leg_l == null or leg_r == null:
		return
	if wings != null:
		wings.visible = _gliding

	if _gliding:
		var flap := sin(Time.get_ticks_msec() * 0.006) * 0.18
		if wings != null:
			wings.rotation.x = -0.55 + flap
		arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.9, 9.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.9, 9.0 * delta)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.55, 9.0 * delta)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.55, 9.0 * delta)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.35, 8.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.15, 8.0 * delta)
		torso.rotation.x = lerpf(torso.rotation.x, 0.18, 8.0 * delta)
		return

	if _swimming:
		var swim_rate := 7.2 if sprinting else 5.2
		_anim_phase += delta * swim_rate
		var moving := speed > 0.4
		var stroke := sin(_anim_phase)
		var kick := cos(_anim_phase * 2.0)
		if moving:
			torso.rotation.x = lerpf(torso.rotation.x, 0.85, 8.0 * delta)
			torso.position.y = lerpf(torso.position.y, 0.06 + sin(_anim_phase * 2.0) * 0.04, 8.0 * delta)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -1.6 + stroke * 0.9, 10.0 * delta)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -1.6 - stroke * 0.9, 10.0 * delta)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.45 + cos(_anim_phase) * 0.35, 10.0 * delta)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.45 - cos(_anim_phase) * 0.35, 10.0 * delta)
			leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.45 + kick * 0.45, 10.0 * delta)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.45 - kick * 0.45, 10.0 * delta)
		else:
			torso.rotation.x = lerpf(torso.rotation.x, 0.12, 6.0 * delta)
			torso.position.y = lerpf(torso.position.y, sin(_anim_phase * 0.65) * 0.05, 6.0 * delta)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.35 + stroke * 0.28, 7.0 * delta)
			arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.35 - stroke * 0.28, 7.0 * delta)
			arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.65, 7.0 * delta)
			arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.65, 7.0 * delta)
			leg_l.rotation.x = lerpf(leg_l.rotation.x, kick * 0.28, 7.0 * delta)
			leg_r.rotation.x = lerpf(leg_r.rotation.x, -kick * 0.28, 7.0 * delta)
		return

	if not on_floor:
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.5, 8.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, 0.5, 8.0 * delta)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.25, 8.0 * delta)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.25, 8.0 * delta)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, -0.35, 8.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.3, 8.0 * delta)
		torso.rotation.x = lerpf(torso.rotation.x, -0.08, 8.0 * delta)
		return

	if speed < 0.4:
		_idle_time += delta
		_anim_phase = lerpf(_anim_phase, 0.0, 10.0 * delta)
		var breathe := sin(_idle_time * 1.8) * 0.035
		var sway := sin(_idle_time * 1.1) * 0.05
		arm_l.rotation.x = lerpf(arm_l.rotation.x, 0.1 + breathe, 7.0 * delta)
		arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.08 - breathe, 7.0 * delta)
		arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.12 + sway, 5.0 * delta)
		arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.12 - sway, 5.0 * delta)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, 9.0 * delta)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, 9.0 * delta)
		torso.position.y = lerpf(torso.position.y, breathe * 0.35, 5.0 * delta)
		torso.rotation.x = lerpf(torso.rotation.x, 0.0, 6.0 * delta)
		var head := _rig_part("head")
		if head != null:
			head.rotation.y = sin(_idle_time * 0.55) * 0.22
		return

	_idle_time = 0.0
	var head := _rig_part("head")
	if head != null:
		head.rotation.y = lerpf(head.rotation.y, 0.0, 8.0 * delta)
	var rate := 10.5 if sprinting else 7.4
	_anim_phase += delta * rate * clampf(speed / WALK_SPEED, 0.55, 1.6)
	var amp := 0.85 if sprinting else 0.6
	var swing := sin(_anim_phase) * amp
	arm_l.rotation.x = swing
	arm_r.rotation.x = -swing
	arm_l.rotation.z = lerpf(arm_l.rotation.z, 0.06, 9.0 * delta)
	arm_r.rotation.z = lerpf(arm_r.rotation.z, -0.06, 9.0 * delta)
	leg_l.rotation.x = -swing * 1.05
	leg_r.rotation.x = swing * 1.05
	torso.rotation.x = lerpf(torso.rotation.x, 0.14 if sprinting else 0.05, 8.0 * delta)
	torso.position.y = lerpf(torso.position.y, absf(sin(_anim_phase)) * 0.03, 12.0 * delta)


## Fire a one-shot from the Ambience audio node, if there is one.
##
## Every combat hit was silent. audio_director.gd has had play_hit() the whole
## time - a noise burst that is exactly the right sound - and nothing ever called
## it, so the most frequent event in the game made no noise at all.
func _play_sfx(method: String) -> void:
	var amb := get_parent().get_node_or_null("Ambience") if get_parent() != null else null
	if amb != null and amb.has_method(method):
		amb.call(method)


func _dodge() -> void:
	if _dodge_cooldown > 0.0 or Game.stamina < 20.0 or not is_on_floor():
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if Game.touch_active and Game.touch_move.length() > 0.05:
		input_dir = Game.touch_move
	_dodge_direction = Basis.from_euler(Vector3(0, _yaw, 0)) * Vector3(input_dir.x, 0.0, input_dir.y)
	if _dodge_direction.length() < 0.1:
		_dodge_direction = -get_forward()
	_dodge_direction = _dodge_direction.normalized()
	_dodge_time = 0.28
	_dodge_cooldown = 0.65
	Game.drain_stamina(20.0)
	_stamina_regen_hold = 0.8
	FX.dust_puff(get_parent(), global_position, Color(0.85, 0.9, 1.0, 0.5))


func _parry() -> void:
	if _parry_cooldown > 0.0 or Game.is_paused:
		return
	_parry_time = 0.42
	_parry_cooldown = 0.85
	var arm := _rig_part("arm_l")
	if arm != null:
		arm.rotation.x = -1.35
		var tw := create_tween()
		tw.tween_property(arm, "rotation:x", 0.1, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(0.85, 0.94, 1.0), 0.95)


func _do_finisher() -> void:
	if _attack_cd > 0.0 or Game.is_paused:
		return
	var forward := get_forward()
	var best: Node3D = null
	var best_d := 4.8
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		var foe := enemy as Node3D
		var d := foe.global_position.distance_to(global_position)
		if d < best_d and (bool(foe.get("_staggered")) or (foe.has_method("is_staggered") and bool(foe.call("is_staggered"))) or (float(foe.get("hp")) <= float(foe.get("max_hp")) * 0.22)):
			best_d = d
			best = foe
	if best == null:
		_do_attack(true, 0.5)
		return
	_attack_cd = 0.72
	var power := Game.attack_power() * Game.hollow_resonance * 2.95
	FX.shockwave(get_parent(), best.global_position, Color(1.0, 0.86, 0.45))
	FX.slash(get_parent(), best.global_position + Vector3(0, 1.0, 0), forward, Color(1.0, 0.9, 0.55), 2)
	_play_sfx("play_hit")
	if best.has_method("take_hit"):
		best.take_hit(power, element_id, forward)
	Game.add_energy(12.0)
	Game.toast.emit("Special Finisher!")


func _do_attack(heavy: bool = false, charge_time: float = 0.0) -> void:
	if _attack_cd > 0.0 or Game.is_paused:
		return
	if heavy and Game.stamina < 15.0:
		return
	if heavy:
		Game.drain_stamina(15.0)
	var is_counter := _guard_counter_time > 0.0
	var charge_bonus := clampf(charge_time / 0.8, 0.0, 1.0)
	_attack_cd = (0.78 if charge_bonus > 0.2 else 0.85) if heavy else 0.42
	_attack_combo = (_attack_combo + 1) % 3
	_combo_reset = 1.1

	var data: Dictionary = Game.character()
	var mult := (2.0 + charge_bonus * 1.45) if heavy else (1.25 if _attack_combo == 2 else 1.0)
	var stagger_amt := (46.0 + charge_bonus * 42.0) if heavy else (22.0 if _attack_combo == 2 else 14.0)
	if is_counter:
		_guard_counter_time = 0.0
		mult = maxf(mult, 2.65)
		stagger_amt = maxf(stagger_amt, 70.0)
		Game.toast.emit("Guard Counter!")
	var power: float = Game.attack_power() * Game.hollow_resonance * mult
	var forward := get_forward()
	var hit_center: Vector3 = global_position + forward * 1.45 + Vector3(0, 0.95, 0)

	FX.slash(get_parent(), hit_center, forward, Color(1.0, 0.9, 0.52) if is_counter or charge_bonus > 0.25 else Game.character()["color"], _attack_combo)
	if charge_bonus > 0.25 or is_counter:
		FX.shockwave(get_parent(), hit_center, Game.character()["color"])

	var arm := _rig_part("arm_r")
	arm.rotation.x = -2.3
	var tw := create_tween()
	tw.tween_property(arm, "rotation:x", 0.4, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var reach := 3.4 if (heavy or is_counter) else 2.6
	var hit_finisher := false
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		var foe := enemy as Node3D
		var to_enemy: Vector3 = foe.global_position - global_position
		if to_enemy.length() < reach and to_enemy.normalized().dot(forward) > 0.25:
			# Only on a real hit, so the sound is information rather than noise.
			_play_sfx("play_hit")
			var hit_power := power
			# Echo Crit Rate & Sonata bonus check
			if randf() < Game.get_echo_crit_rate():
				hit_power *= 1.6
				Game.toast.emit("✦ CRITICAL HIT! ✦")
			var sonatas := Game.get_active_sonatas()
			if heavy and int(sonatas.get("Sierra Gale", 0)) >= 5:
				hit_power *= 1.35
			elif not heavy and int(sonatas.get("Void Thunder", 0)) >= 5:
				hit_power *= 1.35
			if heavy and ((foe.has_method("is_staggered") and bool(foe.call("is_staggered"))) or bool(foe.get("_staggered"))):
				hit_power *= 1.45
				hit_finisher = true
			if enemy.has_method("take_stagger"):
				enemy.take_stagger(stagger_amt)
			if enemy.has_method("take_hit"):
				enemy.take_hit(hit_power, element_id, forward)
	if hit_finisher:
		Game.toast.emit("Stagger Finisher!")

	# Melee hits build elemental energy.
	Game.add_energy(8.0 if is_counter else (6.0 if heavy else 4.0))


func _do_skill() -> void:
	if _skill_cd > 0.0 or Game.is_paused:
		return
	var data: Dictionary = Game.character()
	_skill_cd = float(data["skill_cd"])
	_attack_cd = maxf(_attack_cd, 0.3)
	var forward := get_forward()
	var pos: Vector3 = global_position + forward * 2.0 + Vector3(0, 0.8, 0)

	FX.element_burst(get_parent(), pos, Game.character()["color"], int(data["element_id"]))
	Game.add_energy(12.0)
	skill_used.emit(element_id, pos, float(data["attack"]) * 2.2)

	# Damage everything in the skill radius.
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		var d: float = (enemy as Node3D).global_position.distance_to(pos)
		if d < 5.2 and enemy.has_method("take_hit"):
			enemy.take_hit(float(data["attack"]) * 2.4 * Game.hollow_resonance, element_id, forward)

	var r := _rig_part("arm_l")
	r.rotation.x = -2.6
	var tw := create_tween()
	tw.tween_property(r, "rotation:x", 0.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _do_burst() -> void:
	var data: Dictionary = Game.character()
	var cost: float = float(data["burst_cost"])
	if not Game.spend_energy(cost) or Game.is_paused:
		return
	var pos := global_position + Vector3(0, 1.0, 0)
	FX.ultimate(get_parent(), pos, Game.character()["color"], int(data["element_id"]))

	# Cinematic Burst zoom-punch & Liberation cut-in
	if _camera != null:
		var orig_fov := _camera.fov
		var tw_cam := create_tween()
		tw_cam.tween_property(_camera, "fov", orig_fov - 14.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_cam.tween_property(_camera, "fov", orig_fov, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var vis: Node3D = rig.get("visual") as Node3D
	if vis != null:
		var tw_rig := create_tween()
		tw_rig.tween_property(vis, "position:y", 0.45, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_rig.tween_property(vis, "position:y", 0.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	var burst_mult := 1.0
	var sonatas := Game.get_active_sonatas()
	if int(sonatas.get("Molten Rift", 0)) >= 5:
		burst_mult += 0.35

	burst_used.emit(element_id, pos, float(data["attack"]) * 3.6 * burst_mult)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		var d: float = (enemy as Node3D).global_position.distance_to(global_position)
		if d < 11.0 and enemy.has_method("take_hit"):
			var dir := ((enemy as Node3D).global_position - global_position).normalized()
			if dir.length_squared() < 0.01:
				dir = get_forward()
			if enemy.has_method("take_stagger"):
				enemy.take_stagger(40.0)
			enemy.take_hit(float(data["attack"]) * 3.2 * Game.hollow_resonance * burst_mult, element_id, dir)
	Game.toast.emit("✦ RESONANCE LIBERATION · %s ✦" % data["burst_name"])


func _on_spell_cast(id: String, data: Dictionary) -> void:
	## Perform a Wander spell across all 8 categories via SpellEffects.
	if data.is_empty() or Game.is_paused:
		return
	SpellEffects.execute(self, id, data)


func _spell_has_line_of_sight(origin: Vector3, target: Node3D) -> bool:
	# Physics layer 1 contains walls, terrain and gates; enemies are on layer 8.
	# Keeping spell damage behind the same barriers as movement avoids hitting
	# defenders through a closed dungeon gate.
	if not is_instance_valid(target) or get_world_3d() == null: return false
	var ray := PhysicsRayQueryParameters3D.create(origin, target.global_position + Vector3(0, 0.8, 0), 1)
	ray.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _safe_spatial_destination(forward: Vector3, distance: float) -> Vector3:
	# Never use the outdoor terrain height inside a Hollow, and do not blink
	# through walls or onto empty air. Query the same collision layer as walking.
	var space := get_world_3d().direct_space_state
	var direction := Vector3(forward.x, 0, forward.z).normalized()
	if direction.length_squared() < 0.01:
		return global_position
	var start := global_position + Vector3(0, 0.9, 0)
	var ray := PhysicsRayQueryParameters3D.create(start, start + direction * distance, 1)
	ray.exclude = [get_rid()]
	var hit := space.intersect_ray(ray)
	var travel: float = distance
	if not hit.is_empty():
		travel = maxf(0.0, start.distance_to(hit["position"]) - 0.8)
	var dest := global_position + direction * travel
	var floor_ray := PhysicsRayQueryParameters3D.create(dest + Vector3(0, 3, 0), dest - Vector3(0, 10, 0), 1)
	floor_ray.exclude = [get_rid()]
	var floor_hit := space.intersect_ray(floor_ray)
	if floor_hit.is_empty():
		return global_position
	return Vector3(dest.x, float(floor_hit["position"].y) + SPAWN_CLEARANCE, dest.z)


func _plunge_impact() -> void:
	var pos := global_position
	var fall := clampf((_plunge_start_y - pos.y) * 0.14, 0.0, 1.2)
	_plunge_start_y = pos.y
	FX.shockwave(get_parent(), pos, Game.character()["color"])
	Game.add_energy(10.0)
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy):
			continue
		if (enemy as Node3D).global_position.distance_to(pos) < 6.5 and enemy.has_method("take_hit"):
			var dir := ((enemy as Node3D).global_position - pos).normalized()
			if dir.length_squared() < 0.01:
				dir = get_forward()
			if enemy.has_method("take_stagger"):
				enemy.take_stagger(38.0 + fall * 24.0)
			enemy.take_hit(Game.attack_power() * (1.6 + fall) * Game.hollow_resonance, element_id, dir)


func take_damage(amount: float, from: Vector3) -> void:
	if _parry_time > 0.0:
		_parry_time = 0.0
		_dodge_time = maxf(_dodge_time, 0.7)
		_guard_counter_time = 2.4
		Game.add_energy(15.0)
		FX.ring_burst(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1.0, 0.92, 0.55), 1.45)
		_play_sfx("play_hit")
		for foe in get_tree().get_nodes_in_group("enemy"):
			var f := foe as Node3D
			if f != null and is_instance_valid(f) and f.global_position.distance_to(from) < 3.6:
				if f.has_method("take_stagger"):
					f.call("take_stagger", 65.0)
				if f.has_method("interrupt_attack"):
					f.call("interrupt_attack", 1.8)
		Game.toast.emit("Parried! Guard Counter ready!")
		return
	if _dodge_time > 0.0:
		Game.toast.emit("Dodged!")
		return
	Game.damage(amount)
	if Game.reflect_ratio > 0.0:
		for foe in get_tree().get_nodes_in_group("enemy"):
			var f := foe as Node3D
			if f != null and is_instance_valid(f) and f.global_position.distance_to(from) < 1.2 and f.has_method("take_hit"):
				f.call("take_hit", maxf(10.0, amount * Game.reflect_ratio), element_id, get_forward())
				break
	FX.hit_flash(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1, 0.35, 0.3))
	var push := (global_position - from)
	push.y = 0.0
	if push.length() > 0.01:
		velocity += push.normalized() * 4.5 + Vector3(0, 2.0, 0)


func get_camera_yaw() -> float:
	return _yaw


func get_forward() -> Vector3:
	## Facing direction, robust to a rig that failed to build: fall back to the
	## camera yaw so combat and FX never read a null node.
	var vis := _visual_node()
	if vis != null:
		return -vis.global_transform.basis.z
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func skill_ready_ratio() -> float:
	var cd: float = float(Game.character()["skill_cd"])
	return 1.0 - clampf(_skill_cd / maxf(cd, 0.01), 0.0, 1.0)

