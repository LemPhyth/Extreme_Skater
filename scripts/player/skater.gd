class_name Skater
extends Node2D

signal stunt_performed(stunt_id: String, display_name: String, count: int)
signal continuous_stunt_started(stunt_id: String, display_name: String)
signal continuous_stunt_ended(stunt_id: String)
signal landed(was_perfect: bool, air_time: float)
signal crashed(reason: String)

# Exact Box2D constants reverse-engineered from libExtremeSkater.so (PTM_RATIO = 5.0 px/m)
const PTM_RATIO: float = 5.0
const PTM_SQ: float = 25.0
const STEP_60: float = 1.0 / 60.0

# Inspector-editable physics parameters mapped 1:1 from Stuntman / Board / PlayerHelpSystem
@export_group("Torso Suspension (b2DistanceJoint x2)")
@export var suspension_frequency_hz: float = 8.5
@export var suspension_damping_ratio: float = 0.65
@export var suspension_rest_length: float = 45.0 # 9.0 m * 5
@export var standing_anchor_y: float = -18.0 # Exact Box2D standing height (18px above boardOrigin)
@export var crouch_min_anchor_y: float = -8.5 # Deep athletic crouch without knees clipping board deck
@export var crouch_speed_px: float = 34.0
@export var limb_alive_angular_damp: float = 8.0
@export var limb_ragdoll_angular_damp: float = 0.8

@export_group("Controls & Rotation (Stuntman::updateRotation)")
@export var keyboard_tilt_scale: float = 0.62
@export var board_torque_coeff: float = 400000.0
@export var torso_torque_coeff: float = 40000.0
@export var board_angular_damp: float = 55.0
@export var board_air_spin_damp: float = 34.0 # Crisp ~370 deg/s flips while holding A/D, instant 55.0 stop on release
@export var max_air_spin_omega: float = 7.2 # Caps peak spin at ~412 deg/s (~0.87s per full flip)
@export var torso_angular_damp: float = 40.0
@export var crouch_downhill_pump_force: float = 1800.0 # Boost along velocity when crouching downhill
@export var flat_push_force: float = 1050.0 # Gentle flat-ground lean/pump assist

@export_group("Jump & Landing Assist")
@export var base_jump_force_b2: float = 235.0 # Original jump=180, jumpHigher=300
@export var high_jump_force_b2: float = 315.0
@export var jump_buffer_time: float = 0.30 # Original jumpPendingTime = 0.3s
@export var jump_cooldown_time: float = 0.32
@export var help_landing_distance_px: float = 75.0 # 15.0 m * 5
@export var help_landing_strength: float = 0.55 # PlayerHelpSystem torque scale
@export var wipeout_impact_speed_px: float = 125.0 # Original 20.0 m/s = 100 px/s (+margin)
@export var perfect_landing_angle_deg: float = 22.0

# RigidBody2D nodes (human-editable in Skater.tscn)
@onready var board_body: RigidBody2D = $BoardBody
@onready var wheel_back: RigidBody2D = $WheelBack
@onready var wheel_front: RigidBody2D = $WheelFront
@onready var lower_left_leg: RigidBody2D = $LowerLeftLeg
@onready var upper_left_leg: RigidBody2D = $UpperLeftLeg
@onready var lower_right_leg: RigidBody2D = $LowerRightLeg
@onready var upper_right_leg: RigidBody2D = $UpperRightLeg
@onready var torso_body: RigidBody2D = $TorsoBody
@onready var head_body: RigidBody2D = $HeadBody
@onready var upper_left_arm: RigidBody2D = $UpperLeftArm
@onready var lower_left_arm: RigidBody2D = $LowerLeftArm
@onready var upper_right_arm: RigidBody2D = $UpperRightArm
@onready var lower_right_arm: RigidBody2D = $LowerRightArm

# Editable anchors & particles on BoardBody / TorsoBody
@onready var torso_anchor_left: Marker2D = $BoardBody/TorsoAnchorLeft
@onready var torso_anchor_right: Marker2D = $BoardBody/TorsoAnchorRight
@onready var foot_anchor_left: Marker2D = $BoardBody/FootAnchorLeft
@onready var foot_anchor_right: Marker2D = $BoardBody/FootAnchorRight
@onready var grab_nose_anchor: Marker2D = $BoardBody/GrabNoseAnchor
@onready var grab_tail_anchor: Marker2D = $BoardBody/GrabTailAnchor
@onready var dust_particles: CPUParticles2D = $BoardBody/DustParticles
@onready var spark_particles: CPUParticles2D = $BoardBody/SparkParticles
@onready var fever_particles: CPUParticles2D = $TorsoBody/FeverParticles

# Sprites
@onready var board_sprite: Sprite2D = $BoardBody/BoardSprite
@onready var wheel_back_sprite: Sprite2D = $WheelBack/WheelSprite
@onready var wheel_back_fast: Sprite2D = $WheelBack/WheelFastSprite
@onready var wheel_front_sprite: Sprite2D = $WheelFront/WheelSprite
@onready var wheel_front_fast: Sprite2D = $WheelFront/WheelFastSprite
@onready var lower_left_leg_sprite: Sprite2D = $LowerLeftLeg/Sprite2D
@onready var upper_left_leg_sprite: Sprite2D = $UpperLeftLeg/Sprite2D
@onready var lower_right_leg_sprite: Sprite2D = $LowerRightLeg/Sprite2D
@onready var upper_right_leg_sprite: Sprite2D = $UpperRightLeg/Sprite2D
@onready var torso_sprite: Sprite2D = $TorsoBody/TorsoSprite
@onready var head_sprite: Sprite2D = $HeadBody/HeadSprite
@onready var upper_left_arm_sprite: Sprite2D = $UpperLeftArm/Sprite2D
@onready var lower_left_arm_sprite: Sprite2D = $LowerLeftArm/Sprite2D
@onready var upper_right_arm_sprite: Sprite2D = $UpperRightArm/Sprite2D
@onready var lower_right_arm_sprite: Sprite2D = $LowerRightArm/Sprite2D
@onready var foot_left_sprite: Sprite2D = $FootLeftSprite
@onready var foot_right_sprite: Sprite2D = $FootRightSprite
@onready var spin_sprite: Sprite2D = $TorsoBody/SpinSprite
@onready var shield_aura: Node2D = $TorsoBody/ShieldAura
@onready var shield_flame: Sprite2D = $TorsoBody/ShieldAura/ShieldFlame

# Joints
@onready var foot_joint_left: PinJoint2D = $Joints/FootJointLeft
@onready var foot_joint_right: PinJoint2D = $Joints/FootJointRight
@onready var left_knee_joint: PinJoint2D = $Joints/LeftKneeJoint
@onready var right_knee_joint: PinJoint2D = $Joints/RightKneeJoint
@onready var head_joint: GrooveJoint2D = $Joints/HeadJoint
@onready var left_shoulder_joint: PinJoint2D = $Joints/LeftShoulderJoint
@onready var right_shoulder_joint: PinJoint2D = $Joints/RightShoulderJoint
@onready var left_elbow_joint: PinJoint2D = $Joints/LeftElbowJoint
@onready var right_elbow_joint: PinJoint2D = $Joints/RightElbowJoint

# Public runtime state (preserved compatibility with GameRoot, HUD, and entity scripts)
var velocity: Vector2 = Vector2.ZERO
var is_alive: bool = true
var is_finished: bool = false
var fever_active: bool = false
var is_grounded: bool = false
var on_rail: bool = false
var current_surface: String = "rock"
var ground_normal: Vector2 = Vector2.UP
var is_crouching: bool = false
var air_time: float = 0.0
var active_continuous_stunt: String = ""

# Virtual touch/HUD button flags
var touch_grab_held: bool = false
var touch_crouch_held: bool = false
var touch_lean_axis: float = 0.0

# Internal multi-body collections & initial local pose snapshots
var _all_bodies: Array[RigidBody2D] = []
var _initial_local_transforms: Dictionary = {} # RigidBody2D -> Transform2D

# Internal Box2D-matched state
var _suspension_active: bool = true
var _feet_attached: bool = true
var _anchor_y: float = -22.5
var _crouch_ratio: float = 0.0
var _jump_pending_time: float = 0.0
var _jump_cooldown: float = 0.0
var _spawn_grace_timer: float = 0.35
var _fever_recovery_timer: float = 0.0
var _boost_cooldown: float = 0.0

# Wheel & contact timers (exact Board::tick: 0.3s grace timers)
var _wheel_front_contacts: int = 0
var _wheel_back_contacts: int = 0
var _wheel_front_rail: bool = false
var _wheel_back_rail: bool = false
var _front_air_timer: float = 0.0
var _back_air_timer: float = 0.0
var _was_grounded: bool = false
var _left_ground_timer: float = 0.0
var _landed_debounce: float = 0.0
var _pre_impact_speed: float = 0.0

# Trick & flip tracking
var _last_board_angle: float = 0.0
var _air_angle_accum: float = 0.0
var _backflips_in_jump: int = 0
var _frontflips_in_jump: int = 0
var _spins_180_in_jump: int = 0
var _facing_front: bool = true
var _did_trick_in_air: bool = false
var _manual_timer: float = 0.0
var _grab_active: bool = false
var _grab_stunt_id: String = ""
var _boardslide_active: bool = false
var _spin_anim_timer: float = 0.0
var _shove_anim_timer: float = 0.0
var _helicopter_timer: float = 0.0
var _shield_anim_t: float = 0.0
var _head_turn_pose: int = 0
var _head_turn_tick: float = 0.05

# Rope swing / Rope slide
var _active_rope_swing: Node2D = null
var _active_rope_slide: Node2D = null
var _rope_slide_progress: float = 0.0
var _rope_slide_speed: float = 480.0
var _rope_detach_cooldown: float = 0.0

# Cached skin textures
var _hero_tex: Dictionary = {}
var _board_tex: Dictionary = {}

const SHIELD_FLAMES := [
	preload("res://assets/sprites/gameObjects/onfire_Frame1.png"),
	preload("res://assets/sprites/gameObjects/onfire_Frame2.png"),
	preload("res://assets/sprites/gameObjects/onfire_Frame3.png"),
	preload("res://assets/sprites/gameObjects/onfire_Frame4.png"),
	preload("res://assets/sprites/gameObjects/onfire_Frame5.png"),
]


static func from_body(body: Node) -> Skater:
	if body == null:
		return null
	if body is Skater:
		return body as Skater
	if body.has_meta("skater"):
		var s: Variant = body.get_meta("skater")
		if s is Skater and is_instance_valid(s):
			return s as Skater
	return null


func _ready() -> void:
	add_to_group("player")
	_all_bodies = [
		board_body,
		wheel_back,
		wheel_front,
		lower_left_leg,
		upper_left_leg,
		lower_right_leg,
		upper_right_leg,
		torso_body,
		head_body,
		upper_left_arm,
		lower_left_arm,
		upper_right_arm,
		lower_right_arm,
	]
	for b: RigidBody2D in _all_bodies:
		b.set_meta("skater", self)
		_initial_local_transforms[b] = b.transform

	# Tag primary detection bodies in group "player" for trigger Area2Ds
	board_body.add_to_group("player")
	wheel_back.add_to_group("player")
	wheel_front.add_to_group("player")
	torso_body.add_to_group("player")

	# Connect lethal/assist contact monitors (exact Stuntman::addContact:)
	head_body.body_entered.connect(_on_lethal_part_hit.bind(head_body, "head"))
	torso_body.body_entered.connect(_on_lethal_part_hit.bind(torso_body, "torso"))
	upper_left_leg.body_entered.connect(_on_lethal_part_hit.bind(upper_left_leg, "upper_leg"))
	upper_right_leg.body_entered.connect(_on_lethal_part_hit.bind(upper_right_leg, "upper_leg"))
	lower_left_arm.body_entered.connect(_on_hand_touch_ground)
	lower_right_arm.body_entered.connect(_on_hand_touch_ground)

	_anchor_y = standing_anchor_y
	torso_anchor_left.position.y = _anchor_y
	torso_anchor_right.position.y = _anchor_y
	_last_board_angle = board_body.global_rotation

	apply_selected_skins()
	if not GameState.selection_changed.is_connected(apply_selected_skins):
		GameState.selection_changed.connect(apply_selected_skins)

	shield_aura.visible = false
	fever_particles.emitting = false
	spark_particles.emitting = false


func get_focus_position() -> Vector2:
	if is_instance_valid(torso_body):
		return torso_body.global_position
	return global_position


func get_board_position() -> Vector2:
	if is_instance_valid(board_body):
		return board_body.global_position
	return global_position


func set_initial_velocity(vel: Vector2) -> void:
	velocity = vel
	for b: RigidBody2D in _all_bodies:
		if is_instance_valid(b):
			b.linear_velocity = vel
			b.angular_velocity = 0.0
			b.sleeping = false


func respawn(pos: Vector2, initial_vel: Vector2, angle_deg: float = 0.0) -> void:
	var angle_rad := deg_to_rad(angle_deg)
	var root_xf := Transform2D(angle_rad, pos)
	global_position = pos
	global_rotation = angle_rad

	# Temporarily unbind joints so transforms reset cleanly without impulse pops
	var saved_joints: Array[Dictionary] = []
	for child in $Joints.get_children():
		if child is Joint2D:
			var j: Joint2D = child as Joint2D
			saved_joints.append({"j": j, "a": j.node_a, "b": j.node_b})
			j.node_a = NodePath("")
			j.node_b = NodePath("")

	for b: RigidBody2D in _all_bodies:
		var local_xf: Transform2D = _initial_local_transforms.get(b, Transform2D.IDENTITY)
		var world_xf := root_xf * local_xf
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, world_xf)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, initial_vel)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		b.global_transform = world_xf
		b.linear_velocity = initial_vel
		b.angular_velocity = 0.0
		b.sleeping = false

	# Restore exact original joint bindings, limits, and motors
	foot_joint_left.node_a = NodePath("../../BoardBody")
	foot_joint_left.node_b = NodePath("../../LowerLeftLeg")
	foot_joint_right.node_a = NodePath("../../BoardBody")
	foot_joint_right.node_b = NodePath("../../LowerRightLeg")
	for rec: Dictionary in saved_joints:
		var j: Joint2D = rec["j"] as Joint2D
		if j != foot_joint_left and j != foot_joint_right:
			j.node_a = rec["a"] as NodePath
			j.node_b = rec["b"] as NodePath

	_restore_alive_joint_limits()
	board_body.angular_damp = board_angular_damp
	torso_body.angular_damp = torso_angular_damp
	_reset_runtime_state(initial_vel)


func _restore_alive_joint_limits() -> void:
	# Keep GodotPhysics2D PinJoint2D angular limits disabled (known instability with closed loops & light limbs);
	# angular limits and posture springs are solved via unconditionally stable Erin Catto implicit impulses.
	for j: PinJoint2D in [
		foot_joint_left, foot_joint_right, left_knee_joint, right_knee_joint,
		left_shoulder_joint, right_shoulder_joint, left_elbow_joint, right_elbow_joint
	]:
		j.angular_limit_enabled = false
		j.motor_enabled = false
	for limb: RigidBody2D in [
		lower_left_leg, upper_left_leg, lower_right_leg, upper_right_leg,
		head_body, upper_left_arm, lower_left_arm, upper_right_arm, lower_right_arm
	]:
		limb.angular_damp = limb_alive_angular_damp


func _reset_runtime_state(initial_vel: Vector2) -> void:
	velocity = initial_vel
	is_alive = true
	is_finished = false
	is_grounded = false
	on_rail = false
	is_crouching = false
	_suspension_active = true
	_feet_attached = true
	_anchor_y = standing_anchor_y
	torso_anchor_left.position.y = _anchor_y
	torso_anchor_right.position.y = _anchor_y
	_crouch_ratio = 0.0
	_jump_pending_time = 0.0
	_jump_cooldown = 0.0
	_spawn_grace_timer = 0.35
	_fever_recovery_timer = 0.0
	_boost_cooldown = 0.0
	air_time = 0.0
	_last_board_angle = board_body.global_rotation
	_air_angle_accum = 0.0
	_backflips_in_jump = 0
	_frontflips_in_jump = 0
	_spins_180_in_jump = 0
	_facing_front = true
	_did_trick_in_air = false
	_manual_timer = 0.0
	_grab_active = false
	_grab_stunt_id = ""
	_boardslide_active = false
	_spin_anim_timer = 0.0
	_shove_anim_timer = 0.0
	_helicopter_timer = 0.0
	_active_rope_swing = null
	_active_rope_slide = null
	_rope_detach_cooldown = 0.0
	_set_bodies_visible_for_spin(false)
	_end_continuous_stunt()
	head_sprite.texture = _hero_tex.get("head")
	board_sprite.z_index = 3
	SoundManager.stop_surface_loop()


func _load_tex_fallback(folder: String, candidates: Array[String]) -> Texture2D:
	for fn: String in candidates:
		var path := "res://assets/sprites/%s/%s" % [folder, fn]
		if ResourceLoader.exists(path):
			var t := load(path)
			if t is Texture2D:
				return t as Texture2D
	return null


func apply_selected_skins() -> void:
	var h_folder := GameState.get_hero_folder()
	var b_folder := GameState.get_board_folder()

	_hero_tex = {
		"head": _load_tex_fallback(h_folder, ["head.png"]),
		"head_pain": _load_tex_fallback(h_folder, ["head_pain.png", "head_Pain.png", "head.png"]),
		"head_3q": _load_tex_fallback(h_folder, ["head_threequaters.png", "head.png"]),
		"torso": _load_tex_fallback(h_folder, ["torso.png"]),
		"torso_back": _load_tex_fallback(h_folder, ["torsoBack.png", "torso.png"]),
		"arm_u_f": _load_tex_fallback(h_folder, ["ArmsShoulderLeft.png"]),
		"arm_l_f": _load_tex_fallback(h_folder, ["ArmsHandsLeft.png"]),
		"arm_u_b": _load_tex_fallback(h_folder, ["ArmsShoulderLeftBack.png", "ArmsShoulderLeft.png"]),
		"arm_l_b": _load_tex_fallback(h_folder, ["ArmsHandsLeftBack.png", "ArmsHandsLeft.png"]),
		"leg_u_f": _load_tex_fallback(h_folder, ["UpperLegLeft.png"]),
		"leg_l_f": _load_tex_fallback(h_folder, ["LowerLegLeft.png"]),
		"foot_f": _load_tex_fallback(h_folder, ["footLeft.png"]),
		"leg_u_b": _load_tex_fallback(h_folder, ["UpperLegLeftBack.png", "UpperLegLeft.png"]),
		"leg_l_b": _load_tex_fallback(h_folder, ["LowerLegLeftBack.png", "LowerLegLeft.png"]),
		"foot_b": _load_tex_fallback(h_folder, ["footLeftBack.png", "footLeft.png"]),
		"spin_f1": _load_tex_fallback(h_folder, ["180Front_Frame1.png"]),
		"spin_f2": _load_tex_fallback(h_folder, ["180Front_Frame2.png"]),
		"spin_f3": _load_tex_fallback(h_folder, ["180Front_Frame3.png"]),
		"spin_b1": _load_tex_fallback(h_folder, ["180Back_Frame1.png"]),
		"spin_b2": _load_tex_fallback(h_folder, ["180Back_Frame2.png"]),
		"spin_b3": _load_tex_fallback(h_folder, ["180Back_Frame3.png"]),
	}

	_board_tex = {
		"board": _load_tex_fallback(b_folder, ["Board.png"]),
		"slide": _load_tex_fallback(b_folder, ["BoardSlide.png", "Board.png"]),
		"flip1": _load_tex_fallback(b_folder, ["BoardFlip1.png", "Board.png"]),
		"flip2": _load_tex_fallback(b_folder, ["BoardFlip2.png", "Board.png"]),
		"flip3": _load_tex_fallback(b_folder, ["BoardFlip3.png", "Board.png"]),
		"wheel": _load_tex_fallback(b_folder, ["wheel.png"]),
		"wheel_fast": _load_tex_fallback(b_folder, ["wheelFast.png", "wheel.png"]),
	}

	if not is_node_ready():
		return
	head_sprite.texture = _hero_tex["head"]
	torso_sprite.texture = _hero_tex["torso"]
	upper_left_arm_sprite.texture = _hero_tex["arm_u_f"]
	lower_left_arm_sprite.texture = _hero_tex["arm_l_f"]
	upper_right_arm_sprite.texture = _hero_tex["arm_u_f"]
	lower_right_arm_sprite.texture = _hero_tex["arm_l_f"]
	upper_left_leg_sprite.texture = _hero_tex["leg_u_f"]
	lower_left_leg_sprite.texture = _hero_tex["leg_l_f"]
	upper_right_leg_sprite.texture = _hero_tex["leg_u_f"]
	lower_right_leg_sprite.texture = _hero_tex["leg_l_f"]
	foot_left_sprite.texture = _hero_tex["foot_f"]
	foot_right_sprite.texture = _hero_tex["foot_f"]
	board_sprite.texture = _board_tex["board"]
	wheel_back_sprite.texture = _board_tex["wheel"]
	wheel_front_sprite.texture = _board_tex["wheel"]
	wheel_back_fast.texture = _board_tex["wheel_fast"]
	wheel_front_fast.texture = _board_tex["wheel_fast"]


func set_fever_mode(active: bool) -> void:
	fever_active = active
	if is_node_ready():
		shield_aura.visible = active
		fever_particles.emitting = active
	SoundManager.set_fever_loop(active)


func can_smash_destructible() -> bool:
	return fever_active or velocity.length() > 300.0


func trigger_jump_input() -> void:
	_jump_pending_time = jump_buffer_time


func trigger_spin_trick() -> void:
	if not is_alive or is_finished:
		return
	if on_rail and is_grounded:
		if not _boardslide_active:
			_boardslide_active = true
			_set_continuous_stunt("BoardSlide", "BOARDSLIDE")
			SoundManager.play_sfx("stunt_feedback_enter", -4.0)
		return
	if not is_grounded and _active_rope_swing == null and _active_rope_slide == null:
		var norm_deg := absf(rad_to_deg(wrapf(board_body.global_rotation, -PI, PI)))
		if norm_deg > 110.0:
			_helicopter_timer = 0.55
			_did_trick_in_air = true
			stunt_performed.emit("Helicopter", "HELICOPTER", 1)
			SoundManager.play_sfx("stunt_feedback_enter", -3.0)
			return
		_spins_180_in_jump += 1
		_facing_front = not _facing_front
		_spin_anim_timer = 0.34
		_did_trick_in_air = true
		var deg_val := _spins_180_in_jump * 180
		var sid := "900" if deg_val >= 900 else "180"
		var label := "%d!" % deg_val if deg_val >= 360 else "SWITCH 180"
		stunt_performed.emit(sid, label, _spins_180_in_jump)
		SoundManager.play_sfx("stunt_feedback_enter", -3.0)


func trigger_shove_trick() -> void:
	if not is_alive or is_finished:
		return
	if is_grounded and _jump_cooldown <= 0.0:
		_execute_jump(base_jump_force_b2)
	_shove_anim_timer = 0.38
	_did_trick_in_air = true
	stunt_performed.emit("Pop shove it", "POP SHOVE IT", 1)
	SoundManager.play_sfx("stunt_feedback_enter", -3.0)


# Exact Stuntman::applyBoost: (adds +boost to torso, +0.8*boost to board, plus matching vel to limbs)
func apply_boost(boost_vel_px: Vector2) -> void:
	if not is_alive or _boost_cooldown > 0.0:
		return
	# Original TriggerBoost::Activate only fires if boost direction aligns within +/-90 deg of motion
	var torso_v := torso_body.linear_velocity
	if torso_v.length() > 40.0 and torso_v.normalized().dot(boost_vel_px.normalized()) < -0.15:
		return
	_boost_cooldown = 0.65
	var max_add := 520.0
	var dv := boost_vel_px
	if dv.length() > max_add:
		dv = dv.normalized() * max_add
	torso_body.apply_central_impulse(dv * torso_body.mass)
	board_body.apply_central_impulse(dv * 0.8 * board_body.mass)
	wheel_back.apply_central_impulse(dv * 0.8 * wheel_back.mass)
	wheel_front.apply_central_impulse(dv * 0.8 * wheel_front.mass)
	for b: RigidBody2D in [head_body, upper_left_leg, upper_right_leg, lower_left_leg, lower_right_leg, upper_left_arm, upper_right_arm, lower_left_arm, lower_right_arm]:
		b.apply_central_impulse(dv * 0.85 * b.mass)
	dust_particles.restart()


func apply_slowdown(target_spd: float) -> void:
	if not is_alive:
		return
	var cap := clampf(target_spd * 18.0, 140.0, 420.0)
	var spd := board_body.linear_velocity.length()
	if spd > cap and spd > 1.0:
		var scale_f := cap / spd
		for b: RigidBody2D in _all_bodies:
			b.linear_velocity *= scale_f
	stunt_performed.emit("Catch SlowDowner", "SLOW DOWN!", 1)


func try_grab_rope_swing(rope: Node2D) -> void:
	if not is_alive or _rope_detach_cooldown > 0.0 or _active_rope_swing != null or _active_rope_slide != null:
		return
	_active_rope_swing = rope
	rope.attach_rider(torso_body, velocity)
	_end_continuous_stunt()
	_set_continuous_stunt("Tarzan Rope", "TARZAN ROPE")
	SoundManager.play_sfx("grab_rope", -2.0)


func try_grab_rope_slide(slide: Node2D) -> void:
	if not is_alive or _rope_detach_cooldown > 0.0 or _active_rope_slide != null or _active_rope_swing != null:
		return
	_active_rope_slide = slide
	var a: Vector2 = slide.get_start_global()
	var b: Vector2 = slide.get_end_global()
	var ab := b - a
	var len_sq := maxf(1.0, ab.length_squared())
	_rope_slide_progress = clampf((torso_body.global_position - a).dot(ab) / len_sq, 0.0, 0.92)
	_rope_slide_speed = maxf(360.0, velocity.length())
	_end_continuous_stunt()
	_set_continuous_stunt("RopeSlide", "ROPE SLIDE")
	SoundManager.play_sfx("grab_rope", -2.0)


func hit_spikes(_spike_pos: Vector2, bounce_dir: Vector2) -> void:
	if not is_alive or is_finished:
		return
	if fever_active:
		_trigger_fever_bounce(bounce_dir)
		SoundManager.play_sfx("break_wood", -2.0)
		return
	SoundManager.play_sfx("hero_body_hit_spikes", -1.0)
	bail("spikes")


func hit_boundary() -> void:
	if not is_alive or is_finished:
		return
	SoundManager.play_hero_oob()
	bail("boundary")


# Exact Stuntman::processContactWithNonDestructable Fever Mode bounce (1500 Box2D impulse)
func _trigger_fever_bounce(dir: Vector2) -> void:
	if _fever_recovery_timer > 0.0:
		return
	_fever_recovery_timer = 0.45
	var bounce_v := (dir.normalized() * 0.65 + Vector2.UP * 0.75).normalized() * 260.0
	for b: RigidBody2D in _all_bodies:
		b.linear_velocity = Vector2(maxf(b.linear_velocity.x, 220.0), -absf(bounce_v.y))
	dust_particles.restart()


# Exact StuntmanSkeleton::KillSnowboarderNow — authentic multi-body ragdoll separation!
func bail(reason: String = "crash") -> void:
	if not is_alive:
		return
	is_alive = false
	_suspension_active = false
	_feet_attached = false
	_grab_active = false
	_grab_stunt_id = ""
	_active_rope_swing = null
	_active_rope_slide = null
	_end_continuous_stunt()
	SoundManager.stop_surface_loop()
	spark_particles.emitting = false

	# Detach feet from skateboard & unlock limb joints into authentic ragdoll!
	foot_joint_left.node_a = NodePath("")
	foot_joint_left.node_b = NodePath("")
	foot_joint_right.node_a = NodePath("")
	foot_joint_right.node_b = NodePath("")

	# Release rotational damping so rider and board tumble naturally in authentic ragdoll
	board_body.angular_damp = 0.6
	torso_body.angular_damp = 0.5
	for limb: RigidBody2D in [
		lower_left_leg, upper_left_leg, lower_right_leg, upper_right_leg,
		head_body, upper_left_arm, lower_left_arm, upper_right_arm, lower_right_arm
	]:
		limb.angular_damp = limb_ragdoll_angular_damp
	board_sprite.z_index = 3
	_set_bodies_visible_for_spin(false)
	head_sprite.texture = _hero_tex.get("head_pain", _hero_tex.get("head"))

	# Small separation impulse so rider visually detaches cleanly from the deck
	var sep_v := Vector2(randf_range(-40.0, 70.0), -95.0)
	torso_body.apply_central_impulse(sep_v * torso_body.mass)
	head_body.apply_central_impulse((sep_v + Vector2(0.0, -40.0)) * head_body.mass)
	board_body.apply_torque_impulse(randf_range(-36000.0, 36000.0))

	if reason != "boundary":
		SoundManager.play_hero_pain()
		SoundManager.play_sfx("hero_body_hit_ground_1", -3.0)
	crashed.emit(reason)


func _on_lethal_part_hit(other: Node, part_body: RigidBody2D, part_name: String) -> void:
	if not is_alive or is_finished or _spawn_grace_timer > 0.0:
		return
	if not (other is StaticBody2D):
		return
	if other.is_in_group("rails"):
		return
	# Upper legs only cause wipeout if rider is strongly tilted/inverted
	if part_name == "upper_leg":
		var tilt_deg := absf(rad_to_deg(wrapf(board_body.global_rotation, -PI, PI)))
		if tilt_deg < 78.0:
			return
	var impact_spd := part_body.linear_velocity.length()
	var upside_down := absf(rad_to_deg(wrapf(torso_body.global_rotation, -PI, PI))) > 95.0
	if impact_spd > wipeout_impact_speed_px or (part_name == "head" and (impact_spd > 65.0 or upside_down)):
		if fever_active:
			_trigger_fever_bounce(Vector2.UP)
			return
		bail("impact_" + part_name)


# Exact Stuntman::startHelpLanding: when forearms touch terrain, gently push rider upright
func _on_hand_touch_ground(other: Node) -> void:
	if not is_alive or is_finished or _spawn_grace_timer > 0.0:
		return
	if not (other is StaticBody2D) or other.is_in_group("rails"):
		return
	var ang := wrapf(board_body.global_rotation, -PI, PI)
	if absf(ang) > 0.45 and absf(ang) < 2.1:
		var push_sign := -signf(ang)
		board_body.apply_torque_impulse(push_sign * 9500.0)
		torso_body.apply_central_impulse(Vector2(0.0, -35.0) * torso_body.mass)


func _physics_process(delta: float) -> void:
	# Always sync exported velocity & foot sprites even while ragdolling!
	velocity = board_body.linear_velocity
	_update_feet_sprites()
	_update_wheel_sprites()

	if not is_alive:
		_solve_ragdoll_limits(delta)
		return

	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer -= delta
	if _fever_recovery_timer > 0.0:
		_fever_recovery_timer -= delta
	if _boost_cooldown > 0.0:
		_boost_cooldown -= delta
	if _rope_detach_cooldown > 0.0:
		_rope_detach_cooldown -= delta
	if _jump_cooldown > 0.0:
		_jump_cooldown -= delta
	if _jump_pending_time > 0.0:
		_jump_pending_time -= delta

	# Discrete trick inputs
	if Input.is_action_just_pressed("crouch_jump"):
		_jump_pending_time = jump_buffer_time
	if Input.is_action_just_pressed("trick_spin"):
		trigger_spin_trick()
	if Input.is_action_just_pressed("trick_shove"):
		trigger_shove_trick()

	var lean := clampf(Input.get_axis("lean_left", "lean_right") + touch_lean_axis, -1.0, 1.0)
	var grab_held := Input.is_action_pressed("grab_trick") or touch_grab_held
	var crouch_input := Input.is_action_pressed("crouch_hold") or touch_crouch_held

	# Handle Rope Swing / Rope Slide attachment
	if _active_rope_swing != null and is_instance_valid(_active_rope_swing):
		_process_rope_swing(delta)
		_solve_torso_suspension(delta, lean)
		_solve_head_prismatic_motor(delta)
		_solve_joint_angular_limits(delta)
		_update_visual_effects(delta, lean)
		return
	if _active_rope_slide != null and is_instance_valid(_active_rope_slide):
		_process_rope_slide(delta)
		_solve_torso_suspension(delta, lean)
		_solve_head_prismatic_motor(delta)
		_solve_joint_angular_limits(delta)
		_update_visual_effects(delta, lean)
		return

	# 1. Sample exact wheel contacts against Terrain & Rails (Board::tick:)
	_update_wheel_contacts(delta)

	# 2. Crouch anchor compression & downhill crouch pump (Stuntman::updateCrouch: + Stuntman::tick:)
	is_crouching = crouch_input or _grab_active
	if is_crouching:
		_anchor_y = minf(crouch_min_anchor_y, _anchor_y + crouch_speed_px * delta)
	else:
		# Exact releaseLegs snap/recovery back to +4.5m (-22.5 px)
		_anchor_y = move_toward(_anchor_y, standing_anchor_y, crouch_speed_px * 3.2 * delta)
	torso_anchor_left.position.y = _anchor_y
	torso_anchor_right.position.y = _anchor_y
	_crouch_ratio = clampf((_anchor_y - standing_anchor_y) / maxf(1.0, crouch_min_anchor_y - standing_anchor_y), 0.0, 1.0)

	if is_crouching and is_grounded:
		var vel_len := board_body.linear_velocity.length()
		if vel_len > 15.0:
			var vel_dir := board_body.linear_velocity / vel_len
			# Original dot(normalize(gravity), normalize(vel)) > 0 -> going downhill!
			var downhill_dot := vel_dir.dot(Vector2.DOWN)
			if downhill_dot > 0.02:
				board_body.apply_central_force(vel_dir * crouch_downhill_pump_force * (0.45 + 1.2 * downhill_dot))

	# 3. Buffered jump execution (Stuntman::legsAction: + Stuntman::jump:)
	if _jump_pending_time > 0.0 and is_grounded and _jump_cooldown <= 0.0:
		var force_b2 := lerpf(base_jump_force_b2, high_jump_force_b2, _crouch_ratio)
		_execute_jump(force_b2)
		_jump_pending_time = 0.0

	# 4. Exact Erin Catto implicit torso suspension, head motor, arm posture & joint angular limits
	_solve_torso_suspension(delta, lean)
	_solve_head_prismatic_motor(delta)
	_solve_arm_posture(delta, lean)
	_solve_joint_angular_limits(delta)

	# 5. Exact Box2D accelerometer lean & rotation torque + PlayerHelpSystem landing assist
	_update_rotation_physics(delta, lean, grab_held)

	# 6. Ground/Rail/Manual/Air/Grab trick logic
	_update_tricks_and_landings(delta, lean, grab_held)

	# 7. Visual polish (board grab/shove frames, spin frames, head turn, fever shield, sounds)
	_update_visual_effects(delta, lean)


func _update_wheel_contacts(delta: float) -> void:
	_was_grounded = is_grounded
	_wheel_front_contacts = 0
	_wheel_back_contacts = 0
	_wheel_front_rail = false
	_wheel_back_rail = false

	var n_sum := Vector2.ZERO
	var n_count := 0
	var surf := current_surface

	# Direct PhysicsServer2D contact inspection for both wheels (100% physically accurate!)
	for is_front: bool in [false, true]:
		var wb: RigidBody2D = wheel_front if is_front else wheel_back
		var st := PhysicsServer2D.body_get_direct_state(wb.get_rid())
		if st == null:
			continue
		var c_cnt := st.get_contact_count()
		for i: int in range(c_cnt):
			var col_obj: Object = st.get_contact_collider_object(i)
			if col_obj == null:
				continue
			if col_obj is Node:
				var col_node: Node = col_obj as Node
				if col_node.is_in_group("rails"):
					if is_front:
						_wheel_front_contacts += 1
						_wheel_front_rail = true
					else:
						_wheel_back_contacts += 1
						_wheel_back_rail = true
					n_sum += st.get_contact_local_normal(i)
					n_count += 1
				elif col_node.is_in_group("terrain") or col_node is StaticBody2D:
					if is_front:
						_wheel_front_contacts += 1
					else:
						_wheel_back_contacts += 1
					if col_node.has_method("get_surface_kind"):
						surf = col_node.get_surface_kind()
					n_sum += st.get_contact_local_normal(i)
					n_count += 1

	# Exact Board::tick: 0.3s wheel contact grace timers
	if _wheel_front_contacts > 0:
		_front_air_timer = 0.0
	else:
		_front_air_timer = minf(0.5, _front_air_timer + delta)

	if _wheel_back_contacts > 0:
		_back_air_timer = 0.0
	else:
		_back_air_timer = minf(0.5, _back_air_timer + delta)

	var any_contact := (_wheel_front_contacts > 0) or (_wheel_back_contacts > 0)
	if any_contact:
		_left_ground_timer = 0.0
		_landed_debounce += delta
		is_grounded = true
	else:
		_landed_debounce = 0.0
		_left_ground_timer += delta
		# Small 0.06s debounce so bumpy terrain segments don't flicker air state
		if _left_ground_timer > 0.06 or _jump_cooldown > jump_cooldown_time - 0.12:
			is_grounded = false

	on_rail = any_contact and (_wheel_front_rail or _wheel_back_rail)
	current_surface = surf
	if n_count > 0 and n_sum.length_squared() > 0.01:
		ground_normal = ground_normal.lerp(n_sum.normalized(), minf(1.0, delta * 24.0)).normalized()
	elif not is_grounded:
		_pre_impact_speed = board_body.linear_velocity.length()


# Unconditionally stable Erin Catto implicit angular spring (velocity-level impulse)
func _solve_implicit_angular_spring(
	body_a: RigidBody2D,
	body_b: RigidBody2D,
	target_rel_angle: float,
	freq_hz: float,
	zeta: float,
	max_imp: float,
	delta: float,
	reaction_a: float = 0.0
) -> void:
	var st_a := PhysicsServer2D.body_get_direct_state(body_a.get_rid())
	var st_b := PhysicsServer2D.body_get_direct_state(body_b.get_rid())
	if st_a == null or st_b == null:
		return
	var inv_i_a := st_a.inverse_inertia * reaction_a
	var inv_i_b := st_b.inverse_inertia
	var k_inv := inv_i_a + inv_i_b
	if k_inv <= 1e-9:
		return
	var i_eff := 1.0 / k_inv
	var omega := TAU * freq_hz
	var damp_c := 2.0 * i_eff * zeta * omega
	var stiff_k := i_eff * omega * omega
	var gamma := 1.0 / (delta * (damp_c + delta * stiff_k))
	var ang_err := wrapf((body_b.global_rotation - body_a.global_rotation) - target_rel_angle, -PI, PI)
	var bias := ang_err * delta * stiff_k * gamma
	var eff_mass := 1.0 / (k_inv + gamma)
	var w_rel := body_b.angular_velocity - body_a.angular_velocity
	var j := clampf(-eff_mass * (w_rel + bias), -max_imp, max_imp)
	body_b.apply_torque_impulse(j)
	if reaction_a > 0.0:
		body_a.apply_torque_impulse(-j * reaction_a)


# Unconditionally stable unilateral Erin Catto implicit angular limit (zero bounce!)
func _solve_implicit_angular_limit(
	body_a: RigidBody2D,
	body_b: RigidBody2D,
	rest_rel_angle: float,
	lower_delta: float,
	upper_delta: float,
	delta: float,
	reaction_a: float = 0.25,
	freq_hz: float = 11.0,
	zeta: float = 1.0
) -> void:
	var rel_delta := wrapf((body_b.global_rotation - body_a.global_rotation) - rest_rel_angle, -PI, PI)
	var err := 0.0
	var is_lower := false
	if rel_delta < lower_delta:
		err = rel_delta - lower_delta # negative -> need positive impulse on B
		is_lower = true
	elif rel_delta > upper_delta:
		err = rel_delta - upper_delta # positive -> need negative impulse on B
		is_lower = false
	else:
		return

	var st_a := PhysicsServer2D.body_get_direct_state(body_a.get_rid())
	var st_b := PhysicsServer2D.body_get_direct_state(body_b.get_rid())
	if st_a == null or st_b == null:
		return
	var inv_i_a := st_a.inverse_inertia * reaction_a
	var inv_i_b := st_b.inverse_inertia
	var k_inv := inv_i_a + inv_i_b
	if k_inv <= 1e-9:
		return
	var i_eff := 1.0 / k_inv
	var omega := TAU * freq_hz
	var damp_c := 2.0 * i_eff * zeta * omega
	var stiff_k := i_eff * omega * omega
	var gamma := 1.0 / (delta * (damp_c + delta * stiff_k))
	var bias := err * delta * stiff_k * gamma
	var eff_mass := 1.0 / (k_inv + gamma)
	var w_rel := body_b.angular_velocity - body_a.angular_velocity
	var j := -eff_mass * (w_rel + bias)
	if is_lower:
		j = maxf(0.0, j)
	else:
		j = minf(0.0, j)
	j = clampf(j, -2500.0, 2500.0)
	if absf(j) > 1e-5:
		body_b.apply_torque_impulse(j)
		if reaction_a > 0.0:
			body_a.apply_torque_impulse(-j * reaction_a)


# Unconditionally stable Erin Catto implicit point-to-point central linear spring
func _solve_implicit_linear_spring(
	body_a: RigidBody2D,
	body_b: RigidBody2D,
	target_b_world: Vector2,
	freq_hz: float,
	zeta: float,
	max_imp: float,
	delta: float,
	reaction_a: float = 1.0
) -> void:
	var st_a := PhysicsServer2D.body_get_direct_state(body_a.get_rid())
	var st_b := PhysicsServer2D.body_get_direct_state(body_b.get_rid())
	if st_a == null or st_b == null:
		return
	var inv_m_a := st_a.inverse_mass * reaction_a
	var inv_m_b := st_b.inverse_mass
	var k_inv := inv_m_a + inv_m_b
	if k_inv <= 1e-9:
		return
	var m_eff := 1.0 / k_inv
	var omega := TAU * freq_hz
	var damp_c := 2.0 * m_eff * zeta * omega
	var stiff_k := m_eff * omega * omega
	var gamma := 1.0 / (delta * (damp_c + delta * stiff_k))
	var pos_err := body_b.global_position - target_b_world
	var bias := pos_err * (delta * stiff_k * gamma)
	var eff_mass := 1.0 / (k_inv + gamma)
	var com_a := body_a.global_position + st_a.center_of_mass
	var r_a := target_b_world - com_a
	var v_target := body_a.linear_velocity + Vector2(-body_a.angular_velocity * r_a.y, body_a.angular_velocity * r_a.x)
	var v_rel := body_b.linear_velocity - v_target
	var j_vec := -eff_mass * (v_rel + bias)
	if j_vec.length() > max_imp:
		j_vec = j_vec.normalized() * max_imp
	body_b.apply_central_impulse(j_vec)
	if reaction_a > 0.0:
		body_a.apply_central_impulse(-j_vec * reaction_a)


# Exact Erin Catto Box2D b2DistanceJoint soft constraint solver (freq=8.5Hz, movable anchorB.y)
func _solve_torso_suspension(delta: float, lean: float = 0.0) -> void:
	if not _suspension_active:
		return
	var st_torso := PhysicsServer2D.body_get_direct_state(torso_body.get_rid())
	var st_board := PhysicsServer2D.body_get_direct_state(board_body.get_rid())
	if st_torso == null or st_board == null:
		return

	var inv_m_a := st_torso.inverse_mass
	var inv_i_a := st_torso.inverse_inertia
	var inv_m_b := st_board.inverse_mass
	var inv_i_b := st_board.inverse_inertia
	var com_a := torso_body.global_position + st_torso.center_of_mass
	var com_b := board_body.global_position + st_board.center_of_mass
	var p_a := torso_body.global_position

	var omega := TAU * suspension_frequency_hz
	var rest_len := suspension_rest_length

	# 1. Twin lateral b2DistanceJoint anchors (authentic Box2D horizontal stabilization)
	for anchor: Marker2D in [torso_anchor_left, torso_anchor_right]:
		var p_b := anchor.global_position
		var d := p_b - p_a
		var dist := d.length()
		if dist < 0.001:
			continue
		var u := d / dist
		var r_a := p_a - com_a
		var r_b := p_b - com_b
		var cr_a := r_a.cross(u)
		var cr_b := r_b.cross(u)
		var k_inv := inv_m_a + inv_m_b + cr_a * cr_a * inv_i_a + cr_b * cr_b * inv_i_b
		if k_inv <= 1e-9:
			continue
		var m_eff := 1.0 / k_inv
		var damp_c := 2.0 * m_eff * suspension_damping_ratio * omega
		var stiff_k := m_eff * omega * omega
		var gamma := 1.0 / (delta * (damp_c + delta * stiff_k))
		var bias := (dist - rest_len) * delta * stiff_k * gamma
		var eff_mass := 1.0 / (k_inv + gamma)

		var v_a := torso_body.linear_velocity + Vector2(-torso_body.angular_velocity * r_a.y, torso_body.angular_velocity * r_a.x)
		var v_b := board_body.linear_velocity + Vector2(-board_body.angular_velocity * r_b.y, board_body.angular_velocity * r_b.x)
		var cdot := u.dot(v_b - v_a)
		var imp_mag := clampf(-eff_mass * (cdot + bias), -1800.0, 1800.0)
		var imp_vec := u * imp_mag

		board_body.apply_impulse(imp_vec, p_b - board_body.global_position)
		torso_body.apply_central_impulse(-imp_vec)

	# 2. Implicit central seat suspension (exact crouch height, zero parasitic pitch lever-arm torque!)
	var target_seat := board_body.to_global(Vector2(0.0, _anchor_y))
	_solve_implicit_linear_spring(board_body, torso_body, target_seat, 8.0, 0.78, 2200.0, delta, 1.0)

	# 3. Implicit torso-to-board upright alignment with athletic lean anticipation
	var target_torso_rel := lean * (0.16 if is_grounded else 0.08)
	_solve_implicit_angular_spring(board_body, torso_body, target_torso_rel, 9.0, 0.85, 8000.0, delta, 0.15)


# Unconditionally stable implicit arm balance posture (replaces explicit PD + Godot PinJoint2D motors/limits!)
func _solve_arm_posture(delta: float, lean: float = 0.0) -> void:
	if not is_alive or _grab_active:
		return
	# Subtle natural athletic arm counterbalance when crouching or leaning
	var crouch_spread := _crouch_ratio * 0.22
	var lean_shift := lean * 0.14
	_solve_implicit_angular_spring(torso_body, upper_left_arm, 0.84 + crouch_spread - lean_shift, 5.5, 0.85, 650.0, delta, 0.0)
	_solve_implicit_angular_spring(upper_left_arm, lower_left_arm, -0.427 - crouch_spread * 0.35, 5.5, 0.85, 550.0, delta, 0.0)
	_solve_implicit_angular_spring(torso_body, upper_right_arm, -0.84 - crouch_spread - lean_shift, 5.5, 0.85, 650.0, delta, 0.0)
	_solve_implicit_angular_spring(upper_right_arm, lower_right_arm, 0.427 + crouch_spread * 0.35, 5.5, 0.85, 550.0, delta, 0.0)


# Exact StuntmanSkeleton::createHead prismatic spring + relative angle lock (unconditionally stable)
func _solve_head_prismatic_motor(delta: float) -> void:
	if not is_alive:
		return
	var target_head := torso_body.to_global(Vector2(0.0, -16.65))
	_solve_implicit_linear_spring(torso_body, head_body, target_head, 9.0, 0.88, 350.0, delta, 0.1)
	_solve_implicit_angular_spring(torso_body, head_body, 0.0, 9.5, 0.88, 900.0, delta, 0.0)


# Unconditionally stable implicit angular limits for knees, ankles, shoulders & elbows while riding
func _solve_joint_angular_limits(delta: float) -> void:
	# Knees MUST bend outward (never buckle inward when crouching!)
	_solve_implicit_angular_limit(lower_left_leg, upper_left_leg, 0.2723, -0.10, 1.35, delta, 0.45)
	_solve_implicit_angular_limit(lower_right_leg, upper_right_leg, -0.2723, -1.35, 0.10, delta, 0.45)
	# Gentle outward knee bias during crouch so both knees smoothly open symmetrically
	if _crouch_ratio > 0.05:
		var knee_open := _crouch_ratio * 0.55
		_solve_implicit_angular_spring(lower_left_leg, upper_left_leg, 0.2723 + knee_open, 4.5, 0.9, 320.0, delta, 0.4)
		_solve_implicit_angular_spring(lower_right_leg, upper_right_leg, -0.2723 - knee_open, 4.5, 0.9, 320.0, delta, 0.4)
	# Ankle flexion bounds relative to skateboard deck
	_solve_implicit_angular_limit(board_body, lower_left_leg, 0.2382, -0.72, 0.25, delta, 0.05)
	_solve_implicit_angular_limit(board_body, lower_right_leg, -0.2382, -0.25, 0.72, delta, 0.05)
	# Shoulder & elbow limits (released during mid-air Grab tricks)
	if not _grab_active:
		_solve_implicit_angular_limit(torso_body, upper_left_arm, 0.8404, -0.65, 0.55, delta, 0.05)
		_solve_implicit_angular_limit(torso_body, upper_right_arm, -0.8404, -0.55, 0.65, delta, 0.05)
		_solve_implicit_angular_limit(upper_left_arm, lower_left_arm, -0.4274, -0.55, 0.55, delta, 0.35)
		_solve_implicit_angular_limit(upper_right_arm, lower_right_arm, 0.4274, -0.55, 0.55, delta, 0.35)


# Loose +/-90 deg ragdoll stops after bail() (matches StuntmanSkeleton::KillSnowboarderNow)
func _solve_ragdoll_limits(delta: float) -> void:
	_solve_implicit_angular_limit(lower_left_leg, upper_left_leg, 0.2723, -1.5708, 1.5708, delta, 0.5, 8.0, 1.0)
	_solve_implicit_angular_limit(lower_right_leg, upper_right_leg, -0.2723, -1.5708, 1.5708, delta, 0.5, 8.0, 1.0)
	_solve_implicit_angular_limit(torso_body, upper_left_arm, 0.8404, -1.5708, 1.5708, delta, 0.1, 8.0, 1.0)
	_solve_implicit_angular_limit(torso_body, upper_right_arm, -0.8404, -1.5708, 1.5708, delta, 0.1, 8.0, 1.0)


# Exact Stuntman::jump:(force) impulse distribution scaled proportionally to body masses (zero knee-yank whip!)
func _execute_jump(force_b2: float) -> void:
	var jump_dir := Vector2.UP
	var slope_angle := ground_normal.angle() + PI * 0.5
	# Original Stuntman::jump: rotates jump dir by groundAngle if |angle| < 36 deg (0.628319 rad)
	if absf(slope_angle) < 0.628319 and not _grab_active:
		jump_dir = Vector2.UP.rotated(slope_angle * 0.55)

	# Compute coherent upward velocity delta matching original jump height without tearing rider off board
	var jump_v := clampf(force_b2 * 1.12, 220.0, 375.0)
	for b: RigidBody2D in _all_bodies:
		var mult := 1.06 if b == torso_body else 1.0
		b.apply_central_impulse(jump_dir * (jump_v * mult * b.mass))

	is_grounded = false
	on_rail = false
	_boardslide_active = false
	_jump_cooldown = jump_cooldown_time
	_air_angle_accum = 0.0
	_backflips_in_jump = 0
	_frontflips_in_jump = 0
	_spins_180_in_jump = 0
	_did_trick_in_air = false
	_last_board_angle = board_body.global_rotation
	_end_continuous_stunt()
	SoundManager.play_hero_jump()
	dust_particles.restart()


# Exact Stuntman::accelerometer: + updateRotation: + PlayerHelpSystem::help:
func _update_rotation_physics(delta: float, lean: float, grab_held: bool) -> void:
	# Active air spin uses lower angular_damp for full ~370 deg/s flips; neutral snaps back to 55.0!
	var actively_spinning_air := (not is_grounded) and absf(lean) >= 0.08
	board_body.angular_damp = board_air_spin_damp if actively_spinning_air else board_angular_damp
	torso_body.angular_damp = (board_air_spin_damp * 0.85) if actively_spinning_air else torso_angular_damp

	var tilt := lean * keyboard_tilt_scale
	var rot_val := tilt * 40.0 # Exact accelerometer: tilt * 40.0

	if absf(lean) < 0.08:
		# Damp torso spin relative to board on ground (follows curved slopes smoothly without lagging!)
		if is_grounded:
			torso_body.angular_velocity = lerpf(torso_body.angular_velocity, board_body.angular_velocity, 0.35)
		else:
			torso_body.angular_velocity *= 0.82
			if not grab_held:
				_apply_landing_help_system(delta)
	else:
		if not is_grounded and (lean * board_body.angular_velocity < -0.35):
			# Original updateRotation: instant crisp air-spin direction reversal!
			var rev_omega := clampf(60.0 * STEP_60 * rot_val * 0.22, -max_air_spin_omega, max_air_spin_omega)
			board_body.angular_velocity = rev_omega
			torso_body.angular_velocity = rev_omega
			for limb: RigidBody2D in [
				lower_left_leg, upper_left_leg, lower_right_leg, upper_right_leg,
				head_body, upper_left_arm, lower_left_arm, upper_right_arm, lower_right_arm
			]:
				limb.angular_velocity = lerpf(limb.angular_velocity, rev_omega, 0.65)
		else:
			# Original updateRotation: torque 400000*dt_60*rotVal (board) & 40000*dt_60*rotVal (torso)
			# Converted to Godot pixel inertia via PTM_SQ = 25.0
			var torque_scale := 0.42 if is_grounded else 0.28
			var t_board := board_torque_coeff * STEP_60 * rot_val * PTM_SQ * torque_scale
			var t_torso := torso_torque_coeff * STEP_60 * rot_val * PTM_SQ * (0.12 if is_grounded else 0.28)
			board_body.apply_torque(t_board)
			torso_body.apply_torque(t_torso)
			if not is_grounded:
				board_body.angular_velocity = clampf(board_body.angular_velocity, -max_air_spin_omega, max_air_spin_omega)
				torso_body.angular_velocity = clampf(torso_body.angular_velocity, -max_air_spin_omega, max_air_spin_omega)

		# Gentle flat-ground push assist so player never stalls on completely flat segments
		if is_grounded and not on_rail and lean > 0.15 and board_body.linear_velocity.x < 260.0:
			var slope_tan := Vector2(ground_normal.y, -ground_normal.x)
			if slope_tan.x < 0.0:
				slope_tan = -slope_tan
			board_body.apply_central_force(slope_tan * flat_push_force * lean)

	# Keep natural minimum downhill roll momentum on flat/gentle slopes when not braking
	if is_grounded and not is_finished and lean >= -0.1:
		var spd := board_body.linear_velocity.length()
		if spd < 155.0:
			var slope_tan := Vector2(ground_normal.y, -ground_normal.x)
			if slope_tan.x < 0.0:
				slope_tan = -slope_tan
			board_body.apply_central_force(slope_tan * 680.0)


# Exact PlayerHelpSystem: raycast 75 px (15 m) down; apply stabilizing torque toward ground slope
func _apply_landing_help_system(_delta: float) -> void:
	var space := get_world_2d().direct_space_state
	if space == null:
		return
	var origin := board_body.global_position
	var query := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, help_landing_distance_px), 3)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return
	var n: Vector2 = hit.get("normal", Vector2.UP)
	if n.y >= -0.2:
		return
	var target_ang := n.angle() + PI * 0.5
	var diff := wrapf(target_ang - board_body.global_rotation, -PI, PI)
	var abs_deg := absf(rad_to_deg(diff))
	if abs_deg > 85.0 or abs_deg < 3.0:
		return
	var scale_f := 0.8 if abs_deg < 40.0 else 1.0
	var help_torque := 700000.0 * STEP_60 * PTM_SQ * 0.5 * help_landing_strength * scale_f * clampf(diff / 0.7, -1.0, 1.0)
	board_body.apply_torque(help_torque)
	torso_body.apply_torque(help_torque * 0.15)


func _update_tricks_and_landings(delta: float, lean: float, grab_held: bool) -> void:
	var cur_ang := board_body.global_rotation
	var d_ang := wrapf(cur_ang - _last_board_angle, -PI, PI)
	_last_board_angle = cur_ang

	if is_grounded:
		if not _was_grounded and air_time > 0.18:
			_handle_landing()

		air_time = 0.0
		if _grab_active:
			_end_grab_pose()

		# Rail grind vs true 1-wheel Manual / Nose Manual!
		if on_rail:
			if grab_held and not _boardslide_active:
				_boardslide_active = true
				_set_continuous_stunt("BoardSlide", "BOARDSLIDE")
			elif not _boardslide_active:
				_set_continuous_stunt("5050Grind", "50-50 GRIND")
			spark_particles.emitting = true
		else:
			spark_particles.emitting = false
			if _boardslide_active or active_continuous_stunt == "5050Grind" or active_continuous_stunt == "BoardSlide":
				_boardslide_active = false
				_end_continuous_stunt()

			# Authentic physical wheelie/manual detection (exact Board frontTimer/backTimer + true pitch angle!)
			var spd := board_body.linear_velocity.length()
			var slope_ang := ground_normal.angle() + PI * 0.5
			var pitch_deg := absf(rad_to_deg(wrapf(board_body.global_rotation - slope_ang, -PI, PI)))
			var only_back := (_wheel_back_contacts > 0 and _front_air_timer > 0.30)
			var only_front := (_wheel_front_contacts > 0 and _back_air_timer > 0.30)
			if (only_back or only_front) and pitch_deg > 11.0 and spd > 130.0 and not is_crouching and _spawn_grace_timer <= 0.0:
				_manual_timer += delta
				if _manual_timer > 0.38:
					if only_back:
						_set_continuous_stunt("Manual", "MANUAL")
					else:
						_set_continuous_stunt("Reversed Manual", "NOSE MANUAL")
			else:
				_manual_timer = 0.0
				if active_continuous_stunt == "Manual" or active_continuous_stunt == "Reversed Manual":
					_end_continuous_stunt()

		# Surface rolling loop (exact Board::tick: gain = speed / 210 m/s -> 1050 px/s)
		var spd_ratio := clampf(board_body.linear_velocity.length() / 650.0, 0.0, 1.0)
		if on_rail:
			SoundManager.set_surface_loop("skate_loop_slide_rail_wood", spd_ratio)
		elif current_surface == "grass":
			SoundManager.set_surface_loop("skate_loop_grass", spd_ratio)
		elif current_surface == "planks":
			SoundManager.set_surface_loop("skate_loop_planks", spd_ratio)
		else:
			SoundManager.set_surface_loop("skate_loop_rock", spd_ratio)
	else:
		# Airborne!
		spark_particles.emitting = false
		SoundManager.stop_surface_loop()
		if _was_grounded and (active_continuous_stunt in ["5050Grind", "BoardSlide", "Manual", "Reversed Manual"]):
			_boardslide_active = false
			_end_continuous_stunt()

		air_time += delta
		_air_angle_accum += d_ang

		if _air_angle_accum <= -deg_to_rad(305.0):
			_air_angle_accum += TAU
			_backflips_in_jump += 1
			_did_trick_in_air = true
			var lbl := "BACKFLIP" if _backflips_in_jump == 1 else "%dX BACKFLIP!" % _backflips_in_jump
			stunt_performed.emit("BackFlip", lbl, _backflips_in_jump)
			SoundManager.play_sfx("stunt_feedback_enter", -2.0)
		elif _air_angle_accum >= deg_to_rad(305.0):
			_air_angle_accum -= TAU
			_frontflips_in_jump += 1
			_did_trick_in_air = true
			var lbl := "FRONTFLIP" if _frontflips_in_jump == 1 else "%dX FRONTFLIP!" % _frontflips_in_jump
			stunt_performed.emit("FrontFlip", lbl, _frontflips_in_jump)
			SoundManager.play_sfx("stunt_feedback_enter", -2.0)

		# Mid-air Grab Tricks with authentic physics arm pulling (Stuntman::createGrabPose)!
		if grab_held and air_time > 0.08:
			var norm_deg := rad_to_deg(wrapf(board_body.global_rotation, -PI, PI))
			var chosen_id := "Indy"
			var chosen_lbl := "INDY GRAB"
			if absf(norm_deg) > 115.0:
				chosen_id = "Head Dive"
				chosen_lbl = "HEAD DIVE"
			elif norm_deg > 35.0 and lean > 0.2:
				chosen_id = "Superman"
				chosen_lbl = "SUPERMAN"
			elif lean > 0.35:
				chosen_id = "NoseGrab"
				chosen_lbl = "NOSE GRAB"
			elif lean < -0.35:
				chosen_id = "TailGrab"
				chosen_lbl = "TAIL GRAB"

			if not _grab_active or _grab_stunt_id != chosen_id:
				_start_grab_pose(chosen_id, chosen_lbl)
			_apply_grab_arm_forces(delta)
		elif _grab_active:
			_end_grab_pose()


func _start_grab_pose(stunt_id: String, display_name: String) -> void:
	_grab_active = true
	_grab_stunt_id = stunt_id
	_did_trick_in_air = true
	# Exact Stuntman::createGrabPose: lift board z_index in front of legs (implicit arm limits auto-release while _grab_active)
	board_sprite.z_index = 10
	_set_continuous_stunt(stunt_id, display_name)
	SoundManager.play_sfx("stunt_feedback_enter", -4.0)


func _apply_grab_arm_forces(delta: float) -> void:
	# Physically pull grabbing forearm toward board nose/tail & raise free arm using implicit damped springs!
	var board_up := -board_body.global_transform.y.normalized()
	var grab_target := grab_nose_anchor.global_position if _grab_stunt_id == "NoseGrab" else (
		grab_tail_anchor.global_position if _grab_stunt_id == "TailGrab" else board_body.to_global(Vector2(0.0, 20.0))
	)
	var raise_target := torso_body.global_position + board_up * 24.0 - board_body.global_transform.x.normalized() * 14.0

	if _grab_stunt_id == "Superman":
		var extend_target := torso_body.global_position - board_body.global_transform.x.normalized() * 24.0
		_solve_implicit_linear_spring(torso_body, lower_left_arm, extend_target, 6.0, 0.85, 160.0, delta, 0.0)
		_solve_implicit_linear_spring(board_body, lower_right_arm, grab_target, 6.5, 0.85, 160.0, delta, 0.0)
	else:
		_solve_implicit_linear_spring(board_body, lower_right_arm, grab_target, 7.0, 0.85, 180.0, delta, 0.0)
		_solve_implicit_linear_spring(torso_body, lower_left_arm, raise_target, 6.0, 0.85, 140.0, delta, 0.0)


func _end_grab_pose() -> void:
	_grab_active = false
	_grab_stunt_id = ""
	board_sprite.z_index = 3
	_end_continuous_stunt()


func _handle_landing() -> void:
	var slope_angle := ground_normal.angle() + PI * 0.5
	var angle_err_deg := absf(rad_to_deg(wrapf(board_body.global_rotation - slope_angle, -PI, PI)))

	SoundManager.play_sfx("skate_hit_ground", -4.0)
	dust_particles.restart()

	var is_perfect := angle_err_deg <= perfect_landing_angle_deg and (_did_trick_in_air or air_time > 0.65)
	if is_perfect:
		stunt_performed.emit("Perfect Landing", "PERFECT LANDING!", 1)
		SoundManager.play_sfx("stunt_feedback_paralel", -3.0)
		var slope_tan := Vector2.RIGHT.rotated(slope_angle)
		var surge := slope_tan * 90.0
		for b: RigidBody2D in _all_bodies:
			b.apply_central_impulse(surge * b.mass)

	landed.emit(is_perfect, air_time)
	_air_angle_accum = 0.0
	_backflips_in_jump = 0
	_frontflips_in_jump = 0
	_spins_180_in_jump = 0
	_did_trick_in_air = false
	_end_continuous_stunt()


func _process_rope_swing(_delta: float) -> void:
	var handle_pos: Vector2 = _active_rope_swing.get_handle_global_position()
	var target_torso := handle_pos + Vector2(0.0, 26.0)
	var pull := (target_torso - torso_body.global_position) * 180.0 - torso_body.linear_velocity * 8.0
	torso_body.apply_central_force(pull * torso_body.mass)
	lower_left_arm.apply_central_force((handle_pos - lower_left_arm.global_position) * 90.0)
	lower_right_arm.apply_central_force((handle_pos - lower_right_arm.global_position) * 90.0)
	SoundManager.set_surface_loop("skate_loop_slide_swing", 0.7)

	if _jump_pending_time > 0.0 or Input.is_action_just_released("grab_trick"):
		var rel_vel: Vector2 = _active_rope_swing.get_release_velocity() * 0.65
		for b: RigidBody2D in _all_bodies:
			b.linear_velocity = rel_vel
		_active_rope_swing.detach_rider()
		_active_rope_swing = null
		_rope_detach_cooldown = 0.5
		_jump_pending_time = 0.0
		_end_continuous_stunt()
		SoundManager.play_hero_jump()


func _process_rope_slide(delta: float) -> void:
	var a: Vector2 = _active_rope_slide.get_start_global()
	var b: Vector2 = _active_rope_slide.get_end_global()
	var total_len := maxf(40.0, a.distance_to(b))
	_rope_slide_progress += (_rope_slide_speed * delta) / total_len
	var cable_pt := a.lerp(b, clampf(_rope_slide_progress, 0.0, 1.0))
	var target_torso := cable_pt + Vector2(0.0, 32.0)
	var dir := (b - a).normalized()
	var desired_vel := dir * _rope_slide_speed
	for rb: RigidBody2D in _all_bodies:
		rb.linear_velocity = rb.linear_velocity.lerp(desired_vel, minf(1.0, delta * 18.0))
	torso_body.apply_central_force((target_torso - torso_body.global_position) * 160.0 * torso_body.mass)
	spark_particles.emitting = true
	SoundManager.set_surface_loop("skate_loop_slide_rope", 0.9)

	if _rope_slide_progress >= 1.0 or _jump_pending_time > 0.0:
		var exit_v := dir * maxf(_rope_slide_speed, 360.0) + Vector2(0.0, -210.0 if _jump_pending_time > 0.0 else -50.0)
		for rb: RigidBody2D in _all_bodies:
			rb.linear_velocity = exit_v
		_active_rope_slide = null
		_rope_detach_cooldown = 0.45
		_jump_pending_time = 0.0
		spark_particles.emitting = false
		_end_continuous_stunt()
		SoundManager.stop_surface_loop()
		SoundManager.play_hero_jump()


func _set_continuous_stunt(stunt_id: String, display_name: String) -> void:
	if active_continuous_stunt == stunt_id:
		return
	if active_continuous_stunt != "":
		continuous_stunt_ended.emit(active_continuous_stunt)
	active_continuous_stunt = stunt_id
	continuous_stunt_started.emit(stunt_id, display_name)


func _end_continuous_stunt() -> void:
	if active_continuous_stunt != "":
		var prev := active_continuous_stunt
		active_continuous_stunt = ""
		continuous_stunt_ended.emit(prev)


# Exact Stuntman::updateFeet: (attached to board while alive; attached to lower legs on ragdoll)
func _update_feet_sprites() -> void:
	if _feet_attached:
		foot_left_sprite.global_position = foot_anchor_left.global_position
		foot_right_sprite.global_position = foot_anchor_right.global_position
		foot_left_sprite.global_rotation = board_body.global_rotation
		foot_right_sprite.global_rotation = board_body.global_rotation
	else:
		foot_left_sprite.global_position = lower_left_leg.to_global(Vector2(0.0, 8.0))
		foot_right_sprite.global_position = lower_right_leg.to_global(Vector2(0.0, 8.0))
		foot_left_sprite.global_rotation = lower_left_leg.global_rotation
		foot_right_sprite.global_rotation = lower_right_leg.global_rotation


# Exact Board::updateWheels + setCorrectWheelSprites (fast-blur swap by true angular speed)
func _update_wheel_sprites() -> void:
	var hide_for_3d_board := _boardslide_active or _grab_active or (_shove_anim_timer > 0.0)
	if hide_for_3d_board:
		wheel_back_sprite.visible = false
		wheel_back_fast.visible = false
		wheel_front_sprite.visible = false
		wheel_front_fast.visible = false
		return
	var fast_b := absf(wheel_back.angular_velocity) > 35.0
	wheel_back_sprite.visible = not fast_b
	wheel_back_fast.visible = fast_b
	var fast_f := absf(wheel_front.angular_velocity) > 35.0
	wheel_front_sprite.visible = not fast_f
	wheel_front_fast.visible = fast_f


func _set_bodies_visible_for_spin(spinning: bool) -> void:
	var show_rig := not spinning
	torso_sprite.visible = show_rig
	head_sprite.visible = show_rig
	upper_left_arm_sprite.visible = show_rig
	lower_left_arm_sprite.visible = show_rig
	upper_right_arm_sprite.visible = show_rig
	lower_right_arm_sprite.visible = show_rig
	upper_left_leg_sprite.visible = show_rig
	lower_left_leg_sprite.visible = show_rig
	upper_right_leg_sprite.visible = show_rig
	lower_right_leg_sprite.visible = show_rig
	foot_left_sprite.visible = show_rig
	foot_right_sprite.visible = show_rig
	spin_sprite.visible = spinning


func _update_visual_effects(delta: float, _lean: float) -> void:
	# Shield aura animation
	if fever_active:
		_shield_anim_t += delta * 14.0
		shield_flame.texture = SHIELD_FLAMES[int(_shield_anim_t) % SHIELD_FLAMES.size()]
		shield_aura.rotation = -torso_body.global_rotation

	# Board sprite swap (Pop Shove-It / Boardslide / Grab / Normal)
	if _shove_anim_timer > 0.0:
		_shove_anim_timer -= delta
		var p := 1.0 - clampf(_shove_anim_timer / 0.38, 0.0, 1.0)
		var b_frames: Array = [_board_tex["flip1"], _board_tex["flip2"], _board_tex["flip3"]]
		board_sprite.texture = b_frames[clampi(int(p * 3.0), 0, 2)] as Texture2D
	elif _boardslide_active or _grab_active:
		board_sprite.texture = _board_tex["slide"]
	else:
		board_sprite.texture = _board_tex["board"]

	# 180 / Helicopter spin frames
	if _spin_anim_timer > 0.0 or _helicopter_timer > 0.0:
		if _spin_anim_timer > 0.0:
			_spin_anim_timer -= delta
		if _helicopter_timer > 0.0:
			_helicopter_timer -= delta
		_set_bodies_visible_for_spin(true)
		var t_val := _spin_anim_timer if _spin_anim_timer > 0.0 else _helicopter_timer * 2.0
		var phase := int(absf(t_val) * 18.0) % 3
		var keys: Array[String] = ["spin_f1", "spin_f2", "spin_f3"] if _facing_front else ["spin_b1", "spin_b2", "spin_b3"]
		spin_sprite.texture = _hero_tex[keys[phase]]
	else:
		_set_bodies_visible_for_spin(false)
		torso_sprite.texture = _hero_tex["torso"] if _facing_front else _hero_tex["torso_back"]

	# Exact Stuntman::updateHeadAndCoat: turn head smoothly toward travel direction
	if is_grounded:
		var fwd := torso_body.global_transform.x.dot(torso_body.linear_velocity)
		var want_pose := 3 if fwd >= 0.0 else 0
		if _head_turn_pose != want_pose:
			_head_turn_tick -= delta
			if _head_turn_tick <= 0.0:
				_head_turn_tick = 0.05
				_head_turn_pose += 1 if want_pose > _head_turn_pose else -1
		if _head_turn_pose == 1 or _head_turn_pose == 2:
			head_sprite.texture = _hero_tex["head_3q"]
		else:
			head_sprite.texture = _hero_tex["head"]
		head_sprite.flip_h = (_head_turn_pose < 2)
