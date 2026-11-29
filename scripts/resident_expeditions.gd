extends RefCounted
## A second, playable investigation step for 200 existing resident quests.
## The routing is deterministic; original resident and quest IDs are unchanged.
const DATA := preload("res://scripts/settlement_data.gd")
const STORIES := preload("res://scripts/resident_side_stories.gd")


static func spec(site_id: String, index: int) -> Dictionary:
	if STORIES.get_story(site_id, index).is_empty(): return {}
	if index < 1 or index > 17: return {}
	var kind := ""
	match index:
		1, 5, 9, 13: kind = "trace"
		2, 6, 10, 14, 17: kind = "guarded"
		3, 7, 11, 15: kind = "witness"
		4, 8, 12, 16: kind = "journey"
		_: return {}
	var destination := site_id
	if kind == "journey":
		for i in range(DATA.SITES.size()):
			if str(DATA.SITES[i]["id"]) == site_id:
				destination = str(DATA.SITES[(i + 1) % DATA.SITES.size()]["id"])
				break
	return {"kind": kind, "destination": destination}


static func objective(site_id: String, index: int) -> String:
	var data := spec(site_id, index)
	if data.is_empty(): return ""
	var destination: Dictionary = DATA.by_id(str(data["destination"]))
	var offset := marker_offset(index)
	var north_south := "south" if offset.y > 10.0 else ("north" if offset.y < -10.0 else "")
	var east_west := "east" if offset.x > 10.0 else ("west" if offset.x < -10.0 else "")
	var location := "about %d m %s%s of %s's center" % [roundi(offset.length()), north_south, east_west, str(destination["name"])]
	match str(data["kind"]):
		"trace": return "Inspect the marked evidence %s before collecting the item." % location
		"guarded": return "Investigate the guarded evidence %s and defeat its guards before collecting the item. You can retry after retreat." % location
		"witness": return "Ask %s in %s about the missing item before collecting it." % [str(destination["npc"]), str(destination["name"])]
		"journey": return "Read the marked traveller's account %s, then return to collect the item." % location
	return ""


static func guard_profile(site_id: String, index: int) -> Array:
	# Each true entry is an orc raider; false entries are Hollow scouts.
	# Stable IDs give a mix of solo and paired encounters without a new save key.
	var site_number := 0
	for i in range(DATA.SITES.size()):
		if str(DATA.SITES[i]["id"]) == site_id:
			site_number = i
			break
	match posmod(site_number + index, 4):
		0: return [false]
		1: return [true]
		2: return [false, false]
		_: return [false, true]


static func marker_offset(index: int) -> Vector2:
	# Each role has its own position near the flat edge of the destination.
	return DATA.quest_offset(index, "side").normalized().rotated(0.18 if index >= 11 else 0.0) * 50.0


static var _markers_by_destination: Dictionary = {}


static func markers_for(destination: String) -> Array:
	# Build the small routing table once, rather than scanning 238 possible
	# quests on every collection_changed signal for each loaded village.
	if _markers_by_destination.is_empty():
		for site in DATA.SITES:
			var source_id := str(site["id"])
			for index in range(1, 18):
				var info := spec(source_id, index)
				if info.is_empty() or str(info["kind"]) == "witness": continue
				var dest := str(info["destination"])
				if not _markers_by_destination.has(dest): _markers_by_destination[dest] = []
				_markers_by_destination[dest].append({"source": source_id, "index": index, "kind": info["kind"]})
	return _markers_by_destination.get(destination, [])
