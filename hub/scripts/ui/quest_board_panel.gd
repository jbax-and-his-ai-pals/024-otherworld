class_name QuestBoardPanel
extends PanelContainer

signal builtin_chore_selected(contract: Dictionary)

var _list_box: VBoxContainer
var _pending_label: Label


func _ready() -> void:
	visible = false
	_build_ui()
	HubState.state_changed.connect(refresh)
	HubState.module_toggled.connect(func(_s, _e): refresh())
	QuestBridge.request_dispatched.connect(func(_r, _p): refresh())
	QuestBridge.receipt_ingested.connect(func(_r, _res, _s): refresh())


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -360
	offset_top = -250
	offset_right = 360
	offset_bottom = 250

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "Village Notice Board"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(func(): visible = false)
	header.add_child(close_btn)

	_pending_label = Label.new()
	root.add_child(_pending_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	var footer := HBoxContainer.new()
	root.add_child(footer)
	var poll_btn := Button.new()
	poll_btn.text = "Check Inbox Now"
	poll_btn.pressed.connect(func(): QuestBridge.poll_inbox())
	footer.add_child(poll_btn)

	var mock_btn := Button.new()
	mock_btn.text = "Simulate Receipt (Alt+F9)"
	mock_btn.pressed.connect(func(): QuestBridge.trigger_debug_mock_receipt())
	footer.add_child(mock_btn)


func open_board() -> void:
	refresh()
	visible = true


func refresh() -> void:
	for child in _list_box.get_children():
		child.queue_free()

	var pending_count := QuestBridge.pending_requests.size()
	_pending_label.text = "Pending Outbox Requests: %d" % pending_count

	var story_tier := int(HubState.state.get("story_tier", 1))

	# Built-in Cozy Chores
	var chore_hdr := Label.new()
	chore_hdr.text = "Cozy Village Chores (Always Available)"
	_list_box.add_child(chore_hdr)

	for c in ContractCatalog.get_builtin_contracts():
		if int(c.get("tier", 1)) <= story_tier:
			_add_contract_row(c, false)

	# Enabled Learning Spokes
	var spoke_hdr := Label.new()
	spoke_hdr.text = "Learning Spoke Contracts (Study Boost)"
	_list_box.add_child(spoke_hdr)

	var any_spoke_shown := false
	for c in ContractCatalog.get_spoke_contracts():
		var sid := str(c.get("spoke_id", ""))
		if int(c.get("tier", 1)) <= story_tier and HubState.is_spoke_enabled(sid):
			_add_contract_row(c, true)
			any_spoke_shown = true

	if not any_spoke_shown:
		var paused := Label.new()
		paused.text = "Learning modules are currently paused — toggle any module in [M] Modules to unlock Study Boost contracts."
		paused.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list_box.add_child(paused)


func _add_contract_row(c: Dictionary, is_spoke: bool) -> void:
	var row := HBoxContainer.new()
	var info := Label.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rewards: Dictionary = c.get("rewards", {})
	info.text = "%s (T%d) — +%d XP, +%d Aether\n%s" % [
		str(c.get("title", "")),
		int(c.get("tier", 1)),
		int(rewards.get("skill_xp", 0)),
		int(rewards.get("town_aether", 0)),
		str(c.get("description", ""))
	]
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(info)

	var btn := Button.new()
	btn.text = "Launch Spoke" if is_spoke else "Do Chore"
	btn.pressed.connect(func():
		if is_spoke:
			var res := QuestBridge.dispatch_contract(c, true)
			if not bool(res.get("ok", false)):
				HubState.toast_requested.emit("Launch Failed", str(res.get("reason", "Unknown error")), Color("#d96b6b"))
			else:
				HubState.toast_requested.emit("Spoke Launched", "Dispatched %s" % str(res.get("request_id", "")), Color("#e59a3c"))
		else:
			visible = false
			builtin_chore_selected.emit(c)
	)
	row.add_child(btn)
	_list_box.add_child(row)
