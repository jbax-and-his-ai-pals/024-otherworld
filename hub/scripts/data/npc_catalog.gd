class_name NpcCatalog
extends RefCounted


static func get_all() -> Array[Dictionary]:
	return [
		{
			"id": "elder_rowan",
			"name": "Elder Rowan",
			"role": "Village Caretaker",
			"district_id": "sunstone_plaza",
			"world_pos": Vector2(590, 395),
			"color": Color("#e59a3c")
		},
		{
			"id": "bram_smith",
			"name": "Bram the Smith",
			"role": "Arithmancer",
			"district_id": "arithmancy_foundry",
			"world_pos": Vector2(960, 275),
			"color": Color("#d9824b")
		},
		{
			"id": "mina_botanist",
			"name": "Mina the Botanist",
			"role": "Meadow Keeper",
			"district_id": "meadow_farmstead",
			"world_pos": Vector2(195, 365),
			"color": Color("#6ca978")
		},
		{
			"id": "captain_lin",
			"name": "Captain Lin",
			"role": "Harbor Master",
			"district_id": "lantern_harbor",
			"world_pos": Vector2(915, 705),
			"color": Color("#5c9ead")
		}
	]


static func get_dialogue(npc_id: String, state: Dictionary, math_enabled: bool) -> Dictionary:
	var story_tier := int(state.get("story_tier", 1))
	var aether := int(state.get("town_aether", 0))
	var affinity := int(state.get("npc_affinity", {}).get(npc_id, 0))
	var math_rank := int(state.get("skills", {}).get("math", {}).get("rank", 0))
	var farm_rank := int(state.get("skills", {}).get("farming", {}).get("rank", 0))

	var math_title: String = HubState.get_rank_title(math_rank)
	var farm_title: String = HubState.get_rank_title(farm_rank)
	var best_rank := maxi(math_rank, farm_rank)
	var best_title: String = HubState.get_rank_title(best_rank)

	match npc_id:
		"elder_rowan":
			var lines := [
				"Welcome back, %s! Our village stands at Story Tier %d with %d Town Aether." % [best_title, story_tier, aether],
				"Restore any two districts to the next tier to unlock the next chapter of Otherworld.",
				"Check the Notice Board [Q] anytime—you can toggle learning modules in [M] whenever you like."
			]
			return {
				"speaker": "Elder Rowan",
				"role": "Village Caretaker",
				"title_used": best_title,
				"affinity": affinity,
				"accent_color": Color("#e59a3c"),
				"lines": lines
			}
		"bram_smith":
			var lines: Array[String] = []
			if math_enabled:
				lines.append("Ah, %s! Your Arithmancy is Rank %d (%s)." % [math_title, math_rank, math_title])
				lines.append("Step up to the Arithmancy Anvil or open [Q] Quests to run a Math Forge contract.")
				lines.append("High streaks temper extra Town Aether and coax rare seeds from the embers!")
			else:
				lines.append("The Math Forge module is tucked away for now—no pressure at all.")
				lines.append("Whenever you're in the mood for mental math, flip it on in [M] Modules.")
			return {
				"speaker": "Bram the Smith",
				"role": "Arithmancer",
				"title_used": math_title,
				"affinity": affinity,
				"accent_color": Color("#d9824b"),
				"lines": lines
			}
		"mina_botanist":
			var lines := [
				"Hello, %s! Your green thumb is Rank %d (%s)." % [farm_title, farm_rank, farm_title],
				"Till, plant, and water the 12 meadow plots—every completed chore or study session helps watered crops grow!",
				"Ring the Cottage Bell to rest and advance to a new day."
			]
			return {
				"speaker": "Mina the Botanist",
				"role": "Meadow Keeper",
				"title_used": farm_title,
				"affinity": affinity,
				"accent_color": Color("#6ca978"),
				"lines": lines
			}
		"captain_lin":
			var lines := [
				"Fair winds, %s! Lantern Harbor is waiting to shine again." % best_title,
				"Whether you earn Aether from cozy village chores or external Spokes, every drop counts.",
				"Once two districts reach Tier 2, the whole valley will feel alive."
			]
			return {
				"speaker": "Captain Lin",
				"role": "Harbor Master",
				"title_used": best_title,
				"affinity": affinity,
				"accent_color": Color("#5c9ead"),
				"lines": lines
			}
	return {
		"speaker": "Villager",
		"role": "Neighbor",
		"title_used": best_title,
		"affinity": affinity,
		"accent_color": Color("#f4ead5"),
		"lines": ["Lovely day in Otherworld!"]
	}
