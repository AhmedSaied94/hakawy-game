class_name FakeFirestore
extends Node
## Stands in for Firestore in the tests: the few requests the game makes, with the rules that matter
## for them. firestore.rules says the same, and more.

var port := 0
## Path to fields, such as tables/48213.
var documents: Dictionary[String, Dictionary] = {}
## What was asked for, like "POST :commit".
var asked: PackedStringArray = []
var phones := 0
## Nobody answers while this is on.
var is_silent := false
## Passes that are not good anymore.
var ended: PackedStringArray = []
## The milliseconds of its clock, to decide a lot.
var milliseconds := -1
## Hangs up after every answer.
var hangs_up := false
## What it answers to somebody who wants a new pass.
var renewal_code := 200

var _server := TCPServer.new()
var _peers: Dictionary[StreamPeerTCP, PackedByteArray] = {}


func start() -> String:
	_server.listen(0, "127.0.0.1")
	port = _server.get_local_port()
	return address()


func address() -> String:
	return "http://127.0.0.1:%d" % port


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		_peers[_server.take_connection()] = PackedByteArray()
	for peer: StreamPeerTCP in _peers.keys():
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(peer)
		elif peer.get_available_bytes() > 0:
			_peers[peer].append_array(peer.get_data(peer.get_available_bytes())[1])
			_read(peer)


func _read(peer: StreamPeerTCP) -> void:
	var text := _peers[peer].get_string_from_utf8()
	var end := text.find("\r\n\r\n")
	if end < 0:
		return
	var head := text.left(end)
	var body := text.substr(end + 4)
	var length := 0
	var who := ""
	for line in head.split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			length = int(line.get_slice(":", 1))
		elif line.begins_with("Authorization: Bearer "):
			who = line.trim_prefix("Authorization: Bearer ")
	if body.to_utf8_buffer().size() < length:
		return
	_peers[peer] = PackedByteArray()
	if not is_silent:
		_answer(peer, head.get_slice(" ", 1), body, who)


func _answer(peer: StreamPeerTCP, path: String, body: String, who: String) -> void:
	var short := path.trim_prefix("/v1/projects/test/databases/(default)/documents")
	asked.append(short)
	var answer: Array
	if path.begins_with("/v1/accounts:signUp"):
		phones += 1
		answer = [200, {"idToken": "phone%d" % phones, "refreshToken": "again%d" % phones, "expiresIn": "3600", "localId": "phone%d" % phones}]
	elif path.begins_with("/v1/token") and renewal_code != 200:
		answer = [renewal_code, {}]
	elif path.begins_with("/v1/token"):
		var id := body.get_slice("refresh_token=again", 1)
		answer = [200, {"id_token": "phone" + id, "refresh_token": "again" + id, "expires_in": "3600", "user_id": "phone" + id}]
		ended.erase("phone" + id)
	elif who.is_empty() or who in ended:
		answer = [401, {}]
	elif short == ":commit":
		answer = _commit(JSON.parse_string(body).writes, who)
	elif short.ends_with(":runQuery"):
		answer = [200, _query(short.trim_prefix("/").trim_suffix(":runQuery"), JSON.parse_string(body).structuredQuery)]
	else:
		answer = _look(short.trim_prefix("/").get_slice("?", 0), short.get_slice("?", 1), who)
	var bytes := JSON.stringify(answer[1]).to_utf8_buffer()
	var close := "Connection: close\r\n" if hangs_up else ""
	peer.put_data(("HTTP/1.1 %d X\r\nContent-Length: %d\r\n%s\r\n" % [answer[0], bytes.size(), close]).to_utf8_buffer())
	peer.put_data(bytes)
	if hangs_up:
		peer.disconnect_from_host()
		_peers.erase(peer)


func _look(path: String, mask: String, who: String) -> Array:
	if not documents.has(path):
		return [404, {}]
	var document := documents[path]
	if document.has("b") and who not in [_plain(document.a), _plain(document.b)]:
		return [403, {}]
	var seen := {}
	for field in mask.split("&"):
		var name := field.trim_prefix("mask.fieldPaths=")
		if document.has(name):
			seen[name] = document[name]
	return [200, {"name": path, "fields": seen}]


func _commit(writes: Array, who: String) -> Array:
	# All of them, or none.
	for write: Dictionary in writes:
		if not _may(write, who):
			return [403, {}]
	var results := []
	for write: Dictionary in writes:
		if write.has("delete"):
			documents.erase(_path(write.delete))
			results.append({})
			continue
		var path := _path(write.update.name)
		var document: Dictionary = documents.get_or_add(path, {})
		for field: String in write.updateMask.fieldPaths:
			document[field] = write.update.fields[field]
		var times := []
		for stamp: Dictionary in write.get("updateTransforms", []):
			document[stamp.fieldPath] = {"timestampValue": now()}
			times.append(document[stamp.fieldPath])
		results.append({"transformResults": times} if times else {})
	return [200, {"writeResults": results, "commitTime": now()}]


func _may(write: Dictionary, who: String) -> bool:
	var path := _path(write.get("delete", "") if write.has("delete") else write.update.name)
	if not path.begins_with("tables/"):
		return path.get_file() == who
	var there: Dictionary = documents.get(path, {})
	if write.has("delete"):
		return there.is_empty() or (who == _plain(there.a) and not there.has("b"))
	var exists: bool = write.get("currentDocument", {}).get("exists", not there.is_empty())
	if exists == there.is_empty():
		return false
	if there.is_empty():
		return true
	var a := _plain(there.a)
	var fields: Array = write.updateMask.fieldPaths
	if fields.has("b"):
		return not there.has("b") and who != a
	return fields == (["a_letter"] if who == a else ["b_letter"]) and who in [a, _plain(there.get("b", {}))]


func _query(path: String, query: Dictionary) -> Array:
	var field: String = query.orderBy[0].field.fieldPath
	var found := documents.keys().filter(func(name: String) -> bool:
		return name.begins_with(path.path_join(query.from[0].collectionId) + "/") and documents[name].has(field))
	found.sort_custom(func(one: String, two: String) -> bool: return _plain(documents[one][field]) > _plain(documents[two][field]))
	if found.is_empty():
		return [{"readTime": now()}]
	return found.slice(0, int(query.limit)).map(func(name: String) -> Dictionary:
		return {"document": {"name": name, "fields": documents[name]}, "readTime": now()})


func now(ago := 0.0) -> String:
	var time := Time.get_unix_time_from_system() - ago
	var part := milliseconds if milliseconds >= 0 else int(fmod(time, 1.0) * 1000.0)
	return "%s.%03d000Z" % [Time.get_datetime_string_from_unix_time(int(time)), part]


static func _path(name: String) -> String:
	return name.get_slice("/documents/", 1)


static func _plain(value: Dictionary) -> String:
	return str(value.values()[0]) if value else ""
