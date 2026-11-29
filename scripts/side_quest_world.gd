extends Node3D
## Streams interactive SideQuestNode landmarks for loaded nearby settlements
## so all 168 regional side quests remain lightweight in open-world traversal.

const CATALOG := preload("res://scripts/side_quest_catalog.gd")
const DATA := preload("res://scripts/settlement_data.gd")
const QUEST_NODE := preload("res://scripts/side_quest_node.gd")

var _world: Node3D
var _player: Node3D
var _spawned: Dictionary = {}
var _tick := 0.0


func setup(world: Node3D, player: Node3D) -> void:
	_world = world
	_player = player


func _process(delta: float) -> void:
	if _world == null or _player == null or Game.in_final_dungeon:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.2
	_sync_nearby()


func _sync_nearby() -> void:
	var settlements := _world.get_node_or_null("Settlements")
	if settlements == null:
		return
	var ppos := _player.global_position
	for site in DATA.SITES:
		var sid := str(site["id"])
		var town_node := settlements.get_node_or_null(sid) as Node3D
		if town_node == null:
			continue
		var center := town_node.global_position
		var dist := Vector2(ppos.x - center.x, ppos.z - center.z).length()
		if dist <= 165.0 and not _spawned.has(sid):
			var bucket := Node3D.new()
			bucket.name = "SideQuests_" + sid
			add_child(bucket)
			for q in CATALOG.for_site(sid):
				var off: Vector2 = q["offset"]
				var wx := center.x + off.x
				var wz := center.z + off.y
				var wy := float(_world.call("_height", wx, wz))
				var node := QUEST_NODE.new()
				node.name = str(q["id"])
				node.setup(q, center)
				node.position = Vector3(wx, wy, wz)
				bucket.add_child(node)
			_spawned[sid] = bucket
		elif dist > 230.0 and _spawned.has(sid):
			var old := _spawned[sid] as Node3D
			if is_instance_valid(old):
				old.queue_free()
			_spawned.erase(sid)
