class_name GoalGate
extends Area2D

signal reached()

@export var gate_scale: float = 1.0

@onready var light_sprite: Sprite2D = $LightSprite
@onready var burst_sprite: Sprite2D = $BurstSprite

var _triggered: bool = false
var _t: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	scale = Vector2.ONE * maxf(0.5, gate_scale)


func reset_state() -> void:
	_triggered = false


func _process(delta: float) -> void:
	_t += delta
	light_sprite.rotation += delta * 1.4
	burst_sprite.rotation -= delta * 0.9
	var pulse := 0.5 + 0.08 * sin(_t * 4.0)
	light_sprite.scale = Vector2.ONE * pulse


func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	if Skater.from_body(body) != null:
		_triggered = true
		SoundManager.play_sfx("finish_level", -1.0)
		reached.emit()
