extends Node2D

@onready var cave_player: CharacterBody2D = $Player
@onready var cave_camera: Camera2D = $Player/Camera2D

@export_group("Cave Camera")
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
@export var camera_arena_zoom := 0.78
@export_group("Cave Camera Rooms")
@export var camera_world_bounds := Rect2(-6528, -119, 11788, 4619)
@export var camera_left_room := Rect2(-6528, 300, 2328, 2050)
@export var camera_deep_room := Rect2(-6528, 2100, 2328, 2350)
@export var camera_tunnel_room := Rect2(-4200, 1584, 9460, 1136)
@export var camera_arena_room := Rect2(-6400, 3400, 1680, 780)
@export var camera_arena_view := Rect2(-6400, 3260, 1760, 1040)
@export var camera_arena_center := Vector2(-5520, 3740)
# Bottom of the point-of-no-return pit: frame the wall graffiti beside the player.
@export var camera_pit_area := Rect2(-4440, 7000, 180, 460)
@export var camera_pit_center := Vector2(-4715, 7225)
@export var camera_pit_zoom := 1.35

var camera_room: StringName = &"upper_passage"
var _camera_anchor_y := 0.0
var _camera_look_x := 0.0
var _camera_look_down := 0.0
var _look_down_timer := 0.0
var _camera_arena_weight := 0.0
var _camera_pit_weight := 0.0
var _camera_room_bounds := Rect2()
var _camera_previous_player_position := Vector2.ZERO
var _camera_ground_y := 0.0


func _ready() -> void:
	$Player.global_position = $LiftArrival.global_position
	var tree := get_tree()
	if tree.has_meta(&"cemetery_road_player_state"):
		var state: Dictionary = tree.get_meta(&"cemetery_road_player_state")
		tree.remove_meta(&"cemetery_road_player_state")
		var player := $Player
		player.life = int(state.life)
		player.coin_power = int(state.coin_power)
		player.defence_power_timer = float(state.defence_power_timer)
		player.life_changed.emit(player.life, player.max_life)
		player.power_changed.emit(player.coin_power, player.max_coin_power)
		if state.get("arrival_descent", false):
			var arrival_lift := get_node_or_null(NodePath(String(state.get("arrival_lift", "ArrivalLift"))))
			if arrival_lift == null:
				arrival_lift = $ArrivalLift
			arrival_lift.start_arrival_descent(player)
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
	_camera_arena_weight = 0.0
	_camera_anchor_y = cave_player.global_position.y + camera_neutral_offset.y
	_camera_ground_y = cave_player.global_position.y
	_camera_previous_player_position = cave_player.global_position
	_camera_room_bounds = _select_camera_room(cave_player.global_position)
	cave_camera.zoom = Vector2.ONE * camera_normal_zoom
	cave_camera.global_position = _clamp_camera_center(
		Vector2(cave_player.global_position.x + camera_neutral_offset.x, _camera_anchor_y), _camera_room_bounds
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
	var wanted_bounds := _select_camera_room(player_position)
	var room_weight := 1.0 - exp(-camera_room_response * delta)
	_camera_room_bounds.position = _camera_room_bounds.position.lerp(wanted_bounds.position, room_weight)
	_camera_room_bounds.size = _camera_room_bounds.size.lerp(wanted_bounds.size, room_weight)
	var arena_target := 1.0 if camera_room == &"optional_arena" else 0.0
	_camera_arena_weight = move_toward(_camera_arena_weight, arena_target, delta * 3.0)
	var pit_target := 1.0 if camera_pit_area.has_point(player_position) else 0.0
	_camera_pit_weight = move_toward(_camera_pit_weight, pit_target, delta * 2.0)
	var zoom_target := lerpf(camera_normal_zoom, get_arena_camera_zoom(), _camera_arena_weight)
	zoom_target = lerpf(zoom_target, camera_pit_zoom, _camera_pit_weight)
	cave_camera.zoom = cave_camera.zoom.lerp(Vector2.ONE * zoom_target, room_weight)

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
	target = target.lerp(camera_arena_center, _camera_arena_weight)
	target = target.lerp(camera_pit_center, _camera_pit_weight)
	target = _clamp_camera_center(target, _camera_room_bounds)
	var center := cave_camera.global_position
	var vertical_speed := camera_fall_speed if falling else camera_vertical_follow_speed
	center.x = lerpf(center.x, target.x, 1.0 - exp(-camera_horizontal_smoothing_speed * delta))
	center.y = lerpf(center.y, target.y, 1.0 - exp(-vertical_speed * delta))
	cave_camera.global_position = _clamp_camera_center(center, camera_world_bounds)
	cave_camera.force_update_scroll()


func get_arena_camera_zoom() -> float:
	var viewport_size := get_viewport_rect().size
	var framed_size := camera_arena_room.size + Vector2(80.0, 80.0)
	return minf(camera_arena_zoom, minf(viewport_size.x / framed_size.x, viewport_size.y / framed_size.y))


func _select_camera_room(player_position: Vector2) -> Rect2:
	# A small exit margin avoids room changes flickering at the arena doorway.
	var arena_bounds := camera_arena_room
	if camera_room == &"optional_arena":
		arena_bounds = arena_bounds.grow(48.0)
	if arena_bounds.has_point(player_position):
		camera_room = &"optional_arena"
		return camera_arena_view
	if camera_deep_room.has_point(player_position):
		camera_room = &"deep_chambers"
		return camera_deep_room
	if camera_left_room.has_point(player_position):
		camera_room = &"left_chamber"
		return camera_left_room
	if camera_tunnel_room.has_point(player_position):
		camera_room = &"lower_tunnel"
		return camera_tunnel_room
	camera_room = &"upper_passage"
	return Rect2(-6528, -119, 11788, 2859)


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
