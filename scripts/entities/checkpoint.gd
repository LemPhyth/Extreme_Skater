class_name Checkpoint
extends Area2D

signal activated(checkpoint: Checkpoint)

const MARKER_FOREST := preload("res://assets/sprites/florestSprites/CheckpointMarker.png")
const MARKER_URBAN := preload("res://assets/sprites/warehouseSprites/CheckpointMarker.png")
const FLAME_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/gameObjects/CheckPointFlame1.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame2.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame3.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame4.png"),
	preload("res://assets/sprites/gameObjects/CheckPointFlame5.png"),
]
const SMOKE_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/gameObjects/puff_f1.png"),
	preload("res://assets/sprites/gameObjects/puff_f2.png"),
	preload("res://assets/sprites/gameObjects/puff_f3.png"),
	preload("res://assets/sprites/gameObjects/puff_f4.png"),
]

@export var spawn_velocity: Vector2 = Vector2(180.0, 0.0)
@export var spawn_angle_deg: float = 0.0

@onready var marker_sprite: Sprite2D = $MarkerSprite
@onready var flame_sprite: Sprite2D = $FlameSprite
@onready var burst_sprite: Sprite2D = $BurstSprite
@onready var smoke_particles: CPUParticles2D = $SmokeParticles

var is_activated: bool = false
var _is_urban: bool = false
var _anim_t: float = 0.0
var _burst_t: float = 0.0
var _smoke_emit_t: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_is_urban = _detect_urban_theme()
	marker_sprite.texture = MARKER_URBAN if _is_urban else MARKER_FOREST
	flame_sprite.visible = false
	burst_sprite.visible = false
	if smoke_particles != null:
		smoke_particles.emitting = false
		smoke_particles.modulate = Color(0.84, 0.92, 0.98, 0.72) if _is_urban else Color(0.9, 0.88, 0.85, 0.68)


func _detect_urban_theme() -> bool:
	var p: Node = get_parent()
	while p != null:
		if p is LevelScene:
			return (p as LevelScene).world_theme == 1
		p = p.get_parent()
	return false


func reset_state() -> void:
	is_activated = false
	_anim_t = 0.0
	_burst_t = 0.0
	_smoke_emit_t = 0.0
	flame_sprite.visible = false
	burst_sprite.visible = false
	if smoke_particles != null:
		smoke_particles.emitting = false


func _send_smoke_puff() -> void:
	var puff := Sprite2D.new()
	puff.texture = SMOKE_FRAMES[randi() % SMOKE_FRAMES.size()]
	puff.position = Vector2(randf_range(-5.0, 5.0), -76.0)
	puff.scale = Vector2(0.28, 0.28)
	puff.z_index = 1
	puff.modulate = Color(0.82, 0.92, 1.0, 0.65) if _is_urban else Color(0.92, 0.9, 0.86, 0.62)
	add_child(puff)

	var drift_x := randf_range(-14.0, 22.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(puff, "position", puff.position + Vector2(drift_x, -96.0), 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "scale", Vector2(0.75, 0.75), 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "rotation", randf_range(-0.9, 0.9), 1.35)
	tw.tween_property(puff, "modulate:a", 0.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(puff.queue_free)


func _process(delta: float) -> void:
	if is_activated:
		_anim_t += delta * 12.0
		flame_sprite.visible = true
		flame_sprite.texture = FLAME_FRAMES[int(_anim_t) % FLAME_FRAMES.size()]
		_smoke_emit_t -= delta
		if _smoke_emit_t <= 0.0:
			_smoke_emit_t = 1.4
			_send_smoke_puff()
	if _burst_t > 0.0:
		_burst_t -= delta
		var p := 1.0 - clampf(_burst_t / 0.45, 0.0, 1.0)
		burst_sprite.visible = true
		burst_sprite.scale = Vector2.ONE * lerpf(0.6, 1.5, p)
		burst_sprite.modulate.a = 1.0 - p
	else:
		burst_sprite.visible = false


func _on_body_entered(body: Node2D) -> void:
	if is_activated:
		return
	if Skater.from_body(body) != null:
		is_activated = true
		_burst_t = 0.45
		_smoke_emit_t = 0.35
		if smoke_particles != null:
			smoke_particles.emitting = true
		_send_smoke_puff()
		SoundManager.play_sfx("checkpoint", -2.0)
		activated.emit(self)


func get_respawn_position() -> Vector2:
	return global_position + Vector2(0, -64)
