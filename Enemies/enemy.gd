extends CharacterBody2D

@export var max_life: int = 100
@export var move_speed := 185.0
@export var chase_distance := 520.0
# Keep melee enemies far enough away that the larger golem sprite does not
# completely cover them while their lower z-index is doing its job.
@export var attack_distance := 145.0
@export var attack_vertical_tolerance := 95.0
@export var robot_shock_distance := 260.0
@export var attack_damage: int = 10
@export var attack_cooldown := 1.0
@export var robot_shock_bonus_damage := 3
@export var hurt_cooldown := 0.35
@export var knockback_time := 0.22
@export var coin_power_value := 10
@export var patrol_min_x := 0.0
@export var patrol_max_x := 0.0
@export var sight_vertical_tolerance := 120.0
@export var random_character := true
@export var character_name := ""
@export var sprite_ground_offset := 24.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var health_bar: ProgressBar = $HealthBar

const CHARACTER_NAMES := [
	"SkeletonWhite",
	"SkeletonYellow"
]

const HEALTH_BAR_WIDTH := 68.0
const HEALTH_BAR_HEIGHT := 10.0
const HEALTH_BAR_GAP := 6.0
const SPRITE_VISIBLE_TOP_PADDING := 20.0
const COIN_SCENE := preload("res://Scenes/Coin.tscn")
const SKELETON_SOUNDS := {
	"idle": "res://Resources/character_voices/skeleton_idle.wav",
	"step": "res://Resources/character_voices/skeleton_step.wav",
	"attack": "res://Resources/character_voices/skeleton_attack.wav",
	"hit": "res://Resources/character_voices/skeleton_hit.wav",
	"death": "res://Resources/character_voices/skeleton_death.wav",
}
const ENEMY_SOUND_VOLUME_DB := -2.0
const STEP_SOUND_INTERVAL := 0.4
const IDLE_SOUND_MIN_TIME := 4.0
const IDLE_SOUND_MAX_TIME := 9.0
const ROBOT_SHOCK_FRAME_PATHS := [
	"res://Sprites/Powers/RobotShock/robot_shock_1.png",
	"res://Sprites/Powers/RobotShock/robot_shock_2.png",
	"res://Sprites/Powers/RobotShock/robot_shock_3.png",
	"res://Sprites/Powers/RobotShock/robot_shock_4.png"
]
const CHARACTER_PROFILES := {
	"SkeletonWhite": {
		"pose_dir": "res://Characters/Skeletons/Skeleton_Sword/Skeleton_White/Skeleton_Without_VFX",
		"prefix": "Skeleton_01_White",
		"scale": Vector2(1.7, 1.7),
		"ground_offset": 4.0,
		"health_top_padding": 5.0
	},
	"SkeletonYellow": {
		"pose_dir": "res://Characters/Skeletons/Skeleton_Sword/Skeleton_Yellow/Skeleton_Without_VFX",
		"prefix": "Skeleton_01_Yellow",
		"scale": Vector2(1.7, 1.7),
		"ground_offset": 4.0,
		"health_top_padding": 5.0
	}
}

const SKELETON_FRAME_SIZE := Vector2i(96, 64)

var life: int = 100
var player: Node2D
var attack_timer := 0.0
var hurt_timer := 0.0
var dead := false
var character_key := ""
var idle_textures: Array[Texture2D] = []
var walk_textures: Array[Texture2D] = []
var attack_textures: Array[Texture2D] = []
var hurt_textures: Array[Texture2D] = []
var die_textures: Array[Texture2D] = []
var attack_started_ms := 0
var hurt_started_ms := 0
var health_top_padding := SPRITE_VISIBLE_TOP_PADDING
var flip_direction := false
var network_sync_timer := 0.0
var remote_target_position := Vector2.ZERO
var remote_target_velocity := Vector2.ZERO
var remote_state_age := 0.0
var current_pose := "idle"
var patrol_direction := 1.0
var knockback_timer := 0.0
var voice_audio: AudioStreamPlayer2D
var step_audio: AudioStreamPlayer2D
var sound_streams: Dictionary = {}
var step_sound_timer := 0.0
var idle_sound_timer := 0.0

func _ready() -> void:
	add_to_group("Enemy")
	add_to_group("enemy")
	life = max_life
	if is_zero_approx(patrol_min_x) and is_zero_approx(patrol_max_x):
		patrol_min_x = global_position.x - 120.0
		patrol_max_x = global_position.x + 120.0
	_setup_random_character()
	_setup_skeleton_sounds()
	_find_player()
	_update_health_bar()
	remote_target_position = global_position


# ბრძოლა დისტანციაზეა (range-based), ამიტომ მოთამაშესა და მტერს ფიზიკურად
# არ უნდა ეჯახებოდნენ — თორემ მტრის collision სხეული მოთამაშეს ვერ ატანს ახლოს.
func _ignore_player_collisions() -> void:
	for candidate in get_tree().get_nodes_in_group("Player"):
		if candidate is PhysicsBody2D:
			add_collision_exception_with(candidate)
			candidate.add_collision_exception_with(self)


func _physics_process(delta: float) -> void:
	if dead:
		return

	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		_update_remote_network_motion(delta)
		return

	attack_timer = max(attack_timer - delta, 0.0)
	hurt_timer = max(hurt_timer - delta, 0.0)
	knockback_timer = max(knockback_timer - delta, 0.0)

	_find_player()

	if not is_on_floor():
		velocity += get_gravity() * delta

	if knockback_timer > 0.0:
		move_and_slide()
		_send_network_state(delta)
		return

	if player:
		var enemy_position := get_hit_position()
		var player_position := _get_player_hit_position()
		var distance := enemy_position.distance_to(player_position)
		var direction: float = sign(player_position.x - enemy_position.x)
		var player_in_attack_range := _is_player_in_attack_range()

		if _can_see_player(distance, player_position) and not player_in_attack_range:
			_walk(direction, move_speed, delta)
		else:
			_patrol(delta)

		if player_in_attack_range:
			_try_attack_player()
	else:
		_patrol(delta)

	_update_skeleton_sounds(delta)
	move_and_slide()
	_send_network_state(delta)


func take_damage(amount: int) -> void:
	if dead:
		return

	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		rpc_id(1, "network_take_damage", amount)
		return

	life = max(life - amount, 0)
	_update_health_bar()
	_show_hurt_pose()
	modulate = Color(1.0, 0.45, 0.45)

	if life <= 0:
		_die()
		return

	_play_skeleton_sound("hit")
	await get_tree().create_timer(0.12).timeout
	if not dead:
		modulate = Color.WHITE


func take_kick(amount: int, knockback: Vector2) -> void:
	if dead:
		return

	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		rpc_id(1, "network_take_kick", amount, knockback)
		return

	take_damage(amount)
	apply_knockback(knockback)


func apply_knockback(force: Vector2) -> void:
	if dead:
		return

	velocity = force
	knockback_timer = knockback_time
	if not is_zero_approx(force.x):
		flip_direction = force.x > 0.0
		sprite.flip_h = flip_direction
	_show_hurt_pose()


func get_hit_position() -> Vector2:
	return sprite.global_position


@rpc("any_peer", "reliable")
func network_take_damage(amount: int) -> void:
	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		return
	take_damage(amount)


@rpc("any_peer", "reliable")
func network_take_kick(amount: int, knockback: Vector2) -> void:
	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		return
	take_damage(amount)
	apply_knockback(knockback)


func _find_player() -> void:
	var closest_player: Node2D
	var closest_distance := INF
	for candidate in get_tree().get_nodes_in_group("Player"):
		if not candidate is Node2D:
			continue
		if candidate is CanvasItem and not candidate.visible:
			continue
		if candidate.get("dead") == true:
			continue

		var candidate_position: Vector2 = candidate.global_position
		if candidate.has_method("get_hit_position"):
			candidate_position = candidate.get_hit_position()

		var distance := get_hit_position().distance_to(candidate_position)
		if distance < closest_distance:
			closest_distance = distance
			closest_player = candidate

	player = closest_player


func _try_attack_player() -> void:
	if attack_timer > 0.0:
		return
	if not player:
		return
	if not _is_player_in_attack_range():
		return

	attack_timer = attack_cooldown
	_show_attack_pose()
	_play_skeleton_sound("attack")
	if _is_robot():
		_shock_player(player)
	else:
		_damage_player(player, attack_damage)


func _damage_player(target: Node, amount: int) -> void:
	if not target or not target.has_method("take_damage"):
		return

	var api := get_multiplayer()
	if api and api.has_multiplayer_peer():
		var target_peer_id := int(target.get("network_player_id"))
		if target_peer_id != api.get_unique_id() and target_peer_id in api.get_peers() and target.has_method("network_take_damage"):
			target.rpc_id(target_peer_id, "network_take_damage", amount)
			return

	target.take_damage(amount)


func _shock_player(target: Node) -> void:
	_damage_player(target, attack_damage + robot_shock_bonus_damage)
	if target is Node2D:
		_play_shock_visual(target as Node2D)
	if not target is CanvasItem:
		return

	var shocked_target := target as CanvasItem
	shocked_target.modulate = Color(0.45, 0.9, 1.0)
	get_tree().create_timer(0.18).timeout.connect(func():
		if is_instance_valid(shocked_target) and not shocked_target.get("dead") == true:
			shocked_target.modulate = Color.WHITE
	)


func _play_shock_visual(target: Node2D) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return

	var origin := get_hit_position()
	var target_position := target.global_position
	if target.has_method("get_hit_position"):
		target_position = target.get_hit_position()

	var shock := Node2D.new()
	shock.name = "RobotShock"
	shock.global_position = origin
	shock.z_index = 95
	scene.add_child(shock)

	var local_target := target_position - origin
	var shock_sprite := _make_robot_shock_animation()
	if shock_sprite:
		shock_sprite.position = local_target * 0.5
		shock_sprite.rotation = local_target.angle()
		shock_sprite.scale = Vector2(max(local_target.length() / 256.0, 0.4), 1.25)
		shock.add_child(shock_sprite)
		shock_sprite.play("shock")

	var bolt := Line2D.new()
	bolt.default_color = Color(0.05, 0.85, 1.0, 1.0)
	bolt.width = 14.0
	bolt.joint_mode = Line2D.LINE_JOINT_ROUND
	bolt.begin_cap_mode = Line2D.LINE_CAP_ROUND
	bolt.end_cap_mode = Line2D.LINE_CAP_ROUND
	bolt.points = _shock_points(Vector2.ZERO, local_target, 24.0)
	shock.add_child(bolt)

	var core := Line2D.new()
	core.default_color = Color(0.9, 1.0, 1.0, 1.0)
	core.width = 6.0
	core.joint_mode = Line2D.LINE_JOINT_ROUND
	core.begin_cap_mode = Line2D.LINE_CAP_ROUND
	core.end_cap_mode = Line2D.LINE_CAP_ROUND
	core.points = bolt.points
	shock.add_child(core)

	var branch := Line2D.new()
	branch.default_color = Color(0.35, 0.95, 1.0, 0.9)
	branch.width = 5.0
	branch.joint_mode = Line2D.LINE_JOINT_ROUND
	branch.begin_cap_mode = Line2D.LINE_CAP_ROUND
	branch.end_cap_mode = Line2D.LINE_CAP_ROUND
	branch.points = _shock_points(Vector2.ZERO, local_target, -34.0)
	shock.add_child(branch)

	var pulse := Line2D.new()
	pulse.default_color = Color(0.25, 0.95, 1.0, 1.0)
	pulse.width = 7.0
	pulse.closed = true
	pulse.points = _circle_points(local_target, 34.0, 24)
	shock.add_child(pulse)

	var tween := create_tween()
	tween.set_parallel(true)
	if shock_sprite:
		tween.tween_property(shock_sprite, "modulate:a", 0.0, 0.42)
	tween.tween_property(bolt, "default_color:a", 0.0, 0.42)
	tween.tween_property(core, "default_color:a", 0.0, 0.42)
	tween.tween_property(branch, "default_color:a", 0.0, 0.42)
	tween.tween_property(pulse, "default_color:a", 0.0, 0.42)
	tween.tween_property(pulse, "scale", Vector2(1.9, 1.9), 0.42)
	tween.chain().tween_callback(shock.queue_free)


func _make_robot_shock_animation() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.add_animation("shock")
	frames.set_animation_loop("shock", false)
	frames.set_animation_speed("shock", 18.0)

	for frame_path in ROBOT_SHOCK_FRAME_PATHS:
		var frame_texture := load(frame_path) as Texture2D
		if frame_texture:
			frames.add_frame("shock", frame_texture)

	if frames.get_frame_count("shock") == 0:
		return null

	var shock_sprite := AnimatedSprite2D.new()
	shock_sprite.sprite_frames = frames
	shock_sprite.animation = "shock"
	shock_sprite.centered = true
	shock_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	return shock_sprite


func _shock_points(origin: Vector2, target_position: Vector2, amplitude: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var direction := target_position - origin
	var normal := Vector2(-direction.y, direction.x).normalized()
	var segments := 7
	for index in range(segments + 1):
		var ratio := float(index) / float(segments)
		var point := origin.lerp(target_position, ratio)
		if index > 0 and index < segments:
			var offset := amplitude if index % 2 == 0 else -amplitude
			point += normal * offset
		points.append(point)
	return points


func _circle_points(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in segments:
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


func _try_take_player_hit(distance: float) -> void:
	if hurt_timer > 0.0:
		return
	if not player or not player.has_method("is_attacking_enemy"):
		return
	if distance > attack_distance + 45.0:
		return
	if not player.is_attacking_enemy():
		return

	hurt_timer = hurt_cooldown
	var damage := 25
	if player.has_method("get_attack_damage"):
		damage = int(player.get_attack_damage())
	take_damage(damage)


func _get_player_hit_position() -> Vector2:
	if player and player.has_method("get_hit_position"):
		return player.get_hit_position()
	if player:
		return player.global_position
	return global_position


func _is_player_in_attack_range() -> bool:
	var hit_offset := _get_player_hit_position() - get_hit_position()
	if _is_robot():
		return abs(hit_offset.x) <= robot_shock_distance and abs(hit_offset.y) <= attack_vertical_tolerance
	return abs(hit_offset.x) <= attack_distance and abs(hit_offset.y) <= attack_vertical_tolerance


func _can_see_player(distance: float, player_position: Vector2) -> bool:
	if distance > chase_distance:
		return false
	if abs(player_position.y - get_hit_position().y) > sight_vertical_tolerance:
		return false
	return player_position.x >= patrol_min_x - 80.0 and player_position.x <= patrol_max_x + 80.0


func _patrol(delta: float) -> void:
	_walk(patrol_direction, move_speed * 0.55, delta)


func _walk(direction: float, speed: float, delta: float) -> void:
	if is_zero_approx(direction):
		velocity.x = move_toward(velocity.x, 0.0, speed)
		_show_idle_pose()
		return

	var next_x := global_position.x + direction * speed * delta
	if next_x <= patrol_min_x:
		direction = 1.0
		patrol_direction = 1.0
	elif next_x >= patrol_max_x:
		direction = -1.0
		patrol_direction = -1.0
	else:
		patrol_direction = direction

	velocity.x = direction * speed
	flip_direction = direction < 0
	sprite.flip_h = flip_direction
	_show_walk_pose()


func _update_health_bar() -> void:
	health_bar.max_value = max_life
	health_bar.value = life
	_align_health_bar()


func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	current_pose = "dead"
	_play_skeleton_death_sound()
	modulate = Color(0.65, 0.65, 0.65, 1.0)
	_drop_coins()
	if _is_network_server():
		rpc("_network_enemy_died")
	for frame in die_textures:
		if not is_instance_valid(self):
			return
		sprite.texture = frame
		_align_sprite_to_ground()
		await get_tree().create_timer(0.045).timeout
	queue_free()


func _setup_skeleton_sounds() -> void:
	if _is_robot():
		return
	for key: String in SKELETON_SOUNDS:
		var path: String = SKELETON_SOUNDS[key]
		if ResourceLoader.exists(path):
			sound_streams[key] = load(path) as AudioStream
	voice_audio = AudioStreamPlayer2D.new()
	voice_audio.name = "VoiceAudio"
	voice_audio.volume_db = ENEMY_SOUND_VOLUME_DB
	add_child(voice_audio)
	step_audio = AudioStreamPlayer2D.new()
	step_audio.name = "StepAudio"
	step_audio.volume_db = ENEMY_SOUND_VOLUME_DB
	add_child(step_audio)
	idle_sound_timer = randf_range(IDLE_SOUND_MIN_TIME, IDLE_SOUND_MAX_TIME)


func _play_skeleton_sound(key: String) -> void:
	var stream := sound_streams.get(key) as AudioStream
	var player_node: AudioStreamPlayer2D = step_audio if key == "step" else voice_audio
	if stream == null or player_node == null:
		return
	player_node.stop()
	player_node.stream = stream
	player_node.play()


func _update_skeleton_sounds(delta: float) -> void:
	if sound_streams.is_empty():
		return
	idle_sound_timer -= delta
	if idle_sound_timer <= 0.0:
		idle_sound_timer = randf_range(IDLE_SOUND_MIN_TIME, IDLE_SOUND_MAX_TIME)
		if not voice_audio.playing:
			_play_skeleton_sound("idle")
	if current_pose != "walk" or not is_on_floor() or absf(velocity.x) <= 10.0:
		step_sound_timer = 0.0
		return
	step_sound_timer -= delta
	if step_sound_timer <= 0.0:
		step_sound_timer = STEP_SOUND_INTERVAL
		_play_skeleton_sound("step")


# The enemy is freed right after its death frames, so the death sound gets its own node.
func _play_skeleton_death_sound() -> void:
	var stream := sound_streams.get("death") as AudioStream
	var parent := get_parent()
	if stream == null or parent == null:
		return
	var player_node := AudioStreamPlayer2D.new()
	player_node.stream = stream
	player_node.volume_db = ENEMY_SOUND_VOLUME_DB
	parent.add_child(player_node)
	player_node.global_position = global_position
	player_node.finished.connect(player_node.queue_free)
	player_node.play()


func _drop_coins() -> void:
	var api := get_multiplayer()
	if api and api.has_multiplayer_peer() and not api.is_server():
		return

	# Every killed enemy always drops one coin.
	var coin := COIN_SCENE.instantiate() as Node2D
	if not coin:
		return

	coin.set("power_value", coin_power_value)
	coin.global_position = get_hit_position() + Vector2(randf_range(-14.0, 14.0), 14.0)
	coin.set("ground_y", global_position.y - 42.0)
	coin.set("launch_velocity", Vector2(randf_range(-90.0, 90.0), randf_range(-230.0, -160.0)))

	var scene := get_tree().current_scene
	if not scene:
		coin.queue_free()
		return

	scene.add_child(coin)


func _setup_random_character() -> void:
	var names := CHARACTER_NAMES
	character_key = character_name
	if random_character or character_key.is_empty():
		character_key = names.pick_random()
	if not CHARACTER_PROFILES.has(character_key):
		character_key = "SkeletonWhite"

	var profile: Dictionary = CHARACTER_PROFILES[character_key]
	var prefix: String = profile["prefix"]
	var pose_dir: String = profile["pose_dir"]
	sprite.scale = profile["scale"]
	sprite_ground_offset = float(profile["ground_offset"])
	health_top_padding = float(profile["health_top_padding"])

	idle_textures = _load_skeleton_animation(pose_dir, prefix, "Idle")
	walk_textures = _load_skeleton_animation(pose_dir, prefix, "Walk")
	attack_textures = _load_skeleton_animation(pose_dir, prefix, "Attack1")
	hurt_textures = _load_skeleton_animation(pose_dir, prefix, "Hurt")
	die_textures = _load_skeleton_animation(pose_dir, prefix, "Die")

	if not idle_textures.is_empty():
		sprite.texture = idle_textures[0]
		_align_sprite_to_ground()


func _show_idle_pose() -> void:
	if attack_timer > attack_cooldown - 0.18:
		_set_animation_frame(attack_textures, attack_started_ms, 55, false)
		return
	if hurt_timer > 0.0:
		_set_animation_frame(hurt_textures, hurt_started_ms, 65, false)
		return
	current_pose = "idle"
	_set_animation_frame(idle_textures, 0, 120)


func _show_walk_pose() -> void:
	if attack_timer > attack_cooldown - 0.18:
		_set_animation_frame(attack_textures, attack_started_ms, 55, false)
		return
	if hurt_timer > 0.0:
		_set_animation_frame(hurt_textures, hurt_started_ms, 65, false)
		return
	if walk_textures.is_empty():
		return

	current_pose = "walk"
	# Keep footsteps visually synchronized with the configured difficulty speed.
	var frame_time_ms := maxi(int(round(26000.0 / move_speed)), 70)
	_set_animation_frame(walk_textures, 0, frame_time_ms)


func _show_attack_pose() -> void:
	current_pose = "attack"
	attack_started_ms = Time.get_ticks_msec()
	_set_animation_frame(attack_textures, attack_started_ms, 55)


func _show_hurt_pose() -> void:
	current_pose = "hurt"
	hurt_started_ms = Time.get_ticks_msec()
	_set_animation_frame(hurt_textures, hurt_started_ms, 65, false)


func _set_animation_frame(textures: Array[Texture2D], started_ms: int, frame_time_ms: int, loop := true) -> void:
	if textures.is_empty():
		return
	var elapsed := Time.get_ticks_msec() - started_ms if started_ms > 0 else Time.get_ticks_msec()
	var frame_index := int(elapsed / maxi(frame_time_ms, 1))
	if loop:
		frame_index %= textures.size()
	else:
		frame_index = mini(frame_index, textures.size() - 1)
	if sprite.texture != textures[frame_index]:
		sprite.texture = textures[frame_index]
		_align_sprite_to_ground()


func _align_sprite_to_ground() -> void:
	if not sprite.texture:
		return

	var texture_height := float(sprite.texture.get_height())
	sprite.position.y = sprite_ground_offset - (texture_height * abs(sprite.scale.y) * 0.5)
	_align_health_bar()


func _align_health_bar() -> void:
	if not sprite or not sprite.texture or not health_bar:
		return

	var sprite_top: float = sprite.position.y - (float(sprite.texture.get_height()) * 0.5 - health_top_padding) * abs(sprite.scale.y)
	health_bar.offset_left = -HEALTH_BAR_WIDTH * 0.5
	health_bar.offset_right = HEALTH_BAR_WIDTH * 0.5
	health_bar.offset_bottom = sprite_top - HEALTH_BAR_GAP
	health_bar.offset_top = health_bar.offset_bottom - HEALTH_BAR_HEIGHT


func _load_skeleton_animation(pose_dir: String, prefix: String, animation_name: String) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	var sheet := load("%s/%s_%s.png" % [pose_dir, prefix, animation_name]) as Texture2D
	if not sheet:
		return frames
	var frame_count: int = sheet.get_width() / SKELETON_FRAME_SIZE.x
	for frame_index in frame_count:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(frame_index * SKELETON_FRAME_SIZE.x, 0, SKELETON_FRAME_SIZE.x, SKELETON_FRAME_SIZE.y)
		frames.append(frame)
	return frames


func _is_robot() -> bool:
	return character_key == "Robot"


func _send_network_state(delta: float) -> void:
	if not _is_network_server():
		return

	network_sync_timer -= delta
	if network_sync_timer > 0.0:
		return

	network_sync_timer = 0.1
	rpc("_receive_network_state", global_position, velocity, sprite.flip_h, life, current_pose)


@rpc("authority", "unreliable_ordered")
func _receive_network_state(remote_position: Vector2, remote_velocity: Vector2, remote_flip_h: bool, remote_life: int, remote_pose: String) -> void:
	var api := get_multiplayer()
	if not api or not api.has_multiplayer_peer() or api.is_server():
		return

	remote_target_position = remote_position
	remote_target_velocity = remote_velocity
	remote_state_age = 0.0
	velocity = remote_velocity
	sprite.flip_h = remote_flip_h
	life = remote_life
	current_pose = remote_pose
	_update_health_bar()
	_apply_pose(remote_pose)


func _update_remote_network_motion(delta: float) -> void:
	remote_state_age = min(remote_state_age + delta, 0.18)
	var predicted_position := remote_target_position + remote_target_velocity * remote_state_age
	if global_position.distance_to(predicted_position) > 120.0:
		global_position = predicted_position
		return
	var smoothing := 1.0 - exp(-18.0 * delta)
	global_position = global_position.lerp(predicted_position, smoothing)


@rpc("authority", "reliable")
func _network_enemy_died() -> void:
	if _is_network_server():
		return
	queue_free()


func _apply_pose(pose: String) -> void:
	match pose:
		"walk":
			_show_walk_pose()
		"attack":
			_show_attack_pose()
		"hurt":
			_show_hurt_pose()
		"dead":
			modulate = Color(0.35, 0.35, 0.35, 0.75)
		_:
			_show_idle_pose()


func _is_network_server() -> bool:
	var api := get_multiplayer()
	return api and api.has_multiplayer_peer() and api.is_server()
