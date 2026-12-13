class_name DistrictPanel
extends PanelContainer

var _list_box: VBoxContainer
var _story_label: Label


func _ready() -> void:
	visible = false
	_build_ui()
	HubState.state_changed.connect(refresh)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -350
	offset_top = -230
	offset_right = 350
	offset_bottom = 230

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "Village District Restoration"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	close_btn.pressed.connect(func(): visible = false)
	header.add_child(close_btn)

	_story_label = Label.new()
	root.add_child(_story_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_box)


func open_panel() -> void:
	refresh()
	visible = true


func refresh() -> void:
	for child in _list_box.get_children():
		child.queue_free()

	var story := int(HubState.state.get("story_tier", 1))
	var aether := int(HubState.state.get("town_aether", 0))
	_story_label.text = "Story Tier %d / 4  |  Town Aether: %d  |  Rule: Restore any 2 districts to Tier %d to unlock Story Tier %d" % [
		story, aether, mini(story, 3), mini(story + 1, 4)
	]

	var districts: Dictionary = HubState.state.get("districts", {})
	for d_def in DistrictCatalog.get_all():
		var did: String = d_def["id"]
		var tier := int(districts.get(did, {}).get("tier", 0))
		var tier_name: String = DistrictCatalog.TIER_NAMES[clampi(tier, 0, 3)]
		var cost := DistrictCatalog.get_upgrade_cost(tier)

		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — Tier %d (%s)\n%s" % [
			d_def["name"], tier, tier_name, d_def["tier_descriptions"][tier]
		]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var btn := Button.new()
		if cost < 0:
			btn.text = "Maxed (Radiant)"
			btn.disabled = true
		else:
			btn.text = "Restore (%d Aether)" % cost
			btn.disabled = aether < cost
			btn.pressed.connect(func():
				var res := HubState.restore_district(did)
				if not bool(res.get("ok", false)):
					HubState.toast_requested.emit("Cannot Restore", str(res.get("reason", "")), Color("#d96b6b"))
			)
		row.add_child(btn)
		_list_box.add_child(row)
