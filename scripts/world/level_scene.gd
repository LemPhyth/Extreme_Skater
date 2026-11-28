class_name LevelScene
extends Node2D

@export var level_id: String = ""
@export var level_name: String = ""
@export_enum("Forest:0", "Urban:1") var world_theme: int = 0
@export var spawn_velocity: Vector2 = Vector2(310.0, 250.0)
@export var spawn_angle_deg: float = 0.0
@export var mission_texts: PackedStringArray = PackedStringArray(["", "", ""])
@export_multiline var mission_graph_json: String = "{}"

@onready var spawn_point: Marker2D = $SpawnPoint


func get_spawn_position() -> Vector2:
	if spawn_point != null:
		return spawn_point.global_position
	return Vector2.ZERO
