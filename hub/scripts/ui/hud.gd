class_name CozyHUD
extends CanvasLayer

signal open_quests_requested
signal open_modules_requested
signal open_districts_requested

var _stats_label: Label
var _telemetry_panel: PanelContainer
var _telemetry_label: Label
var _toast_box: VBoxContainer


func _ready() -> void:
	_build_ui()
	HubState.state_changed.connect(_refresh)
	HubState.toast_requested.connect(show_toast)
	QuestBridge.live_telemetry_updated.connect(_on_telemetry)
	QuestBridge.receipt_ingested.connect(func(_r, _res, _s): _telemetry_panel.visible = false)
	_refresh()


func _build_ui() -> void:
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_bottom = 48
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.11, 0.09, 0.92)
	style.border_width_bottom = 2
	style.border_color = Color("#e59a3c")
	top_bar.add_theme_stylebox_override("panel", style)
	add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	top_bar.add_child(hbox)

	_stats_label = Label.new()
	_stats_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats_label.add_theme_color_override("font_color", Color("#f4ead5"))
	hbox.add_child(_stats_label)

	for btn_def in [
		{"text": "[Q] Quests", "sig": open_quests_requested},
		{"text": "[M] Modules", "sig": open_modules_requested},
		{"text": "[R] Districts", "sig": open_districts_requested}
	]:
		var b := Button.new()
		b.text = btn_def["text"]
		b.pressed.connect(func(): btn_def["sig"].emit())
		hbox.add_child(b)

	var mock_btn := Button.new()
	mock_btn.text = "[Alt+F9] Mock Receipt"
	mock_btn.pressed.connect(func(): QuestBridge.trigger_debug_mock_receipt())
	hbox.add_child(mock_btn)

	# Live Telemetry Pill
	_telemetry_panel = PanelContainer.new()
	_telemetry_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_telemetry_panel.offset_left = -330
	_telemetry_panel.offset_top = 58
	_telemetry_panel.offset_right = -14
	_telemetry_panel.offset_bottom = 96
	_telemetry_panel.visible = false
	add_child(_telemetry_panel)

	_telemetry_label = Label.new()
	_telemetry_label.add_theme_color_override("font_color", Color("#e59a3c"))
	_telemetry_panel.add_child(_telemetry_label)

	# Toast stack
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_box.offset_left = -360
	_toast_box.offset_top = -240
	_toast_box.offset_right = -16
	_toast_box.offset_bottom = -16
	_toast_box.alignment = BoxContainer.ALIGNMENT_END
	add_child(_toast_box)


func _refresh() -> void:
	var s := HubState.state
	var day := int(s.get("day", 1))
	var story := int(s.get("story_tier", 1))
	var aether := int(s.get("town_aether", 0))
	var math_rank := int(s.get("skills", {}).get("math", {}).get("rank", 0))
	var farm_rank := int(s.get("skills", {}).get("farming", {}).get("rank", 0))
	var seeds_dict: Dictionary = s.get("inventory", {}).get("seeds", {})
	var total_seeds := 0
	for k in seeds_dict.keys():
		total_seeds += int(seeds_dict[k])

	_stats_label.text = "  Day %d  |  Story Tier %d  |  Aether: %d  |  Math: R%d (%s)  |  Farm: R%d  |  Seeds: %d" % [
		day,
		story,
		aether,
		math_rank,
		HubState.get_rank_title(math_rank),
		farm_rank,
		total_seeds
	]


func _on_telemetry(info: Dictionary) -> void:
	var ev := str(info.get("event", ""))
	var payload: Dictionary = info.get("payload", {})
	var spoke := str(info.get("spoke_id", "spoke"))
	_telemetry_panel.visible = true
	if ev == "progress":
		_telemetry_label.text = " Live %s: %d/%d  •  Streak %d  •  %.0f%%" % [
			spoke,
			int(payload.get("completed", 0)),
			int(payload.get("total", 0)),
			int(payload.get("streak", 0)),
			float(payload.get("accuracy", 1.0)) * 100.0
		]
	elif ev == "spoke_connected":
		_telemetry_label.text = " Connected: %s" % str(payload.get("title", spoke))
	elif ev == "receipt_ready":
		_telemetry_label.text = " Receipt Ready (%s)" % str(payload.get("status", "done"))


func show_toast(title: String, body: String, accent: Color = Color("#e59a3c")) -> void:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.11, 0.09, 0.94)
	st.border_width_left = 4
	st.border_color = accent
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = "%s\n%s" % [title, body]
	lbl.add_theme_color_override("font_color", Color("#f4ead5"))
	panel.add_child(lbl)
	_toast_box.add_child(panel)

	var timer := get_tree().create_timer(4.5)
	timer.timeout.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
	)
