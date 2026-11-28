@tool
class_name Mountain
extends StaticBody2D

const TEX_FILL_T1_ROCK := preload("res://assets/textures/terrain/t1_mountainFill.png")
const TEX_SURF_T1_ROCK := preload("res://assets/textures/terrain/t1_mountainSurface.png")
const TEX_FILL_T1_GRASS := preload("res://assets/textures/terrain/t1_mountainFillGrass.png")
const TEX_SURF_T1_GRASS := preload("res://assets/textures/terrain/t1_mountainSurfaceGrass.png")
const TEX_FILL_T2 := preload("res://assets/textures/terrain/t2_mountainFill.png")
const TEX_SURF_T2 := preload("res://assets/textures/terrain/t2_mountainSurface.png")

@export_enum("ForestRock:0", "ForestGrass:1", "Urban:2") var mountain_theme: int = 0:
	set(v):
		mountain_theme = v
		if is_inside_tree():
			rebuild()

@export var points: PackedVector2Array = PackedVector2Array():
	set(v):
		points = v
		if is_inside_tree():
			rebuild()

@export var surface_width: float = 36.0:
	set(v):
		surface_width = v
		if is_inside_tree():
			rebuild()

@onready var fill_polygon: Polygon2D = $FillPolygon
@onready var surface_line: Line2D = $SurfaceLine
@onready var collision_polygon: CollisionPolygon2D = $CollisionPolygon


func _ready() -> void:
	add_to_group("terrain")
	rebuild()


func get_surface_kind() -> String:
	match mountain_theme:
		1:
			return "grass"
		2:
			return "planks"
		_:
			return "rock"


func rebuild() -> void:
	if not is_node_ready():
		return
	if points.size() < 3:
		return

	# Clean near-duplicate consecutive vertices so collision polygon never fails triangulation
	var cleaned := PackedVector2Array()
	for p in points:
		if cleaned.is_empty() or cleaned[cleaned.size() - 1].distance_squared_to(p) > 4.0:
			cleaned.append(p)
	if cleaned.size() >= 3 and cleaned[0].distance_squared_to(cleaned[cleaned.size() - 1]) <= 4.0:
		cleaned.remove_at(cleaned.size() - 1)
	if cleaned.size() < 3:
		return

	var fill_tex: Texture2D = TEX_FILL_T1_ROCK
	var surf_tex: Texture2D = TEX_SURF_T1_ROCK
	match mountain_theme:
		1:
			fill_tex = TEX_FILL_T1_GRASS
			surf_tex = TEX_SURF_T1_GRASS
		2:
			fill_tex = TEX_FILL_T2
			surf_tex = TEX_SURF_T2

	fill_polygon.polygon = cleaned
	fill_polygon.texture = fill_tex
	fill_polygon.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	fill_polygon.texture_scale = Vector2(1.0, 1.0)
	fill_polygon.uv = cleaned

	# Build closed rim line for surface texture
	var rim := PackedVector2Array(cleaned)
	rim.append(cleaned[0])
	surface_line.points = rim
	surface_line.texture = surf_tex
	surface_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	surface_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	surface_line.width = surface_width
	surface_line.joint_mode = Line2D.LINE_JOINT_ROUND
	surface_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	surface_line.end_cap_mode = Line2D.LINE_CAP_ROUND

	collision_polygon.polygon = cleaned
