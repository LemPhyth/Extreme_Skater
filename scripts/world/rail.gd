@tool
class_name Rail
extends StaticBody2D

const TEX_RAIL_FOREST := preload("res://assets/textures/terrain/railFlorest_high.png")
const TEX_RAIL_URBAN := preload("res://assets/textures/terrain/warehouseRail_high.png")

@export_enum("Forest:0", "Urban:1") var rail_theme: int = 0:
	set(v):
		rail_theme = v
		if is_inside_tree():
			rebuild()

@export var points: PackedVector2Array = PackedVector2Array():
	set(v):
		points = v
		if is_inside_tree():
			rebuild()

@export var rail_width: float = 28.0:
	set(v):
		rail_width = v
		if is_inside_tree():
			rebuild()

@onready var rail_line: Line2D = $RailLine
var _segment_nodes: Array[CollisionShape2D] = []


func _ready() -> void:
	add_to_group("rails")
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	if points.size() < 2:
		return

	rail_line.points = points
	rail_line.width = rail_width
	rail_line.texture = TEX_RAIL_URBAN if rail_theme == 1 else TEX_RAIL_FOREST
	rail_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	rail_line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	rail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	rail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	rail_line.end_cap_mode = Line2D.LINE_CAP_ROUND

	for cs in _segment_nodes:
		if is_instance_valid(cs):
			cs.queue_free()
	_segment_nodes.clear()

	# Also clear any leftover generated collision shapes if rebuilt in editor
	for child in get_children():
		if child is CollisionShape2D and child.name.begins_with("Seg_"):
			child.queue_free()

	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		if a.distance_squared_to(b) < 1.0:
			continue
		var cs := CollisionShape2D.new()
		cs.name = "Seg_%d" % i
		var seg := SegmentShape2D.new()
		seg.a = a
		seg.b = b
		cs.shape = seg
		cs.one_way_collision = true
		cs.one_way_collision_margin = 18.0
		add_child(cs)
		_segment_nodes.append(cs)
