@tool
class_name RopeSwing
extends Area2D

const TEX_KNOT := preload("res://assets/sprites/florestSprites/Knot.png")
const ROPE_SEGMENTS := 10

@export var rope_length: float = 200.0:
	set(v):
		rope_length = maxf(60.0, v)
		if is_inside_tree():
			rebuild()

@onready var rope_line: Line2D = $RopeLine
@onready var anchor_sprite: Sprite2D = $AnchorSprite
@onready var knot_sprite: Sprite2D = $KnotSprite
@onready var handle_sprite: Sprite2D = $HandleSprite
@onready var collider: CollisionShape2D = $CollisionShape2D

var _swing_angle: float = 0.0
var _angular_vel: float = 0.0
var _grabbed_body: Node2D = null
var _regrab_cooldown: float = 0.0
var _idle_t: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_idle_t = randf() * TAU
	rebuild()


func _build_curved_rope_points(tip: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(ROPE_SEGMENTS + 1)

	# Perpendicular to rope chord for subtle Verlet-like bow and sag (original VRope feel)
	var chord_dir := tip.normalized() if tip.length_squared() > 1.0 else Vector2.DOWN
	var perp := Vector2(-chord_dir.y, chord_dir.x)
	var is_grabbed := _grabbed_body != null and is_instance_valid(_grabbed_body)
	var whip_bow: float
	var grav_sag: float
	if is_grabbed:
		# Taut under rider load with slight dynamic whip trailing angular velocity
		whip_bow = clampf(-_angular_vel * 5.0, -14.0, 14.0)
		grav_sag = 3.0 * absf(sin(_swing_angle))
	else:
		# Gentle natural slack + ambient breeze ripple when hanging free
		var breeze := sin(_idle_t * 2.1) * minf(6.0, rope_length * 0.03)
		whip_bow = clampf(-_angular_vel * 11.0 + breeze, -20.0, 20.0)
		grav_sag = minf(12.0, rope_length * 0.06) * (0.35 + 0.65 * absf(sin(_swing_angle)))

	var ctrl := tip * 0.5 + perp * whip_bow + Vector2(0.0, grav_sag)
	for i in range(ROPE_SEGMENTS + 1):
		var t := float(i) / float(ROPE_SEGMENTS)
		var inv := 1.0 - t
		pts[i] = (2.0 * inv * t) * ctrl + (t * t) * tip
	return pts


func rebuild() -> void:
	if not is_node_ready():
		return
	var tip := Vector2(sin(_swing_angle), cos(_swing_angle)) * rope_length
	rope_line.points = _build_curved_rope_points(tip)
	if knot_sprite != null:
		knot_sprite.texture = TEX_KNOT
		knot_sprite.position = Vector2(0.0, 4.0)
	handle_sprite.position = tip
	collider.position = tip
	var sh := CircleShape2D.new()
	sh.radius = maxf(65.0, rope_length * 0.35)
	collider.shape = sh


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_idle_t += delta
	if _regrab_cooldown > 0.0:
		_regrab_cooldown -= delta

	if _grabbed_body != null and is_instance_valid(_grabbed_body):
		# Pendulum physics while skater swings
		var gravity_torque := -18.0 * sin(_swing_angle)
		var lean := Input.get_axis("lean_left", "lean_right")
		_angular_vel += (gravity_torque + lean * 7.5) * delta
		_angular_vel *= 0.995
		_swing_angle = clampf(_swing_angle + _angular_vel * delta, -1.35, 1.35)
	else:
		# Gentle idle sway
		var gravity_torque := -12.0 * sin(_swing_angle)
		_angular_vel = (_angular_vel + gravity_torque * delta) * 0.97
		_swing_angle += _angular_vel * delta

	var tip := Vector2(sin(_swing_angle), cos(_swing_angle)) * rope_length
	rope_line.points = _build_curved_rope_points(tip)
	handle_sprite.position = tip
	handle_sprite.rotation = -_swing_angle
	collider.position = tip


func get_handle_global_position() -> Vector2:
	return global_position + Vector2(sin(_swing_angle), cos(_swing_angle)) * rope_length


func get_release_velocity() -> Vector2:
	var tangent := Vector2(cos(_swing_angle), -sin(_swing_angle))
	return tangent * (_angular_vel * rope_length * 1.25) + Vector2(220.0, -240.0)


func attach_rider(body: Node2D, entry_vel: Vector2) -> void:
	_grabbed_body = body
	var rel := body.global_position - global_position
	_swing_angle = clampf(atan2(rel.x, maxf(20.0, rel.y)), -1.25, 1.25)
	var tangent := Vector2(cos(_swing_angle), -sin(_swing_angle))
	var tangential_speed := entry_vel.dot(tangent)
	_angular_vel = clampf(tangential_speed / maxf(80.0, rope_length), -4.5, 4.5)
	if absf(_angular_vel) < 1.8:
		_angular_vel = 2.4


func detach_rider() -> void:
	_grabbed_body = null
	_regrab_cooldown = 0.65


func _on_body_entered(body: Node2D) -> void:
	if _regrab_cooldown > 0.0 or _grabbed_body != null:
		return
	var s := Skater.from_body(body)
	if s != null:
		s.try_grab_rope_swing(self)
