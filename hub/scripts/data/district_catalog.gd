class_name DistrictCatalog
extends RefCounted

const MAX_TIER := 3
const TIER_NAMES := ["Overgrown", "Restored", "Flourishing", "Radiant"]
const TIER_COSTS := [100, 220, 400]


static func get_all() -> Array[Dictionary]:
	return [
		{
			"id": "meadow_farmstead",
			"name": "Meadow Farmstead",
			"tagline": "Rich loam, heirloom seedbeds, and Mina's greenhouse.",
			"world_pos": Vector2(240, 320),
			"color": Color("#6ca978"),
			"tier_descriptions": [
				"Weeds tangle the old garden walls.",
				"Fresh timber frames and clear irrigation channels.",
				"Sun-warmed greenhouse glass and blooming borders.",
				"Radiant botanical haven with golden fireflies."
			]
		},
		{
			"id": "sunstone_plaza",
			"name": "Sunstone Plaza",
			"tagline": "The village heart, notice board, and town clock.",
			"world_pos": Vector2(640, 350),
			"color": Color("#e59a3c"),
			"tier_descriptions": [
				"Cracked cobblestones and a silent sundial.",
				"Swept flagstones and warm evening lanterns.",
				"Chimes ring from the restored clocktower.",
				"Festival banners flutter in golden aether."
			]
		},
		{
			"id": "arithmancy_foundry",
			"name": "Arithmancy Foundry",
			"tagline": "Bram's rune-anvil where calculation tempers brass.",
			"world_pos": Vector2(1010, 240),
			"color": Color("#d9824b"),
			"tier_descriptions": [
				"Cold hearth and soot-covered rune slates.",
				"Glowing coals and freshly calibrated brass scales.",
				"Humming resonance chimes and gleaming tools.",
				"Masterwork forge radiating steady amber light."
			]
		},
		{
			"id": "lantern_harbor",
			"name": "Lantern Harbor",
			"tagline": "Wooden pier, amphitheater, and Captain Lin's skiff.",
			"world_pos": Vector2(980, 740),
			"color": Color("#5c9ead"),
			"tier_descriptions": [
				"Weathered pilings and unlit harbor posts.",
				"Sturdy cedar planks and bobbing paper lanterns.",
				"Bustling dockside market and acoustic shell.",
				"Starlit amphitheater mirrored in calm water."
			]
		}
	]


static func get_by_id(district_id: String) -> Dictionary:
	for d in get_all():
		if d["id"] == district_id:
			return d
	return {}


static func get_upgrade_cost(current_tier: int) -> int:
	if current_tier < 0 or current_tier >= MAX_TIER:
		return -1
	return TIER_COSTS[current_tier]


static func compute_story_tier(districts: Dictionary) -> int:
	var tier1_count := 0
	var tier2_count := 0
	var tier3_count := 0
	for district_id in districts.keys():
		var d: Dictionary = districts[district_id]
		var t := int(d.get("tier", 0))
		if t >= 1:
			tier1_count += 1
		if t >= 2:
			tier2_count += 1
		if t >= 3:
			tier3_count += 1

	var story := 1
	if tier1_count >= 2:
		story = 2
	if tier2_count >= 2:
		story = 3
	if tier3_count >= 2:
		story = 4
	return story
