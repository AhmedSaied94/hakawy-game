class_name PackPicker
## Decides which version of every pack to use.


## Returns the newest version of every pack that this engine can play and whose
## [member PackInfo.needs] are met. A newer version that asks for a newer engine is
## passed over, so the player keeps the last one that works.
static func pick(packs: Array[PackInfo], engine_level: int) -> Dictionary[String, PackInfo]:
	var versions := _by_id(packs, engine_level)
	# Start from the newest of each and step down whatever cannot stand. Stepping one pack
	# down can only take ground from under others, never give it back, so this always ends
	# at the newest set that fits together.
	var is_settled := false
	while not is_settled:
		is_settled = true
		for id: String in versions.keys():
			if not _stands(versions[id][0], versions):
				versions[id].pop_front()
				if versions[id].is_empty():
					versions.erase(id)
				is_settled = false
	var picked: Dictionary[String, PackInfo] = {}
	for id: String in versions:
		picked[id] = versions[id][0]
	return picked


## Puts every pack after the ones it needs.
static func in_order(picked: Dictionary[String, PackInfo]) -> Array[PackInfo]:
	var ordered: Array[PackInfo] = []
	var seen: Dictionary[String, bool] = {}
	for id in picked:
		_visit(id, picked, seen, ordered)
	return ordered


## Usable versions of each pack, newest first.
static func _by_id(packs: Array[PackInfo], engine_level: int) -> Dictionary[String, Array]:
	var versions: Dictionary[String, Array] = {}
	for pack in packs:
		if pack.engine <= engine_level:
			versions.get_or_add(pack.id, []).append(pack)
	for id in versions:
		versions[id].sort_custom(_is_better)
	return versions


## Newer first. Of two copies of one version, the one that is quicker to get.
static func _is_better(a: PackInfo, b: PackInfo) -> bool:
	return a.version > b.version or (a.version == b.version and _nearness(a) > _nearness(b))


## 2 inside the game, 1 downloaded, 0 still online.
static func _nearness(pack: PackInfo) -> int:
	return 2 if pack.path.begins_with("res://") else int(pack.path != "")


static func _stands(pack: PackInfo, versions: Dictionary[String, Array]) -> bool:
	for id in pack.needs:
		if not versions.has(id) or versions[id][0].version < pack.needs[id]:
			return false
	return true


static func _visit(id: String, picked: Dictionary[String, PackInfo], seen: Dictionary[String, bool], ordered: Array[PackInfo]) -> void:
	if seen.has(id):
		return
	seen[id] = true
	for needed in picked[id].needs:
		_visit(needed, picked, seen, ordered)
	ordered.append(picked[id])
