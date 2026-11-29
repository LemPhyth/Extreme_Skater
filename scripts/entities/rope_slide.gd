@tool
class_name RopeSlide
extends Area2D

const TEX_TRUNK_CAP := preload("res://assets/sprites/gameObjects/RopeTreeTrunk.png")
const TEX_TRUNK_TILE := preload("res://assets/sprites/gameObjects/RopeTreeTrunk_tile.png")

@export var end_offset: Vector2 = Vector2(400.0, 120.0):
	set(v):
		end_offset = v
		if is_inside_tree():
			rebuild()

@export var post_height: float = 220.0:
	set(v):
		post_height = maxf(48.0, v)
		if is_inside_tree():
			rebuild()

@onready var cable_line: Line2D = $CableLine
@onready var start_post: Sprite2D = $StartPost
@onready var end_post: Sprite2D = $EndPost
@onready var start_trunk_cap: Sprite2D = $StartTrunkCap
@onready var end_trunk_cap: Sprite2D = $EndTrunkCap
@onready var start_trunk_shaft: Sprite2D = $StartTrunkShaft
@onready var end_trunk_shaft: Sprite2D = $EndTrunkShaft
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

	var cap_offset := Vector2(0.0, 20.0)
	var shaft_top_y := 52.0
	var shaft_rect := Rect2(0.0, 0.0, 8.0, post_height)

	if start_trunk_cap != null:
		start_trunk_cap.texture = TEX_TRUNK_CAP
		start_trunk_cap.position = cap_offset
	if end_trunk_cap != null:
		end_trunk_cap.texture = TEX_TRUNK_CAP
		end_trunk_cap.position = end_offset + cap_offset

	if start_trunk_shaft != null:
		start_trunk_shaft.texture = TEX_TRUNK_TILE
		start_trunk_shaft.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		start_trunk_shaft.region_enabled = true
		start_trunk_shaft.region_rect = shaft_rect
		start_trunk_shaft.position = Vector2(0.0, shaft_top_y)
	if end_trunk_shaft != null:
		end_trunk_shaft.texture = TEX_TRUNK_TILE
		end_trunk_shaft.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		end_trunk_shaft.region_enabled = true
		end_trunk_shaft.region_rect = shaft_rect
		end_trunk_shaft.position = end_offset + Vector2(0.0, shaft_top_y)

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
