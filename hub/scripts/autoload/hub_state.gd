extends Node

signal state_changed
signal progression_applied(summary: Dictionary)
signal district_upgraded(district_id: String, new_tier: int)
signal story_tier_unlocked(new_tier: int)
signal module_toggled(spoke_id: String, enabled: bool)
signal farm_updated
signal toast_requested(title: String, body: String, accent: Color)

const RANK_TITLES := [
	"Uninitiated",   # 0
	"Dabbling",      # 1
	"Curious",       # 2
	"Apprentice",    # 3
	"Initiate",      # 4
	"Journeyman",    # 5
	"Capable",       # 6
	"Adept",         # 7
	"Seasoned",      # 8
	"Accomplished",  # 9
	"Masterwork",    # 10
	"Renowned",      # 11
	"Virtuoso",      # 12
	"Luminary",      # 13
	"Sage",          # 14
	"Grandmaster",   # 15
	"Legendary"      # 16
]

const RARE_DROPS := [
	"starbloom_seed",
	"sunberry_seed",
	"moonmoss_seed",
	"brass_windchime_blueprint",
	"prism_lantern_blueprint"
]

var state: Dictionary = {}


func _ready() -> void:
	load_state()


func create_default_state() -> Dictionary:
	var plots: Array = []
	for _i in range(12):
		plots.append({
			"state": "empty",
			"crop": "",
			"growth": 0,
			"watered": false
		})

	return {
		"schema_version": "1.0",
		"day": 1,
		"story_tier": 1,
		"town_aether": 80,
		"skills": {
			"math": {"xp": 0, "rank": 0, "sessions": 0, "best_accuracy": 0.0},
			"farming": {"xp": 0, "rank": 0, "sessions": 0, "best_accuracy": 0.0},
			"general": {"xp": 0, "rank": 0, "sessions": 0, "best_accuracy": 0.0}
		},
		"districts": {
			"meadow_farmstead": {"tier": 0, "aether_invested": 0},
			"sunstone_plaza": {"tier": 0, "aether_invested": 0},
			"arithmancy_foundry": {"tier": 0, "aether_invested": 0},
			"lantern_harbor": {"tier": 0, "aether_invested": 0}
		},
		"enabled_spokes": {
			"math_forge": true,
			"reference_cli": true
		},
		"npc_affinity": {
			"elder_rowan": 1,
			"bram_smith": 1,
			"mina_botanist": 1,
			"captain_lin": 1
		},
		"inventory": {
			"seeds": {
				"turnip_seed": 4,
				"starbloom_seed": 1
			},
			"crops": {},
			"rare_items": {}
		},
		"farm_plots": plots,
		"world_flags": [],
		"completed_requests": []
	}


func load_state() -> void:
	var loaded: Variant = CozyPaths.read_json(CozyPaths.hub_state_path)
	if loaded is Dictionary:
		state = _merge_defaults(loaded, create_default_state())
	else:
		state = create_default_state()
		save_state()
	state_changed.emit()


func reset_state_for_tests() -> void:
	state = create_default_state()
	save_state()
	state_changed.emit()


func save_state() -> void:
	CozyPaths.write_json_atomic(CozyPaths.hub_state_path, state)


static func get_rank_title(rank: int) -> String:
	var idx := clampi(rank, 0, RANK_TITLES.size() - 1)
	return RANK_TITLES[idx]


static func xp_for_rank(rank: int) -> int:
	if rank <= 0:
		return 0
	return 25 * rank * rank


static func rank_from_xp(xp: int) -> int:
	var r := 0
	for candidate in range(1, 17):
		if xp >= xp_for_rank(candidate):
			r = candidate
		else:
			break
	return r


func is_spoke_enabled(spoke_id: String) -> bool:
	var enabled_map: Dictionary = state.get("enabled_spokes", {})
	return bool(enabled_map.get(spoke_id, true))


func set_spoke_enabled(spoke_id: String, enabled: bool) -> void:
	var enabled_map: Dictionary = state.get("enabled_spokes", {})
	enabled_map[spoke_id] = enabled
	state["enabled_spokes"] = enabled_map
	save_state()
	module_toggled.emit(spoke_id, enabled)
	state_changed.emit()


func apply_spoke_receipt(request: Dictionary, receipt: Dictionary, skill_domain: String = "general") -> Dictionary:
	var metrics: Dictionary = receipt.get("metrics", {})
	var rewards: Dictionary = request.get("rewards", {})
	var params: Dictionary = request.get("parameters", {})

	var accuracy := clampf(float(metrics.get("accuracy", 0.0)), 0.0, 1.0)
	var max_streak := maxi(0, int(metrics.get("max_streak", 0)))
	var duration_seconds := maxi(0, int(metrics.get("duration_seconds", 0)))
	var status := str(receipt.get("status", "success"))
	var min_accuracy := float(params.get("min_accuracy", 0.75))

	if status == "cancelled":
		return {"xp_gained": 0, "aether_gained": 0, "rare_drop": "", "rank_up": false}

	# 1. Accuracy / Mastery -> Skill XP & Diegetic Rank (0-16)
	var base_xp := int(rewards.get("skill_xp", 40))
	var xp_gained := int(round(float(base_xp) * clampf(accuracy, 0.25, 1.25)))
	var skills: Dictionary = state["skills"]
	if not skills.has(skill_domain):
		skills[skill_domain] = {"xp": 0, "rank": 0, "sessions": 0, "best_accuracy": 0.0}

	var skill_entry: Dictionary = skills[skill_domain]
	var old_rank := int(skill_entry.get("rank", 0))
	var new_xp := int(skill_entry.get("xp", 0)) + xp_gained
	var new_rank := rank_from_xp(new_xp)
	skill_entry["xp"] = new_xp
	skill_entry["rank"] = new_rank
	skill_entry["sessions"] = int(skill_entry.get("sessions", 0)) + 1
	skill_entry["best_accuracy"] = maxf(float(skill_entry.get("best_accuracy", 0.0)), accuracy)

	# 2. Session Effort / Duration -> Town Aether
	var base_aether := int(rewards.get("town_aether", 60))
	var duration_bonus := clampi(int(duration_seconds / 15), 0, 30)
	var aether_gained := base_aether + duration_bonus
	state["town_aether"] = int(state.get("town_aether", 0)) + aether_gained

	# 3. Streaks / Bonus Thresholds -> Rare Drops
	var rare_drop := ""
	if max_streak >= 5 or accuracy >= 0.90:
		var drop_idx := (int(skill_entry["sessions"]) + max_streak) % RARE_DROPS.size()
		rare_drop = RARE_DROPS[drop_idx]
		var inv: Dictionary = state["inventory"]
		if rare_drop.ends_with("_seed"):
			var seeds: Dictionary = inv["seeds"]
			seeds[rare_drop] = int(seeds.get(rare_drop, 0)) + 1
		else:
			var rare_items: Dictionary = inv["rare_items"]
			rare_items[rare_drop] = int(rare_items.get(rare_drop, 0)) + 1

	# Unlock flag on success
	var unlock_flag := str(rewards.get("unlock_flag", ""))
	if not unlock_flag.is_empty() and status == "success" and accuracy >= min_accuracy:
		var flags: Array = state["world_flags"]
		if not flags.has(unlock_flag):
			flags.append(unlock_flag)

	# Track completed request
	var req_id := str(receipt.get("request_id", ""))
	if not req_id.is_empty():
		var completed: Array = state["completed_requests"]
		if not completed.has(req_id):
			completed.append(req_id)

	# Study-nurtures-farm: advance watered crops by 1 stage
	_grow_watered_crops()

	# Boost NPC affinity
	var npc_id := "bram_smith" if skill_domain == "math" else "elder_rowan"
	var affinity: Dictionary = state["npc_affinity"]
	affinity[npc_id] = int(affinity.get(npc_id, 0)) + 1

	save_state()

	var summary := {
		"xp_gained": xp_gained,
		"aether_gained": aether_gained,
		"rare_drop": rare_drop,
		"skill_domain": skill_domain,
		"old_rank": old_rank,
		"new_rank": new_rank,
		"rank_up": new_rank > old_rank,
		"rank_title": get_rank_title(new_rank)
	}
	progression_applied.emit(summary)
	state_changed.emit()
	return summary


func apply_builtin_chore_completion(contract: Dictionary, accuracy: float = 1.0, duration_seconds: int = 20) -> Dictionary:
	var fake_request := {
		"request_id": str(contract.get("id", "builtin")),
		"parameters": {"min_accuracy": 0.6},
		"rewards": contract.get("rewards", {"skill_xp": 30, "town_aether": 55})
	}
	var fake_receipt := {
		"request_id": str(contract.get("id", "builtin")),
		"status": "success" if accuracy >= 0.6 else "partial",
		"metrics": {
			"accuracy": accuracy,
			"max_streak": 3,
			"duration_seconds": duration_seconds
		}
	}
	return apply_spoke_receipt(fake_request, fake_receipt, str(contract.get("skill_domain", "farming")))


func restore_district(district_id: String) -> Dictionary:
	var districts: Dictionary = state.get("districts", {})
	if not districts.has(district_id):
		return {"ok": false, "reason": "Unknown district"}

	var d: Dictionary = districts[district_id]
	var current_tier := int(d.get("tier", 0))
	if current_tier >= DistrictCatalog.MAX_TIER:
		return {"ok": false, "reason": "Already at Radiant Tier 3"}

	var cost := DistrictCatalog.get_upgrade_cost(current_tier)
	var aether := int(state.get("town_aether", 0))
	if aether < cost:
		return {"ok": false, "reason": "Need %d Town Aether" % cost}

	state["town_aether"] = aether - cost
	var new_tier := current_tier + 1
	d["tier"] = new_tier
	d["aether_invested"] = int(d.get("aether_invested", 0)) + cost

	var old_story := int(state.get("story_tier", 1))
	var new_story := DistrictCatalog.compute_story_tier(districts)
	state["story_tier"] = new_story

	save_state()
	district_upgraded.emit(district_id, new_tier)
	if new_story > old_story:
		story_tier_unlocked.emit(new_story)
		toast_requested.emit(
			"Story Tier %d Unlocked!" % new_story,
			"Restoring multiple districts awakened new village contracts.",
			Color("#e59a3c")
		)
	state_changed.emit()
	return {"ok": true, "new_tier": new_tier, "new_story_tier": new_story}


func interact_farm_plot(index: int) -> String:
	var plots: Array = state.get("farm_plots", [])
	if index < 0 or index >= plots.size():
		return ""
	var plot: Dictionary = plots[index]
	var pstate := str(plot.get("state", "empty"))

	match pstate:
		"empty":
			plot["state"] = "tilled"
			plot["growth"] = 0
			plot["watered"] = false
			save_state()
			farm_updated.emit()
			state_changed.emit()
			return "Tilled soil."
		"tilled":
			var seed_name := _pick_available_seed()
			if seed_name.is_empty():
				return "No seeds left! Complete chores or study streaks for more."
			var seeds: Dictionary = state["inventory"]["seeds"]
			seeds[seed_name] = int(seeds[seed_name]) - 1
			if seeds[seed_name] <= 0:
				seeds.erase(seed_name)
			plot["state"] = "planted"
			plot["crop"] = seed_name.replace("_seed", "")
			plot["growth"] = 0
			plot["watered"] = false
			save_state()
			farm_updated.emit()
			state_changed.emit()
			return "Planted %s!" % plot["crop"].capitalize()
		"planted":
			if not bool(plot.get("watered", false)):
				plot["watered"] = true
				save_state()
				farm_updated.emit()
				state_changed.emit()
				return "Watered %s." % str(plot["crop"]).capitalize()
			return "Already watered today."
		"ripe":
			var crop_name := str(plot.get("crop", "turnip"))
			var crops: Dictionary = state["inventory"]["crops"]
			crops[crop_name] = int(crops.get(crop_name, 0)) + 1
			var aether_gain := 25 if crop_name == "turnip" else 45
			state["town_aether"] = int(state.get("town_aether", 0)) + aether_gain
			var farm_skill: Dictionary = state["skills"]["farming"]
			farm_skill["xp"] = int(farm_skill.get("xp", 0)) + 15
			farm_skill["rank"] = rank_from_xp(int(farm_skill["xp"]))
			plot["state"] = "tilled"
			plot["crop"] = ""
			plot["growth"] = 0
			plot["watered"] = false
			save_state()
			farm_updated.emit()
			state_changed.emit()
			return "Harvested %s (+%d Aether)!" % [crop_name.capitalize(), aether_gain]
	return ""


func advance_day() -> void:
	state["day"] = int(state.get("day", 1)) + 1
	_grow_watered_crops()
	save_state()
	farm_updated.emit()
	state_changed.emit()
	toast_requested.emit("Day %d Begins" % int(state["day"]), "Watered crops have grown overnight.", Color("#6ca978"))


func _grow_watered_crops() -> void:
	var plots: Array = state.get("farm_plots", [])
	for plot in plots:
		if str(plot.get("state", "")) == "planted" and bool(plot.get("watered", false)):
			var g := int(plot.get("growth", 0)) + 1
			plot["growth"] = g
			plot["watered"] = false
			if g >= 2:
				plot["state"] = "ripe"


func _pick_available_seed() -> String:
	var seeds: Dictionary = state.get("inventory", {}).get("seeds", {})
	for key in ["starbloom_seed", "sunberry_seed", "moonmoss_seed", "turnip_seed"]:
		if int(seeds.get(key, 0)) > 0:
			return key
	for key in seeds.keys():
		if int(seeds[key]) > 0:
			return str(key)
	return ""


func _merge_defaults(loaded: Dictionary, defaults: Dictionary) -> Dictionary:
	var result := defaults.duplicate(true)
	for k in loaded.keys():
		if result.has(k) and result[k] is Dictionary and loaded[k] is Dictionary:
			result[k] = _merge_defaults(loaded[k], result[k])
		else:
			result[k] = loaded[k]
	return result
