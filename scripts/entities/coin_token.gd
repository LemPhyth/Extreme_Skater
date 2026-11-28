class_name CoinToken
extends Area2D

signal collected(coin: CoinToken, is_gold: bool)

@export var token_id: String = ""
@export var is_gold: bool = true

@onready var sprite: Sprite2D = $Sprite2D

var _collected: bool = false
var _anim_t: float = 0.0

const GOLD_FRAMES := [
	preload("res://assets/sprites/gameObjects/GoldCoin1.png"),
	preload("res://assets/sprites/gameObjects/GoldCoin2.png"),
	preload("res://assets/sprites/gameObjects/GoldCoin3.png"),
	preload("res://assets/sprites/gameObjects/GoldCoin4.png"),
	preload("res://assets/sprites/gameObjects/GoldCoin5.png"),
	preload("res://assets/sprites/gameObjects/GoldCoin6.png"),
]
const SILVER_FRAMES := [
	preload("res://assets/sprites/gameObjects/SilverCoin1.png"),
	preload("res://assets/sprites/gameObjects/SilverCoin2.png"),
	preload("res://assets/sprites/gameObjects/SilverCoin3.png"),
	preload("res://assets/sprites/gameObjects/SilverCoin4.png"),
	preload("res://assets/sprites/gameObjects/SilverCoin5.png"),
	preload("res://assets/sprites/gameObjects/SilverCoin6.png"),
]


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_anim_t = randf() * 6.0
	_update_frame()


func setup_for_level(level_id: String) -> void:
	if token_id != "" and GameState.is_token_collected(level_id, token_id):
		is_gold = false
	else:
		is_gold = true
	_update_frame()


func reset_state() -> void:
	_collected = false
	visible = true
	set_deferred("monitoring", true)
	sprite.scale = Vector2(0.55, 0.55)
	sprite.modulate = Color.WHITE


func _process(delta: float) -> void:
	if _collected:
		return
	_anim_t += delta * 10.0
	_update_frame()


func _update_frame() -> void:
	if not is_node_ready():
		return
	var frames := GOLD_FRAMES if is_gold else SILVER_FRAMES
	sprite.texture = frames[int(_anim_t) % frames.size()]


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if Skater.from_body(body) != null:
		_collected = true
		set_deferred("monitoring", false)
		SoundManager.play_sfx("coin_gold" if is_gold else "coin_silver", -3.0)
		collected.emit(self, is_gold)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "scale", Vector2(1.0, 1.0), 0.18)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.18)
		tw.chain().tween_callback(func(): visible = false)
