extends CharacterBody2D

const EnemyHealthBarScript := preload("res://Scripts/Enemies/enemy_health_bar.gd")

signal defeated(enemy: Node)
signal emergence_finished(enemy: Node)

enum State {
	DORMANT,
	EMERGING,
	IDLE,
	CHASE,
	WINDUP,
	ATTACK,
	RECOVERY,
	HURT,
	DYING,
	DEAD,
}

const ANIMATION_FOLDERS := {
	"dying": "Dying",
	"falling_down": "Falling Down",
	"hurt": "Hurt",
	"idle": "Idle",
	"idle_blinking": "Idle Blinking",
	"jump_loop": "Jump Loop",
	"jump_start": "Jump Start",
	"kicking": "Kicking",
	"run_slashing": "Run Slashing",
	"run_throwing": "Run Throwing",
	"running": "Running",
	"slashing": "Slashing",
	"slashing_in_air": "Slashing in The Air",
	"sliding": "Sliding",
	"throwing": "Throwing",
	"throwing_in_air": "Throwing in The Air",
	"walking": "Walking",
}

const NON_LOOPING_ANIMATIONS := [
	"dying", "falling_down", "hurt", "jump_start", "kicking",
	"run_slashing", "run_throwing", "slashing", "slashing_in_air",
	"sliding", "throwing", "throwing_in_air",
]

const SOURCE_ROOTS := {
	"zombie": "res://Resources/Second_prompt/zombies, skeletons/Zombie_Villager_2/PNG/PNG Sequences",
	"skeleton": "res://Resources/Second_prompt/zombies, skeletons/Skeleton_Warrior_1/PNG/PNG Sequences",
	"skeleton_crusader": "res://Characters/Skeleton_crusider/Skeleton_Crusader_1/PNG/PNG Sequences",
	"minotaur": "res://Characters/Minotaurs/Minotaur_1/PNG/PNG Sequences",
	"skeleton_soldier": "res://Characters/Skeleton_crusider/Skeleton_Crusader_2/PNG/PNG Sequences",
	"minotaur_brute": "res://Characters/Minotaurs/Minotaur_2/PNG/PNG Sequences",
}

const SOUND_DIR := "res://Resources/character_voices/"
const ENEMY_SOUNDS := {
	"skeleton": {
		"idle": ["skeleton_idle"], "step": ["skeleton_step"], "attack": ["skeleton_attack"],
		"hit": ["skeleton_hit"], "death": ["skeleton_death"],
	},
	"skeleton_soldier": {
		"idle": ["skeleton_idle"], "step": ["skeleton_step"], "attack": ["skeleton_attack"],
		"hit": ["skeleton_hit"], "death": ["skeleton_death"],
	},
	"skeleton_crusader": {
		"idle": ["skeleton_idle"], "step": ["skeleton_step"], "attack": ["skeleton_attack"],
		"hit": ["skeleton_hit"], "death": ["skeleton_death"],
		"slide_start": ["skeleton_crusader_slide_start"], "slide_loop": ["skeleton_crusader_slide_loop"],
	},
	"minotaur": {
		"emerge": ["minotaur_roar"], "idle": ["minotaur_growl", "minotaur_snort"], "attack": ["minotaur_roar"],
		"hit": ["minotaur_hit"], "death": ["minotaur_death"],
	},
	"minotaur_brute": {
		"emerge": ["minotaur_roar"], "idle": ["minotaur_growl", "minotaur_snort"], "attack": ["minotaur_roar"],
		"hit": ["minotaur_hit"], "death": ["minotaur_death"],
	},
}
const ENEMY_SOUND_VOLUME_DB := -2.0
const STEP_SOUND_INTERVAL := 0.4
const IDLE_SOUND_MIN_TIME := 4.0
const IDLE_SOUND_MAX_TIME := 9.0

static var _frames_cache: Dictionary = {}
static var _loaded_animations: Dictionary = {}
static var _next_shared_idle_msec: Dictionary = {}

const SOURCE_FRAME_SIZE := 900.0

@export_enum("zombie", "skeleton", "skeleton_crusader", "minotaur", "skeleton_soldier", "minotaur_brute") var enemy_kind := "zombie"
@export var max_life := 75
@export var move_speed := 95.0
@export var detection_distance := 520.0
@export var attack_distance := 78.0
@export var attack_vertical_tolerance := 85.0
@export var attack_damage := 10
@export var attack_animation := "kicking"
@export var windup_time := 0.58
@export var active_time := 0.16
@export var recovery_time := 0.90
@export var recognition_time := 0.55
@export var emergence_time := 1.0
@export var patrol_half_width := 170.0
@export var sprite_scale := 0.22
@export var low_memory_mode := true
## Frames are downscaled to this width once, then shared by every enemy of the same kind
## (900 px source frames cost ~3 MB each; 256 px costs ~0.26 MB). 0 = full size.
@export var frame_resolution := 256
## false: killing this enemy never ends the level with the HUD "You Win" popup.
@export var counts_for_level_result := true
@export_group("Sounds")
## How far (world px) the enemy can be heard, and how quickly it fades with distance.
@export var sound_max_distance := 2000.0
@export var sound_attenuation := 1.0
@export var step_volume_db := ENEMY_SOUND_VOLUME_DB
@export var idle_sound_min_time := IDLE_SOUND_MIN_TIME
@export var idle_sound_max_time := IDLE_SOUND_MAX_TIME
## Random pitch spread so a group does not repeat the exact same sample.
@export_range(0.0, 0.3) var pitch_variation := 0.0
## Enemies of this kind take turns for idle groans instead of groaning together.
@export var share_idle_cooldown := false
@export_group("")

var life := 0
var dead := false
var state := State.DORMANT
var state_time := 0.0
var spawn_x := 0.0
var player: Node2D
var damage_applied := false
var registered_with_hud := false
var knockback_velocity := 0.0

var sprite: AnimatedSprite2D
var body_collision: CollisionShape2D
var health_bar: Node2D

var voice_audio: AudioStreamPlayer2D
var step_audio: AudioStreamPlayer2D
var loop_audio: AudioStreamPlayer2D
var _sound_streams: Dictionary = {}
var step_sound_timer := 0.0
var idle_sound_timer := 0.0


func _ready() -> void:
	if _is_kill_remembered():
		# Killed earlier in this run: stays dead after scene changes.
		queue_free()
		return
	_ensure_runtime_nodes()
	_setup_enemy_sounds()
	life = max_life
	spawn_x = global_position.x
	sprite.sprite_frames = _get_lazy_sprite_frames(enemy_kind)
	_play_animation(&"idle")
	_apply_sprite_display_scale()
	sprite.position = Vector2(0.0, -66.0)
	_apply_dormant_state()


func _physics_process(delta: float) -> void:
	if state in [State.DORMANT, State.EMERGING, State.DEAD]:
		return

	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0

	state_time = maxf(state_time - delta, 0.0)
	knockback_velocity = move_toward(knockback_velocity, 0.0, 560.0 * delta)

	match state:
		State.IDLE:
			velocity.x = knockback_velocity
			if state_time <= 0.0:
				_set_state(State.CHASE)
		State.CHASE:
			_update_chase()
		State.WINDUP:
			velocity.x = knockback_velocity
			if state_time <= 0.0:
				_set_state(State.ATTACK)
		State.ATTACK:
			velocity.x = knockback_velocity
			if not damage_applied:
				_try_damage_player()
				damage_applied = true
			if state_time <= 0.0:
				_set_state(State.RECOVERY)
		State.RECOVERY:
			velocity.x = knockback_velocity
			if state_time <= 0.0:
				_set_state(State.CHASE)
		State.HURT:
			velocity.x = knockback_velocity
			if state_time <= 0.0:
				_set_state(State.CHASE)
		State.DYING:
			velocity.x = 0.0
			if state_time <= 0.0:
				_finish_death()

	_update_enemy_sounds(delta, state == State.CHASE and is_on_floor() and absf(velocity.x) > 10.0)
	move_and_slide()


func begin_emergence() -> void:
	if state != State.DORMANT:
		return
	visible = true
	if not registered_with_hud:
		add_to_group("Enemy")
		add_to_group("enemy")
		registered_with_hud = true
	state = State.EMERGING
	body_collision.set_deferred("disabled", true)
	health_bar.visible = false
	_play_animation(&"idle")
	sprite.position = Vector2(0.0, 18.0)
	sprite.modulate = Color(1.0, 1.0, 1.0, 0.18)
	var rise := create_tween()
	rise.set_parallel(true)
	rise.set_trans(Tween.TRANS_QUAD)
	rise.set_ease(Tween.EASE_OUT)
	rise.tween_property(sprite, "position:y", -66.0, emergence_time)
	rise.tween_property(sprite, "modulate:a", 1.0, emergence_time * 0.72)
	rise.chain().tween_callback(_complete_emergence)


func prepare_dormant() -> void:
	if not is_node_ready():
		return
	_apply_dormant_state()


func take_damage(amount: int) -> void:
	if dead or state in [State.DORMANT, State.EMERGING, State.DYING, State.DEAD]:
		return
	life = maxi(life - maxi(amount, 0), 0)
	_update_health_bar()
	if life <= 0:
		_begin_death()
	else:
		_play_enemy_sound("hit")
		_set_state(State.HURT)


func take_kick(amount: int, knockback: Vector2) -> void:
	take_damage(amount)
	if not dead:
		apply_knockback(knockback)


func apply_knockback(force: Vector2) -> void:
	if dead or state in [State.DORMANT, State.EMERGING]:
		return
	knockback_velocity = clampf(force.x, -260.0, 260.0)
	velocity.y = minf(force.y, 0.0)


func get_hit_position() -> Vector2:
	return global_position + Vector2(0.0, -48.0)


func get_animation_library_summary() -> Dictionary:
	var summary := {}
	var root_path := String(SOURCE_ROOTS.get(enemy_kind, SOURCE_ROOTS["zombie"]))
	for animation_name: String in ANIMATION_FOLDERS:
		var folder_name := String(ANIMATION_FOLDERS[animation_name])
		summary[animation_name] = _png_paths(root_path.path_join(folder_name)).size()
	return summary


func get_runtime_loaded_frame_count() -> int:
	var total := 0
	for animation_name in sprite.sprite_frames.get_animation_names():
		total += sprite.sprite_frames.get_frame_count(animation_name)
	return total


func get_runtime_max_texture_width() -> int:
	var maximum_width := 0
	for animation_name in sprite.sprite_frames.get_animation_names():
		for frame_index in sprite.sprite_frames.get_frame_count(animation_name):
			var texture := sprite.sprite_frames.get_frame_texture(animation_name, frame_index)
			if texture != null:
				maximum_width = maxi(maximum_width, texture.get_width())
	return maximum_width


func _ensure_runtime_nodes() -> void:
	sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		sprite = AnimatedSprite2D.new()
		sprite.name = "AnimatedSprite2D"
		sprite.z_index = 9
		add_child(sprite)

	body_collision = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_collision == null:
		body_collision = CollisionShape2D.new()
		body_collision.name = "CollisionShape2D"
		body_collision.position = Vector2(0.0, -45.0)
		var shape := CapsuleShape2D.new()
		shape.radius = 22.0
		shape.height = 90.0
		body_collision.shape = shape
		add_child(body_collision)

	health_bar = get_node_or_null("HealthBar") as Node2D
	if health_bar == null:
		health_bar = EnemyHealthBarScript.new()
		health_bar.name = "HealthBar"
		health_bar.z_index = 20
		health_bar.position = Vector2(0.0, -126.0)
		add_child(health_bar)


func _apply_dormant_state() -> void:
	state = State.DORMANT
	state_time = 0.0
	dead = false
	life = max_life
	velocity = Vector2.ZERO
	knockback_velocity = 0.0
	_stop_slide_sound()
	visible = false
	body_collision.set_deferred("disabled", true)
	health_bar.visible = false
	_update_health_bar()
	if registered_with_hud:
		remove_from_group("Enemy")
		remove_from_group("enemy")
		registered_with_hud = false


func _complete_emergence() -> void:
	if state != State.EMERGING:
		return
	body_collision.set_deferred("disabled", false)
	health_bar.visible = true
	_set_state(State.IDLE)
	_play_enemy_sound("emerge")
	emergence_finished.emit(self)


func _set_state(next_state: State) -> void:
	if dead and next_state != State.DEAD:
		return
	state = next_state
	match state:
		State.IDLE:
			state_time = recognition_time
			_play_animation(&"idle")
		State.CHASE:
			state_time = 0.0
			_play_animation(&"walking")
		State.WINDUP:
			state_time = windup_time
			damage_applied = false
			_play_animation(StringName(attack_animation))
			_play_enemy_sound("attack")
		State.ATTACK:
			state_time = active_time
		State.RECOVERY:
			state_time = recovery_time
			_play_animation(&"idle")
		State.HURT:
			state_time = 0.34
			_play_animation(&"hurt")


func _update_chase() -> void:
	_find_player()
	if player == null:
		_patrol()
		return
	var offset := player.global_position - global_position
	if absf(offset.y) > 140.0 or absf(offset.x) > detection_distance:
		_patrol()
		return
	var direction := signf(offset.x)
	if not is_zero_approx(direction):
		sprite.flip_h = direction < 0.0
	if absf(offset.x) <= attack_distance and absf(offset.y) <= attack_vertical_tolerance:
		velocity.x = knockback_velocity
		_set_state(State.WINDUP)
		return
	velocity.x = direction * move_speed + knockback_velocity
	if sprite.animation != &"walking":
		_play_animation(&"walking")


func _patrol() -> void:
	var left := spawn_x - patrol_half_width
	var right := spawn_x + patrol_half_width
	var direction := -1.0 if global_position.x >= right else 1.0
	if global_position.x > left and global_position.x < right:
		direction = -1.0 if sprite.flip_h else 1.0
	sprite.flip_h = direction < 0.0
	velocity.x = direction * move_speed * 0.45 + knockback_velocity


func _find_player() -> void:
	if is_instance_valid(player) and player.get("dead") != true:
		return
	player = null
	var best_distance := INF
	for candidate in get_tree().get_nodes_in_group("Player"):
		if not candidate is Node2D or candidate.get("dead") == true:
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			player = candidate as Node2D


func _try_damage_player() -> void:
	_find_player()
	if player == null or not player.has_method("take_damage"):
		return
	var offset := player.global_position - global_position
	var facing := -1.0 if sprite.flip_h else 1.0
	if absf(offset.y) > attack_vertical_tolerance:
		return
	if offset.x * facing < -16.0 or offset.x * facing > attack_distance + 12.0:
		return
	player.call("take_damage", attack_damage)


func _begin_death() -> void:
	if dead:
		return
	dead = true
	state = State.DYING
	state_time = 1.65
	velocity = Vector2.ZERO
	body_collision.set_deferred("disabled", true)
	health_bar.visible = false
	_play_animation(&"dying")
	_stop_slide_sound()
	_play_detached_sound("death")
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.has_method("record_enemy_defeated"):
		settings.call("record_enemy_defeated", self)
	defeated.emit(self)


func _is_kill_remembered() -> bool:
	var settings := get_node_or_null("/root/GameSettings")
	return settings != null and settings.has_method("is_enemy_defeated") and bool(settings.call("is_enemy_defeated", self))


func _finish_death() -> void:
	state = State.DEAD
	remove_from_group("Enemy")
	remove_from_group("enemy")
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.35)
	fade.tween_callback(queue_free)


func _update_health_bar() -> void:
	if health_bar != null:
		health_bar.call("set_values", life, max_life)


func _setup_enemy_sounds() -> void:
	var sound_set: Dictionary = ENEMY_SOUNDS.get(enemy_kind, {})
	if sound_set.is_empty():
		return
	for key: String in sound_set:
		var streams: Array = []
		for file_name: String in sound_set[key]:
			var path := SOUND_DIR + file_name + ".wav"
			if not ResourceLoader.exists(path):
				continue
			var stream := load(path) as AudioStream
			if stream != null:
				streams.append(_make_looping(stream) if key == "slide_loop" else stream)
		if not streams.is_empty():
			_sound_streams[key] = streams
	voice_audio = _create_sound_player("VoiceAudio")
	step_audio = _create_sound_player("StepAudio")
	step_audio.volume_db = step_volume_db
	loop_audio = _create_sound_player("SlideLoopAudio")
	idle_sound_timer = randf_range(idle_sound_min_time, idle_sound_max_time)


func _create_sound_player(player_name: String) -> AudioStreamPlayer2D:
	var player_node := AudioStreamPlayer2D.new()
	player_node.name = player_name
	player_node.volume_db = ENEMY_SOUND_VOLUME_DB
	player_node.max_distance = sound_max_distance
	player_node.attenuation = sound_attenuation
	add_child(player_node)
	return player_node


func _make_looping(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav == null:
		return stream
	var looped := wav.duplicate() as AudioStreamWAV
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_begin = 0
	looped.loop_end = int(wav.get_length() * wav.mix_rate)
	return looped


func _pick_sound(key: String) -> AudioStream:
	var streams: Array = _sound_streams.get(key, [])
	if streams.is_empty():
		return null
	return streams.pick_random() as AudioStream


func _play_enemy_sound(key: String) -> void:
	var stream := _pick_sound(key)
	var player_node: AudioStreamPlayer2D = step_audio if key == "step" else voice_audio
	if stream == null or player_node == null:
		return
	player_node.stop()
	player_node.stream = stream
	player_node.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player_node.play()


# Death sounds outlive the enemy node, which is freed shortly after dying.
func _play_detached_sound(key: String) -> void:
	var stream := _pick_sound(key)
	var parent := get_parent()
	if stream == null or parent == null:
		return
	var player_node := AudioStreamPlayer2D.new()
	player_node.stream = stream
	player_node.volume_db = ENEMY_SOUND_VOLUME_DB
	player_node.max_distance = sound_max_distance
	player_node.attenuation = sound_attenuation
	player_node.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	parent.add_child(player_node)
	player_node.global_position = global_position
	player_node.finished.connect(player_node.queue_free)
	player_node.play()


func _update_enemy_sounds(delta: float, walking: bool) -> void:
	if _sound_streams.is_empty():
		return
	idle_sound_timer -= delta
	if idle_sound_timer <= 0.0:
		idle_sound_timer = randf_range(idle_sound_min_time, idle_sound_max_time)
		var now := Time.get_ticks_msec()
		var shared_ok := not share_idle_cooldown or now >= int(_next_shared_idle_msec.get(enemy_kind, 0))
		if not voice_audio.playing and shared_ok:
			_play_enemy_sound("idle")
			if share_idle_cooldown:
				_next_shared_idle_msec[enemy_kind] = now + int(idle_sound_min_time * 1000.0)
	if not walking:
		step_sound_timer = 0.0
		return
	step_sound_timer -= delta
	if step_sound_timer <= 0.0:
		step_sound_timer = STEP_SOUND_INTERVAL
		_play_enemy_sound("step")


func _start_slide_sound() -> void:
	_play_enemy_sound("slide_start")
	var stream := _pick_sound("slide_loop")
	if stream == null or loop_audio == null:
		return
	loop_audio.stream = stream
	loop_audio.play()


func _stop_slide_sound() -> void:
	if loop_audio != null:
		loop_audio.stop()


static func frames_cache_key(kind: String, resolution: int) -> String:
	return "%s:%d" % [kind, resolution]


func get_frames_cache_key() -> String:
	return frames_cache_key(enemy_kind, frame_resolution)


## Loading screen calls this when the next scene starts. Keeps only the frame sets in
## keep_keys (the new scene's enemies); everything else is dropped so RAM/VRAM is freed
## once no enemy uses it.
static func release_cached_frames(keep_keys: Array = []) -> void:
	for key in _frames_cache.keys():
		if key not in keep_keys:
			_frames_cache.erase(key)
			_loaded_animations.erase(key)


func _get_lazy_sprite_frames(kind: String) -> SpriteFrames:
	var key := frames_cache_key(kind, frame_resolution)
	if _frames_cache.has(key):
		return _frames_cache[key] as SpriteFrames

	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for animation_name: String in ANIMATION_FOLDERS:
		frames.add_animation(StringName(animation_name))
		frames.set_animation_loop(StringName(animation_name), animation_name not in NON_LOOPING_ANIMATIONS)
		frames.set_animation_speed(StringName(animation_name), _animation_fps(animation_name))
	_frames_cache[key] = frames
	_loaded_animations[key] = {}
	return frames


func _play_animation(animation_name: StringName) -> void:
	if low_memory_mode and animation_name != &"idle":
		animation_name = &"idle"
	_ensure_animation_loaded(String(animation_name))
	if sprite.sprite_frames.get_frame_count(animation_name) > 0:
		sprite.play(animation_name)


func _ensure_animation_loaded(animation_name: String) -> void:
	var cache_key := get_frames_cache_key()
	var loaded_for_kind: Dictionary = _loaded_animations.get(cache_key, {})
	if int(loaded_for_kind.get(animation_name, 0)) == 2:
		return
	var folder_name := String(ANIMATION_FOLDERS.get(animation_name, ""))
	if folder_name.is_empty():
		return
	var root_path := String(SOURCE_ROOTS.get(enemy_kind, SOURCE_ROOTS["zombie"]))
	var frame_paths := _png_paths(root_path.path_join(folder_name))
	var already_loaded := sprite.sprite_frames.get_frame_count(StringName(animation_name))
	for index in range(already_loaded, frame_paths.size()):
		# Fallback only (frames not prepared by the loading screen): same downscale,
		# so every frame of a kind has the same size.
		var texture := _load_story_scaled(frame_paths[index])
		if texture != null:
			sprite.sprite_frames.add_frame(StringName(animation_name), texture)
	loaded_for_kind[animation_name] = 2
	_loaded_animations[cache_key] = loaded_for_kind


func _story_used_animations() -> Array:
	if low_memory_mode:
		return ["idle"]
	var names := ["idle", "walking", "hurt", "dying"]
	if attack_animation not in names:
		names.append(attack_animation)
	return names


func _load_story_scaled(path: String) -> Texture2D:
	var texture := load(path) as Texture2D
	if texture == null or frame_resolution <= 0 or texture.get_width() <= frame_resolution:
		return texture
	var image := texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	_downscale_story_frame(0, [image], frame_resolution)
	return ImageTexture.create_from_image(image)


static func _downscale_story_frame(index: int, images: Array, resolution: int) -> void:
	var image: Image = images[index]
	if image == null or image.is_empty():
		return
	var height := int(round(float(image.get_height()) * resolution / float(image.get_width())))
	image.resize(resolution, height, Image.INTERPOLATE_LANCZOS)


## Called by the loading screen on an instance that is NOT in the tree: loads this enemy's
## frames on background threads and downscales them on worker threads before the scene
## appears, so nothing is decoded during play. Main-thread work is time-sliced.
func prepare_frames_for_loading(tree: SceneTree, budget_msec := 8) -> void:
	var cache_key := get_frames_cache_key()
	var frames := _get_lazy_sprite_frames(enemy_kind)
	var slice_start := Time.get_ticks_msec()
	for animation_name: String in _story_used_animations():
		var anim := StringName(animation_name)
		var loaded_for_kind: Dictionary = _loaded_animations.get(cache_key, {})
		if int(loaded_for_kind.get(animation_name, 0)) == 2 or not frames.has_animation(anim):
			continue
		var folder_name := String(ANIMATION_FOLDERS.get(animation_name, ""))
		if folder_name.is_empty():
			continue
		var root_path := String(SOURCE_ROOTS.get(enemy_kind, SOURCE_ROOTS["zombie"]))
		var paths := _png_paths(root_path.path_join(folder_name))
		var start := frames.get_frame_count(anim)
		for index in range(start, paths.size()):
			ResourceLoader.load_threaded_request(paths[index])
		var textures: Array = []
		var images: Array = []
		for index in range(start, paths.size()):
			var path := paths[index]
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
				slice_start = Time.get_ticks_msec()
			var texture: Texture2D = null
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
				texture = ResourceLoader.load_threaded_get(path) as Texture2D
			var image: Image = null
			if texture != null and frame_resolution > 0 and texture.get_width() > frame_resolution:
				image = texture.get_image()
				if image != null and image.is_compressed():
					image.decompress()
			textures.append(texture)
			images.append(image)
			if Time.get_ticks_msec() - slice_start >= budget_msec:
				await tree.process_frame
				slice_start = Time.get_ticks_msec()
		if not images.is_empty():
			var task := WorkerThreadPool.add_group_task(
				_downscale_story_frame.bind(images, frame_resolution), images.size()
			)
			while not WorkerThreadPool.is_group_task_completed(task):
				await tree.process_frame
			WorkerThreadPool.wait_for_group_task_completion(task)
			slice_start = Time.get_ticks_msec()
		if frames.get_frame_count(anim) != start:
			continue # Filled elsewhere meanwhile; keep frame indices aligned.
		for index in images.size():
			var frame_texture: Texture2D = textures[index]
			if images[index] != null:
				frame_texture = ImageTexture.create_from_image(images[index])
			if frame_texture != null:
				frames.add_frame(anim, frame_texture)
		loaded_for_kind = _loaded_animations.get(cache_key, {})
		loaded_for_kind[animation_name] = 2
		_loaded_animations[cache_key] = loaded_for_kind

func _apply_sprite_display_scale() -> void:
	var idle_frames := sprite.sprite_frames
	if idle_frames.get_frame_count(&"idle") == 0:
		sprite.scale = Vector2.ONE * sprite_scale
		return
	var texture := idle_frames.get_frame_texture(&"idle", 0)
	var imported_width := float(texture.get_width()) if texture != null else SOURCE_FRAME_SIZE
	var import_compensation := SOURCE_FRAME_SIZE / maxf(imported_width, 1.0)
	sprite.scale = Vector2.ONE * sprite_scale * import_compensation


func _png_paths(folder_path: String) -> PackedStringArray:
	var paths := PackedStringArray()
	# ResourceLoader.list_directory() sees imported textures the same way in the editor and in
	# exported builds; DirAccess only sees the packed/remapped files inside the .pck.
	var files := ResourceLoader.list_directory(folder_path)
	if files.is_empty():
		files = DirAccess.get_files_at(folder_path)
	files.sort()
	for file_name in files:
		# Exported builds list imported textures as "name.png.import" (raw .png is not packed).
		var png_name: String = file_name.trim_suffix(".import")
		if png_name.to_lower().ends_with(".png") and not paths.has(folder_path.path_join(png_name)):
			paths.append(folder_path.path_join(png_name))
	return paths


func _animation_fps(animation_name: String) -> float:
	if animation_name in ["slashing", "kicking", "hurt", "run_slashing"]:
		return 11.0
	if animation_name == "dying":
		return 9.0
	return 9.0
