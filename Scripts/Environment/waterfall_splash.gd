extends AnimatedSprite2D

## Throws water droplets off the local player's head while they stand in this
## waterfall's stream. Attach to a "pour" waterfall AnimatedSprite2D.

# Opaque core of BrokenWallWaterShader's stream, as a fraction of frame width.
const STREAM_HALF_WIDTH := 0.075

@export var splash_color := Color(0.74, 0.9, 1.0, 0.9)

var _splash: CPUParticles2D
var _player: Node2D


func _ready() -> void:
	_splash = CPUParticles2D.new()
	_splash.name = "HeadSplash"
	_splash.top_level = true
	_splash.z_index = 11
	# Absolute, so splashes on background falls (z -89) still draw in front of the rock.
	_splash.z_as_relative = false
	_splash.emitting = false
	_splash.amount = 44
	_splash.lifetime = 0.55
	_splash.local_coords = false
	_splash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_splash.emission_rect_extents = Vector2(16.0, 3.0)
	_splash.direction = Vector2.UP
	_splash.spread = 80.0
	_splash.initial_velocity_min = 60.0
	_splash.initial_velocity_max = 180.0
	_splash.gravity = Vector2(0.0, 560.0)
	_splash.scale_amount_min = 2.0
	_splash.scale_amount_max = 4.0
	_splash.color = splash_color
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_splash.color_ramp = fade
	add_child(_splash)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("LocalPlayer") as Node2D
		if _player == null:
			_splash.emitting = false
			return
	var head := _player_head(_player)
	var under := _in_stream(head)
	if under:
		_splash.global_position = head
	_splash.emitting = under


func _in_stream(point: Vector2) -> bool:
	var texture := sprite_frames.get_frame_texture(animation, frame)
	if texture == null:
		return false
	var size := texture.get_size() * global_scale.abs()
	var center := global_position
	return (
		absf(point.x - center.x) <= size.x * STREAM_HALF_WIDTH
		and point.y >= center.y - size.y * 0.5
		and point.y <= center.y + size.y * 0.5
	)


func _player_head(player: Node2D) -> Vector2:
	var body := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if body == null or body.sprite_frames == null:
		return player.global_position
	var texture := body.sprite_frames.get_frame_texture(body.animation, body.frame)
	if texture == null:
		return player.global_position
	var height := texture.get_size().y * absf(body.global_scale.y)
	var top := body.global_position.y + body.offset.y * absf(body.global_scale.y)
	if body.centered:
		top -= height * 0.5
	# Frames carry some transparent headroom above the golem's head.
	return Vector2(player.global_position.x, top + height * 0.2)
