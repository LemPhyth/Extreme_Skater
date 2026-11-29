extends Node2D

# Anchors Parallax2D layers to the parent LevelScene's SpawnPoint so levels placed at
# arbitrary world Y altitudes (e.g. y = -20284 to +5785) keep exact original horizon framing,
# and enforces downward-only vertical wrapping (original ymaxrepeat) for lower cave/wall fills.

@export var downward_wrap_layer: NodePath = NodePath("")
@export var downward_wrap_step: float = 0.0

var _anchor_pos: Vector2 = Vector2.ZERO
var _wrap_layer: Parallax2D = null
var _wrap_base_offset_y: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	# Defer until parent LevelScene and its sibling SpawnPoint have entered the tree
	call_deferred("_setup_anchors")


func _setup_anchors() -> void:
	if _initialized:
		return
	_initialized = true

	var parent_node := get_parent()
	if parent_node is LevelScene:
		var lvl := parent_node as LevelScene
		var sp := lvl.get_node_or_null("SpawnPoint") as Marker2D
		if sp != null:
			_anchor_pos = sp.global_position
		else:
			_anchor_pos = lvl.get_spawn_position()
	else:
		_anchor_pos = Vector2.ZERO

	for child in get_children():
		if child is Parallax2D:
			var layer := child as Parallax2D
			layer.scroll_offset += Vector2(
				_anchor_pos.x * layer.scroll_scale.x,
				_anchor_pos.y * layer.scroll_scale.y
			)

	if not downward_wrap_layer.is_empty():
		_wrap_layer = get_node_or_null(downward_wrap_layer) as Parallax2D
		if _wrap_layer != null:
			_wrap_base_offset_y = _wrap_layer.scroll_offset.y


func _process(_delta: float) -> void:
	if not _initialized:
		_setup_anchors()
	if _wrap_layer == null or downward_wrap_step <= 1.0:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return

	# Keep lower fill strictly below the horizon seam (never wrapping upward into sky/ceiling),
	# while seamlessly repeating downward if the player descends deep into a level.
	var cam_rel_y := (cam.get_screen_center_position().y - _anchor_pos.y) * _wrap_layer.scroll_scale.y
	var steps_down := floori(maxf(0.0, cam_rel_y - downward_wrap_step) / downward_wrap_step)
	_wrap_layer.scroll_offset.y = _wrap_base_offset_y + float(steps_down) * downward_wrap_step
