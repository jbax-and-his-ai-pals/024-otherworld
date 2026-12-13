class_name CozyPlayer
extends CharacterBody2D

signal interact_requested(target: Dictionary)

const BASE_SPEED := 220.0
const SPRINT_MULT := 1.5
const INTERACT_RANGE := 68.0

var interactables: Array[Dictionary] = []
var nearest_target: Dictionary = {}
var _walk_phase: float = 0.0
var _facing: Vector2 = Vector2.DOWN


func _ready() -> void:
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = 1400
	cam.limit_bottom = 860
	add_child(cam)


func _physics_process(delta: float) -> void:
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := BASE_SPEED * (SPRINT_MULT if Input.is_action_pressed("sprint") else 1.0)
	velocity = dir * speed
	if dir.length() > 0.1:
		_facing = dir.normalized()
		_walk_phase += delta * 10.0
	else:
		_walk_phase = 0.0

	position = (position + velocity * delta).clamp(Vector2(48, 48), Vector2(1352, 812))
	_update_nearest_interactable()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not nearest_target.is_empty():
		interact_requested.emit(nearest_target)
		get_viewport().set_input_as_handled()


func _update_nearest_interactable() -> void:
	var best_dist := INTERACT_RANGE
	var best: Dictionary = {}
	for item in interactables:
		var d := position.distance_to(item["pos"])
		if d < best_dist:
			best_dist = d
			best = item
	nearest_target = best


func _draw() -> void:
	var bob := absf(sin(_walk_phase)) * 3.0
	draw_circle(Vector2(0, 12), 13.0, Color(0, 0, 0, 0.28))
	draw_circle(Vector2(0, -bob), 14.0, Color("#e59a3c"))
	draw_circle(Vector2(0, -11 - bob), 10.0, Color("#f4ead5"))
	# Facing dot
	draw_circle(_facing * 6.0 + Vector2(0, -11 - bob), 2.5, Color("#231b17"))

	if not nearest_target.is_empty():
		var prompt := "[E] %s" % str(nearest_target.get("label", "Interact"))
		draw_rect(Rect2(-78, -48, 156, 22), Color(0.12, 0.09, 0.08, 0.88))
		draw_string(ThemeDB.fallback_font, Vector2(-74, -33), prompt, HORIZONTAL_ALIGNMENT_CENTER, 148, 11, Color("#f4ead5"))
