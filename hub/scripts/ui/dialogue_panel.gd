class_name DialoguePanel
extends PanelContainer

var _speaker_lbl: Label
var _body_lbl: Label


func _ready() -> void:
	visible = false
	_build_ui()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 140
	offset_top = -190
	offset_right = -140
	offset_bottom = -20

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_speaker_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(func(): visible = false)
	header.add_child(close_btn)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_body_lbl)


func show_dialogue(dlg: Dictionary) -> void:
	_speaker_lbl.text = "%s (%s)  •  Affinity %d  •  Addresses you as: %s" % [
		str(dlg.get("speaker", "Villager")),
		str(dlg.get("role", "")),
		int(dlg.get("affinity", 0)),
		str(dlg.get("title_used", "Uninitiated"))
	]
	var lines: Array = dlg.get("lines", [])
	_body_lbl.text = "\n".join(PackedStringArray(lines))
	visible = true
