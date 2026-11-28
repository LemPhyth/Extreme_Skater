@tool
class_name Spikes
extends Area2D

const TEX_WOOD := preload("res://assets/textures/terrain/woodSpikes_high.png")
const TEX_URBAN := preload("res://assets/textures/terrain/warehouseSpikes_high.png")

@export_enum("Wood:0", "Urban:1") var spike_theme: int = 0:
	set(v):
		spike_theme = v
		if is_inside_tree():
			rebuild()

@export var width: float = 128.0:
	set(v):
		width = maxf(24.0, v)
		if is_inside_tree():
			rebuild()

@export var height: float = 56.0:
	set(v):
		height = maxf(20.0, v)
		if is_inside_tree():
			rebuild()

@onready var visual: Sprite2D = $Sprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	var tex: Texture2D = TEX_URBAN if spike_theme == 1 else TEX_WOOD
	visual.texture = tex
	visual.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	visual.region_enabled = true
	var tex_h := float(tex.get_height())
	var scale_y := height / maxf(1.0, tex_h)
	visual.scale = Vector2(scale_y, scale_y)
	visual.region_rect = Rect2(0, 0, width / maxf(0.1, scale_y), tex_h)

	var rect := RectangleShape2D.new()
	rect.size = Vector2(width * 0.88, height * 0.72)
	collider.shape = rect


func _on_body_entered(body: Node2D) -> void:
	var s := Skater.from_body(body)
	if s != null:
		s.hit_spikes(global_position, Vector2.UP.rotated(global_rotation))
