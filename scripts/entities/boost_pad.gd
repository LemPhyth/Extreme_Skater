class_name BoostPad
extends Area2D

@export var boost_speed: float = 850.0 # Exact TriggerBoost 170.0 m/s * PTM 5.0
@export var cooldown_time: float = 0.6

@onready var sprite: Sprite2D = $Sprite2D
@onready var burst_sprite: Sprite2D = $BurstSprite

var _cooldown: float = 0.0
var _burst_timer: float = 0.0
const BURST_FRAMES := [
	preload("res://assets/sprites/gameObjects/SpeedUpFrame1.png"),
	preload("res://assets/sprites/gameObjects/SpeedUpFrame2.png"),
	preload("res://assets/sprites/gameObjects/SpeedUpFrame3.png"),
]


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	burst_sprite.visible = false


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
	if _burst_timer > 0.0:
		_burst_timer -= delta
		var p := 1.0 - clampf(_burst_timer / 0.3, 0.0, 1.0)
		var idx := clampi(int(p * BURST_FRAMES.size()), 0, BURST_FRAMES.size() - 1)
		burst_sprite.texture = BURST_FRAMES[idx]
		burst_sprite.visible = true
		burst_sprite.scale = Vector2.ONE * lerpf(0.85, 1.15, p)
		burst_sprite.modulate.a = 1.0 - p * 0.7
	else:
		burst_sprite.visible = false


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0:
		return
	var s := Skater.from_body(body)
	if s != null:
		_cooldown = cooldown_time
		_burst_timer = 0.3
		var dir := Vector2.RIGHT.rotated(global_rotation)
		s.apply_boost(dir * boost_speed)
		SoundManager.play_sfx("speed_boost", -3.0)
