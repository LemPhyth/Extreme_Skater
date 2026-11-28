@tool
class_name BoundaryHazard
extends Area2D

@export var width: float = 400.0:
	set(v):
		width = maxf(20.0, v)
		if is_inside_tree():
			rebuild()

@export var height: float = 120.0:
	set(v):
		height = maxf(20.0, v)
		if is_inside_tree():
			rebuild()

@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, height)
	collider.shape = rect


func _on_body_entered(body: Node2D) -> void:
	var s := Skater.from_body(body)
	if s != null:
		s.hit_boundary()
