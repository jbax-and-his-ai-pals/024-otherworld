extends Node

var _failures: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_failures += 1
		printerr("[FAIL] %s" % msg)


func _run_all() -> void:
	var temp_home := ProjectSettings.globalize_path("user://cozy_os_test_%d" % Time.get_ticks_msec())
	CozyPaths.configure_paths(temp_home)
	CozyPaths.ensure_directories()
	CozyPaths.ensure_default_manifest(true)
	HubState.reset_state_for_tests()
	QuestBridge.load_manifest()

	# 1. Progression Normalization
	var summary := HubState.apply_spoke_receipt(
		{
			"request_id": "req_t1",
			"rewards": {"skill_xp": 60, "town_aether": 80, "unlock_flag": "test_flag"},
			"parameters": {"min_accuracy": 0.75}
		},
		{
			"protocol_version": "1.0",
			"request_id": "req_t1",
			"spoke_id": "math_forge",
			"status": "success",
			"metrics": {"accuracy": 0.95, "max_streak": 6, "duration_seconds": 60}
		},
		"math"
	)
	_assert(int(summary["xp_gained"]) > 0, "Progression applies skill XP")
	_assert(int(summary["aether_gained"]) == 84, "Progression applies base + duration Aether (80 + 60/15)")
	_assert(not str(summary["rare_drop"]).is_empty(), "High streak/accuracy grants rare drop")
	_assert(HubState.state["world_flags"].has("test_flag"), "Unlock flag recorded")

	# 2. District Gating Rules
	HubState.state["town_aether"] = 2000
	HubState.restore_district("meadow_farmstead")
	_assert(int(HubState.state["story_tier"]) == 1, "1 district at T1 stays Story Tier 1")
	HubState.restore_district("sunstone_plaza")
	_assert(int(HubState.state["story_tier"]) == 2, "Any 2 districts at T1 unlocks Story Tier 2")
	HubState.restore_district("meadow_farmstead")
	HubState.restore_district("sunstone_plaza")
	_assert(int(HubState.state["story_tier"]) == 3, "Any 2 districts at T2 unlocks Story Tier 3")

	# 3. Optional Module Toggles
	HubState.set_spoke_enabled("math_forge", false)
	_assert(not HubState.is_spoke_enabled("math_forge"), "Math Forge module can be paused")
	var chore_sum := HubState.apply_builtin_chore_completion(ContractCatalog.get_builtin_contracts()[0], 1.0, 15)
	_assert(int(chore_sum["aether_gained"]) > 0, "Built-in chores work with learning modules paused")

	# 4. Farm Loop
	_assert(HubState.interact_farm_plot(0) == "Tilled soil.", "Farm plot empty -> tilled")
	_assert(HubState.interact_farm_plot(0).begins_with("Planted"), "Farm plot tilled -> planted")
	_assert(HubState.interact_farm_plot(0).begins_with("Watered"), "Farm plot planted -> watered")
	HubState.advance_day()
	HubState.interact_farm_plot(0)
	HubState.advance_day()
	_assert(str(HubState.state["farm_plots"][0]["state"]) == "ripe", "Watered crop ripens after 2 growth ticks")
	_assert(HubState.interact_farm_plot(0).begins_with("Harvested"), "Ripe crop harvests cleanly")

	# 5. QuestBridge File Drop-box + Alt+F9 Mock
	var dispatch := QuestBridge.dispatch_contract(ContractCatalog.get_spoke_contracts()[0], false)
	_assert(bool(dispatch.get("ok", false)), "QuestBridge dispatches outbox request")
	QuestBridge.trigger_debug_mock_receipt()
	_assert(QuestBridge.pending_requests.is_empty(), "Alt+F9 mock receipt ingested and cleared pending")

	if _failures == 0:
		print("ALL HUB TESTS PASSED")
		get_tree().quit(0)
	else:
		printerr("HUB TESTS FAILED: %d" % _failures)
		get_tree().quit(1)
