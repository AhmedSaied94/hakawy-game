class_name Firestore
extends Node
## The few things this game asks of Firestore, over its web address: to look at a document, to write, and
## to find the newest ones. Nobody has to make an account: the phone gets a name of its own.
##
## https://firebase.google.com/docs/firestore/use-rest-api

## The phone has a pass now. [member renewal] may have changed.
signal signed_in

const SIGN_UP := "https://identitytoolkit.googleapis.com"
const RENEW := "https://securetoken.googleapis.com"
const DOCUMENTS := "https://firestore.googleapis.com"
## Seconds before its end at which a pass is made new.
const EARLY := 300

const WRONG := 400
const DENIED := 403
const NOT_THERE := 404
const NO_PASS := 401

## The name of this phone, which only Firestore knows, or nothing before [method sign_in].
var me := ""
## What the phone needs to be the same one tomorrow. Keep it.
var renewal := ""

var _project := ""
var _key := ""
var _pass := ""
var _ends_at := 0.0
var _sign_up: Wire
var _renew: Wire
var _documents: Wire


## With [param address] everything goes to one server of a test.
func _init(project: String, key: String, address := "") -> void:
	_project = project
	_key = key
	_sign_up = Wire.new(address if address else SIGN_UP)
	_renew = Wire.new(address if address else RENEW)
	_documents = Wire.new(address if address else DOCUMENTS)


func _ready() -> void:
	for wire: Wire in [_sign_up, _renew, _documents]:
		add_child(wire)


## Gets a pass, if there is none that is still good. Returns false without internet.
func sign_in() -> bool:
	if _pass and Time.get_unix_time_from_system() < _ends_at:
		return true
	if renewal:
		var body := "grant_type=refresh_token&refresh_token=" + renewal.uri_encode()
		var answer := await _renew.ask("/v1/token", _headers("application/x-www-form-urlencoded"), body)
		if answer.is_good() and answer.data is Dictionary:
			return _keep(answer.data, "id_token", "refresh_token", "expires_in", "user_id")
		# Only if nobody knows this phone anymore it gets a new name. Else it is still who it was.
		if answer.code != WRONG:
			return false
	var made := await _sign_up.ask("/v1/accounts:signUp", _headers(), JSON.stringify({"returnSecureToken": true}))
	if not made.is_good() or made.data is not Dictionary:
		return false
	return _keep(made.data, "idToken", "refreshToken", "expiresIn", "localId")


## A document as a dictionary in [member Wire.Answer.data]. Name only the [param fields] that are needed.
func look(path: String, fields: PackedStringArray) -> Wire.Answer:
	var mask := "&".join(Array(fields).map(func(field: String) -> String: return "mask.fieldPaths=" + field))
	var answer := await _ask("/%s?%s" % [path, mask])
	if answer.is_good():
		answer.data = _read(answer.data)
	return answer


## Writes some documents at once, or none of them. Make them with [method put] and [method remove]. The
## time of the server, if it was asked for, is in [member Wire.Answer.data].
func write(writes: Array[Dictionary]) -> Wire.Answer:
	var answer := await _ask(":commit", {"writes": writes})
	var time := ""
	if answer.is_good() and answer.data is Dictionary:
		for result: Variant in answer.data.get("writeResults", []):
			if result is Dictionary and result.get("transformResults"):
				time = result.transformResults[0].get("timestampValue", "")
	answer.data = time
	return answer


## The documents below [param path] with the latest [param field], and what time it is:
## {"now", "found": [dictionary, ...]}.
func newest(path: String, field: String, count: int) -> Wire.Answer:
	var order := {"field": {"fieldPath": field}, "direction": "DESCENDING"}
	var query := {"from": [{"collectionId": path.get_file()}], "orderBy": [order], "limit": count}
	var answer := await _ask("/%s:runQuery" % path.get_base_dir(), {"structuredQuery": query})
	var found := []
	var now := ""
	if answer.is_good() and answer.data is Array:
		for row: Variant in answer.data:
			if row is Dictionary:
				now = row.get("readTime", now)
				if row.has("document"):
					found.append(_read(row.document))
	answer.data = {"now": now, "found": found}
	return answer


## Puts these fields into a document and leaves its others alone. [param stamp] is a field that gets the
## time of the server. With [param exists] the document must be there already, or must not.
func put(path: String, fields: Dictionary, stamp := "", exists: Variant = null) -> Dictionary:
	var made := {"update": {"name": _name_of(path), "fields": _dress(fields)}, "updateMask": {"fieldPaths": fields.keys()}}
	if stamp:
		made.updateTransforms = [{"fieldPath": stamp, "setToServerValue": "REQUEST_TIME"}]
	if exists is bool:
		made.currentDocument = {"exists": exists}
	return made


func remove(path: String) -> Dictionary:
	return {"delete": _name_of(path)}


func _ask(path: String, body := {}) -> Wire.Answer:
	for again: bool in [true, false]:
		if not await sign_in():
			return Wire.Answer.new()
		var headers := _headers()
		headers.append("Authorization: Bearer " + _pass)
		var answer := await _documents.ask("/v1/projects/%s/databases/(default)/documents%s" % [_project, path], headers,
			JSON.stringify(body) if body else "")
		if answer.code != NO_PASS or not again:
			return answer
		# The clock of the phone may be wrong.
		_pass = ""
	return Wire.Answer.new()


func _keep(data: Dictionary, pass_name: String, renewal_name: String, ends: String, who: String) -> bool:
	_pass = str(data.get(pass_name, ""))
	renewal = str(data.get(renewal_name, ""))
	me = str(data.get(who, ""))
	_ends_at = Time.get_unix_time_from_system() + int(str(data.get(ends, "0"))) - EARLY
	if _pass.is_empty() or me.is_empty():
		return false
	signed_in.emit()
	return true


func _headers(kind := "application/json") -> PackedStringArray:
	return ["Content-Type: " + kind, "X-Goog-Api-Key: " + _key]


func _name_of(path: String) -> String:
	return "projects/%s/databases/(default)/documents/%s" % [_project, path]


## Firestore wants to know of every value what it is.
static func _dress(fields: Dictionary) -> Dictionary:
	var dressed := {}
	for field: String in fields:
		var value: Variant = fields[field]
		dressed[field] = {"integerValue": str(value)} if value is int else {"stringValue": str(value)}
	return dressed


static func _read(document: Variant) -> Dictionary:
	var plain := {}
	var fields: Variant = document.get("fields") if document is Dictionary else null
	if fields is Dictionary:
		for field: String in fields:
			var value: Dictionary = fields[field]
			plain[field] = int(value.integerValue) if value.has("integerValue") else value.get("stringValue", value.get("timestampValue", ""))
	return plain
