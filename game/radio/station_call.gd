class_name StationCall
extends RefCounted
## One call to a station on the internet. It goes along to wherever the station really sends from,
## and hands over what comes in.

const MOST_TURNS := 5
## Bytes at once. A second of music has about 16 thousand.
const PART := 32 << 10
const KINDS: PackedStringArray = ["audio/mpeg", "audio/mp3", "audio/mpg"]
const HEADERS: PackedStringArray = ["Accept: audio/mpeg"]
const MOVED: PackedInt32Array = [301, 302, 303, 307, 308]
const WAITING: Array[HTTPClient.Status] = [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING]

## Why nothing comes any more, or nothing.
var problem := ""

var _client := HTTPClient.new()
## Set for stations that say neither how much will come nor that it goes on until they hang up.
## [HTTPClient] believes that nothing comes then.
var _line: StreamPeer
var _path := "/"
## The address without the path.
var _host := ""
var _turns := 0
var _is_asked := false
var _is_answered := false


func _init(url: String) -> void:
	_client.read_chunk_size = PART
	_go_to(url)


## Call this every frame. Returns what came in since.
func step() -> PackedByteArray:
	if problem:
		return []
	if _line:
		return _read_line()
	_client.poll()
	var status := _client.get_status()
	if status == HTTPClient.STATUS_BODY and _is_answered:
		return _client.read_response_body_chunk()
	if status not in WAITING:
		_go_on(status)
	return []


## Asks for the sound, and looks at the answer.
func _go_on(status: HTTPClient.Status) -> void:
	if status == HTTPClient.STATUS_CONNECTED and not _is_asked:
		_is_asked = true
		if _client.request(HTTPClient.METHOD_GET, _path, HEADERS) != OK:
			problem = "it cannot be asked"
	elif _client.has_response() and not _is_answered:
		_read_answer()
	else:
		problem = "the connection ended"


func _read_answer() -> void:
	var headers := _client.get_response_headers_as_dictionary()
	var code := _client.get_response_code()
	if code in MOVED:
		_turns += 1
		_go_to(_header(headers, "location"))
	elif code != HTTPClient.RESPONSE_OK:
		problem = "answer %d" % code
	elif _header(headers, "content-type").get_slice(";", 0).strip_edges().to_lower() not in KINDS:
		problem = "no mp3: " + _header(headers, "content-type")
	else:
		_is_answered = true
		if _client.get_status() == HTTPClient.STATUS_CONNECTED:
			_line = _client.connection


func _read_line() -> PackedByteArray:
	_line.poll()
	var answer := _line.get_partial_data(PART)
	if answer[0] != OK:
		problem = "the connection ended"
		return []
	return answer[1]


func _go_to(url: String) -> void:
	_client.close()
	_is_asked = false
	if url.begins_with("/") and not url.begins_with("//"):
		url = _host + url
	# Some stations point to an address that is not safe, although the safe one works too.
	if url.begins_with("http://") and not PackDownloader.is_safe(url):
		url = "https://" + url.trim_prefix("http://")
	var parts := RegEx.create_from_string("^(https?)://([^/:?#]+)(?::(\\d+))?([/?].*)?$").search(url)
	if parts == null or not PackDownloader.is_safe(url) or _turns > MOST_TURNS:
		problem = "no safe address"
		return
	_path = parts.get_string(4) if parts.get_string(4) else "/"
	_host = url.trim_suffix(parts.get_string(4))
	var is_open := parts.get_string(1) == "http"
	var port := parts.get_string(3).to_int() if parts.get_string(3) else 443
	if _client.connect_to_host(parts.get_string(2), port, null if is_open else TLSOptions.client()) != OK:
		problem = "no connection"


static func _header(headers: Dictionary, name: String) -> String:
	for key: String in headers:
		if key.to_lower() == name:
			return headers[key]
	return ""
