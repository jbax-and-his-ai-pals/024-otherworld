class_name ContractCatalog
extends RefCounted


static func get_builtin_contracts() -> Array[Dictionary]:
	return [
		{
			"id": "builtin_lantern_kindling",
			"title": "Hearth Lantern Kindling",
			"description": "Tap Space/Click as the ember passes the brass ring to light village lanterns.",
			"tier": 1,
			"spoke_id": "",
			"hook_type": "builtin_chore",
			"skill_domain": "farming",
			"is_learning": false,
			"parameters": {"hits_needed": 5, "speed": 1.0},
			"rewards": {"skill_xp": 30, "town_aether": 55, "unlock_flag": "plaza_lanterns_lit"}
		},
		{
			"id": "builtin_herb_sorting",
			"title": "Meadow Herb Sorting",
			"description": "Bundle fragrant sun-herbs in rhythm for Mina's drying rack.",
			"tier": 1,
			"spoke_id": "",
			"hook_type": "builtin_chore",
			"skill_domain": "farming",
			"is_learning": false,
			"parameters": {"hits_needed": 5, "speed": 1.15},
			"rewards": {"skill_xp": 35, "town_aether": 60}
		},
		{
			"id": "builtin_harbor_tally",
			"title": "Harbor Crate Tally",
			"description": "Help Captain Lin rhythm-seal supply crates before high tide.",
			"tier": 2,
			"spoke_id": "",
			"hook_type": "builtin_chore",
			"skill_domain": "farming",
			"is_learning": false,
			"parameters": {"hits_needed": 6, "speed": 1.3},
			"rewards": {"skill_xp": 45, "town_aether": 80}
		},
		{
			"id": "builtin_festival_prep",
			"title": "Starlight Festival Prep",
			"description": "String glowing windchimes across Sunstone Plaza.",
			"tier": 3,
			"spoke_id": "",
			"hook_type": "builtin_chore",
			"skill_domain": "farming",
			"is_learning": false,
			"parameters": {"hits_needed": 7, "speed": 1.45},
			"rewards": {"skill_xp": 60, "town_aether": 110, "unlock_flag": "festival_chimes_hung"}
		}
	]


static func get_spoke_contracts() -> Array[Dictionary]:
	return [
		{
			"id": "math_hearth_ledger",
			"title": "Kindle the Hearth Ledger",
			"description": "Warm up with quick mental addition & subtraction for Bram's forge.",
			"tier": 1,
			"spoke_id": "math_forge",
			"hook_type": "mental_math",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "hearth_ledger",
				"difficulty": 1,
				"count": 6,
				"min_accuracy": 0.75,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 50, "town_aether": 90, "unlock_flag": "foundry_hearth_lit"}
		},
		{
			"id": "math_anvil_runes",
			"title": "Anvil Rune Balance",
			"description": "Solve missing-operand rune equations to balance the foundry scales.",
			"tier": 1,
			"spoke_id": "math_forge",
			"hook_type": "algebra_forge",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "anvil_runes",
				"difficulty": 1,
				"count": 5,
				"min_accuracy": 0.75,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 55, "town_aether": 95}
		},
		{
			"id": "math_guild_sprint",
			"title": "Guild Tally Sprint",
			"description": "Brisk mixed mental math to calibrate the Sunstone Plaza clock.",
			"tier": 2,
			"spoke_id": "math_forge",
			"hook_type": "speed_drill",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "guild_sprint",
				"difficulty": 2,
				"count": 8,
				"min_accuracy": 0.80,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 75, "town_aether": 130, "unlock_flag": "plaza_clock_tuned"}
		},
		{
			"id": "math_bridge_timber",
			"title": "Bridge Timber Calculations",
			"description": "Multiply & divide span lengths for Lantern Harbor's cedar pier.",
			"tier": 2,
			"spoke_id": "math_forge",
			"hook_type": "mental_math",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "bridge_timber",
				"difficulty": 3,
				"count": 8,
				"min_accuracy": 0.80,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 85, "town_aether": 145}
		},
		{
			"id": "math_equation_tempering",
			"title": "Masterwork Equation Tempering",
			"description": "Two-step algebraic runes to align the harbor beacon.",
			"tier": 3,
			"spoke_id": "math_forge",
			"hook_type": "algebra_forge",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "equation_tempering",
				"difficulty": 4,
				"count": 8,
				"min_accuracy": 0.85,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 110, "town_aether": 180, "unlock_flag": "harbor_beacon_aligned"}
		},
		{
			"id": "math_grand_trial",
			"title": "Grand Arithmancer's Trial",
			"description": "High-tier mental math & squares for legendary village mastery.",
			"tier": 4,
			"spoke_id": "math_forge",
			"hook_type": "speed_drill",
			"skill_domain": "math",
			"is_learning": true,
			"parameters": {
				"target_id": "grand_trial",
				"difficulty": 5,
				"count": 10,
				"min_accuracy": 0.85,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 150, "town_aether": 240, "unlock_flag": "grand_arithmancer"}
		},
		{
			"id": "ref_cli_check",
			"title": "Reference CLI Verification",
			"description": "Minimal terminal spoke to verify Cozy OS IPC end-to-end.",
			"tier": 1,
			"spoke_id": "reference_cli",
			"hook_type": "habit_check",
			"skill_domain": "general",
			"is_learning": true,
			"parameters": {
				"target_id": "ref_check",
				"prompt": "Type 'ok' to complete the reference IPC check:",
				"min_accuracy": 0.50,
				"practice_allowed": true
			},
			"rewards": {"skill_xp": 25, "town_aether": 40}
		}
	]
