class_name SlowDowner
extends Area2D

signal triggered()

@export var target_speed: float = 360.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var active_ring: Sprite2D = $ActiveRing

var _cooldown: float = 0.0
var _fx_timer: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	active_ring.visible = false


func _process(delta: float) -> void:
	sprite.rotation -= delta * 1.2
	if _cooldown > 0.0:
		_cooldown -= delta
	if _fx_timer > 0.0:
		_fx_timer -= delta
		var p := 1.0 - clampf(_fx_timer / 0.35, 0.0, 1.0)
		active_ring.visible = true
		active_ring.scale = Vector2.ONE * lerpf(0.4, 0.9, p)
		active_ring.modulate.a = 1.0 - p
	else:
		active_ring.visible = false


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0:
		return
	var s := Skater.from_body(body)
	if s != null:
		_cooldown = 0.65
		_fx_timer = 0.35
		s.apply_slowdown(target_speed)
		SoundManager.play_sfx("speed_slowdowner", -3.0)
		triggered.emit()
