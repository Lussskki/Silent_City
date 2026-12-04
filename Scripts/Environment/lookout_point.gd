extends Area2D
## Hilltop lookout: the first time the player reaches it, the camera glides to a
## landmark (the cemetery crypt by default), frames it, holds, then returns.
## Works through Camera2D.offset and the scene's camera_normal_zoom, so the
## scene's own camera script keeps full control of following the player.

@export var focus_target: NodePath
## World-space shift from the target's origin to the centre of the framed view.
@export var focus_offset := Vector2(40.0, 30.0)
## Zoom used while framing the landmark (scene default is 1.9; lower = wider).
@export var lookout_zoom := 1.55
@export var pan_time := 2.2
@export var hold_time := 2.0
@export var return_time := 1.6
@export var one_shot := true

var _used := false
var _tween: Tween
var _cam: Camera2D
var _rig: Node
var _base_zoom := 0.0
var _target: Node2D
var weight := 0.0:
	set(value):
		weight = value
		_apply()


func _ready() -> void:
	process_physics_priority = 30  # after the scene camera script (20)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _used and one_shot:
		return
	if not body.is_in_group("player"):
		return
	_cam = body.get_node_or_null("Camera2D") as Camera2D
	_target = get_node_or_null(focus_target) as Node2D
	if _cam == null or _target == null:
		return
	_rig = body.get_parent()
	if _rig != null and "camera_normal_zoom" in _rig:
		_base_zoom = _rig.camera_normal_zoom
	else:
		_rig = null
	_used = true
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "weight", 1.0, pan_time)
	_tween.tween_interval(hold_time)
	_tween.tween_property(self, "weight", 0.0, return_time)
	_tween.tween_callback(_finish)


func _physics_process(_delta: float) -> void:
	if weight > 0.0:
		_apply()


func _apply() -> void:
	if _cam == null or _target == null:
		return
	if _rig != null:
		_rig.camera_normal_zoom = lerpf(_base_zoom, lookout_zoom, weight)
		_cam.zoom = Vector2.ONE * _rig.camera_normal_zoom
	var desired := _target.global_position + focus_offset
	_cam.offset = (desired - _cam.global_position) * weight


func _finish() -> void:
	if _cam != null:
		_cam.offset = Vector2.ZERO
	if _rig != null:
		_rig.camera_normal_zoom = _base_zoom
