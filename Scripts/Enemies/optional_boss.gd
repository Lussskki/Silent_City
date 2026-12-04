extends "res://Scripts/Enemies/story_enemy.gd"
# Animated cave fighter. Reuses the story enemy's health bar, damage intake, death and
# emergence; adds its own fight loop (idle -> chase -> attack -> recover, plus an optional
# telegraphed dash) and stays inside its arena/zone.
# With a boss_id it is an optional side boss: its defeat is recorded permanently in
# GameSettings (completion %). With an empty boss_id it is a regular cave villain that
# records nothing and respawns with the scene. Reward: none yet (placeholder hook below).

signal optional_boss_defeated(boss_id: String)

enum Boss { IDLE, CHASE, ATTACK, RECOVER, DASH_WINDUP, DASH, DASH_RECOVER }

const BOSS_LOOPING := ["idle", "walking", "running", "sliding"]
# Craftpix frames are 900 px; the character's feet sit on source row 750.
const SOURCE_FEET_FROM_CENTER := 300.0

static var _boss_frames: Dictionary = {}
# Frames built by the loading screen before the scene appears; kept until the player
# leaves for a scene that does not use them (survives level restarts).
static var _prepared_frames: Dictionary = {}
static var _frame_path_cache: Dictionary = {}

@export var boss_id := ""
@export var arena_trigger_path: NodePath

@export_group("Animation")
## frame_resolution (inherited from story_enemy.gd) defaults to 360 for cave fighters;
## scenes can still override it.
func _init() -> void:
	# set() instead of the bare name: the editor may compile this before it reloads the parent.
	set("frame_resolution", 360)
	# Cave fighters are optional, so killing them never ends the level with the HUD "You Win" popup.
	set("counts_for_level_result", false)

@export var idle_fps := 12.0
@export var chase_animation := "walking"
@export var chase_fps := 18.0
@export var attack_fps := 14.0
@export var dash_fps := 14.0
@export var hurt_fps := 30.0
@export var dying_fps := 10.0
## Distance to the player at which frames start streaming in.
@export var preload_distance := 1800.0

@export_group("Melee")
## Slashing frame where the swing pauses as a readable windup.
@export var attack_hold_frame := 1
@export var attack_windup_time := 0.3
## Swing frames on which the hit can land (inclusive).
@export var attack_hit_first_frame := 3
@export var attack_hit_last_frame := 5
@export var attack_reach := 130.0
@export var attack_recover_time := 0.55

@export_group("Dash")
@export var dash_enabled := true
@export var dash_animation := "sliding"
@export var dash_speed := 520.0
@export var dash_distance := 320.0
@export var dash_damage := 12
@export var dash_windup_time := 0.45
@export var dash_recover_time := 0.5
@export var dash_cooldown_min := 3.5
@export var dash_cooldown_max := 6.0
@export var dash_min_range := 170.0
@export var dash_max_range := 560.0
@export var dash_windup_color := Color(1.35, 1.1, 0.55, 1.0)

@export_group("Hits")
## Minimum time between Hurt animations; hits always deal damage.
@export var hurt_cooldown := 0.9
@export var hurt_time := 0.35
@export var knockback_scale := 0.35
@export var arena_edge_margin := 30.0

var boss_state := Boss.IDLE
var boss_timer := 0.0
var dash_cooldown_timer := 1.5
var hurt_timer := 0.0
var hurt_cooldown_timer := 0.0
var hit_flash_timer := 0.0
var attack_hit_done := false
var attack_hold_elapsed := 0.0
var dash_direction := 1.0
var dash_start_x := 0.0
var dash_hit_done := false
var player_in_arena := false
var arena_min_x := -INF
var arena_max_x := INF
var _preload_queue: Array = []
var _ground_offset_y := 0.0
# Per-frame lift (texture px) for Dying frames whose art drops below the feet line.
var _dying_lift: Dictionary = {}
var _dying_lift_measured := false
var _preload_started := false


func _ready() -> void:
	if _is_recorded_defeated() or _is_kill_remembered():
		# Victory is permanent: a defeated boss never respawns after reload.
		queue_free()
		return
	low_memory_mode = false
	_request_threaded_frames()
	super._ready()
	floor_snap_length = 18.0
	_apply_ground_offset()
	defeated.connect(_on_boss_defeated)
	var trigger := get_node_or_null(arena_trigger_path) as Area2D
	if trigger:
		trigger.body_entered.connect(_on_arena_body_entered)
		trigger.body_exited.connect(_on_arena_body_exited)
		_read_arena_bounds(trigger)
	dash_cooldown_timer = randf_range(1.2, dash_cooldown_min)
	_snap_to_floor.call_deferred()


# ------------------------------------------------------------------ arena / trigger

func _read_arena_bounds(trigger: Area2D) -> void:
	var shape_node := trigger.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null or not shape_node.shape is RectangleShape2D:
		return
	var half_width := (shape_node.shape as RectangleShape2D).size.x * 0.5 * absf(shape_node.global_scale.x)
	arena_min_x = shape_node.global_position.x - half_width + arena_edge_margin
	arena_max_x = shape_node.global_position.x + half_width - arena_edge_margin


func _on_arena_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		player_in_arena = true
		begin_emergence()


func _on_arena_body_exited(body: Node) -> void:
	if body.is_in_group("Player"):
		player_in_arena = false


func _snap_to_floor() -> void:
	if not is_inside_tree():
		return
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -120), global_position + Vector2(0, 240), collision_mask)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit:
		global_position.y = hit.position.y


# ------------------------------------------------------------------ fight loop

func _complete_emergence() -> void:
	super._complete_emergence()
	sprite.speed_scale = 1.0
	_enter(Boss.IDLE, recognition_time)


func _physics_process(delta: float) -> void:
	_preload_step()
	if state in [State.DORMANT, State.EMERGING, State.DEAD]:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	if state == State.DYING:
		velocity.x = 0.0
		move_and_slide()
		if not _dying_lift_measured:
			_measure_all_dying_lifts()
		sprite.offset.y = _ground_offset_y - float(_dying_lift.get(sprite.frame, 0.0))
		state_time -= delta
		if state_time <= 0.0:
			_finish_death()
		return

	boss_timer = maxf(boss_timer - delta, 0.0)
	dash_cooldown_timer = maxf(dash_cooldown_timer - delta, 0.0)
	hurt_timer = maxf(hurt_timer - delta, 0.0)
	hurt_cooldown_timer = maxf(hurt_cooldown_timer - delta, 0.0)
	hit_flash_timer = maxf(hit_flash_timer - delta, 0.0)
	knockback_velocity = move_toward(knockback_velocity, 0.0, 700.0 * delta)

	match boss_state:
		Boss.IDLE:
			velocity.x = knockback_velocity
			_show_base_animation(&"idle")
			if boss_timer <= 0.0 and _engaged():
				_enter(Boss.CHASE)
		Boss.CHASE:
			_update_boss_chase()
		Boss.ATTACK:
			_update_attack(delta)
		Boss.RECOVER:
			velocity.x = knockback_velocity
			_show_base_animation(&"idle")
			if boss_timer <= 0.0:
				_enter(Boss.CHASE)
		Boss.DASH_WINDUP:
			velocity.x = 0.0
			if boss_timer <= 0.0:
				_enter(Boss.DASH)
		Boss.DASH:
			_update_dash()
		Boss.DASH_RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 2400.0 * delta)
			_show_base_animation(&"idle")
			if boss_timer <= 0.0:
				_enter(Boss.CHASE)

	_update_enemy_sounds(delta, boss_state == Boss.CHASE and is_on_floor() and absf(velocity.x) > 10.0)
	_limit_to_arena()
	move_and_slide()
	_keep_inside_arena()
	_update_tint()


func _enter(next: Boss, time := 0.0) -> void:
	if boss_state == Boss.DASH and next != Boss.DASH:
		_stop_slide_sound()
	boss_state = next
	boss_timer = time
	sprite.speed_scale = 1.0
	match next:
		Boss.ATTACK:
			attack_hit_done = false
			attack_hold_elapsed = 0.0
			velocity.x = 0.0
			_restart_animation(StringName(attack_animation))
			_play_enemy_sound("attack")
		Boss.RECOVER:
			boss_timer = attack_recover_time
		Boss.DASH_WINDUP:
			boss_timer = dash_windup_time
			dash_direction = _player_direction()
			_face(dash_direction)
			_restart_animation(&"idle")
			if not _sound_streams.has("slide_start"):
				_play_enemy_sound("attack")
		Boss.DASH:
			dash_start_x = global_position.x
			dash_hit_done = false
			_restart_animation(StringName(dash_animation))
			_start_slide_sound()
		Boss.DASH_RECOVER:
			boss_timer = dash_recover_time
			dash_cooldown_timer = randf_range(dash_cooldown_min, dash_cooldown_max)


func _engaged() -> bool:
	_find_player()
	return player != null and player_in_arena


func _player_direction() -> float:
	if player == null:
		return -1.0 if sprite.flip_h else 1.0
	var direction := signf(player.global_position.x - global_position.x)
	return direction if direction != 0.0 else 1.0


func _face(direction: float) -> void:
	if direction != 0.0:
		sprite.flip_h = direction < 0.0


func _update_boss_chase() -> void:
	if not _engaged():
		velocity.x = knockback_velocity
		_show_base_animation(&"idle")
		return
	var offset := player.global_position - global_position
	var direction := _player_direction()
	_face(direction)
	if absf(offset.x) <= attack_distance and absf(offset.y) <= attack_vertical_tolerance:
		_enter(Boss.ATTACK)
		return
	if (
		dash_enabled
		and dash_cooldown_timer <= 0.0
		and absf(offset.x) >= dash_min_range
		and absf(offset.x) <= dash_max_range
		and absf(offset.y) <= attack_vertical_tolerance
	):
		_enter(Boss.DASH_WINDUP)
		return
	velocity.x = direction * move_speed + knockback_velocity
	_show_base_animation(StringName(chase_animation))


func _update_attack(delta: float) -> void:
	velocity.x = 0.0
	# Hold the raised weapon briefly so the swing is readable, then let it fall.
	if sprite.frame >= attack_hold_frame and attack_hold_elapsed < attack_windup_time:
		attack_hold_elapsed += delta
		sprite.speed_scale = 0.0 if attack_hold_elapsed < attack_windup_time else 1.0
	if (
		not attack_hit_done
		and sprite.frame >= attack_hit_first_frame
		and sprite.frame <= attack_hit_last_frame
	):
		if _try_hit_player(attack_damage, attack_reach):
			attack_hit_done = true
	if sprite.frame > attack_hit_last_frame:
		attack_hit_done = true
	var last_frame := sprite.sprite_frames.get_frame_count(StringName(attack_animation)) - 1
	if not sprite.is_playing() or (sprite.frame >= last_frame and sprite.frame_progress >= 0.95):
		_enter(Boss.RECOVER)


func _update_dash() -> void:
	velocity.x = dash_direction * dash_speed
	if not dash_hit_done and player != null:
		var offset := player.global_position - global_position
		if absf(offset.x) <= 60.0 and absf(offset.y) <= attack_vertical_tolerance + 20.0:
			dash_hit_done = _deal_damage(dash_damage)
	var travelled := absf(global_position.x - dash_start_x)
	var at_edge := (
		(dash_direction < 0.0 and global_position.x <= arena_min_x + 1.0)
		or (dash_direction > 0.0 and global_position.x >= arena_max_x - 1.0)
	)
	if travelled >= dash_distance or at_edge or (is_on_wall() and travelled > 8.0):
		velocity.x = dash_direction * dash_speed * 0.35
		_enter(Boss.DASH_RECOVER)


func _try_hit_player(damage: int, reach: float) -> bool:
	_find_player()
	if player == null:
		return false
	var offset := player.global_position - global_position
	var facing := -1.0 if sprite.flip_h else 1.0
	if absf(offset.y) > attack_vertical_tolerance:
		return false
	if offset.x * facing < -24.0 or offset.x * facing > reach:
		return false
	return _deal_damage(damage)


func _deal_damage(damage: int) -> bool:
	if player == null or not player.has_method("take_damage"):
		return false
	player.call("take_damage", damage)
	return true


func _limit_to_arena() -> void:
	if global_position.x <= arena_min_x and velocity.x < 0.0:
		velocity.x = 0.0
	elif global_position.x >= arena_max_x and velocity.x > 0.0:
		velocity.x = 0.0


func _keep_inside_arena() -> void:
	if arena_min_x < arena_max_x:
		global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)


# ------------------------------------------------------------------ damage / death

func take_damage(amount: int) -> void:
	if dead or state in [State.DORMANT, State.EMERGING, State.DYING, State.DEAD]:
		return
	life = maxi(life - maxi(amount, 0), 0)
	_update_health_bar()
	hit_flash_timer = 0.12
	if life <= 0:
		sprite.speed_scale = 1.0
		_begin_death()
		return
	_play_enemy_sound("hit")
	# No stun: attacks and dashes keep going; Hurt only plays between actions.
	if boss_state in [Boss.IDLE, Boss.CHASE, Boss.RECOVER, Boss.DASH_RECOVER] and hurt_cooldown_timer <= 0.0:
		hurt_timer = hurt_time
		hurt_cooldown_timer = hurt_cooldown
		_restart_animation(&"hurt")


func apply_knockback(force: Vector2) -> void:
	if dead or state in [State.DORMANT, State.EMERGING]:
		return
	if boss_state in [Boss.ATTACK, Boss.DASH_WINDUP, Boss.DASH]:
		return
	knockback_velocity = clampf(force.x * knockback_scale, -120.0, 120.0)


func get_hit_position() -> Vector2:
	return global_position + Vector2(0.0, -70.0)


func _on_boss_defeated(_enemy: Node) -> void:
	var settings := get_node_or_null("/root/GameSettings")
	if settings and settings.has_method("record_optional_boss_defeated"):
		settings.call("record_optional_boss_defeated", boss_id)
	optional_boss_defeated.emit(boss_id)
	_grant_reward()


func _grant_reward() -> void:
	# Placeholder hook: rewards are not designed yet.
	pass


func _is_recorded_defeated() -> bool:
	var settings := get_node_or_null("/root/GameSettings")
	return (
		settings != null
		and settings.has_method("is_optional_boss_defeated")
		and bool(settings.call("is_optional_boss_defeated", boss_id))
	)


# ------------------------------------------------------------------ visuals

func _show_base_animation(animation_name: StringName) -> void:
	# A short Hurt overlay replaces idle/walk without stopping the movement.
	if hurt_timer > 0.0:
		return
	_play_animation(animation_name)


func _restart_animation(animation_name: StringName) -> void:
	_ensure_animation_loaded(String(animation_name))
	sprite.play(animation_name)
	sprite.frame = 0
	sprite.frame_progress = 0.0


func _update_tint() -> void:
	var tint := Color.WHITE
	if boss_state == Boss.DASH_WINDUP:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
		tint = Color.WHITE.lerp(dash_windup_color, pulse)
	elif boss_state == Boss.ATTACK and sprite.speed_scale == 0.0:
		tint = Color.WHITE.lerp(dash_windup_color, 0.45)
	if hit_flash_timer > 0.0:
		tint = Color(1.0, 0.55, 0.55, 1.0)
	sprite.modulate = Color(tint.r, tint.g, tint.b, sprite.modulate.a)


func _apply_ground_offset() -> void:
	# Feet on the body origin at any frame_resolution / sprite_scale.
	var texture := sprite.sprite_frames.get_frame_texture(&"idle", 0)
	if texture == null or sprite.scale.y == 0.0:
		return
	var feet_in_texture := SOURCE_FEET_FROM_CENTER * float(texture.get_height()) / SOURCE_FRAME_SIZE
	_ground_offset_y = 66.0 / sprite.scale.y - feet_in_texture
	sprite.offset = Vector2(0.0, _ground_offset_y)


# ------------------------------------------------------------------ frames (downscaled, streamed)

func _exit_tree() -> void:
	# Release the downscaled frames with the boss (defeat, scene change or restart).
	_boss_frames.erase("boss:%s:%d" % [enemy_kind, frame_resolution])


func _get_lazy_sprite_frames(kind: String) -> SpriteFrames:
	var key := "boss:%s:%d" % [kind, frame_resolution]
	if not _boss_frames.has(key) and _prepared_frames.has(key):
		_boss_frames[key] = _prepared_frames[key]
	if not _boss_frames.has(key):
		var frames := SpriteFrames.new()
		if frames.has_animation(&"default"):
			frames.remove_animation(&"default")
		_boss_frames[key] = frames
	var shared := _boss_frames[key] as SpriteFrames
	var speeds := {"idle": idle_fps, "hurt": hurt_fps, "dying": dying_fps}
	speeds[attack_animation] = attack_fps
	if dash_enabled:
		speeds[dash_animation] = dash_fps
	speeds[chase_animation] = chase_fps
	for animation_name: String in speeds:
		if not shared.has_animation(StringName(animation_name)):
			shared.add_animation(StringName(animation_name))
			shared.set_animation_loop(StringName(animation_name), animation_name in BOSS_LOOPING)
		shared.set_animation_speed(StringName(animation_name), float(speeds[animation_name]))
	return shared


func _request_threaded_frames() -> void:
	# Queue every frame on background threads at spawn so the fight never waits on disk/decoding.
	# Frames the loading screen already prepared are skipped (no full-size reload).
	var frames := _get_lazy_sprite_frames(enemy_kind)
	for animation_name: String in _used_animations():
		var paths := _frame_paths(animation_name)
		for index in range(frames.get_frame_count(StringName(animation_name)), paths.size()):
			ResourceLoader.load_threaded_request(paths[index])


func _used_animations() -> Array:
	var names := ["idle", chase_animation, attack_animation, "hurt", "dying"]
	if dash_enabled and dash_animation not in names:
		names.append(dash_animation)
	return names


func _play_animation(animation_name: StringName) -> void:
	_ensure_animation_loaded(String(animation_name))
	if sprite.animation != animation_name or not sprite.is_playing():
		sprite.play(animation_name)


func _frame_paths(animation_name: String) -> PackedStringArray:
	var folder_name := String(ANIMATION_FOLDERS.get(animation_name, ""))
	if folder_name.is_empty():
		return PackedStringArray()
	# Cached: this runs every tick from _play_animation, so never re-list the folder on disk.
	var folder_path := String(SOURCE_ROOTS.get(enemy_kind, "")).path_join(folder_name)
	if not _frame_path_cache.has(folder_path):
		_frame_path_cache[folder_path] = _png_paths(folder_path)
	return _frame_path_cache[folder_path]


func _ensure_animation_loaded(animation_name: String) -> void:
	if not sprite.sprite_frames.has_animation(StringName(animation_name)):
		return
	var paths := _frame_paths(animation_name)
	while sprite.sprite_frames.get_frame_count(StringName(animation_name)) < paths.size():
		_load_next_frame(animation_name, paths)


func _load_next_frame(animation_name: String, paths: PackedStringArray) -> void:
	var index := sprite.sprite_frames.get_frame_count(StringName(animation_name))
	var texture := _load_scaled(paths[index])
	if texture == null:
		# Keep frame indices aligned even if one file is missing.
		texture = PlaceholderTexture2D.new()
	sprite.sprite_frames.add_frame(StringName(animation_name), texture)


func _measure_all_dying_lifts() -> void:
	_dying_lift_measured = true
	for index in sprite.sprite_frames.get_frame_count(&"dying"):
		_measure_dying_lift(index, sprite.sprite_frames.get_frame_texture(&"dying", index))


func _measure_dying_lift(index: int, texture: Texture2D) -> void:
	var image := texture.get_image() if texture != null else null
	if image == null or image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	var feet_row := float(image.get_height()) * (0.5 + SOURCE_FEET_FROM_CENTER / SOURCE_FRAME_SIZE)
	var bottom := float(image.get_used_rect().end.y)
	if bottom > feet_row:
		_dying_lift[index] = bottom - feet_row


func _load_scaled(path: String) -> Texture2D:
	var texture := load(path) as Texture2D
	if texture == null or frame_resolution <= 0 or texture.get_width() <= frame_resolution:
		return texture
	var image := texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	var height := int(round(float(image.get_height()) * frame_resolution / float(image.get_width())))
	image.resize(frame_resolution, height, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(image)


## Called by the loading screen on an instance that is NOT in the tree: builds this
## fighter's downscaled frames before the scene appears, so nothing decodes during play.
## Main-thread work is time-sliced and the Lanczos resizes run on worker threads.
func prepare_frames_for_loading(tree: SceneTree, budget_msec := 8) -> void:
	var settings := tree.root.get_node_or_null("GameSettings")
	if (
		settings != null
		and settings.has_method("is_optional_boss_defeated")
		and bool(settings.call("is_optional_boss_defeated", boss_id))
	):
		return # A defeated boss never spawns, so its frames are not needed.
	var key := "boss:%s:%d" % [enemy_kind, frame_resolution]
	if not _prepared_frames.has(key):
		_prepared_frames[key] = _get_lazy_sprite_frames(enemy_kind)
	var frames: SpriteFrames = _prepared_frames[key]
	var slice_start := Time.get_ticks_msec()
	for animation_name: String in _used_animations():
		var anim := StringName(animation_name)
		var paths := _frame_paths(animation_name)
		var start := frames.get_frame_count(anim)
		if start >= paths.size():
			continue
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
		var task := WorkerThreadPool.add_group_task(
			_downscale_frame.bind(images, frame_resolution), images.size()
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
			elif frame_texture == null:
				frame_texture = PlaceholderTexture2D.new()
			frames.add_frame(anim, frame_texture)


static func _downscale_frame(index: int, images: Array, resolution: int) -> void:
	var image: Image = images[index]
	if image == null or image.is_empty():
		return
	var height := int(round(float(image.get_height()) * resolution / float(image.get_width())))
	image.resize(resolution, height, Image.INTERPOLATE_LANCZOS)


## Loading screen calls this when entering a scene without cave fighters: drops every
## boss frame set (prepared or lazily loaded) so its RAM/VRAM is freed.
static func release_all_frames() -> void:
	_prepared_frames.clear()
	_boss_frames.clear()


## Loading screen calls this when entering a scene that has no cave fighters.
static func release_prepared_frames() -> void:
	for key in _prepared_frames:
		if _boss_frames.get(key) == _prepared_frames[key]:
			_boss_frames.erase(key)
	_prepared_frames.clear()


func _preload_step() -> void:
	# Stream the remaining animations one frame per tick once the player is near,
	# so entering the arena never stalls on a burst of texture loads.
	if not _preload_started:
		_find_player()
		if player == null or player.global_position.distance_to(global_position) > preload_distance:
			return
		_preload_started = true
		for animation_name: String in _used_animations():
			_preload_queue.append(animation_name)
	while not _preload_queue.is_empty():
		var animation_name: String = _preload_queue[0]
		var paths := _frame_paths(animation_name)
		if sprite.sprite_frames.get_frame_count(StringName(animation_name)) >= paths.size():
			_preload_queue.pop_front()
			continue
		_load_next_frame(animation_name, paths)
		return
