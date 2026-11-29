class_name TutorialTrigger
extends Area2D

const TutorialCatalog := preload("res://scripts/tutorials/tutorial_catalog.gd")

signal tutorial_triggered(tutorial_type: int, message: String)

@export var tutorial_type: int = 0

var _shown: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func reset_state() -> void:
	_shown = false


func _on_body_entered(body: Node2D) -> void:
	if _shown:
		return
	if Skater.from_body(body) != null:
		_shown = true
		var msg: String = TutorialCatalog.get_summary_message(tutorial_type)
		SoundManager.play_sfx("hint", -4.0)
		tutorial_triggered.emit(tutorial_type, msg)
