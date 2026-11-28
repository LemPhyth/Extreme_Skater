@tool
class_name GlowEffect
extends Node2D

@export var pulse_frequency: float = 2.0
@export var glow_scale: float = 0.65

@onready var glow_sprite: Sprite2D = $GlowSprite
var _t: float = 0.0


func _ready() -> void:
	_t = randf() * TAU
	glow_sprite.scale = Vector2.ONE * glow_scale


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta * maxf(1.0, pulse_frequency + 1.5)
	var a := 0.35 + 0.45 * (0.5 + 0.5 * sin(_t))
	glow_sprite.modulate.a = a
	glow_sprite.scale = Vector2.ONE * glow_scale * (0.9 + 0.18 * sin(_t * 0.8))
