extends Control

# Full-screen explorer's map (toggle_map action, default M). Discovery is tracked
# continuously in cheap 256x192 world cells; the painted map is only rendered
# while open, from textures cached on first open.

const PAPER := preload("res://Resources/UI/Map/parchment_alpha.png")
const FRAME := preload("res://Resources/UI/Map/map_frame.png")
const TITLE_PLATE := preload("res://Resources/UI/Map/map_title_plate.png")
const ROCK_FILL := preload("res://Resources/UI/Map/map_fill_rock.png")
const WOOD_FILL := preload("res://Resources/UI/Map/map_fill_wood.png")
const NOISE := preload("res://Resources/UI/Map/map_fog_noise.png")
const MARKER := preload("res://Resources/UI/Map/map_player_marker.png")
const ICON_LIFT := preload("res://Resources/UI/Map/map_icon_lift.png")
const ICON_SAVE := preload("res://Resources/UI/Map/map_icon_save.png")
const ICON_BRIDGE := preload("res://Resources/UI/Map/map_icon_bridge.png")
const ICON_LANTERN := preload("res://Resources/UI/Map/map_icon_lantern.png")
const ICON_HOUSE := preload("res://Resources/UI/Map/map_icon_house.png")
const ICON_TREE := preload("res://Resources/UI/Map/map_icon_tree.png")
const ICON_BUSH := preload("res://Resources/UI/Map/map_icon_bush.png")
const ICON_GRAVE := preload("res://Resources/UI/Map/map_icon_grave.png")
const ICON_FENCE := preload("res://Resources/UI/Map/map_icon_fence.png")
const ICON_FIRE := preload("res://Resources/UI/Map/map_icon_fire.png")
const ICON_SIGN := preload("res://Resources/UI/Map/map_icon_sign.png")
const ICON_LADDER := preload("res://Resources/UI/Map/map_icon_ladder.png")
const ICON_CRYSTAL := preload("res://Resources/UI/Map/map_icon_crystal.png")
const ICON_SPIKE := preload("res://Resources/UI/Map/map_icon_spike.png")
const ICON_ROCK := preload("res://Resources/UI/Map/map_icon_rock.png")
const ICON_WATERFALL := preload("res://Resources/UI/Map/map_icon_waterfall.png")
const ICON_SEA := preload("res://Resources/UI/Map/map_icon_sea.png")
# Red skull = boss (optional_boss with a boss_id, e.g. the Minotaur); yellow skull = regular enemy.
const ICON_ENEMY := preload("res://Resources/UI/Map/map_icon_enemy.png")
const ICON_ENEMY_MINOR := preload("res://Resources/UI/Map/map_icon_enemy_minor.png")
const COMPASS := preload("res://Resources/UI/Map/map_compass.png")
const MAP_SHADER := preload("res://Resources/UI/Map/explorer_map.gdshader")
const SESSION_KEY := &"silent_city_explored_maps"
const TOGGLE_ACTION := &"toggle_map"
const CELL_SIZE := Vector2(256,192)
const LIFT_SCRIPT := "res://Scripts/wooden_lift.gd"
const SAVE_SCRIPT := "res://Scripts/Environment/underground_save_place.gd"
# Map icon per object script; add one line here (and one PNG) to show a new object type.
const ICON_BY_SCRIPT := {
 LIFT_SCRIPT: ICON_LIFT,
 SAVE_SCRIPT: ICON_SAVE,
 "res://Scripts/sagging_bridge.gd": ICON_BRIDGE,
 "res://Scripts/Environment/proximity_lantern.gd": ICON_LANTERN,
 "res://Scripts/Environment/bridge_waterfall.gd": ICON_WATERFALL,
 "res://Scripts/Environment/waterfall_splash.gd": ICON_WATERFALL,
}
const SEA_SCRIPT := "res://Scripts/Environment/sea_water.gd"
# Living enemies (including ones still hidden in their graves) get ICON_ENEMY at their current position.
const ENEMY_SCRIPTS := ["res://Scripts/Enemies/story_enemy.gd","res://Scripts/Enemies/optional_boss.gd"]
const SEA_TINT := Color(0.16,0.62,0.72,0.45)
# Scenery icons by sprite texture file name; first match wins and earlier entries win overlaps.
# Ground/terrain tiles are not listed because the terrain fill already draws them.
const ICON_BY_TEXTURE_WORD := [
 ["house",ICON_HOUSE],["cottage",ICON_HOUSE],["longhouse",ICON_HOUSE],["manor",ICON_HOUSE],
 ["ladder",ICON_LADDER],["signpost",ICON_SIGN],["bridge part",ICON_BRIDGE],
 ["lantern",ICON_LANTERN],["candlestick",ICON_LANTERN],["fire",ICON_FIRE],
 ["headstone",ICON_GRAVE],["coffin",ICON_GRAVE],["skull",ICON_GRAVE],["bone",ICON_GRAVE],["rune stone",ICON_GRAVE],
 ["spike",ICON_SPIKE],["crystal",ICON_CRYSTAL],
 ["tree",ICON_TREE],["bush",ICON_BUSH],["fence",ICON_FENCE],
 ["rock",ICON_ROCK],["pile stones",ICON_ROCK],["stones_redraw",ICON_ROCK],["pillar",ICON_ROCK],["environment - stone",ICON_ROCK],
]
# true: the map draws the level's real sprites, polygons and lines in their own colors;
# false: scenery is drawn as the icons listed in ICON_BY_TEXTURE_WORD instead.
const REAL_SCENERY := true
# Real-art pieces larger than this share of the map area (sky, cave backdrops) are left out.
const MAX_SCENERY_AREA := 0.2
# true: everything shows from the moment the map opens; false: only inside explored cells.
const REVEAL_ALL_ICONS := false
const SCENE_TITLES := {
 "res://Scenes/OuterGraveyardMoonlit.tscn": "Outer Graveyard",
 "res://Scenes/cemetery_road.tscn": "Cemetery Road",
 "res://Scenes/Cemetery.tscn": "Cemetery",
}
const FRAME_MARGIN := 48
const SHEET_MARGIN := Vector2(26,30)
const MASK_MAX_PIXELS := 2048.0
const MIN_VIEW_WIDTH := 900.0
const CREAM := Color(1.0,0.91,0.80)
const TEXT_SHADOW := Color(0.12,0.07,0.05,0.85)

var _player: CharacterBody2D
var _scene: Node
var _scene_key := ""
var _maps: Dictionary = {}
var _explored: Dictionary = {}
var _elapsed := 0.0
var _open := false
var _paused_by_map := false
var _dragging := false
var _pulse := 0.0
var _render_frames := 0

# Map data cached on first open.
var _built := false
var _solids: Array[PackedVector2Array] = []
var _platforms: Array[PackedVector2Array] = []
var _landmarks: Array[Dictionary] = []
var _seas: Array[Control] = []
# Shader-drawn still water (cave pools) shown as a water tint, without the sea icon.
var _pools: Array[Control] = []
var _enemies: Array[Node2D] = []
var _scenery: Array = []
var _scenery_painter: Node2D
var _bounds := Rect2()
var _grid_origin := Vector2i.ZERO
var _grid_size := Vector2i.ONE
var _explored_image: Image
var _explored_texture: ImageTexture
var _explored_rect := Rect2()
var _view_center := Vector2.ZERO
var _view_width := 2000.0

var _canvas: TextureRect
var _render: SubViewport
var _render_rect: ColorRect
var _marks: Control
var _material: ShaderMaterial
var _mask_viewport: SubViewport
var _mask_painter: Node2D

func _ready() -> void:
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 process_mode = Node.PROCESS_MODE_ALWAYS
 focus_mode = Control.FOCUS_NONE
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 visible = false
 _scene = get_parent().get_parent()
 _scene_key = _scene.scene_file_path
 _player = _scene.get_node_or_null("Player") as CharacterBody2D
 _maps = get_tree().get_meta(SESSION_KEY,{})
 var settings := get_node_or_null("/root/GameSettings")
 if settings != null and not settings.pending_load_data.is_empty():
  _maps = {}
 _explored = _maps.get(_scene_key,{})
 _maps[_scene_key] = _explored
 get_tree().set_meta(SESSION_KEY,_maps)
 _build_ui()
 _refresh_discovery()

func is_open() -> bool:
 return _open

func _process(delta: float) -> void:
 if _open:
  _process_open(delta)
  return
 if get_tree().paused or not is_instance_valid(_player):
  return
 _elapsed += delta
 if _elapsed < 0.1:
  return
 _elapsed = 0.0
 _refresh_discovery()

func _input(event: InputEvent) -> void:
 if not _open:
  if event.is_action_pressed(TOGGLE_ACTION) and not event.is_echo() and _can_open():
   get_viewport().set_input_as_handled()
   open_map()
  return
 var is_back_button: bool = event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B
 if (event.is_action_pressed(TOGGLE_ACTION) and not event.is_echo()) or is_back_button:
  get_viewport().set_input_as_handled()
  close_map()
  return
 # The map is one fixed frame fitted to the explored area: no zoom or pan input.
 # Esc / menu_back stay visible to runtime_hud.gd, which closes the map with them.
 if not (event.is_action("ui_cancel") or event.is_action("menu_back")):
  get_viewport().set_input_as_handled()

func _can_open() -> bool:
 if _open or get_tree().paused or not is_instance_valid(_player):
  return false
 var pause_panel := get_parent().get_node_or_null("PauseMenu") as Control
 if pause_panel != null and pause_panel.visible:
  return false
 var focused := get_viewport().gui_get_focus_owner()
 return not (focused is LineEdit or focused is TextEdit)

func open_map() -> void:
 if _open:
  return
 if not _built:
  _build_map_data()
 _refresh_discovery()
 _update_explored_texture()
 if _scenery_painter != null:
  _scenery_painter.queue_redraw()
 _open = true
 visible = true
 mouse_filter = Control.MOUSE_FILTER_STOP
 var focused := get_viewport().gui_get_focus_owner()
 if focused != null:
  focused.release_focus()
 _paused_by_map = not get_tree().paused
 get_tree().paused = true
 # The terrain mask renders on the next frame; refresh the map for a few frames.
 _render_frames = 3
 _fit_view.call_deferred()

func close_map() -> void:
 if not _open:
  return
 _open = false
 _dragging = false
 visible = false
 mouse_filter = Control.MOUSE_FILTER_IGNORE
 if _paused_by_map:
  get_tree().paused = false
 _paused_by_map = false

func _process_open(delta: float) -> void:
 _pulse += delta
 if _render_frames > 0:
  _render_frames -= 1
  _render.render_target_update_mode = SubViewport.UPDATE_ONCE
 _marks.queue_redraw()

# ---------------------------------------------------------------- discovery

func _cell(point: Vector2) -> Vector2i:
 return Vector2i(floori(point.x/CELL_SIZE.x),floori(point.y/CELL_SIZE.y))

func _key(cell: Vector2i) -> String:
 return "%d:%d" % [cell.x,cell.y]

func _refresh_discovery() -> void:
 if not is_instance_valid(_player):
  return
 var cell := _cell(_player.global_position)
 # Reveal a small neighborhood; distant rooms remain hidden until approached.
 for y in range(-1,2):
  for x in range(-1,2):
   _explored[_key(cell+Vector2i(x,y))] = true

func _is_explored(world_position: Vector2) -> bool:
 return _explored.has(_key(_cell(world_position)))

func _update_explored_texture() -> void:
 _explored_image.fill(Color.BLACK)
 var low := Vector2i(1 << 30,1 << 30)
 var high := -low
 for key in _explored:
  var parts := String(key).split(":")
  if parts.size() != 2:
   continue
  var cell := Vector2i(int(parts[0]),int(parts[1]))
  var local := cell-_grid_origin
  if local.x < 0 or local.y < 0 or local.x >= _grid_size.x or local.y >= _grid_size.y:
   continue
  _explored_image.set_pixel(local.x,local.y,Color.WHITE)
  low = low.min(cell)
  high = high.max(cell)
 _explored_texture.update(_explored_image)
 if high.x >= low.x:
  _explored_rect = Rect2(Vector2(low)*CELL_SIZE,Vector2(high-low+Vector2i.ONE)*CELL_SIZE)
 else:
  _explored_rect = Rect2(_player.global_position-CELL_SIZE,CELL_SIZE*2.0)

# ---------------------------------------------------------------- cached map data

func _collect_terrain(node: Node, with_scenery := true) -> void:
 if node is CollisionPolygon2D:
  var polygon := node as CollisionPolygon2D
  if not polygon.disabled and polygon.get_parent() is StaticBody2D and polygon.get_parent().collision_layer != 0:
   _add_shape(polygon.get_global_transform()*polygon.polygon,polygon.one_way_collision)
 elif node is TileMapLayer and node.collision_enabled:
  var layer := node as TileMapLayer
  var to_world := layer.get_global_transform()
  for cell in layer.get_used_cells():
   var data := layer.get_cell_tile_data(cell)
   if data == null or data.get_collision_polygons_count(0) == 0:
    continue
   var center := layer.map_to_local(cell)
   for index in range(data.get_collision_polygons_count(0)):
    var points := data.get_collision_polygon_points(0,index)
    var local := PackedVector2Array()
    for point in points:
     local.append(center+point)
    _add_shape(to_world*local,data.is_collision_polygon_one_way(0,index))
 elif node is CollisionShape2D:
  var collision := node as CollisionShape2D
  if not collision.disabled and collision.get_parent() is StaticBody2D and collision.get_parent().collision_layer != 0 and collision.shape is RectangleShape2D:
   var rect := collision.shape.get_rect()
   var corners := PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
   _add_shape(collision.get_global_transform()*corners,collision.one_way_collision)
 var script := node.get_script() as Script
 if script != null and node is Node2D and ENEMY_SCRIPTS.has(script.resource_path):
  _enemies.append(node)
 elif script != null and node is Node2D and ICON_BY_SCRIPT.has(script.resource_path):
  _landmarks.append({"node": node,"icon": ICON_BY_SCRIPT[script.resource_path],"rank": -1})
 elif script != null and node is Control and script.resource_path == SEA_SCRIPT:
  _seas.append(node)
 elif node is ColorRect and (node as ColorRect).is_visible_in_tree() and (node.name.to_lower().contains("water") or node.name.to_lower().contains("pool")):
  _pools.append(node)
 elif not REAL_SCENERY and (node is Sprite2D or node is AnimatedSprite2D) and (node as CanvasItem).is_visible_in_tree():
  var file := _texture_file(node)
  for rank in range(ICON_BY_TEXTURE_WORD.size()):
   if file.contains(ICON_BY_TEXTURE_WORD[rank][0]):
    _landmarks.append({"node": node,"icon": ICON_BY_TEXTURE_WORD[rank][1],"rank": rank})
    break
 # HUD layers, parallax backdrops and the player are not part of the drawn level.
 if node is CanvasLayer or node is Parallax2D or node == _player:
  with_scenery = false
 # Shader-painted polygons (cave walls) only look right with their shader; the terrain fill shows them instead.
 if REAL_SCENERY and with_scenery and (node is Sprite2D or node is AnimatedSprite2D or (node is Polygon2D and (node as Polygon2D).material == null)) and (node as CanvasItem).is_visible_in_tree():
  _scenery.append(node)
 for child in node.get_children():
  _collect_terrain(child,with_scenery)

func _texture_file(node: Node) -> String:
 var texture: Texture2D
 if node is Sprite2D:
  texture = (node as Sprite2D).texture
 else:
  var animated := node as AnimatedSprite2D
  if animated.sprite_frames != null and animated.sprite_frames.has_animation(animated.animation) and animated.sprite_frames.get_frame_count(animated.animation) > 0:
   texture = animated.sprite_frames.get_frame_texture(animated.animation,0)
 while texture is AtlasTexture:
  texture = (texture as AtlasTexture).atlas
 return texture.resource_path.get_file().to_lower() if texture != null else ""

func _add_shape(points: PackedVector2Array, one_way: bool) -> void:
 if points.size() < 3:
  return
 if Geometry2D.triangulate_polygon(points).is_empty():
  points = Geometry2D.convex_hull(points)
  if points.size() < 3:
   return
 (_platforms if one_way else _solids).append(points)

func _build_map_data() -> void:
 _built = true
 _collect_terrain(_scene)
 _landmarks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rank"] < b["rank"])
 var has_bounds := false
 for list in [_solids,_platforms]:
  for polygon: PackedVector2Array in list:
   for point in polygon:
    if not has_bounds:
     _bounds = Rect2(point,Vector2.ZERO)
     has_bounds = true
    else:
     _bounds = _bounds.expand(point)
 if not has_bounds:
  _bounds = Rect2(_player.global_position-CELL_SIZE*4.0,CELL_SIZE*8.0)
 _bounds = _bounds.grow(CELL_SIZE.x)
 _prepare_scenery()
 _grid_origin = _cell(_bounds.position)-Vector2i.ONE
 _grid_size = _cell(_bounds.end)-_grid_origin+Vector2i(2,2)
 _explored_image = Image.create(_grid_size.x,_grid_size.y,false,Image.FORMAT_L8)
 _explored_texture = ImageTexture.create_from_image(_explored_image)
 # Rasterize collision geometry once into a small mask texture.
 var resolution := maxf(6.0,maxf(_bounds.size.x,_bounds.size.y)/MASK_MAX_PIXELS)
 var mask_size := Vector2i(ceili(_bounds.size.x/resolution),ceili(_bounds.size.y/resolution))
 _mask_viewport = SubViewport.new()
 _mask_viewport.name = "TerrainMask"
 _mask_viewport.size = mask_size
 _mask_viewport.transparent_bg = true
 _mask_viewport.disable_3d = true
 _mask_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
 _mask_painter = Node2D.new()
 _mask_painter.scale = Vector2.ONE/resolution
 _mask_painter.position = -_bounds.position/resolution
 _mask_painter.draw.connect(_draw_mask)
 _mask_viewport.add_child(_mask_painter)
 add_child(_mask_viewport)
 _material.set_shader_parameter("terrain_mask",_mask_viewport.get_texture())
 _material.set_shader_parameter("mask_origin",_bounds.position)
 _material.set_shader_parameter("mask_world_size",Vector2(mask_size)*resolution)
 _material.set_shader_parameter("explored_mask",_explored_texture)
 _material.set_shader_parameter("grid_origin",Vector2(_grid_origin)*CELL_SIZE)
 _material.set_shader_parameter("grid_world_size",Vector2(_grid_size)*CELL_SIZE)

func _prepare_scenery() -> void:
 # Drop backdrop-sized pieces and order the rest like the game does (z index, then tree order).
 var max_area := _bounds.get_area()*MAX_SCENERY_AREA
 var entries := []
 for index in range(_scenery.size()):
  var item := _scenery[index] as Node2D
  var area := _scenery_world_rect(item).get_area()
  if area <= 0.0 or area > max_area:
   continue
  entries.append([_effective_z(item),index,item])
 entries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
 _scenery.clear()
 for entry in entries:
  _scenery.append(entry[2])
 _scenery_painter = Node2D.new()
 _scenery_painter.name = "Scenery"
 _scenery_painter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
 _scenery_painter.draw.connect(_draw_scenery)
 _render.add_child(_scenery_painter)

func _effective_z(item: Node2D) -> int:
 var z := 0
 var node: Node = item
 while node is CanvasItem:
  z += (node as CanvasItem).z_index
  if not (node as CanvasItem).z_as_relative:
   break
  node = node.get_parent()
 return z

func _scenery_local_rect(item: Node2D) -> Rect2:
 if item is Sprite2D:
  return (item as Sprite2D).get_rect()
 if item is AnimatedSprite2D:
  var texture := _animated_texture(item as AnimatedSprite2D)
  if texture == null:
   return Rect2()
  var animated := item as AnimatedSprite2D
  return Rect2(animated.offset-(texture.get_size()*0.5 if animated.centered else Vector2.ZERO),texture.get_size())
 var points: PackedVector2Array = (item as Polygon2D).polygon if item is Polygon2D else (item as Line2D).points
 if points.is_empty():
  return Rect2()
 var rect := Rect2(points[0],Vector2.ZERO)
 for point in points:
  rect = rect.expand(point)
 return rect.grow((item as Line2D).width*0.5) if item is Line2D else rect

func _scenery_world_rect(item: Node2D) -> Rect2:
 var local := _scenery_local_rect(item)
 if not local.has_area():
  return Rect2()
 return item.get_global_transform()*local

func _animated_texture(animated: AnimatedSprite2D) -> Texture2D:
 if animated.sprite_frames == null or not animated.sprite_frames.has_animation(animated.animation) or animated.sprite_frames.get_frame_count(animated.animation) == 0:
  return null
 return animated.sprite_frames.get_frame_texture(animated.animation,clampi(animated.frame,0,animated.sprite_frames.get_frame_count(animated.animation)-1))

func _draw_scenery() -> void:
 # Drawn in world coordinates; the painter's transform maps them onto the map view.
 for entry in _scenery:
  if not is_instance_valid(entry):
   continue
  var item := entry as Node2D
  if not item.is_visible_in_tree():
   continue
  if not (REVEAL_ALL_ICONS or _is_explored(item.global_position)):
   continue
  var color := item.modulate*item.self_modulate
  _scenery_painter.draw_set_transform_matrix(item.get_global_transform())
  if item is Sprite2D:
   var sprite := item as Sprite2D
   if sprite.texture == null:
    continue
   var source := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO,sprite.texture.get_size())
   var frame_size := source.size/Vector2(sprite.hframes,sprite.vframes)
   source = Rect2(source.position+Vector2(sprite.frame_coords)*frame_size,frame_size)
   var rect := sprite.get_rect()
   if sprite.flip_h:
    rect = Rect2(rect.position.x+rect.size.x,rect.position.y,-rect.size.x,rect.size.y)
   if sprite.flip_v:
    rect = Rect2(rect.position.x,rect.position.y+rect.size.y,rect.size.x,-rect.size.y)
   _scenery_painter.draw_texture_rect_region(sprite.texture,rect,source,color)
  elif item is AnimatedSprite2D:
   var texture := _animated_texture(item as AnimatedSprite2D)
   if texture != null:
    _scenery_painter.draw_texture_rect(texture,_scenery_local_rect(item),false,color)
  elif item is Polygon2D:
   var polygon := item as Polygon2D
   if polygon.polygon.size() < 3:
    continue
   if polygon.texture != null and polygon.uv.size() == polygon.polygon.size():
    var uvs := PackedVector2Array()
    for uv in polygon.uv:
     uvs.append(uv/polygon.texture.get_size())
    _scenery_painter.draw_colored_polygon(polygon.polygon,polygon.color*color,uvs,polygon.texture)
   else:
    _scenery_painter.draw_colored_polygon(polygon.polygon,polygon.color*color)
  else:
   var line := item as Line2D
   if line.points.size() >= 2:
    _scenery_painter.draw_polyline(line.points,line.default_color*color,line.width)
 _scenery_painter.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_mask() -> void:
 for polygon in _platforms:
  _mask_painter.draw_colored_polygon(polygon,Color(0,1,0))
 for polygon in _solids:
  _mask_painter.draw_colored_polygon(polygon,Color(1,0,0))

# ---------------------------------------------------------------- UI and view

func _build_ui() -> void:
 var backdrop := ColorRect.new()
 backdrop.name = "Backdrop"
 backdrop.color = Color(0.04,0.035,0.06,0.8)
 backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(backdrop)
 backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var sheet := Control.new()
 sheet.name = "Sheet"
 sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
 add_child(sheet)
 sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
 sheet.offset_left = SHEET_MARGIN.x
 sheet.offset_top = SHEET_MARGIN.y
 sheet.offset_right = -SHEET_MARGIN.x
 sheet.offset_bottom = -SHEET_MARGIN.y
 # The painted map renders into a cached viewport, refreshed only when the view changes.
 _render = SubViewport.new()
 _render.name = "MapRender"
 _render.disable_3d = true
 _render.transparent_bg = false
 _render.render_target_update_mode = SubViewport.UPDATE_DISABLED
 _render_rect = ColorRect.new()
 _material = ShaderMaterial.new()
 _material.shader = MAP_SHADER
 _material.set_shader_parameter("paper_tex",PAPER)
 _material.set_shader_parameter("rock_tex",ROCK_FILL)
 _material.set_shader_parameter("wood_tex",WOOD_FILL)
 _material.set_shader_parameter("noise_tex",NOISE)
 _render_rect.material = _material
 _render.add_child(_render_rect)
 add_child(_render)
 _canvas = TextureRect.new()
 _canvas.name = "MapCanvas"
 _canvas.texture = _render.get_texture()
 _canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
 _canvas.stretch_mode = TextureRect.STRETCH_SCALE
 _canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
 sheet.add_child(_canvas)
 _canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,FRAME_MARGIN-6)
 _canvas.resized.connect(_on_canvas_resized)
 _marks = Control.new()
 _marks.name = "Marks"
 _marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
 _marks.clip_contents = true
 _canvas.add_child(_marks)
 _marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 _marks.draw.connect(_draw_marks)
 var frame := NinePatchRect.new()
 frame.name = "Frame"
 frame.texture = FRAME
 frame.draw_center = false
 frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
 frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
 frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
 for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
  frame.set_patch_margin(side,FRAME_MARGIN)
 sheet.add_child(frame)
 frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var plate := NinePatchRect.new()
 plate.name = "TitlePlate"
 plate.texture = TITLE_PLATE
 plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
 plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
 for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
  plate.set_patch_margin(side,18)
 sheet.add_child(plate)
 plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
 plate.offset_left = -150
 plate.offset_right = 150
 plate.offset_top = -22
 plate.offset_bottom = 30
 var title := _make_label(SCENE_TITLES.get(_scene_key,"Explored"),22)
 plate.add_child(title)
 title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var hint := _make_label("%s / Esc  Close" % _toggle_key_name(),15)
 sheet.add_child(hint)
 hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 hint.offset_top = -FRAME_MARGIN+6
 hint.offset_bottom = -4

func _make_label(text: String, font_size: int) -> Label:
 var label := Label.new()
 label.text = text
 label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 label.add_theme_font_size_override("font_size",font_size)
 label.add_theme_color_override("font_color",CREAM)
 label.add_theme_color_override("font_shadow_color",TEXT_SHADOW)
 label.add_theme_constant_override("shadow_offset_x",1)
 label.add_theme_constant_override("shadow_offset_y",1)
 return label

func _toggle_key_name() -> String:
 if not InputMap.has_action(TOGGLE_ACTION):
  return "M"
 for event in InputMap.action_get_events(TOGGLE_ACTION):
  if event is InputEventKey:
   var key := event as InputEventKey
   return OS.get_keycode_string(key.keycode if key.keycode != KEY_NONE else key.physical_keycode)
 return "M"

func _on_canvas_resized() -> void:
 if _render_rect == null:
  return
 var pixels := Vector2i(maxi(16,int(_canvas.size.x)),maxi(16,int(_canvas.size.y)))
 _render.size = pixels
 _render_rect.size = Vector2(pixels)
 if _open:
  _apply_view()

func _aspect() -> float:
 return maxf(_canvas.size.x,1.0)/maxf(_canvas.size.y,1.0)

func _view_size() -> Vector2:
 return Vector2(_view_width,_view_width/_aspect())

func _world_per_pixel() -> float:
 return _view_width/maxf(_canvas.size.x,1.0)

func _max_view_width() -> float:
 return maxf(MIN_VIEW_WIDTH,maxf(_bounds.size.x,_bounds.size.y*_aspect())*1.1)

func _fit_view() -> void:
 _on_canvas_resized()
 # The whole level fits in one frame; unexplored parts stay hidden under the fog.
 var area := _bounds
 _view_width = maxf(MIN_VIEW_WIDTH,maxf(area.size.x,area.size.y*_aspect())*1.02)
 _view_center = area.get_center()
 _apply_view()

func _zoom_at(factor: float, local_point: Vector2) -> void:
 var view := _view_size()
 var origin := _view_center-view*0.5
 var anchor := origin+local_point/_canvas.size*view
 _view_width = clampf(_view_width*factor,MIN_VIEW_WIDTH,_max_view_width())
 var new_view := _view_size()
 _view_center = anchor-local_point/_canvas.size*new_view+new_view*0.5
 _apply_view()

func _apply_view() -> void:
 if not _built:
  return
 _view_center = _view_center.clamp(_bounds.position,_bounds.end)
 var view := _view_size()
 _material.set_shader_parameter("view_origin",_view_center-view*0.5)
 _material.set_shader_parameter("view_size",view)
 _material.set_shader_parameter("canvas_px",_canvas.size)
 if _scenery_painter != null:
  var pixels_per_unit := Vector2(_render.size)/view
  _scenery_painter.transform = Transform2D(0.0,pixels_per_unit,0.0,-(_view_center-view*0.5)*pixels_per_unit)
 _render.render_target_update_mode = SubViewport.UPDATE_ONCE
 _marks.queue_redraw()

func _to_canvas(world_position: Vector2) -> Vector2:
 var view := _view_size()
 return ((world_position-(_view_center-view*0.5))/view*_canvas.size).round()

func _draw_marks() -> void:
 if not _built:
  return
 var compass_size := clampf(_canvas.size.y*0.2,80.0,150.0)
 _marks.draw_texture_rect(COMPASS,Rect2(Vector2(14,_canvas.size.y-compass_size-10),Vector2.ONE*compass_size),false,Color(1,1,1,0.75))
 # Icons that would overlap one already drawn are skipped, so gameplay landmarks win over scenery.
 var occupied := {}
 # Water shows only over explored cells, so a big sea appears piece by piece as it is discovered.
 for sea in _seas:
  if not is_instance_valid(sea):
   continue
  var area := sea.get_global_rect()
  _draw_water(area)
  if REVEAL_ALL_ICONS or _is_explored(area.get_center()):
   _place_icon(occupied,ICON_SEA,area.get_center())
 for pool in _pools:
  if is_instance_valid(pool) and pool.is_visible_in_tree():
   _draw_water(pool.get_global_rect())
 # Freed nodes (collected / defeated) drop out.
 for landmark in _landmarks:
  var node = landmark["node"]
  if not is_instance_valid(node) or not (REVEAL_ALL_ICONS or _is_explored(node.global_position)):
   continue
  _place_icon(occupied,landmark["icon"],node.global_position)
 # Enemies draw over other icons so they are never hidden; defeated ones drop out.
 for enemy in _enemies:
  if not is_instance_valid(enemy) or enemy.get("dead") == true:
   continue
  if not (REVEAL_ALL_ICONS or _is_explored(enemy.global_position)):
   continue
  var boss_id = enemy.get("boss_id")
  var enemy_icon: Texture2D = ICON_ENEMY if boss_id != null and str(boss_id) != "" else ICON_ENEMY_MINOR
  _marks.draw_texture(enemy_icon,_to_canvas(enemy.global_position)-enemy_icon.get_size()*0.5)
 if not is_instance_valid(_player):
  return
 var at := _to_canvas(_player.global_position)
 var wave := 0.5+0.5*sin(_pulse*4.0)
 _marks.draw_arc(at,22.0+wave*8.0,0.0,TAU,40,Color(1.0,0.6,0.22,0.65*(1.0-wave)),2.0,true)
 _marks.draw_texture(MARKER,at-MARKER.get_size()*0.5)

func _draw_water(area: Rect2) -> void:
 if REVEAL_ALL_ICONS:
  var full_top_left := _to_canvas(area.position)
  _marks.draw_rect(Rect2(full_top_left,_to_canvas(area.end)-full_top_left),SEA_TINT)
  return
 var low := _cell(area.position)
 var high := _cell(area.end)
 for y in range(low.y,high.y+1):
  for x in range(low.x,high.x+1):
   if not _explored.has(_key(Vector2i(x,y))):
    continue
   var piece := area.intersection(Rect2(Vector2(x,y)*CELL_SIZE,CELL_SIZE))
   if piece.has_area():
    var top_left := _to_canvas(piece.position)
    _marks.draw_rect(Rect2(top_left,_to_canvas(piece.end)-top_left),SEA_TINT)

func _place_icon(occupied: Dictionary, icon: Texture2D, world_position: Vector2) -> void:
 var rect := Rect2(_to_canvas(world_position)-icon.get_size()*0.5,icon.get_size())
 if not Rect2(Vector2.ZERO,_canvas.size).intersects(rect):
  return
 var cell := Vector2i((rect.position/rect.size).floor())
 for y in range(-1,2):
  for x in range(-1,2):
   for other: Rect2 in occupied.get(cell+Vector2i(x,y),[]):
    if other.intersects(rect):
     return
 if not occupied.has(cell):
  occupied[cell] = []
 occupied[cell].append(rect)
 _marks.draw_texture(icon,rect.position)

# ---------------------------------------------------------------- save data

func get_save_state() -> Dictionary:
 return {"explored_maps":_maps.duplicate(true)}

func apply_save_state(state: Dictionary) -> void:
 var saved = state.get("explored_maps",{})
 if not saved is Dictionary:
  return
 _maps = saved.duplicate(true)
 _explored = _maps.get(_scene_key,{})
 _maps[_scene_key] = _explored
 get_tree().set_meta(SESSION_KEY,_maps)
 if _open:
  _update_explored_texture()
  _apply_view()
