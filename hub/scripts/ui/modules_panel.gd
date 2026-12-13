class_name ModulesPanel
extends PanelContainer

var _list_box: VBoxContainer
var _ws_label: Label


func _ready() -> void:
	visible = false
	_build_ui()
	QuestBridge.manifest_loaded.connect(func(_s): refresh())
	HubState.module_toggled.connect(func(_s, _e): refresh())


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -340
	offset_top = -220
	offset_right = 340
	offset_bottom = 220

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "Optional Learning Modules (Spokes)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(func(): visible = false)
	header.add_child(close_btn)

	_ws_label = Label.new()
	root.add_child(_ws_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	var footer := HBoxContainer.new()
	root.add_child(footer)
	var reload_btn := Button.new()
	reload_btn.text = "Reload Manifest"
	reload_btn.pressed.connect(func(): QuestBridge.load_manifest())
	footer.add_child(reload_btn)

	var open_dir_btn := Button.new()
	open_dir_btn.text = "Open Data Folder"
	open_dir_btn.pressed.connect(func(): OS.shell_open(CozyPaths.data_dir))
	footer.add_child(open_dir_btn)


func open_panel() -> void:
	refresh()
	visible = true


func refresh() -> void:
	for child in _list_box.get_children():
		child.queue_free()

	var ws_ok := QuestBridge.telemetry_server != null and QuestBridge.telemetry_server.is_listening
	_ws_label.text = "Telemetry WebSocket (ws://127.0.0.1:9420): %s" % ("Listening" if ws_ok else "Offline (File IPC active)")

	for spoke in QuestBridge.spokes_list:
		var sid := str(spoke.get("spoke_id", ""))
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (%s)\nDomain: %s  |  Hooks: %s" % [
			str(spoke.get("display_name", sid)),
			sid,
			str(spoke.get("skill_domain", "general")),
			", ".join(PackedStringArray(spoke.get("supported_hooks", [])))
		]
		row.add_child(lbl)

		var toggle := CheckButton.new()
		toggle.button_pressed = HubState.is_spoke_enabled(sid)
		toggle.text = "Enabled" if toggle.button_pressed else "Paused"
		toggle.toggled.connect(func(pressed: bool):
			HubState.set_spoke_enabled(sid, pressed)
		)
		row.add_child(toggle)
		_list_box.add_child(row)
