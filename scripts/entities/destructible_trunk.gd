@tool
class_name DestructibleTrunk
extends StaticBody2D

const TEX_SOLID_FOREST := preload("res://assets/sprites/florestSprites/NewTrunk.png")
const TEX_BREAK_FOREST := preload("res://assets/sprites/florestSprites/OldTrunk.png")
const TEX_SOLID_URBAN := preload("res://assets/sprites/warehouseSprites/NewTrunk.png")
const TEX_BREAK_URBAN := preload("res://assets/sprites/warehouseSprites/OldTrunk.png")
const GIBS_FOREST := [
	preload("res://assets/sprites/florestSprites/OldTrunk_Gib1.png"),
	preload("res://assets/sprites/florestSprites/OldTrunk_Gib2.png"),
	preload("res://assets/sprites/florestSprites/OldTrunk_Gib3.png"),
	preload("res://assets/sprites/florestSprites/OldTrunk_Gib4.png"),
]
const GIBS_URBAN := [
	preload("res://assets/sprites/warehouseSprites/OldTrunk_Gib1.png"),
	preload("res://assets/sprites/warehouseSprites/OldTrunk_Gib2.png"),
	preload("res://assets/sprites/warehouseSprites/OldTrunk_Gib3.png"),
	preload("res://assets/sprites/warehouseSprites/OldTrunk_Gib4.png"),
]

@export_enum("Forest:0", "Urban:1") var theme_index: int = 0:
	set(v):
		theme_index = v
		if is_inside_tree():
			rebuild()

@export var is_destructible: bool = false:
	set(v):
		is_destructible = v
		if is_inside_tree():
			rebuild()

@export var is_invisible: bool = false:
	set(v):
		is_invisible = v
		if is_inside_tree():
			rebuild()

@export var horizontal_size: float = 1.0:
	set(v):
		horizontal_size = maxf(0.1, v)
		if is_inside_tree():
			rebuild()

@onready var trunk_top: Sprite2D = $Visuals/TrunkTop
@onready var trunk_bottom: Sprite2D = $Visuals/TrunkBottom
@onready var visuals: Node2D = $Visuals
@onready var solid_col: CollisionShape2D = $CollisionShape2D
@onready var break_area: Area2D = $BreakArea
@onready var break_col: CollisionShape2D = $BreakArea/CollisionShape2D

var _broken: bool = false


func _ready() -> void:
	add_to_group("terrain")
	if is_destructible:
		add_to_group("destructibles")
	break_area.body_entered.connect(_on_break_area_entered)
	rebuild()


func get_surface_kind() -> String:
	return "planks"


func rebuild() -> void:
	if not is_node_ready():
		return
	var tex: Texture2D
	if theme_index == 1:
		tex = TEX_BREAK_URBAN if is_destructible else TEX_SOLID_URBAN
	else:
		tex = TEX_BREAK_FOREST if is_destructible else TEX_SOLID_FOREST

	# Exact DestructibleEntity::initWithPos: two stacked 44x160 trunk sprites = 44x320 px at horizontal_size=1.0
	trunk_top.texture = tex
	trunk_bottom.texture = tex
	visuals.visible = not is_invisible and not _broken
	visuals.scale = Vector2(1.0, horizontal_size)

	var w := 36.0
	var h := 320.0 * horizontal_size
	var r1 := RectangleShape2D.new()
	r1.size = Vector2(w, h)
	solid_col.shape = r1

	var r2 := RectangleShape2D.new()
	r2.size = Vector2(w + 24.0, h + 12.0)
	break_col.shape = r2

	# Keep on layer 1 (Terrain) so ramps/bridges are always rideable; BreakArea handles shattering
	collision_layer = 1
	break_area.monitoring = is_destructible and not _broken


func reset_state() -> void:
	_broken = false
	solid_col.set_deferred("disabled", false)
	break_area.set_deferred("monitoring", is_destructible)
	visuals.visible = not is_invisible


func _on_break_area_entered(body: Node2D) -> void:
	if _broken or not is_destructible:
		return
	var s := Skater.from_body(body)
	if s == null:
		return
	var vel: Vector2 = s.velocity
	var has_fever: bool = s.fever_active

	# Determine if player is hitting head-on (barrier) vs riding smoothly along top (ramp)
	var trunk_axis := Vector2.UP.rotated(global_rotation)
	var impact_perp := absf(vel.normalized().dot(trunk_axis.orthogonal())) if vel.length() > 10.0 else 0.0
	var is_barrier_hit := impact_perp > 0.55 and vel.length() > 260.0

	if has_fever or s.is_invincible_hero() or is_barrier_hit:
		if has_fever or s.is_invincible_hero():
			s.play_smash_effect(global_position, 1.0)
		shatter(vel)


func shatter(impact_vel: Vector2) -> void:
	if _broken:
		return
	_broken = true
	visuals.visible = false
	solid_col.set_deferred("disabled", true)
	break_area.set_deferred("monitoring", false)
	SoundManager.play_sfx("break_metal" if theme_index == 1 else "break_wood", -2.0)

	var gib_textures := GIBS_URBAN if theme_index == 1 else GIBS_FOREST
	var parent_node := get_parent()
	if parent_node == null:
		return
	for i in range(gib_textures.size()):
		var gib := RigidBody2D.new()
		gib.collision_layer = 64
		gib.collision_mask = 1
		gib.global_position = global_position + Vector2(randf_range(-16, 16), randf_range(-110, 110) * horizontal_size).rotated(global_rotation)
		gib.linear_velocity = impact_vel * randf_range(0.35, 0.75) + Vector2(randf_range(-160, 220), randf_range(-260, -80))
		gib.angular_velocity = randf_range(-10.0, 10.0)
		var sp := Sprite2D.new()
		sp.texture = gib_textures[i]
		sp.scale = Vector2.ONE
		gib.add_child(sp)
		var cs := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 10.0
		cs.shape = sh
		gib.add_child(cs)
		parent_node.call_deferred("add_child", gib)
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(gib):
				gib.queue_free()
		)
