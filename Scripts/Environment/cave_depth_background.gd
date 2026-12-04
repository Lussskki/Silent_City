@tool
extends Polygon2D

@export_node_path("Node2D") var player_path := NodePath("../../../Player")
@export_range(-200.0, 4500.0, 10.0) var preview_depth := 600.0
@export_range(0.1, 10.0, 0.1) var transition_response := 3.0

var _depth := 600.0
var _initialized := false


func _process(delta: float) -> void:
	var background_material := material as ShaderMaterial
	if background_material == null:
		return
	var wanted_depth := preview_depth
	if not Engine.is_editor_hint():
		var player := get_node_or_null(player_path) as Node2D
		if player != null:
			wanted_depth = player.global_position.y
	if not _initialized or Engine.is_editor_hint():
		_depth = wanted_depth
		_initialized = true
	else:
		_depth = lerpf(_depth, wanted_depth, 1.0 - exp(-transition_response * delta))
	background_material.set_shader_parameter("exploration_y", _depth)