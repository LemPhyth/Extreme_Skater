class_name SlowDowner
extends Area2D

signal triggered()

const TEX_IDLE := preload("res://assets/sprites/gameObjects/SlowDown.png")
const TEX_ACTIVE := preload("res://assets/sprites/gameObjects/SlowDownActive.png")

## Target speed limit in original Box2D m/s (multiplied by PTM_RATIO 5.0 -> px/s, e.g. 60.0 = 300 px/s).
@export var target_speed: float = 60.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var active_overlay: Sprite2D = $ActiveOverlay
@onready var active_ring: Sprite2D = $ActiveRing

var _cooldown: float = 0.0
var _fx_timer: float = 0.0
var _active_timer: float = 0.0
var _idle_t: float = 0.0

const FX_DURATION := 0.42
const ACTIVE_DURATION := 0.6


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	sprite.texture = TEX_IDLE
	if active_overlay != null:
		active_overlay.texture = TEX_ACTIVE
		active_overlay.visible = false
	active_ring.visible = false
	_idle_t = randf() * TAU


func _process(delta: float) -> void:
	_idle_t += delta
	# Keep the STOP sign upright with a subtle warning pulse rather than flipping upside-down
	sprite.rotation = sin(_idle_t * 3.0) * 0.06
	if _cooldown > 0.0:
		_cooldown -= delta

	if _active_timer > 0.0:
		_active_timer = maxf(0.0, _active_timer - delta)
		var remain := clampf(_active_timer / ACTIVE_DURATION, 0.0, 1.0)
		var pop := 1.0 + 0.18 * sin((1.0 - remain) * PI)
		sprite.scale = Vector2.ONE * pop
		if active_overlay != null:
			active_overlay.visible = true
			active_overlay.rotation = sprite.rotation
			active_overlay.scale = Vector2.ONE * (1.04 * pop)
			active_overlay.modulate.a = clampf(remain * 1.4, 0.0, 1.0)
		if remain > 0.55:
			sprite.texture = TEX_ACTIVE
		else:
			sprite.texture = TEX_IDLE
	else:
		sprite.texture = TEX_IDLE
		sprite.scale = Vector2.ONE * (1.0 + 0.04 * sin(_idle_t * 4.0))
		if active_overlay != null:
			active_overlay.visible = false

	if _fx_timer > 0.0:
		_fx_timer = maxf(0.0, _fx_timer - delta)
		var p := 1.0 - clampf(_fx_timer / FX_DURATION, 0.0, 1.0)
		active_ring.visible = true
		active_ring.scale = Vector2.ONE * lerpf(0.65, 1.35, p)
		active_ring.modulate.a = 1.0 - p
	else:
		active_ring.visible = false


func _on_body_entered(body: Node2D) -> void:
	if _cooldown > 0.0:
		return
	var s := Skater.from_body(body)
	if s != null:
		_cooldown = 1.4 # Exact TriggerSlowdowner::Activate elapsedTime = 1.4s
		_fx_timer = FX_DURATION
		_active_timer = ACTIVE_DURATION
		sprite.texture = TEX_ACTIVE
		s.apply_slowdown(target_speed)
		SoundManager.play_sfx("speed_slowdowner", -3.0)
		triggered.emit()
