class_name Wire
extends Node
## Keeps a connection to one server open, so that small questions are answered quickly. They go out one
## after the other.

## Who waits for this is forgotten together with the wire, which is as it should be.
signal _ticked

## Seconds to wait for an answer.
const PATIENCE := 12.0
const LONGEST := 256 << 10


class Answer:
	## 0 if nobody answered.
	var code := 0
	var data: Variant

	func is_good() -> bool:
		return code == HTTPClient.RESPONSE_OK


var _address := ""
var _client := HTTPClient.new()
var _is_busy := false


## [param address] starts with https://. Only tests talk to this computer without it.
func _init(address: String) -> void:
	_address = address.trim_suffix("/")


func _process(_delta: float) -> void:
	_ticked.emit()


func ask(path: String, headers: PackedStringArray = [], body := "") -> Answer:
	while _is_busy:
		await _ticked
	_is_busy = true
	var was_open := _client.get_status() == HTTPClient.STATUS_CONNECTED
	var answer := await _try(path, headers, body)
	# A server hangs up when nobody asked for a while. That shows only when somebody does.
	if answer.code == 0 and was_open:
		answer = await _try(path, headers, body)
	_is_busy = false
	return answer


func _try(path: String, headers: PackedStringArray, body: String) -> Answer:
	var answer := Answer.new()
	var end := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	if not await _connect(end):
		_client.close()
		return answer
	var method := HTTPClient.METHOD_POST if body else HTTPClient.METHOD_GET
	if _client.request(method, path, headers, body) != OK or not await _while(HTTPClient.STATUS_REQUESTING, end) or not _client.has_response():
		_client.close()
		return answer
	var code := _client.get_response_code()
	var bytes := PackedByteArray()
	while _client.get_status() == HTTPClient.STATUS_BODY:
		_client.poll()
		bytes.append_array(_client.read_response_body_chunk())
		if bytes.size() > LONGEST or Time.get_ticks_msec() > end:
			_client.close()
			return answer
		await _ticked
	answer.code = code
	answer.data = PackFiles.parse(bytes)
	return answer


func _connect(end: int) -> bool:
	_client.poll()
	if _client.get_status() == HTTPClient.STATUS_CONNECTED:
		return true
	_client.close()
	if not PackDownloader.is_safe(_address + "/"):
		push_error("This must go over HTTPS: " + _address)
		return false
	var port := int(_address.get_slice(":", 2)) if _address.count(":") > 1 else -1
	if _client.connect_to_host(_address.get_slice(":", 0) + ":" + _address.get_slice(":", 1), port) != OK:
		return false
	return await _while(HTTPClient.STATUS_RESOLVING, end) and await _while(HTTPClient.STATUS_CONNECTING, end) \
		and _client.get_status() == HTTPClient.STATUS_CONNECTED


## Waits as long as the connection is in this state. Returns false if that took too long.
func _while(status: HTTPClient.Status, end: int) -> bool:
	while _client.get_status() == status:
		_client.poll()
		if Time.get_ticks_msec() > end:
			return false
		await _ticked
	return true
