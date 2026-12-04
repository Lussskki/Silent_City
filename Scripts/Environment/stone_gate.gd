extends Node2D

## Stone gate column: starts raised and blocks the way. When the player is close and
## presses F / Triangle (lift_descend), it shakes and grinds down into the ground (or back
## up again) with dust, rumble, camera shake and pad vibration, ending with a thump.
## It can be used any number of times. It never rises while the player stands on it.
## (Story hooks later: open_gate() / close_gate() / toggle_gate(), signals below.)

signal gate_opened
signal gate_closed

@export var parts: Array[NodePath] = []
@export var lower_distance := 256.0
@export var shake_time := 0.6
@export var lower_time := 2.2
@export var interact_distance := 230.0
@export var prompt_text := "[F / △] Open"
@export var close_prompt_text := "[F / △] Close"
## Player must be at least this far (x) from the column for it to rise.
@export var clear_distance := 60.0
@export var rumble_sound: AudioStream

var opened := false
var _moving := false
var _down := 0.0
var _nodes: Array[Node2D] = []
var _start: Array[Vector2] = []
var _prompt: Label
var _dust: CPUParticles2D
var _rumble: AudioStreamPlayer2D
var _rumble_timer := 0.0
var _camera: Camera2D
var _camera_rest_offset := Vector2.ZERO


func _ready() -> void:
	for path in parts:
		var node := get_node_or_null(path) as Node2D
		if node != null:
			_nodes.append(node)
			_start.append(node.position)
	_build_prompt()
	_build_dust()
	_rumble = AudioStreamPlayer2D.new()
	_rumble.name = "Rumble"
	_rumble.stream = rumble_sound
	_rumble.volume_db = -4.0
	_rumble.max_distance = 1400.0
	add_child(_rumble)


func _physics_process(delta: float) -> void:
	if _moving:
		_prompt.visible = false
		return
	var player := _local_player()
	var near := (
		player != null
		and player.is_on_floor()
		and player.global_position.distance_to(global_position) <= interact_distance
	)
	if near and opened and absf(player.global_position.x - global_position.x) < clear_distance:
		near = false # Standing on the lowered column: it must not rise under the player.
	_prompt.text = close_prompt_text if opened else prompt_text
	_prompt.visible = near
	if near and Input.is_action_just_pressed("lift_descend"):
		toggle_gate()


func toggle_gate() -> void:
	if opened:
		close_gate()
	else:
		open_gate()


func open_gate() -> void:
	if opened or _moving:
		return
	await _move_gate(lower_distance)
	opened = true
	gate_opened.emit()


func close_gate() -> void:
	if not opened or _moving:
		return
	await _move_gate(0.0)
	opened = false
	gate_closed.emit()


func _move_gate(target_down: float) -> void:
	var from_down := _down
	_moving = true
	_prompt.visible = false
	var player := _local_player()
	_camera = player.get_node_or_null("Camera2D") as Camera2D if player != null else null
	if _camera != null:
		_camera_rest_offset = _camera.offset
	# 1) Warning shake: the stones rattle in place.
	_dust.amount = 10
	_dust.restart()
	_vibrate(0.25, 0.1, shake_time)
	var t := 0.0
	while t < shake_time:
		var delta := get_physics_process_delta_time()
		t += delta
		var k := t / shake_time
		_apply(from_down, Vector2(sin(t * 70.0) * 3.0 * k, 0.0))
		_shake_camera(2.0 * k)
		_tick_rumble(delta, 0.8)
		await get_tree().physics_frame
	# 2) Grinding down into the ground (or back up).
	_dust.amount = 28
	_dust.emitting = true
	_dust.one_shot = false
	_vibrate(0.35, 0.2, lower_time)
	t = 0.0
	while t < lower_time:
		var delta := get_physics_process_delta_time()
		t += delta
		var p := clampf(t / lower_time, 0.0, 1.0)
		var eased := p * p * (3.0 - 2.0 * p)
		var jitter := Vector2(sin(t * 55.0) * 2.0, sin(t * 83.0) * 1.5)
		_apply(lerpf(from_down, target_down, eased), jitter)
		_shake_camera(3.0)
		_tick_rumble(delta, 0.6)
		await get_tree().physics_frame
	# 3) Thump at the end of the travel.
	_apply(target_down, Vector2.ZERO)
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 40
	_dust.restart()
	_vibrate(0.9, 0.6, 0.25)
	_play_rumble(0.45)
	t = 0.0
	while t < 0.35:
		t += get_physics_process_delta_time()
		_shake_camera(8.0 * (1.0 - t / 0.35))
		await get_tree().physics_frame
	if _camera != null:
		_camera.offset = _camera_rest_offset
	_moving = false


func _apply(down: float, jitter: Vector2) -> void:
	_down = down
	for index in _nodes.size():
		_nodes[index].position = _start[index] + Vector2(0.0, down) + jitter


func _shake_camera(amount: float) -> void:
	if _camera != null:
		_camera.offset = _camera_rest_offset + Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


func _tick_rumble(delta: float, pitch: float) -> void:
	_rumble_timer -= delta
	if _rumble_timer <= 0.0:
		_rumble_timer = 0.22
		_play_rumble(pitch + randf_range(-0.05, 0.05))


func _play_rumble(pitch: float) -> void:
	if _rumble.stream == null:
		return
	_rumble.pitch_scale = pitch
	_rumble.play()


func _vibrate(weak: float, strong: float, duration: float) -> void:
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, weak, strong, duration)


func _local_player() -> CharacterBody2D:
	for body in get_tree().get_nodes_in_group("Player"):
		if body is CharacterBody2D and body.get("local_player") != false:
			return body
	return null


func _build_prompt() -> void:
	_prompt = Label.new()
	_prompt.text = prompt_text
	_prompt.position = Vector2(-150, -170)
	_prompt.size = Vector2(300, 40)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_font_size_override("font_size", 14)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_prompt.add_theme_constant_override("outline_size", 4)
	_prompt.z_index = 100
	_prompt.visible = false
	add_child(_prompt)


func _build_dust() -> void:
	_dust = CPUParticles2D.new()
	_dust.name = "GateDust"
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 28
	_dust.lifetime = 0.9
	_dust.explosiveness = 0.6
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = Vector2(40, 4)
	_dust.direction = Vector2(0, -1)
	_dust.spread = 70.0
	_dust.initial_velocity_min = 30.0
	_dust.initial_velocity_max = 90.0
	_dust.gravity = Vector2(0, 140)
	_dust.scale_amount_min = 3.0
	_dust.scale_amount_max = 7.0
	_dust.color = Color(0.62, 0.58, 0.55, 0.6)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0))
	_dust.color_ramp = fade
	_dust.z_index = 5
	add_child(_dust)
