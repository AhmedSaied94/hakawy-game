class_name PackInfo
extends RefCounted
## What a pack says about itself. Its pack.json and the online list use the same fields.

const BIGGEST := 64 * 1024 * 1024

## Short name, the same in every version: "alex".
var id := ""
## Goes up by one every time the pack is published.
var version := 0
var title := ""
## The lowest engine level that can play this version.
var engine := 1
## Packs that must be there first, with the lowest version that will do.
var needs: Dictionary[String, int] = {}
## Size and SHA-256 of the file. Only the online list has them.
var size := 0
var sha256 := ""
## SHA-256 of what is inside the zip. The pack builder uses it to notice changes.
var content := ""
## Where the pack is on this device. Empty while it is only online.
var path := ""


## Reads the fields out of parsed JSON. Returns null if something is missing or wrong.
static func from_json(data: Variant) -> PackInfo:
	if data is not Dictionary:
		return null
	var info := PackInfo.new()
	info.id = _text(data.get("id"))
	info.version = _whole(data.get("version"))
	info.title = _text(data.get("title"))
	info.engine = _whole(data.get("engine", 1))
	info.size = _whole(data.get("size", 0))
	info.sha256 = _text(data.get("sha256", ""))
	info.content = _text(data.get("content", ""))
	if not is_good_id(info.id) or info.version < 1 or info.engine < 1 or info.title.is_empty():
		return null
	if info.size < 0 or info.size > BIGGEST:
		return null
	var wanted: Variant = data.get("needs", {})
	if wanted is not Dictionary:
		return null
	for key: Variant in wanted:
		if not is_good_id(_text(key)) or _whole(wanted[key]) < 1:
			return null
		info.needs[key] = _whole(wanted[key])
	return info


## Small letters, digits and underscores only, so an id is always safe in a file name.
static func is_good_id(text: String) -> bool:
	return text.length() <= 32 and text.is_valid_ascii_identifier() and text == text.to_lower()


func file_name() -> String:
	return "%s-%d.zip" % [id, version]


func to_json() -> Dictionary:
	var data := {"id": id, "version": version, "title": title, "engine": engine}
	if needs:
		data["needs"] = needs
	if sha256:
		data["size"] = size
		data["sha256"] = sha256
		data["content"] = content
	return data


static func _text(value: Variant) -> String:
	return value if value is String else ""


## JSON has no whole numbers, so 3 arrives as 3.0. Anything else becomes -1.
static func _whole(value: Variant) -> int:
	if (value is float or value is int) and value == floorf(value):
		return int(value)
	return -1
