class_name FileServer
extends Node
## A tiny web server for the download tests. Files are kept in memory.

var files: Dictionary[String, PackedByteArray] = {}
## Paths that were asked for, in order.
var asked: PackedStringArray = []
var port := 0
## Paths that stop half way, like a phone that lost its wifi.
var stuck: PackedStringArray = []

var _server := TCPServer.new()
var _open: Array[StreamPeerTCP] = []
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


func _answer(peer: StreamPeerTCP, path: String) -> void:
	var body: PackedByteArray = files.get(path, PackedByteArray())
	var status := "200 OK" if files.has(path) else "404 Not Found"
	peer.put_data(("HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status, body.size()]).to_utf8_buffer())
	peer.put_data(body.slice(0, body.size() / 2) if path in stuck else body)
