@tool
class_name AwesomeArea
extends Area2D

signal entered_awesome(area: AwesomeArea)
signal exited_awesome(area: AwesomeArea)

@export var entity_id: int = 0
@export var bonus_name: String = ""
@export var bonus_points: int = 0
@export var repeatable: bool = false
@export var invisible: bool = true
@export var width: float = 200.0:
	set(v):
		width = maxf(24.0, v)
		if is_inside_tree():
			rebuild()
@export var height: float = 200.0:
	set(v):
		height = maxf(24.0, v)
		if is_inside_tree():
			rebuild()

@onready var collider: CollisionShape2D = $CollisionShape2D
var _triggered: bool = false
var _entered_audio_active: bool = false
var _player_bodies_inside: int = 0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = Vector2(width, height)
	collider.shape = rect


func reset_state() -> void:
	_triggered = false
	_entered_audio_active = false
	_player_bodies_inside = 0


func _on_body_entered(body: Node2D) -> void:
	if Skater.from_body(body) == null:
		return
	_player_bodies_inside += 1
	if _player_bodies_inside > 1:
		return
	if _triggered and not repeatable:
		return
	_triggered = true
	_entered_audio_active = true
	if bonus_points > 0 or bonus_name != "":
		SoundManager.play_sfx("special_area_feedback", -3.0)
		SoundManager.play_sfx("awesome_in", -5.0)
	elif not invisible:
		SoundManager.play_sfx("awesome_in", -5.0)
	entered_awesome.emit(self)


func _on_body_exited(body: Node2D) -> void:
	if Skater.from_body(body) == null:
		return
	_player_bodies_inside = maxi(0, _player_bodies_inside - 1)
	if _player_bodies_inside == 0:
		if _entered_audio_active:
			_entered_audio_active = false
			if bonus_points > 0 or bonus_name != "" or not invisible:
				SoundManager.play_sfx("awesome_out", -5.0)
		exited_awesome.emit(self)
