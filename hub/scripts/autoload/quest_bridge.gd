extends Node

signal manifest_loaded(spokes: Array)
signal request_dispatched(request: Dictionary, pid: int)
signal receipt_ingested(request: Dictionary, receipt: Dictionary, summary: Dictionary)
signal live_telemetry_updated(info: Dictionary)

var spokes_by_id: Dictionary = {}
var spokes_list: Array = []
var pending_requests: Dictionary = {}
var telemetry_server: TelemetryServer = null
var _poll_timer: Timer = null
var _req_counter: int = 1


func _ready() -> void:
	load_manifest()
	_sync_counter_from_disk()
	_setup_telemetry()
	_setup_poll_timer()
	poll_inbox()


func load_manifest() -> void:
	spokes_by_id.clear()
	spokes_list.clear()
	var data: Variant = CozyPaths.read_json(CozyPaths.manifest_path)
	if data is Dictionary and data.has("spokes") and data["spokes"] is Array:
		spokes_list = data["spokes"]
		for entry in spokes_list:
			if entry is Dictionary and entry.has("spoke_id"):
				var sid := str(entry["spoke_id"])
				spokes_by_id[sid] = entry
	manifest_loaded.emit(spokes_list)


func _setup_telemetry() -> void:
	telemetry_server = TelemetryServer.new()
	telemetry_server.name = "TelemetryServer"
	add_child(telemetry_server)
	telemetry_server.start_server()
	telemetry_server.telemetry_received.connect(_on_telemetry_received)


func _setup_poll_timer() -> void:
	_poll_timer = Timer.new()
	_poll_timer.wait_time = 1.5
	_poll_timer.autostart = true
	_poll_timer.timeout.connect(poll_inbox)
	add_child(_poll_timer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		poll_inbox()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9 and event.alt_pressed:
			trigger_debug_mock_receipt()
			get_viewport().set_input_as_handled()


func _on_telemetry_received(spoke_id: String, event_name: String, payload: Dictionary, request_id: String) -> void:
	live_telemetry_updated.emit({
		"spoke_id": spoke_id,
		"event": event_name,
		"payload": payload,
		"request_id": request_id
	})
	if event_name == "receipt_ready":
		poll_inbox()


func dispatch_contract(contract: Dictionary, launch_process: bool = true) -> Dictionary:
	var spoke_id := str(contract.get("spoke_id", ""))
	if not spokes_by_id.has(spoke_id):
		return {"ok": false, "reason": "Spoke '%s' not found in manifest.json" % spoke_id}

	var req_id := _next_request_id()
	var request := {
		"protocol_version": "1.0",
		"request_id": req_id,
		"spoke_id": spoke_id,
		"hook_type": str(contract.get("hook_type", "mental_math")),
		"title": str(contract.get("title", "Cozy OS Contract")),
		"parameters": contract.get("parameters", {}).duplicate(true),
		"rewards": contract.get("rewards", {"skill_xp": 50, "town_aether": 80}).duplicate(true)
	}

	var req_path := CozyPaths.outbox_dir.path_join("%s.json" % req_id)
	var write_err := CozyPaths.write_json_atomic(req_path, request)
	if write_err != OK:
		return {"ok": false, "reason": "Failed to write outbox request (err=%d)" % write_err}

	pending_requests[req_id] = request

	var pid := -1
	if launch_process:
		var spoke_def: Dictionary = spokes_by_id[spoke_id]
		var launch_cmd: Array = spoke_def.get("launch_cmd", [])
		if launch_cmd.is_empty():
			return {"ok": false, "reason": "Empty launch_cmd for %s" % spoke_id}

		var exe := str(launch_cmd[0])
		var args: PackedStringArray = PackedStringArray()
		for i in range(1, launch_cmd.size()):
			args.append(str(launch_cmd[i]))
		args.append("--quest-file")
		args.append(req_path)
		args.append("--inbox-dir")
		args.append(CozyPaths.inbox_dir)
		args.append("--ws-url")
		args.append("ws://127.0.0.1:%d" % TelemetryServer.PORT)

		pid = OS.create_process(exe, args, false)

	request_dispatched.emit(request, pid)
	return {"ok": true, "request_id": req_id, "quest_file": req_path, "pid": pid}


func poll_inbox() -> int:
	var dir := DirAccess.open(CozyPaths.inbox_dir)
	if dir == null:
		return 0

	var ingested := 0
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("res_") and fname.ends_with(".json"):
			var res_path := CozyPaths.inbox_dir.path_join(fname)
			if _ingest_receipt_file(res_path):
				ingested += 1
		fname = dir.get_next()
	dir.list_dir_end()
	return ingested


func _ingest_receipt_file(res_path: String) -> bool:
	var data: Variant = CozyPaths.read_json(res_path)
	if not (data is Dictionary):
		return false
	var receipt: Dictionary = data
	for key in ["protocol_version", "request_id", "spoke_id", "status", "metrics"]:
		if not receipt.has(key):
			return false

	var req_id := str(receipt["request_id"])
	var spoke_id := str(receipt["spoke_id"])
	var req_path := CozyPaths.outbox_dir.path_join("%s.json" % req_id)

	var request: Dictionary = {}
	if pending_requests.has(req_id):
		request = pending_requests[req_id]
		pending_requests.erase(req_id)
	elif FileAccess.file_exists(req_path):
		var disk_req: Variant = CozyPaths.read_json(req_path)
		if disk_req is Dictionary:
			request = disk_req
	else:
		request = {
			"protocol_version": "1.0",
			"request_id": req_id,
			"spoke_id": spoke_id,
			"hook_type": "external",
			"parameters": {"min_accuracy": 0.75},
			"rewards": {"skill_xp": 50, "town_aether": 80}
		}

	var skill_domain := "general"
	if spokes_by_id.has(spoke_id):
		skill_domain = str(spokes_by_id[spoke_id].get("skill_domain", "general"))

	var summary := HubState.apply_spoke_receipt(request, receipt, skill_domain)

	# Archive both request and receipt
	var res_name := res_path.get_file()
	DirAccess.rename_absolute(res_path, CozyPaths.archive_dir.path_join(res_name))
	if FileAccess.file_exists(req_path):
		DirAccess.rename_absolute(req_path, CozyPaths.archive_dir.path_join("%s.json" % req_id))

	receipt_ingested.emit(request, receipt, summary)
	HubState.toast_requested.emit(
		"Receipt Ingested (%s)" % spoke_id,
		"+%d %s XP  •  +%d Aether%s" % [
			int(summary.get("xp_gained", 0)),
			skill_domain.capitalize(),
			int(summary.get("aether_gained", 0)),
			("  •  Rare: %s" % str(summary.get("rare_drop", ""))) if not str(summary.get("rare_drop", "")).is_empty() else ""
		],
		Color("#6ca978")
	)
	return true


func trigger_debug_mock_receipt() -> void:
	var target_req_id := ""
	var target_spoke_id := "math_forge"

	if not pending_requests.is_empty():
		target_req_id = str(pending_requests.keys()[0])
		target_spoke_id = str(pending_requests[target_req_id].get("spoke_id", "math_forge"))
	else:
		var dispatched := dispatch_contract({
			"spoke_id": "math_forge",
			"hook_type": "mental_math",
			"title": "Debug Mock Arithmancy",
			"parameters": {"difficulty": 1, "count": 5, "min_accuracy": 0.75},
			"rewards": {"skill_xp": 50, "town_aether": 100}
		}, false)
		target_req_id = str(dispatched.get("request_id", "req_debug_001"))

	var suffix := target_req_id.substr(4) if target_req_id.begins_with("req_") else target_req_id
	var res_path := CozyPaths.inbox_dir.path_join("res_%s.json" % suffix)
	var mock_receipt := {
		"protocol_version": "1.0",
		"request_id": target_req_id,
		"spoke_id": target_spoke_id,
		"status": "success",
		"metrics": {
			"accuracy": 0.92,
			"max_streak": 7,
			"duration_seconds": 65
		}
	}
	CozyPaths.write_json_atomic(res_path, mock_receipt)
	poll_inbox()


func _next_request_id() -> String:
	var req_id := "req_%03d" % _req_counter
	_req_counter += 1
	return req_id


func _sync_counter_from_disk() -> void:
	var max_num := 0
	for dir_path in [CozyPaths.outbox_dir, CozyPaths.archive_dir]:
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.list_dir_begin()
		var f := d.get_next()
		while not f.is_empty():
			if f.begins_with("req_") and f.ends_with(".json"):
				var num_str := f.substr(4, f.length() - 9)
				if num_str.is_valid_int():
					max_num = maxi(max_num, num_str.to_int())
			f = d.get_next()
		d.list_dir_end()
	_req_counter = max_num + 1
