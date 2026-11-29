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
	# Exact TriggerSpikes::init (bIphone4=true): native 1.0x HD texture (height = 84 px), tiled horizontally by width
	visual.scale = Vector2.ONE
	visual.region_rect = Rect2(0, 0, width, tex_h)

	var rect := RectangleShape2D.new()
	rect.size = Vector2(width * 0.88, maxf(height * 0.85, tex_h * 0.68))
	collider.shape = rect


func _on_body_entered(body: Node2D) -> void:
	var s := Skater.from_body(body)
	if s != null:
		s.hit_spikes(global_position, Vector2.UP.rotated(global_rotation))
