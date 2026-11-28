@tool
class_name RopeSlide
extends Area2D

@export var end_offset: Vector2 = Vector2(400.0, 120.0):
	set(v):
		end_offset = v
		if is_inside_tree():
			rebuild()

@onready var cable_line: Line2D = $CableLine
@onready var start_post: Sprite2D = $StartPost
@onready var end_post: Sprite2D = $EndPost
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	cable_line.points = PackedVector2Array([Vector2.ZERO, end_offset])
	start_post.position = Vector2.ZERO
	end_post.position = end_offset

	var mid := end_offset * 0.5
	var length := maxf(40.0, end_offset.length())
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, 130.0)
	collider.shape = rect
	collider.position = mid
	collider.rotation = end_offset.angle()


func get_start_global() -> Vector2:
	return global_position


func get_end_global() -> Vector2:
	return global_position + end_offset


func _on_body_entered(body: Node2D) -> void:
	var s := Skater.from_body(body)
	if s != null:
		s.try_grab_rope_slide(self)
