extends Node2D

@onready var cave_player: CharacterBody2D = $Player
@onready var cave_camera: Camera2D = $Player/Camera2D

@export_group("Outdoor Character")
@export_range(0.5, 1.5, 0.05) var character_size_multiplier := 0.8
@export_range(0.5, 2.0, 0.05) var movement_speed_multiplier := 1.1

@export_group("Player Camera")
@export var camera_horizontal_smoothing_speed := 9.0
@export var camera_vertical_follow_speed := 7.0
@export var camera_fall_speed := 18.0
@export var camera_look_ahead := 140.0
@export var camera_look_response := 4.0
@export var camera_neutral_offset := Vector2(0.0, -60.0)
@export var camera_dead_zone_up := 145.0
@export var camera_dead_zone_down := 40.0
## Hold Down while standing still to look below the golem.
@export var camera_look_down_distance := 170.0
@export var camera_look_down_delay := 0.3
@export var camera_fall_threshold := 300.0
@export var camera_fall_distance := 48.0
@export var camera_fall_anticipation := 0.12
@export var camera_room_response := 4.0
@export var camera_normal_zoom := 1.9
@export var camera_world_bounds := Rect2(-9, -119, 8609, 1360)

var _camera_anchor_y := 0.0
var _camera_look_x := 0.0
var _camera_look_down := 0.0
var _look_down_timer := 0.0
var _camera_previous_player_position := Vector2.ZERO
var _camera_ground_y := 0.0


func _ready() -> void:
	cave_player.scale *= character_size_multiplier
	cave_player.character_walk_speed *= movement_speed_multiplier
	cave_player.character_run_speed *= movement_speed_multiplier
	_configure_camera()


func _configure_camera() -> void:
	# Independent axes share one smoothing layer. Physics interpolation renders
	# the world-space camera between ticks without inheriting player movement.
	process_physics_priority = 20
	cave_camera.top_level = true
	cave_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	cave_camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cave_camera.position_smoothing_enabled = false
	cave_camera.limit_smoothed = false
	cave_camera.drag_horizontal_enabled = false
	cave_camera.drag_vertical_enabled = false
	cave_camera.offset = Vector2.ZERO
	cave_camera.limit_left = int(camera_world_bounds.position.x)
	cave_camera.limit_top = int(camera_world_bounds.position.y)
	cave_camera.limit_right = int(camera_world_bounds.end.x)
	cave_camera.limit_bottom = int(camera_world_bounds.end.y)
	snap_camera_to_player()


func snap_camera_to_player() -> void:
	_camera_look_x = 0.0
	_camera_look_down = 0.0
	_look_down_timer = 0.0
	_camera_anchor_y = cave_player.global_position.y + camera_neutral_offset.y
	_camera_ground_y = cave_player.global_position.y
	_camera_previous_player_position = cave_player.global_position
	cave_camera.zoom = Vector2.ONE * camera_normal_zoom
	cave_camera.global_position = _clamp_camera_center(
		Vector2(cave_player.global_position.x + camera_neutral_offset.x, _camera_anchor_y), camera_world_bounds
	)
	cave_camera.reset_physics_interpolation()
	cave_camera.reset_smoothing()
	cave_camera.force_update_scroll()


func _physics_process(delta: float) -> void:
	var player_position := cave_player.global_position
	# Scene arrivals and respawns may teleport; ordinary movement never resets smoothing.
	if player_position.distance_squared_to(_camera_previous_player_position) > 810000.0:
		snap_camera_to_player()
	_camera_previous_player_position = player_position
	cave_camera.zoom = Vector2.ONE * camera_normal_zoom

	var look_target := 0.0
	if absf(cave_player.velocity.x) > 12.0:
		look_target = camera_look_ahead * clampf(cave_player.velocity.x / 400.0, -1.0, 1.0)
	_camera_look_x = lerpf(_camera_look_x, look_target, 1.0 - exp(-camera_look_response * delta))
	var focus_y := player_position.y + camera_neutral_offset.y
	var falling := (
		cave_player.velocity.y > camera_fall_threshold
		and player_position.y - _camera_ground_y > camera_fall_distance
	)
	if cave_player.is_on_floor() or cave_player.is_climbing_ladder:
		_camera_anchor_y = focus_y
		_camera_ground_y = player_position.y
	elif falling:
		_camera_anchor_y = maxf(_camera_anchor_y, focus_y + minf(cave_player.velocity.y * camera_fall_anticipation, 110.0))
	elif focus_y < _camera_anchor_y - camera_dead_zone_up:
		_camera_anchor_y = focus_y + camera_dead_zone_up
	elif focus_y > _camera_anchor_y + camera_dead_zone_down:
		_camera_anchor_y = focus_y - camera_dead_zone_down

	_look_down_timer = _look_down_timer + delta if _wants_look_down() else 0.0
	var look_down_target := camera_look_down_distance if _look_down_timer >= camera_look_down_delay else 0.0
	_camera_look_down = lerpf(_camera_look_down, look_down_target, 1.0 - exp(-camera_look_response * delta))

	var target := Vector2(player_position.x + camera_neutral_offset.x + _camera_look_x, _camera_anchor_y + _camera_look_down)
	target = _clamp_camera_center(target, camera_world_bounds)
	var center := cave_camera.global_position
	var vertical_speed := camera_fall_speed if falling else camera_vertical_follow_speed
	center.x = lerpf(center.x, target.x, 1.0 - exp(-camera_horizontal_smoothing_speed * delta))
	center.y = lerpf(center.y, target.y, 1.0 - exp(-vertical_speed * delta))
	cave_camera.global_position = _clamp_camera_center(center, camera_world_bounds)
	cave_camera.force_update_scroll()


func _clamp_camera_center(target: Vector2, bounds: Rect2) -> Vector2:
	var half_view := get_viewport_rect().size * 0.5 / cave_camera.zoom
	var minimum := bounds.position + half_view
	var maximum := bounds.end - half_view
	if maximum.x < minimum.x:
		target.x = bounds.get_center().x
	else:
		target.x = clampf(target.x, minimum.x, maximum.x)
	if maximum.y < minimum.y:
		target.y = bounds.get_center().y
	else:
		target.y = clampf(target.y, minimum.y, maximum.y)
	return target


func _wants_look_down() -> bool:
	# Down alone looks down; Run + Down stays the slide.
	if cave_player.has_method("_is_gameplay_input_blocked") and cave_player._is_gameplay_input_blocked():
		return false
	if not cave_player.is_on_floor() or cave_player.is_climbing_ladder:
		return false
	if absf(cave_player.velocity.x) > 12.0 or Input.is_action_pressed("run"):
		return false
	return (
		Input.is_action_pressed("ui_down")
		or Input.is_key_pressed(KEY_DOWN)
		or Input.is_physical_key_pressed(KEY_DOWN)
	)
