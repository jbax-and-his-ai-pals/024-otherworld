class_name VillageRenderer
extends Node2D

const FARM_ORIGIN := Vector2(115, 415)
const PLOT_SIZE := Vector2(52, 42)
const PLOT_GAP := Vector2(12, 12)

var _time: float = 0.0


func _ready() -> void:
	HubState.state_changed.connect(queue_redraw)
	HubState.farm_updated.connect(queue_redraw)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func get_farm_plot_center(index: int) -> Vector2:
	var col := index % 4
	var row := index / 4
	return FARM_ORIGIN + Vector2(
		col * (PLOT_SIZE.x + PLOT_GAP.x) + PLOT_SIZE.x * 0.5,
		row * (PLOT_SIZE.y + PLOT_GAP.y) + PLOT_SIZE.y * 0.5
	)


func _draw() -> void:
	# Lush meadow background
	draw_rect(Rect2(0, 0, 1400, 860), Color("#3c5e44"))
	draw_rect(Rect2(40, 40, 1320, 780), Color("#466c4e"))

	# Shimmering creek & wooden bridge to Lantern Harbor
	draw_rect(Rect2(0, 610, 1400, 56), Color("#3b6e84"))
	var ripple_x := fmod(_time * 28.0, 180.0)
	for rx in range(0, 1400, 180):
		draw_line(
			Vector2(rx + ripple_x, 630),
			Vector2(rx + ripple_x + 42, 630),
			Color(0.75, 0.92, 0.98, 0.35),
			2.0
		)
	# Bridge
	draw_rect(Rect2(880, 600, 96, 76), Color("#7a5538"))
	draw_rect(Rect2(880, 600, 96, 6), Color("#a07450"))
	draw_rect(Rect2(880, 670, 96, 6), Color("#a07450"))

	# Winding cobblestone paths
	_draw_path(Vector2(240, 320), Vector2(640, 350))
	_draw_path(Vector2(640, 350), Vector2(1010, 240))
	_draw_path(Vector2(640, 350), Vector2(928, 600))

	# Districts
	var districts: Dictionary = HubState.state.get("districts", {})
	for d_def in DistrictCatalog.get_all():
		var d_id: String = d_def["id"]
		var tier := int(districts.get(d_id, {}).get("tier", 0))
		_draw_district(d_def, tier)

	# 12 Farm Plots (4x3)
	var plots: Array = HubState.state.get("farm_plots", [])
	for i in range(mini(12, plots.size())):
		_draw_farm_plot(i, plots[i])

	# Interactive Stations
	_draw_station(Vector2(640, 295), "Notice Board [Q]", Color("#e59a3c"), true)
	_draw_station(Vector2(695, 365), "Restoration Shrine [R]", Color("#f4ead5"), true)
	_draw_station(Vector2(315, 320), "Cottage Rest Bell", Color("#6ca978"), true)
	var math_on := HubState.is_spoke_enabled("math_forge")
	_draw_station(
		Vector2(1035, 290),
		"Arithmancy Anvil" if math_on else "Anvil (Paused)",
		Color("#e59a3c") if math_on else Color("#6e655f"),
		math_on
	)

	# NPCs
	for npc in NpcCatalog.get_all():
		_draw_npc(npc)


func _draw_path(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color("#8a7965"), 28.0)
	draw_line(a, b, Color("#9e8c76"), 18.0)


func _draw_district(d_def: Dictionary, tier: int) -> void:
	var pos: Vector2 = d_def["world_pos"]
	var col: Color = d_def["color"]
	var radius := 74.0 + tier * 8.0

	if tier >= 2:
		var pulse := 0.14 + 0.05 * sin(_time * 2.2)
		draw_circle(pos, radius + 16.0, Color(col.r, col.g, col.b, pulse))

	draw_circle(pos, radius, Color(0.14, 0.11, 0.09, 0.38))
	# Cottage / Landmark roof
	var roof_col := col.darkened(0.45 - tier * 0.12)
	draw_rect(Rect2(pos.x - 36, pos.y - 28, 72, 48), Color("#4a372b"))
	draw_colored_polygon(
		PackedVector2Array([pos + Vector2(-44, -26), pos + Vector2(0, -56), pos + Vector2(44, -26)]),
		roof_col
	)
	if tier >= 1:
		draw_rect(Rect2(pos.x - 10, pos.y - 4, 20, 24), Color("#e59a3c"))

	var font := ThemeDB.fallback_font
	var label := "%s (T%d)" % [d_def["name"], tier]
	draw_string(font, pos + Vector2(-62, 42), label, HORIZONTAL_ALIGNMENT_CENTER, 124, 12, Color("#f4ead5"))


func _draw_farm_plot(index: int, plot: Dictionary) -> void:
	var center := get_farm_plot_center(index)
	var rect := Rect2(center - PLOT_SIZE * 0.5, PLOT_SIZE)
	var pstate := str(plot.get("state", "empty"))
	var watered := bool(plot.get("watered", false))

	var soil_col := Color("#557a55")
	if pstate == "tilled":
		soil_col = Color("#6f4e37")
	elif pstate == "planted" or pstate == "ripe":
		soil_col = Color("#463022") if watered else Color("#6f4e37")

	draw_rect(rect, soil_col)
	draw_rect(rect, Color("#3a281c"), false, 2.0)

	if pstate == "planted":
		var growth := int(plot.get("growth", 0))
		var r := 6.0 + growth * 4.0
		draw_circle(center, r, Color("#82c985"))
	elif pstate == "ripe":
		var crop := str(plot.get("crop", "turnip"))
		var crop_col := Color("#f4ead5")
		if crop == "starbloom":
			crop_col = Color("#e59a3c")
		elif crop == "sunberry":
			crop_col = Color("#e06d53")
		elif crop == "moonmoss":
			crop_col = Color("#7ec8e3")
		draw_circle(center, 12.0 + 2.0 * sin(_time * 4.0), crop_col)


func _draw_station(pos: Vector2, label: String, col: Color, active: bool) -> void:
	if active:
		draw_circle(pos, 22.0, Color(col.r, col.g, col.b, 0.22))
	draw_rect(Rect2(pos.x - 14, pos.y - 14, 28, 28), Color("#2f241e"))
	draw_rect(Rect2(pos.x - 14, pos.y - 14, 28, 28), col, false, 2.5)
	draw_string(ThemeDB.fallback_font, pos + Vector2(-58, 28), label, HORIZONTAL_ALIGNMENT_CENTER, 116, 11, Color("#f4ead5"))


func _draw_npc(npc: Dictionary) -> void:
	var pos: Vector2 = npc["world_pos"]
	var col: Color = npc["color"]
	var bob := sin(_time * 2.5 + pos.x * 0.01) * 2.0
	draw_circle(pos + Vector2(0, 10), 12.0, Color(0, 0, 0, 0.25))
	draw_circle(pos + Vector2(0, bob), 13.0, col)
	draw_circle(pos + Vector2(0, -10 + bob), 9.0, Color("#f4ead5"))
	draw_string(ThemeDB.fallback_font, pos + Vector2(-52, 28), npc["name"], HORIZONTAL_ALIGNMENT_CENTER, 104, 11, Color("#f4ead5"))
