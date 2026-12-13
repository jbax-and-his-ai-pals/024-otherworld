class_name TelemetryServer
extends Node

signal telemetry_received(spoke_id: String, event: String, payload: Dictionary, request_id: String)
signal client_count_changed(count: int)

const PORT := 9420
const BIND_HOST := "127.0.0.1"

var is_listening: bool = false
var _tcp_server := TCPServer.new()
var _peers: Array[WebSocketPeer] = []


func start_server() -> bool:
	var err := _tcp_server.listen(PORT, BIND_HOST)
	if err != OK:
		push_warning("Cozy OS TelemetryServer could not bind %s:%d (err=%d). File drop-box IPC still active." % [BIND_HOST, PORT, err])
		is_listening = false
		return false
	is_listening = true
	return true


func stop_server() -> void:
	for peer in _peers:
		peer.close()
	_peers.clear()
	_tcp_server.stop()
	is_listening = false


func _process(_delta: float) -> void:
	if not is_listening:
		return

	while _tcp_server.is_connection_available():
		var tcp := _tcp_server.take_connection()
		if tcp != null:
			var ws := WebSocketPeer.new()
			var err := ws.accept_stream(tcp)
			if err == OK:
				_peers.append(ws)
				client_count_changed.emit(_peers.size())

	var closed_indices: Array[int] = []
	for i in range(_peers.size()):
		var peer := _peers[i]
		peer.poll()
		var pstate := peer.get_ready_state()
		if pstate == WebSocketPeer.STATE_OPEN:
			while peer.get_available_packet_count() > 0:
				var raw := peer.get_packet().get_string_from_utf8()
				_handle_packet(raw)
		elif pstate == WebSocketPeer.STATE_CLOSED:
			closed_indices.append(i)

	if not closed_indices.is_empty():
		closed_indices.reverse()
		for idx in closed_indices:
			_peers.remove_at(idx)
		client_count_changed.emit(_peers.size())


func _handle_packet(raw: String) -> void:
	var json := JSON.new()
	if json.parse(raw) != OK:
		return
	var data: Variant = json.data
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	telemetry_received.emit(
		str(d.get("spoke_id", "")),
		str(d.get("event", "")),
		d.get("payload", {}) if d.get("payload") is Dictionary else {},
		str(d.get("request_id", ""))
	)
