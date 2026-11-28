class_name Checkpoint
extends Area2D

signal activated(checkpoint: Checkpoint)

@export var spawn_velocity: Vector2 = Vector2(180.0, 0.0)
@export var spawn_angle_deg: float = 0.0

@onready var marker_sprite: Sprite2D = $MarkerSprite
@onready var flame_sprite: Sprite2D = $FlameSprite
@onready var burst_sprite: Sprite2D = $BurstSprite

var is_activated: bool = false
var _anim_t: float = 0.0
var _burst_t: float = 0.0

const FLAME_FRAMES := [
	preload("res://assets/sprites/gameObjects/CheckPointFlame1.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame2.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame3.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame4.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame5.png"),
]


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	flame_sprite.visible = false
	burst_sprite.visible = false


func _process(delta: float) -> void:
	if is_activated:
		_anim_t += delta * 12.0
		flame_sprite.visible = true
		flame_sprite.texture = FLAME_FRAMES[int(_anim_t) % FLAME_FRAMES.size()]
	if _burst_t > 0.0:
		_burst_t -= delta
		var p := 1.0 - clampf(_burst_t / 0.45, 0.0, 1.0)
		burst_sprite.visible = true
		burst_sprite.scale = Vector2.ONE * lerpf(0.3, 1.1, p)
		burst_sprite.modulate.a = 1.0 - p
	else:
		burst_sprite.visible = false


func _on_body_entered(body: Node2D) -> void:
	if is_activated:
		return
	if Skater.from_body(body) != null:
		is_activated = true
		_burst_t = 0.45
		SoundManager.play_sfx("checkpoint", -2.0)
		activated.emit(self)


func get_respawn_position() -> Vector2:
	return global_position + Vector2(0, -64)
