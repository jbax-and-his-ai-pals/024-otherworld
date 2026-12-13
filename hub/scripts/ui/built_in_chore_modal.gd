class_name BuiltInChoreModal
extends PanelContainer

var _contract: Dictionary = {}
var _hits: int = 0
var _hits_needed: int = 5
var _cursor: float = 0.0
var _dir: float = 1.0
var _speed: float = 1.1
var _active: bool = false
var _start_ms: int = 0

var _title_lbl: Label
var _status_lbl: Label
var _bar: ProgressBar


func _ready() -> void:
	visible = false
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -260
	offset_top = -130
	offset_right = 260
	offset_bottom = 130

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_title_lbl)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 28)
	root.add_child(_bar)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_status_lbl)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(hbox)

	var tap_btn := Button.new()
	tap_btn.text = "Kindle! [Space]"
	tap_btn.pressed.connect(_on_tap)
	hbox.add_child(tap_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(func():
		_active = false
		visible = false
	)
	hbox.add_child(cancel_btn)


func start_chore(contract: Dictionary) -> void:
	_contract = contract
	var params: Dictionary = contract.get("parameters", {})
	_hits = 0
	_hits_needed = int(params.get("hits_needed", 5))
	_speed = float(params.get("speed", 1.1))
	_cursor = 0.1
	_dir = 1.0
	_active = true
	_start_ms = Time.get_ticks_msec()
	_title_lbl.text = "%s\nTap when the bar is between 35%% and 65%%!" % str(contract.get("title", "Cozy Chore"))
	_status_lbl.text = "Progress: 0 / %d" % _hits_needed
	visible = true


func _process(delta: float) -> void:
	if not _active:
		return
	_cursor += _dir * _speed * delta
	if _cursor >= 1.0:
		_cursor = 1.0
		_dir = -1.0
	elif _cursor <= 0.0:
		_cursor = 0.0
		_dir = 1.0
	_bar.value = _cursor * 100.0


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("interact"):
		_on_tap()
		get_viewport().set_input_as_handled()


func _on_tap() -> void:
	if not _active:
		return
	if _cursor >= 0.35 and _cursor <= 0.65:
		_hits += 1
		_status_lbl.text = "Nice! Progress: %d / %d" % [_hits, _hits_needed]
		if _hits >= _hits_needed:
			_active = false
			visible = false
			var dur := maxi(5, int((Time.get_ticks_msec() - _start_ms) / 1000))
			var summary := HubState.apply_builtin_chore_completion(_contract, 1.0, dur)
			HubState.toast_requested.emit(
				"Chore Complete!",
				"+%d Farming XP  •  +%d Aether" % [int(summary.get("xp_gained", 0)), int(summary.get("aether_gained", 0))],
				Color("#6ca978")
			)
	else:
		_status_lbl.text = "Almost! Aim for the middle (35%-65%). (%d / %d)" % [_hits, _hits_needed]
