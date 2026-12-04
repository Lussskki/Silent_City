extends Node2D

## Rope bridge: the deck dips under the player's feet and the dip follows them along the
## bridge (deepest where they stand, less near the banks). Planks and the walking surface
## are driven from code; the old centred "sag" animation is no longer played.

const DECK_LENGTH := 512.0
## Extra dip under the player (deck pixels) when standing in the middle.
@export var max_sag := 36.0
## How deep it still dips right next to a bank (fraction of max_sag).
@export_range(0.0, 1.0) var bank_sag_fraction := 0.35
## How fast the dip follows the player along the deck, and how fast it settles in/out.
@export var follow_speed := 9.0
@export var settle_time := 0.3

@onready var player_trigger: Area2D = $PlayerTrigger
@onready var bridge_deck: Node2D = $BridgeDeck
@onready var walking_collision: CollisionPolygon2D = $BridgeDeck/WalkingSurface/CollisionPolygon2D

var is_lowered := false
var planks: Array[Node2D] = []
var _rest_y: PackedFloat32Array = []
var _rest_rotation: PackedFloat32Array = []
var _load_x := DECK_LENGTH * 0.5
var _weight := 0.0


func _ready() -> void:
	process_physics_priority = -1
	for child in bridge_deck.get_children():
		if child is AnimatableBody2D:
			planks.append(child)
	planks.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.position.x < b.position.x)
	for plank in planks:
		_rest_y.append(plank.position.y)
		_rest_rotation.append(plank.rotation)
	_apply_deck()


func _physics_process(delta: float) -> void:
	var standing_x := _standing_deck_x()
	is_lowered = standing_x >= 0.0
	if is_lowered:
		var target := clampf(standing_x, 24.0, DECK_LENGTH - 24.0)
		# Jump straight under the player when they land; then glide with them.
		if _weight <= 0.0:
			_load_x = target
		else:
			_load_x = lerpf(_load_x, target, 1.0 - exp(-follow_speed * delta))
	_weight = move_toward(_weight, 1.0 if is_lowered else 0.0, delta / maxf(settle_time, 0.01))
	_apply_deck()


func _standing_deck_x() -> float:
	for body in player_trigger.get_overlapping_bodies():
		if body.is_in_group("Player") and _is_standing_on_deck(body):
			return bridge_deck.to_local(body.global_position).x
	return -1.0


## Extra downward dip at deck x for the current load point and weight.
func _dip(x: float) -> float:
	if _weight <= 0.0:
		return 0.0
	var p := clampf(_load_x, 1.0, DECK_LENGTH - 1.0)
	var t := x / p if x <= p else (DECK_LENGTH - x) / (DECK_LENGTH - p)
	t = clampf(t, 0.0, 1.0)
	var shape := sin(t * PI * 0.5)
	var centre_factor := 4.0 * p * (DECK_LENGTH - p) / (DECK_LENGTH * DECK_LENGTH)
	var depth := max_sag * lerpf(bank_sag_fraction, 1.0, centre_factor)
	return depth * shape * smoothstep(0.0, 1.0, _weight)


## Resting top of the deck at x (through the planks' resting tops; banks at -22).
func _rest_top(x: float) -> float:
	var previous := Vector2(0.0, -22.0)
	for index in planks.size():
		var point := Vector2(planks[index].position.x, _rest_y[index] - 8.0)
		if x <= point.x:
			return lerpf(previous.y, point.y, (x - previous.x) / maxf(point.x - previous.x, 0.001))
		previous = point
	var end := Vector2(DECK_LENGTH, -22.0)
	return lerpf(previous.y, end.y, clampf((x - previous.x) / maxf(end.x - previous.x, 0.001), 0.0, 1.0))


func _apply_deck() -> void:
	if planks.is_empty():
		return
	for index in planks.size():
		var plank := planks[index]
		var x := plank.position.x
		# Under load the resting centre sag gives way to the dip at the player's feet.
		var w := smoothstep(0.0, 1.0, _weight)
		plank.position.y = lerpf(_rest_y[index], _rest_y[0], w) + _dip(x)
		var slope := (_dip(x + 8.0) - _dip(x - 8.0)) / 16.0
		plank.rotation = lerpf(_rest_rotation[index], 0.0, w) + atan(slope)
	var surface := PackedVector2Array()
	surface.append(Vector2(-64.0, -22.0))
	for index in range(17):
		var x := float(index) * 32.0
		surface.append(Vector2(x, lerpf(_rest_top(x), -22.0, smoothstep(0.0, 1.0, _weight)) + _dip(x)))
	surface.append(Vector2(576.0, -22.0))
	surface.append(Vector2(576.0, 64.0))
	surface.append(Vector2(-64.0, 64.0))
	if walking_collision.polygon != surface:
		walking_collision.polygon = surface


func _is_standing_on_deck(body: Node2D) -> bool:
	var character := body as CharacterBody2D
	if character == null or not character.is_on_floor():
		return false
	var deck_x := bridge_deck.to_local(character.global_position).x
	if deck_x <= 0.0 or deck_x >= DECK_LENGTH:
		return false
	# The broad trigger includes both banks; only the actual deck should carry weight.
	var query := PhysicsRayQueryParameters2D.create(
		character.global_position,
		character.global_position + Vector2(0.0, 80.0),
		character.collision_mask,
		[character.get_rid()]
	)
	var floor_hit := get_world_2d().direct_space_state.intersect_ray(query)
	return floor_hit.get("collider") == walking_collision.get_parent()
