@tool
class_name CameraZone
extends Area2D

signal player_entered_zone(zone: CameraZone)
signal player_exited_zone(zone: CameraZone)

@export var radius: float = 400.0:
	set(v):
		radius = maxf(40.0, v)
		if is_inside_tree():
			rebuild()
@export var zoom_factor: float = 1.0
@export var cam_type: int = 0
@export var cam_center_offset: Vector2 = Vector2.ZERO

@onready var collider: CollisionShape2D = $CollisionShape2D
var _player_bodies_inside: int = 0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	var c := CircleShape2D.new()
	c.radius = radius
	collider.shape = c


func get_focus_position() -> Vector2:
	return global_position + cam_center_offset


func _on_body_entered(body: Node2D) -> void:
	if Skater.from_body(body) == null:
		return
	_player_bodies_inside += 1
	if _player_bodies_inside == 1:
		player_entered_zone.emit(self)


func _on_body_exited(body: Node2D) -> void:
	if Skater.from_body(body) == null:
		return
	_player_bodies_inside = maxi(0, _player_bodies_inside - 1)
	if _player_bodies_inside == 0:
		player_exited_zone.emit(self)
