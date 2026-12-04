extends CanvasLayer

const AURA_SCALE := Vector2(2.65, 2.65)
const ORBIT_RADIUS := Vector2(118.0, 58.0)
const LOADER_VARIANT_COUNT := 4
# After a scene change the loader stays up while every texture and material of the new
# scene is drawn once (tiny and almost transparent, under the loader). The driver uploads
# the textures and compiles the shaders here instead of when the player first reaches them.
const WARMUP_LAYER := 99
const WARMUP_FRAMES := 3
const WARMUP_ITEM_PIXELS := 2.0
const OptionalBossScript := preload("res://Scripts/Enemies/optional_boss.gd")
const StoryEnemyScript := preload("res://Scripts/Enemies/story_enemy.gd")
# Enemy animation frames built while the loader is visible, so the level never
# decodes/resizes sprites during play.
const SCENE_ENEMY_WARMUP := {
	"res://Scenes/cemetery_road.tscn": [
		"res://Scenes/Enemies/CaveSkeletonSoldier.tscn",
		"res://Scenes/Enemies/CaveMinotaurBrute.tscn",
		"res://Scenes/Enemies/SkeletonCrusaderBoss.tscn",
		"res://Scenes/Enemies/MinotaurBoss.tscn",
	],
	# Grave skeletons (grave_encounter.gd): idle frames prepared and downscaled here.
	"res://Scenes/Cemetery.tscn": [
		"res://Scenes/Enemies/SkeletonWarrior.tscn",
	],
}
const LOADER_VARIANTS := [
	{
		"texture": preload("res://Characters/Minotaurs/Minotaur_3/PNG/PNG Sequences/Idle/0_Minotaur_Idle_000.png"),
		"scale": Vector2(0.22, 0.22),
		"aura": Color(1.0, 0.55, 0.30, 0.76),
		"orbit_a": Color(1.0, 0.72, 0.34, 0.92),
		"orbit_b": Color(0.95, 0.38, 0.20, 0.78),
	},
	{
		"texture": preload("res://Characters/Active_Players/Stone_Golem/PNG/PNG Sequences/Idle/0_Golem_Idle_000.png"),
		"scale": Vector2(0.22, 0.22),
		"aura": Color(0.62, 1.0, 0.32, 0.74),
		"orbit_a": Color(0.72, 1.0, 0.38, 0.92),
		"orbit_b": Color(0.35, 0.78, 0.22, 0.76),
	},
	{
		"texture": preload("res://Characters/Active_Players/Ice_Golem/PNG/PNG Sequences/Idle/0_Golem_Idle_000.png"),
		"scale": Vector2(0.22, 0.22),
		"aura": Color(0.42, 0.92, 1.0, 0.78),
		"orbit_a": Color(0.55, 1.0, 1.0, 0.94),
		"orbit_b": Color(0.26, 0.65, 1.0, 0.78),
	},
	{
		"texture": preload("res://Characters/Skeleton_crusider/Skeleton_Crusader_1/PNG/PNG Sequences/Idle/0_Skeleton_Crusader_Idle_000.png"),
		"scale": Vector2(0.22, 0.22),
		"aura": Color(0.75, 0.58, 1.0, 0.76),
		"orbit_a": Color(0.86, 0.70, 1.0, 0.92),
		"orbit_b": Color(0.48, 0.36, 0.92, 0.78),
	},
]

@onready var overlay: Control = $Overlay
@onready var visual_root: Node2D = $Overlay/VisualRoot
@onready var aura: Sprite2D = $Overlay/VisualRoot/Aura
@onready var character: Sprite2D = $Overlay/VisualRoot/Character
@onready var orbit_a: Sprite2D = $Overlay/VisualRoot/OrbitA
@onready var orbit_b: Sprite2D = $Overlay/VisualRoot/OrbitB

var animation_time := 0.0
var last_variant_index := -1
var scene_change_in_progress := false
# Per scene: which story-enemy frame sets were prepared, and whether cave bosses were.
var _story_frame_keys: Dictionary = {}
var _boss_frames_prepared: Dictionary = {}
# Scene whose enemy frames change_scene_with_loading just prepared (consumed by _on_scene_changed).
var _frames_prepared_for := ""

func _ready() -> void:
	layer = 100
	overlay.visible = false
	_center_visual()
	overlay.resized.connect(_center_visual)
	get_tree().scene_changed.connect(_on_scene_changed)


func _process(delta: float) -> void:
	if not overlay.visible:
		return

	animation_time += delta
	var pulse := 1.0 + sin(animation_time * 2.4) * 0.055
	aura.rotation = animation_time * 0.85
	aura.scale = AURA_SCALE * pulse
	character.position.y = sin(animation_time * 2.1) * 7.0
	character.rotation = sin(animation_time * 1.35) * 0.025

	var orbit_angle := animation_time * 1.8
	orbit_a.position = Vector2(cos(orbit_angle) * ORBIT_RADIUS.x, sin(orbit_angle) * ORBIT_RADIUS.y)
	orbit_b.position = Vector2(cos(orbit_angle + PI) * ORBIT_RADIUS.x, sin(orbit_angle + PI) * ORBIT_RADIUS.y)
	orbit_a.rotation = -animation_time * 2.2
	orbit_b.rotation = animation_time * 2.5

	# Swap draw order while the particles pass behind and in front of the Wraith.
	orbit_a.z_index = 2 if sin(orbit_angle) > 0.0 else -1
	orbit_b.z_index = 2 if sin(orbit_angle + PI) > 0.0 else -1


func show_loading(_message := "", variant_index: int = -1) -> int:
	animation_time = 0.0
	var selected_variant := _select_variant(variant_index)
	_apply_variant(selected_variant)
	_center_visual()
	overlay.visible = true
	return selected_variant


func hide_loading() -> void:
	overlay.visible = false


func change_scene_with_loading(scene_path: String) -> Error:
	if scene_change_in_progress:
		return ERR_BUSY
	scene_change_in_progress = true
	var tree := get_tree()
	var previous_scene := tree.current_scene
	var previous_process_mode := previous_scene.process_mode
	previous_scene.process_mode = Node.PROCESS_MODE_DISABLED
	show_loading()
	# Draw the existing loader before starting the resource request.
	await tree.process_frame
	await tree.process_frame
	var shown_at := Time.get_ticks_msec()
	var status := ResourceLoader.load_threaded_get_status(scene_path)
	var error := OK
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		error = ResourceLoader.load_threaded_request(scene_path, "PackedScene", true)
	if error == OK:
		while true:
			status = ResourceLoader.load_threaded_get_status(scene_path)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				break
			if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				error = ERR_CANT_OPEN
				break
			await tree.process_frame
	if error == OK:
		var packed_scene := ResourceLoader.load_threaded_get(scene_path) as PackedScene
		await _prepare_enemy_frames(scene_path)
		# Let the orbit animation read clearly even on a cached scene load.
		while Time.get_ticks_msec() - shown_at < 350:
			await tree.process_frame
		error = tree.change_scene_to_packed(packed_scene) if packed_scene != null else ERR_CANT_OPEN
	if error != OK:
		if is_instance_valid(previous_scene):
			previous_scene.process_mode = previous_process_mode
		hide_loading()
	scene_change_in_progress = false
	return error


func _select_variant(requested_index: int) -> int:
	if requested_index >= 0:
		return requested_index % LOADER_VARIANT_COUNT
	if last_variant_index < 0:
		return randi() % LOADER_VARIANT_COUNT
	# Pick any variant except the one shown immediately before it.
	return (last_variant_index + 1 + randi() % (LOADER_VARIANT_COUNT - 1)) % LOADER_VARIANT_COUNT


func _apply_variant(variant_index: int) -> void:
	var variant: Dictionary = LOADER_VARIANTS[variant_index]
	character.texture = variant["texture"] as Texture2D
	character.scale = variant["scale"]
	character.position = Vector2.ZERO
	character.rotation = 0.0
	aura.modulate = variant["aura"]
	orbit_a.modulate = variant["orbit_a"]
	orbit_b.modulate = variant["orbit_b"]
	last_variant_index = variant_index


func _center_visual() -> void:
	if visual_root:
		visual_root.position = overlay.size * 0.5


func _prepare_enemy_frames(scene_path: String) -> void:
	var story_keys: Array = []
	var bosses := false
	for enemy_path: String in SCENE_ENEMY_WARMUP.get(scene_path, []):
		var enemy_scene := load(enemy_path) as PackedScene
		if enemy_scene == null:
			continue
		var enemy := enemy_scene.instantiate()
		if enemy.get_script() == OptionalBossScript:
			bosses = true
		elif enemy.has_method("get_frames_cache_key"):
			story_keys.append(enemy.get_frames_cache_key())
		if enemy.has_method("prepare_frames_for_loading"):
			await enemy.prepare_frames_for_loading(get_tree())
		enemy.free()
	_story_frame_keys[scene_path] = story_keys
	_boss_frames_prepared[scene_path] = bosses
	_frames_prepared_for = scene_path


func _on_scene_changed() -> void:
	var current := get_tree().current_scene
	var scene_path := current.scene_file_path if current != null else ""
	# Scene opened without change_scene_with_loading (main menu start / saved game): build its
	# enemy frames here, behind the loader, so the level does not stall on them in play.
	var prepared_by_loader := _frames_prepared_for == scene_path
	_frames_prepared_for = ""
	if current != null and not prepared_by_loader and SCENE_ENEMY_WARMUP.has(scene_path):
		if not overlay.visible:
			show_loading()
		var previous_process_mode := current.process_mode
		current.process_mode = Node.PROCESS_MODE_DISABLED
		await _prepare_enemy_frames(scene_path)
		_frames_prepared_for = ""
		if is_instance_valid(current):
			current.process_mode = previous_process_mode
	# Free frames the previous scene's enemies used and the new scene does not need.
	var keep_boss_frames := bool(_boss_frames_prepared.get(scene_path, false))
	var keep_keys: Array = _story_frame_keys.get(scene_path, []).duplicate()
	if current != null:
		# Enemies already in the new scene (also when it was opened without this loader).
		for node in current.find_children("*", "CharacterBody2D", true, false):
			if node.get_script() == OptionalBossScript:
				keep_boss_frames = true
			elif node.has_method("get_frames_cache_key"):
				var key: String = node.get_frames_cache_key()
				if key not in keep_keys:
					keep_keys.append(key)
	if not keep_boss_frames:
		OptionalBossScript.release_all_frames()
	StoryEnemyScript.release_cached_frames(keep_keys)
	await _warm_up_scene(current)
	hide_loading()


func _warm_up_scene(scene: Node) -> void:
	if scene == null:
		return
	var pairs := _collect_warmup_pairs(scene)
	if pairs.is_empty():
		return
	var started := Time.get_ticks_msec()
	var previous_process_mode := scene.process_mode
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	var warm_layer := CanvasLayer.new()
	warm_layer.layer = WARMUP_LAYER
	add_child(warm_layer)
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	var placeholder := ImageTexture.create_from_image(white)
	var index := 0
	for pair: Array in pairs:
		var texture: Texture2D = pair[0] if pair[0] != null else placeholder
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.centered = false
		sprite.material = pair[1]
		sprite.modulate = Color(1.0, 1.0, 1.0, 0.02)
		var size := texture.get_size()
		sprite.scale = Vector2(WARMUP_ITEM_PIXELS / maxf(size.x, 1.0), WARMUP_ITEM_PIXELS / maxf(size.y, 1.0))
		sprite.position = Vector2(float(index % 64), floorf(index / 64.0)) * WARMUP_ITEM_PIXELS
		warm_layer.add_child(sprite)
		index += 1
	for i in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	warm_layer.queue_free()
	if is_instance_valid(scene):
		scene.process_mode = previous_process_mode
	if OS.is_debug_build():
		print("LoadingScreen warm-up %s: %d items, %d ms" % [
			scene.scene_file_path if is_instance_valid(scene) else "?", pairs.size(), Time.get_ticks_msec() - started
		])


## Unique [texture, material] pairs drawn by the scene's CanvasItems (material may be null).
func _collect_warmup_pairs(scene: Node) -> Array:
	var pairs: Array = []
	var seen := {}
	var nodes: Array[Node] = scene.find_children("*", "CanvasItem", true, false)
	if scene is CanvasItem:
		nodes.append(scene)
	for node in nodes:
		var item := node as CanvasItem
		var material: Material = item.material
		var textures: Array = []
		var node_texture = item.get("texture")
		if node_texture is Texture2D:
			textures.append(node_texture)
		var animated := item as AnimatedSprite2D
		if animated != null and animated.sprite_frames != null:
			var frames: SpriteFrames = animated.sprite_frames
			for animation_name in frames.get_animation_names():
				for frame_index in frames.get_frame_count(animation_name):
					textures.append(frames.get_frame_texture(animation_name, frame_index))
		var tile_layer := item as TileMapLayer
		if tile_layer != null and tile_layer.tile_set != null:
			var tile_set: TileSet = tile_layer.tile_set
			for source_index in tile_set.get_source_count():
				var source := tile_set.get_source(tile_set.get_source_id(source_index)) as TileSetAtlasSource
				if source != null and source.texture != null:
					textures.append(source.texture)
		var shader_material := material as ShaderMaterial
		if shader_material != null and shader_material.shader != null:
			for uniform: Dictionary in shader_material.shader.get_shader_uniform_list():
				var value = shader_material.get_shader_parameter(uniform["name"])
				if value is Texture2D:
					textures.append(value)
		if textures.is_empty() and material != null:
			textures.append(null)
		for entry in textures:
			var texture: Texture2D = entry as Texture2D
			var atlas_texture := texture as AtlasTexture
			if atlas_texture != null and atlas_texture.atlas != null:
				texture = atlas_texture.atlas
			var key := "%s|%s" % [
				str(texture.get_rid()) if texture != null else "-",
				str(material.get_instance_id()) if material != null else "-"
			]
			if seen.has(key):
				continue
			seen[key] = true
			pairs.append([texture, material])
	return pairs
