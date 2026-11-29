@tool
class_name Rail
extends StaticBody2D

const TEX_RAIL_FOREST := preload("res://assets/textures/terrain/railFlorest_high.png")
const TEX_RAIL_URBAN := preload("res://assets/textures/terrain/warehouseRail_high.png")

# Exact original Rail::addNode / Rail::configureNodePhysics / Rail::BuildArrays constants (PTM_RATIO = 5.0 px/m):
# - Original Box2D rail fixture is ALWAYS a solid 2-sided polygon (NEVER one-way!) with total thickness 2.0 m (10.0 px),
#   friction = 1.0, colliding ONLY with WheelBack/WheelFront (BoardBody & rider limbs exclude layer 2 Rails).
# - In Godot levels, Mountain.CollisionPolygon sits flush at Mountain.points (+0.0 px) and all 268 terrain-to-rail
#   junctions have median offset ~0.0 px. Placing the rail's top riding face flush at points[i] (+0.0 px) and extending
#   its 10.0 px solid thickness inward (-ride_normal) eliminates all artificial step/curb obstacles at terrain junctions,
#   keeps solid 2-sided underside/inverted/single-wheel collisions intact, and eliminates protruding end-cap snags.
const COLLIDER_THICKNESS: float = 10.0
const VISUAL_TOP_EMBED_FOREST: float = 1.5 # Compensates for railFlorest_high.png organic top outline dip (1.2..2.0 px)
const VISUAL_TOP_EMBED_URBAN: float = 0.5
const LOOP_MIN_SIDE_LEN_PX: float = 260.0
const LOOP_MIN_SIDE_RATIO: float = 0.18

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

@export var rail_width: float = 30.0:
	set(v):
		rail_width = v
		if is_inside_tree():
			rebuild()

@onready var rail_line: Line2D = $RailLine
var _segment_nodes: Array[CollisionShape2D] = []


func _ready() -> void:
	add_to_group("rails")
	rebuild()


func _compute_miter_vectors(pts: PackedVector2Array, seg_normals: Array[Vector2], depth: float) -> Array[Vector2]:
	var n_pts: int = pts.size()
	var offsets: Array[Vector2] = []
	offsets.resize(n_pts)
	for i: int in range(n_pts):
		var n_prev: Vector2 = seg_normals[i - 1] if (i > 0 and i - 1 < seg_normals.size()) else Vector2.ZERO
		var n_next: Vector2 = seg_normals[i] if (i < seg_normals.size()) else Vector2.ZERO
		var avg: Vector2 = n_prev + n_next
		if avg.length_squared() < 0.0001:
			var fallback: Vector2 = n_next if n_next.length_squared() > 0.0001 else (n_prev if n_prev.length_squared() > 0.0001 else Vector2.UP)
			offsets[i] = fallback * depth
			continue
		var unit_n: Vector2 = avg.normalized()
		var ref_n: Vector2 = n_next if n_next.length_squared() > 0.0001 else n_prev
		var cos_half: float = clampf(unit_n.dot(ref_n), 0.55, 1.0)
		var miter_len: float = minf(depth / cos_half, depth * 1.65)
		offsets[i] = unit_n * miter_len
	return offsets


func rebuild() -> void:
	if not is_node_ready():
		return
	if points.size() < 2:
		return

	var seg_count: int = points.size() - 1
	var raw_left_normals: Array[Vector2] = []
	raw_left_normals.resize(seg_count)

	var ny_weighted: float = 0.0
	var total_len: float = 0.0
	var vertical_len: float = 0.0
	var pos_ny_len: float = 0.0
	var neg_ny_len: float = 0.0
	var bottom_horiz_y: float = -1e18
	var bottom_horiz_left_y: float = -1.0
	var has_horiz: bool = false

	for i: int in range(seg_count):
		var d: Vector2 = points[i + 1] - points[i]
		var seg_len: float = d.length()
		if seg_len < 1.0:
			raw_left_normals[i] = Vector2.UP
			continue
		var left_n: Vector2 = Vector2(d.y, -d.x) / seg_len
		raw_left_normals[i] = left_n
		ny_weighted += left_n.y * seg_len
		total_len += seg_len
		if absf(left_n.y) < 0.35:
			vertical_len += seg_len
		elif left_n.y > 0.35:
			pos_ny_len += seg_len
		else:
			neg_ny_len += seg_len
		if absf(left_n.y) >= 0.5:
			var mid_y: float = 0.5 * (points[i].y + points[i + 1].y)
			if mid_y > bottom_horiz_y:
				bottom_horiz_y = mid_y
				bottom_horiz_left_y = left_n.y
				has_horiz = true

	# Classify rail geometry across all 500 rails:
	# - True C-loop: significant length facing both up and down -> bottom entry faces UP, wrapping concave interior.
	# - Pure vertical wall (> 65% vertical without loop): centered 10 px solid beam.
	# - Normal rails (downhill, uphill, convex hill arches, RTL): dominant upward normal.
	var min_loop_len: float = maxf(LOOP_MIN_SIDE_LEN_PX, total_len * LOOP_MIN_SIDE_RATIO)
	var is_true_loop: bool = (pos_ny_len >= min_loop_len) and (neg_ny_len >= min_loop_len)
	var is_pure_vertical_wall: bool = (total_len > 1.0) and ((vertical_len / total_len) > 0.65) and (not is_true_loop)

	var normal_sign: float = 1.0
	if is_true_loop and has_horiz:
		normal_sign = 1.0 if bottom_horiz_left_y <= 0.0 else -1.0
	else:
		normal_sign = 1.0 if ny_weighted <= 0.0 else -1.0

	var seg_normals: Array[Vector2] = []
	seg_normals.resize(seg_count)
	for i: int in range(seg_count):
		seg_normals[i] = raw_left_normals[i] * normal_sign

	# Align RailLine visually so the visible rail top outline hugs the riding surface (points[i]) with zero floating gap.
	var visual_pts := PackedVector2Array()
	visual_pts.resize(points.size())
	if not is_pure_vertical_wall:
		var top_embed: float = VISUAL_TOP_EMBED_URBAN if rail_theme == 1 else VISUAL_TOP_EMBED_FOREST
		var vis_shift: float = maxf(0.0, rail_width * 0.5 - top_embed)
		var vis_offsets: Array[Vector2] = _compute_miter_vectors(points, seg_normals, vis_shift)
		for i: int in range(points.size()):
			visual_pts[i] = points[i] - vis_offsets[i]
	else:
		visual_pts = points

	rail_line.points = visual_pts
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

	for child in get_children():
		if child is CollisionShape2D and child.name.begins_with("Seg_"):
			child.queue_free()

	# Build watertight solid 2-sided quad strip (NEVER one-way!):
	# - Normal / loop rails: top face flush at points[i] (0.0 px above terrain junctions), solid 10.0 px thickness inward.
	# - Pure vertical wall rails: centered ±5.0 px around points[i].
	var miter_top: Array[Vector2] = []
	if is_pure_vertical_wall:
		miter_top = _compute_miter_vectors(points, seg_normals, COLLIDER_THICKNESS * 0.5)
	var miter_bot: Array[Vector2] = _compute_miter_vectors(points, seg_normals, COLLIDER_THICKNESS * 0.5 if is_pure_vertical_wall else COLLIDER_THICKNESS)

	for i: int in range(seg_count):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var d: Vector2 = b - a
		var seg_len: float = d.length()
		if seg_len < 1.0:
			continue

		var ride_n: Vector2 = seg_normals[i]
		var a_top: Vector2 = (a + miter_top[i]) if is_pure_vertical_wall else a
		var b_top: Vector2 = (b + miter_top[i + 1]) if is_pure_vertical_wall else b
		var a_bot: Vector2 = a - miter_bot[i]
		var b_bot: Vector2 = b - miter_bot[i + 1]

		# Guard against extreme hairpin corners inverting the mitered underside edge
		var top_dir: Vector2 = b_top - a_top
		var bot_dir: Vector2 = b_bot - a_bot
		if top_dir.length_squared() < 1.0 or bot_dir.dot(top_dir) <= 0.25 * top_dir.length_squared():
			if is_pure_vertical_wall:
				a_top = a + ride_n * (COLLIDER_THICKNESS * 0.5)
				b_top = b + ride_n * (COLLIDER_THICKNESS * 0.5)
				a_bot = a - ride_n * (COLLIDER_THICKNESS * 0.5)
				b_bot = b - ride_n * (COLLIDER_THICKNESS * 0.5)
			else:
				a_top = a
				b_top = b
				a_bot = a - ride_n * COLLIDER_THICKNESS
				b_bot = b - ride_n * COLLIDER_THICKNESS

		# Ensure consistent convex winding for GodotPhysics2D
		var quad := PackedVector2Array([a_top, b_top, b_bot, a_bot])
		var signed_area2: float = (b_top - a_top).cross(b_bot - a_top)
		if absf(signed_area2) < 1.0:
			continue
		if signed_area2 < 0.0:
			quad = PackedVector2Array([a_top, a_bot, b_bot, b_top])

		var poly := ConvexPolygonShape2D.new()
		poly.points = quad

		var cs := CollisionShape2D.new()
		cs.name = "Seg_%d" % i
		cs.shape = poly
		cs.one_way_collision = false # Exact original Box2D: solid 2-sided on every rail segment!

		add_child(cs)
		_segment_nodes.append(cs)
