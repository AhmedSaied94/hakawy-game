class_name FileServer
extends Node
## A tiny web server for the download tests. Files are kept in memory.

const PART := 256 << 10

var files: Dictionary[String, PackedByteArray] = {}
## Paths that were asked for, in order.
var asked: PackedStringArray = []
var port := 0
## More lines for the answer to some paths, such as where something has moved to.
var notes: Dictionary[String, String] = {}
## Paths that are answered like a radio station does: nobody says how much will come.
var endless: PackedStringArray = []
## Paths that stop half way, like a phone that lost its wifi.
var stuck: PackedStringArray = []

var _server := TCPServer.new()
var _open: Array[StreamPeerTCP] = []
## What has not been sent yet: peers and bytes. Who asks runs in the same thread, so sending may not
## wait for them to read.
var _sending: Array[Array] = []
## Kept, so that the connection stays open.
var _held: Array[StreamPeerTCP] = []


func start(at_port := 0) -> void:
	_server.listen(at_port, "127.0.0.1")
	port = _server.get_local_port()


func stop() -> void:
	_server.stop()


func url() -> String:
	return "http://127.0.0.1:%d/" % port


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		_open.append(_server.take_connection())
	for peer: StreamPeerTCP in _open.duplicate():
		peer.poll()
		if peer.get_available_bytes() > 0:
			var path := peer.get_utf8_string(peer.get_available_bytes()).get_slice(" ", 1).trim_prefix("/")
			asked.append(path)
			_answer(peer, path)
			_open.erase(peer)
			if path in stuck:
				_held.append(peer)
	_send()


func _send() -> void:
	for waiting: Array in _sending.duplicate():
		var sent: Array = waiting[0].put_partial_data(waiting[1].slice(0, PART))
		waiting[1] = waiting[1].slice(sent[1])
		if sent[0] != OK or waiting[1].is_empty():
			_sending.erase(waiting)


func _answer(peer: StreamPeerTCP, path: String) -> void:
	var body: PackedByteArray = files.get(path, PackedByteArray())
	var status := "200 OK" if files.has(path) else "404 Not Found"
	if notes.get(path, "").begins_with("Location"):
		status = "302 Found"
	var length := "" if path in endless else "Content-Length: %d\r\nConnection: close\r\n" % body.size()
	peer.put_data(("HTTP/1.1 %s\r\n%s%s\r\n" % [status, length, notes.get(path, "")]).to_utf8_buffer())
	if path in stuck:
		body = body.slice(0, body.size() / 2)
	if body:
		_sending.append([peer, body])
