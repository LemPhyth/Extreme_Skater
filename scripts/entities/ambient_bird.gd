@tool
class_name AmbientBird
extends Area2D

const BIRD_1 := preload("res://assets/sprites/florestSprites/Bird1.png")
const BIRD_2 := preload("res://assets/sprites/florestSprites/Bird2.png")

@export var trigger_radius: float = 400.0:
	set(v):
		trigger_radius = maxf(40.0, v)
		if is_inside_tree():
			rebuild()
@export var bird_offset: Vector2 = Vector2.ZERO:
	set(v):
		bird_offset = v
		if is_inside_tree():
			rebuild()
@export var fly_velocity: Vector2 = Vector2(-180.0, -190.0)

@onready var bird_sprite: Sprite2D = $BirdSprite
@onready var collider: CollisionShape2D = $CollisionShape2D

var _flying: bool = false
var _t: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	bird_sprite.position = bird_offset
	bird_sprite.flip_h = fly_velocity.x < 0.0
	var c := CircleShape2D.new()
	c.radius = trigger_radius
	collider.shape = c


func reset_state() -> void:
	_flying = false
	_t = 0.0
	bird_sprite.visible = true
	bird_sprite.position = bird_offset
	bird_sprite.texture = BIRD_1


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _flying:
		return
	_t += delta
	bird_sprite.position += fly_velocity * delta
	bird_sprite.texture = BIRD_1 if int(_t * 12.0) % 2 == 0 else BIRD_2
	if _t > 5.0:
		bird_sprite.visible = false
		_flying = false


func _on_body_entered(body: Node2D) -> void:
	if _flying:
		return
	if Skater.from_body(body) != null:
		_flying = true
		_t = 0.0
		SoundManager.play_sfx("birds_take_off", -6.0)
