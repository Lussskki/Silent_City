extends RefCounted

## Golem animation frames, prepared once during a loading screen and kept for the whole run.
##
## The source art is 900x900 (about 3.2 MB of video memory per frame, 190-360 frames per golem),
## so one golem needs 0.6-1.2 GB. Each frame is downscaled once to half size (a quarter of the
## memory) and keeps reporting its original size (set_size_override), so sprite scales, foot
## baselines and menus are unaffected. The result stays cached, so lifts and respawns no longer
## decode the whole set again. Without a prepared cache the animation helpers load the original
## frames exactly as before.

const DOWNSCALE := 2
const FRAME_PATHS := {
	"player": "res://Resources/ash_golem_sprite_frames.tres",
	"golem": "res://Resources/golem_sprite_frames.tres",
	"ice_golem": "res://Resources/ice_golem_sprite_frames.tres",
}

static var _cache: Dictionary = {}
static var _preparing: Dictionary = {}


static func frames_path_for(character: String) -> String:
	return String(FRAME_PATHS.get(character, ""))


## Downscaled frames for a frames resource path, or null when they were not prepared.
static func get_cached(frames_path: String) -> SpriteFrames:
	return _cache.get(frames_path) as SpriteFrames


## Builds the downscaled frames of one character (no-op when already cached). Call it while a
## loading screen is visible; it yields every frame so the loader keeps animating.
static func prepare(character: String, tree: SceneTree) -> void:
	var path := frames_path_for(character)
	if path.is_empty() or _cache.has(path):
		return
	if _preparing.has(path):
		while _preparing.has(path):
			await tree.process_frame
		return
	_preparing[path] = true
	var started := Time.get_ticks_msec()
	var memory_before := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var source := await _load_source(path, tree)
	if source != null:
		var built := await _build_downscaled(source, tree)
		if built != null:
			_cache[path] = built
	source = null
	_preparing.erase(path)
	if OS.is_debug_build():
		print("PlayerFrameCache %s: %d ms, texture memory %.0f MB -> %.0f MB" % [
			character, Time.get_ticks_msec() - started,
			memory_before / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		])


static func _load_source(path: String, tree: SceneTree) -> SpriteFrames:
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		# No sub-threads: two big texture graphs loading at once can race in the renderer.
		if ResourceLoader.load_threaded_request(path, "SpriteFrames", false) != OK:
			return ResourceLoader.load(path, "SpriteFrames") as SpriteFrames
	while true:
		status = ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		await tree.process_frame
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		return null
	return ResourceLoader.load_threaded_get(path) as SpriteFrames


static func _build_downscaled(source: SpriteFrames, tree: SceneTree) -> SpriteFrames:
	var result := SpriteFrames.new()
	if result.has_animation(&"default"):
		result.remove_animation(&"default")
	for animation_name in source.get_animation_names():
		var anim := StringName(animation_name)
		result.add_animation(anim)
		result.set_animation_speed(anim, source.get_animation_speed(anim))
		result.set_animation_loop(anim, source.get_animation_loop(anim))
		var count := source.get_frame_count(anim)
		if count == 0:
			continue
		# One animation at a time keeps the CPU-side images small (about 100 MB at most).
		var images: Array = []
		var sizes: Array[Vector2i] = []
		for index in count:
			var texture := source.get_frame_texture(anim, index)
			images.append(texture.get_image() if texture != null else null)
			sizes.append(Vector2i(texture.get_size()) if texture != null else Vector2i.ZERO)
		var task := WorkerThreadPool.add_group_task(_downscale_image.bind(images), count)
		while not WorkerThreadPool.is_group_task_completed(task):
			await tree.process_frame
		WorkerThreadPool.wait_for_group_task_completion(task)
		for index in count:
			var image: Image = images[index]
			var frame_texture: Texture2D
			if image != null and not image.is_empty():
				var small := ImageTexture.create_from_image(image)
				small.set_size_override(sizes[index])
				frame_texture = small
			else:
				frame_texture = source.get_frame_texture(anim, index)
			result.add_frame(anim, frame_texture, source.get_frame_duration(anim, index))
		images.clear()
		await tree.process_frame
	return result


static func _downscale_image(index: int, images: Array) -> void:
	var image: Image = images[index]
	if image == null or image.is_empty():
		return
	if image.is_compressed():
		image.decompress()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	# Spread edge colors into transparent pixels so resizing leaves no dark fringe.
	image.fix_alpha_edges()
	image.resize(
		maxi(int(image.get_width() / float(DOWNSCALE)), 1),
		maxi(int(image.get_height() / float(DOWNSCALE)), 1),
		Image.INTERPOLATE_LANCZOS
	)
