extends Node2D

var _village: VillageRenderer
var _player: CozyPlayer
var _hud: CozyHUD
var _quest_board: QuestBoardPanel
var _modules_panel: ModulesPanel
var _district_panel: DistrictPanel
var _dialogue_panel: DialoguePanel
var _chore_modal: BuiltInChoreModal


func _ready() -> void:
	_village = VillageRenderer.new()
	add_child(_village)

	_player = CozyPlayer.new()
	_player.position = Vector2(560, 380)
	add_child(_player)

	_build_interactables()
	_player.interact_requested.connect(_on_player_interact)

	_hud = CozyHUD.new()
	add_child(_hud)

	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	_quest_board = QuestBoardPanel.new()
	_modules_panel = ModulesPanel.new()
	_district_panel = DistrictPanel.new()
	_dialogue_panel = DialoguePanel.new()
	_chore_modal = BuiltInChoreModal.new()

	for p in [_quest_board, _modules_panel, _district_panel, _dialogue_panel, _chore_modal]:
		ui_layer.add_child(p)

	_hud.open_quests_requested.connect(func(): _quest_board.open_board())
	_hud.open_modules_requested.connect(func(): _modules_panel.open_panel())
	_hud.open_districts_requested.connect(func(): _district_panel.open_panel())
	_quest_board.builtin_chore_selected.connect(func(c): _chore_modal.start_chore(c))


func _build_interactables() -> void:
	var list: Array[Dictionary] = [
		{"type": "board", "pos": Vector2(640, 295), "label": "Notice Board"},
		{"type": "districts", "pos": Vector2(695, 365), "label": "Restoration Shrine"},
		{"type": "rest", "pos": Vector2(315, 320), "label": "Rest Bell (Next Day)"},
		{"type": "anvil", "pos": Vector2(1035, 290), "label": "Arithmancy Anvil"}
	]
	for npc in NpcCatalog.get_all():
		list.append({
			"type": "npc",
			"npc_id": npc["id"],
			"pos": npc["world_pos"],
			"label": "Talk to %s" % npc["name"]
		})
	for i in range(12):
		list.append({
			"type": "farm",
			"plot_index": i,
			"pos": _village.get_farm_plot_center(i),
			"label": "Tend Farm Plot"
		})
	_player.interactables = list


func _on_player_interact(target: Dictionary) -> void:
	match str(target.get("type", "")):
		"board", "anvil":
			_quest_board.open_board()
		"districts":
			_district_panel.open_panel()
		"rest":
			HubState.advance_day()
		"npc":
			var npc_id := str(target.get("npc_id", ""))
			var dlg := NpcCatalog.get_dialogue(npc_id, HubState.state, HubState.is_spoke_enabled("math_forge"))
			_dialogue_panel.show_dialogue(dlg)
		"farm":
			var msg := HubState.interact_farm_plot(int(target.get("plot_index", 0)))
			if not msg.is_empty():
				HubState.toast_requested.emit("Meadow Farmstead", msg, Color("#6ca978"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_board"):
		_quest_board.visible = not _quest_board.visible
		if _quest_board.visible:
			_quest_board.refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_modules"):
		_modules_panel.visible = not _modules_panel.visible
		if _modules_panel.visible:
			_modules_panel.refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_districts"):
		_district_panel.visible = not _district_panel.visible
		if _district_panel.visible:
			_district_panel.refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		for p in [_quest_board, _modules_panel, _district_panel, _dialogue_panel]:
			p.visible = false
		get_viewport().set_input_as_handled()
