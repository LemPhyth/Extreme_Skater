@tool
class_name SignPost
extends Node2D

const TEX_DANGER := preload("res://assets/sprites/gameObjects/Danger.png")
const TEX_ROPE := preload("res://assets/sprites/gameObjects/Rope.png")
const TEX_DIR := preload("res://assets/sprites/gameObjects/ChangeDirection.png")
const TEX_ARROW := preload("res://assets/sprites/florestSprites/Sign_Arrow.png")

@export_enum("Danger:0", "Arrow:1", "Rope:2", "ChangeDirection:3") var sign_type: int = 0:
	set(v):
		sign_type = v
		if is_inside_tree():
			rebuild()

@export var is_flipped: bool = false:
	set(v):
		is_flipped = v
		if is_inside_tree():
			rebuild()

@onready var base_sprite: Sprite2D = $BaseSprite
@onready var plaque_sprite: Sprite2D = $PlaqueSprite


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	match sign_type:
		1:
			plaque_sprite.texture = TEX_ARROW
		2:
			plaque_sprite.texture = TEX_ROPE
		3:
			plaque_sprite.texture = TEX_DIR
		_:
			plaque_sprite.texture = TEX_DANGER
	plaque_sprite.flip_h = is_flipped
	base_sprite.flip_h = is_flipped
