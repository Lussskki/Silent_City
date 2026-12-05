extends Node
# tmp: ladder/outline capture with visible collision shapes (not part of the game)
# usage: Godot.exe --path . res://tmp/ladder_capture.tscn -- <scene.tscn> <out_dir> <job> [<job> ...]
#   job "ladder:<NodeName>"         -> <Node>_top.png, <Node>_bottom.png, <Node>_player_top.png + prints shape rect
#   job "pt:<name>:<x>:<y>[:<zoom>]" -> <name>.png centred on global (x, y)
const W := 960
const H := 540
var cam: Camera2D
var inst: Node

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	get_tree().debug_collisions_hint = true
	get_window().size = Vector2i(W, H)
	inst = load(a[0]).instantiate()
	add_child(inst)
	for c in inst.find_children("*", "CanvasLayer", true, false):
		if c.name.contains("HUD") or c.name.contains("Loading"):
			c.visible = false
	cam = Camera2D.new()
	add_child(cam)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(a[1]))
	for job in a.slice(2):
		var p: PackedStringArray = job.split(":")
		if p[0] == "pt":
			await shot(Vector2(float(p[2]), float(p[3])), a[1] + "/" + p[1] + ".png", float(p[4]) if p.size() > 4 else 1.0)
		elif p[0] == "ladder":
			await do_ladder(p[1], a[1])
	get_tree().quit()

func do_ladder(nm: String, out: String) -> void:
	var l := inst.find_child(nm, true, false) as Node2D
	if l == null:
		print("MISSING ", nm); return
	var cs: CollisionShape2D = null
	for c in l.get_children():
		if c is CollisionShape2D: cs = c; break
	var r := Rect2(l.global_position, Vector2.ZERO)
	if cs and cs.shape is RectangleShape2D:
		var e: Vector2 = cs.shape.size * 0.5
		var t := cs.global_transform
		r = Rect2(t * -e, Vector2.ZERO).expand(t * e)
	print("LADDER %s rect top=(%.1f,%.1f) bottom=(%.1f,%.1f)" % [nm, r.get_center().x, r.position.y, r.get_center().x, r.end.y])
	await shot(Vector2(r.get_center().x, r.position.y), "%s/%s_top.png" % [out, nm], 1.0)
	await shot(Vector2(r.get_center().x, r.end.y), "%s/%s_bottom.png" % [out, nm], 1.0)
	var pl := inst.find_child("Player", true, false) as CharacterBody2D
	if pl == null:
		print("NO_PLAYER in scene, skipped player_top for ", nm); return
	# drop the player beside the ladder top on the floor side, let physics settle
	for side in [-1, 1]:
		pl.global_position = Vector2(r.get_center().x + side * 40, r.position.y - 80)
		pl.velocity = Vector2.ZERO
		for i in 90:
			await get_tree().physics_frame
		print("PLAYER %s side=%d pos=(%.1f,%.1f) on_floor=%s dy_from_top=%.1f" % [nm, side, pl.global_position.x, pl.global_position.y, pl.is_on_floor(), pl.global_position.y - r.position.y])
	await shot(pl.global_position, "%s/%s_player_top.png" % [out, nm], 1.0)

func shot(pos: Vector2, path: String, zoom: float) -> void:
	cam.global_position = pos
	cam.zoom = Vector2(zoom, zoom)
	for i in 12:
		cam.make_current()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sz := img.get_size()
	img.get_region(Rect2i(maxi(0, (sz.x - W) / 2), maxi(0, (sz.y - H) / 2), mini(W, sz.x), mini(H, sz.y))).save_png(path)
	print("saved ", path)
