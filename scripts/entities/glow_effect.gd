@tool
class_name GlowEffect
extends Node2D

const GLOW_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/gameObjects/Glow.png"),
	preload("res://assets/sprites/gameObjects/Glow1.png"),
	preload("res://assets/sprites/gameObjects/Glow2.png"),
]

@export var pulse_frequency: float = 2.0
@export var glow_scale: float = 1.0

@onready var glow_sprite: Sprite2D = $GlowSprite

var _t: float = 0.0
var _frame_t: float = 0.0


func _ready() -> void:
	_t = randf() * TAU
	_frame_t = randf() * float(GLOW_FRAMES.size())
	glow_sprite.scale = Vector2.ONE * glow_scale
	glow_sprite.texture = GLOW_FRAMES[0]


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var speed := maxf(1.5, pulse_frequency + 1.8)
	_t += delta * speed
	_frame_t += delta * maxf(3.2, speed * 1.6)
	var idx := int(_frame_t) % GLOW_FRAMES.size()
	glow_sprite.texture = GLOW_FRAMES[idx]
	var a := 0.42 + 0.52 * (0.5 + 0.5 * sin(_t))
	glow_sprite.modulate.a = a
	var sc := glow_scale * (0.88 + 0.2 * sin(_t * 0.85))
	glow_sprite.scale = Vector2(sc, sc)
