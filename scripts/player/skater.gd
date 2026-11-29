class_name Skater
extends Node2D

signal stunt_performed(stunt_id: String, display_name: String, count: int)
signal continuous_stunt_started(stunt_id: String, display_name: String)
signal continuous_stunt_ended(stunt_id: String)
signal landed(was_perfect: bool, air_time: float)
signal crashed(reason: String)
signal fever_shield_broken()

# Exact Box2D constants reverse-engineered from libExtremeSkater.so (PTM_RATIO = 5.0 px/m)
const PTM_RATIO: float = 5.0
const PTM_SQ: float = 25.0
const STEP_60: float = 1.0 / 60.0
const B2_MAX_TRANSLATION: float = 1.75 # Custom Box2D b2_maxTranslation in libExtremeSkater.so (b2Island::Solve, 1.75^2 = 3.0625)
const B2_MAX_SPEED_PX: float = 1050.0 # Exact 1.75 m / (1/120 s) * PTM 5.0 = 210 m/s = 1050 px/s
const FEVER_BREAK_RECOVERY_SEC: float = 0.4 # Exact Stuntman::updateFeverMode: 0.4s before stopFeverMode
const SHIELD_BLAST_DURATION_SEC: float = 0.3 # Exact HeroShield::updateFadeMode: blast hides at 0.3s
const SHIELD_SHATTER_DURATION_SEC: float = 1.2 # Exact HeroShieldShard/Wave CCFadeOut(1.2)
const SHIELD_ROTATE_MIN_SPEED_PX: float = 100.0 # Exact HeroShield::updateNormalMode: 20 m/s * 5
const TREE_EXPLOSION_DURATION_SEC: float = 0.5 # Exact TreeExplosion::tick: 0.5s

# Inspector-editable physics parameters mapped 1:1 from Stuntman / Board / PlayerHelpSystem
@export_group("Gravity & Speed Limit")
## Uniform gravity multiplier applied to ALL 13 rigid bodies simultaneously.
## 1.0 = exact original Box2D gravity (-68 m/s^2 * 5 px/m = 340 px/s^2 from Project Settings -> Physics -> 2D -> Default Gravity).
## Coupled with max_speed_px (1050 px/s): raising gravity without raising max_speed_px shortens hill climb height.
@export_range(0.2, 4.0, 0.05) var gravity_scale_multiplier: float = 1.0:
	set(v):
		gravity_scale_multiplier = clampf(v, 0.1, 10.0)
		_apply_gravity_scale_to_all_bodies()
## Hard terminal velocity cap matching original Box2D b2Island::Solve (b2_maxTranslation = 1.75 m at 120 Hz -> 210 m/s = 1050 px/s).
## Prevents runaway downhill acceleration and escalating ramp launches. Set to 0 to disable.
@export_range(0.0, 2500.0, 10.0) var max_speed_px: float = B2_MAX_SPEED_PX
## Optional uniform linear damping across all 13 bodies (0.0 = exact original Box2D linearDamping).
@export_range(0.0, 2.0, 0.02) var linear_damp_override: float = 0.0:
	set(v):
		linear_damp_override = clampf(v, 0.0, 5.0)
		_apply_linear_damp_to_all_bodies()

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
@export var crouch_downhill_pump_force: float = 420.0 # Exact Stuntman::tick: 5000 * (1/60) * PTM 5.0 = 416.7 along downhill velocity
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
@export var good_landing_max_angle_deg: float = 42.0

@export_group("Tricks, Pre-Input & Rail Grace")
@export_range(0.15, 0.80, 0.01) var trick_duration_180: float = 0.36
@export_range(0.15, 0.80, 0.01) var trick_duration_shove: float = 0.38
@export_range(0.20, 0.90, 0.01) var trick_duration_feet_off: float = 0.46
@export_range(0.25, 1.00, 0.01) var trick_duration_helicopter: float = 0.55
## Single-slot pre-input buffer lifetime (seconds). Pressing a trick while another trick is running
## queues it and fires automatically the moment the current trick completes (if still airborne).
@export_range(0.05, 0.50, 0.01) var trick_input_buffer_time: float = 0.25
## Safe near-completion threshold [0..1] for discrete air tricks: touching ground before this ratio
## triggers a wipeout (or breaks Fever shield); touching ground at/after this ratio finishes safely.
@export_range(0.40, 0.95, 0.01) var trick_safe_finish_ratio: float = 0.75
## Original Board::HACKStopRailSlide rail grace timer (~0.12s) so rail grinds don't flicker over seams/rebounds.
@export_range(0.0, 0.25, 0.005) var rail_grace_time: float = 0.12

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
@onready var cloud_trail_particles: CPUParticles2D = $BoardBody/CloudTrailParticles
@onready var banana_trail_particles: CPUParticles2D = $BoardBody/BananaTrailParticles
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
@onready var stick_prop_sprite: Sprite2D = $LowerRightArm/StickProp
@onready var foot_left_sprite: Sprite2D = $FootLeftSprite
@onready var foot_right_sprite: Sprite2D = $FootRightSprite
@onready var spin_sprite: Sprite2D = $TorsoBody/SpinSprite
@onready var shield_aura: Node2D = $TorsoBody/ShieldAura
@onready var shield_bubble: Node2D = $TorsoBody/ShieldAura/Bubble
@onready var shield_frame_l: Sprite2D = $TorsoBody/ShieldAura/Bubble/FrameL
@onready var shield_frame_r: Sprite2D = $TorsoBody/ShieldAura/Bubble/FrameR
@onready var shield_blast: Node2D = $TorsoBody/ShieldAura/Blast
@onready var shield_shatter_waves: Node2D = $TorsoBody/ShieldAura/ShatterWaves
@onready var shield_shatter_shards: Node2D = $TorsoBody/ShieldAura/ShatterShards
@onready var puff_fx_layer: Node2D = $PuffFxLayer
@onready var smash_effect: Node2D = $SmashEffect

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
var _fever_shield_intact: bool = false
var _fever_breaking: bool = false
var _fever_recovery_elapsed: float = 0.4
var _fever_bounce_cooldown: float = 0.0
var _shield_shatter_active: bool = false
var _shield_shatter_elapsed: float = 0.0
var _shield_wave_nodes: Array[Sprite2D] = []
var _shield_shard_nodes: Array[Sprite2D] = []
var _shield_radial_dirs: Array[Vector2] = []
var _boost_cooldown: float = 0.0

# Wheel & contact timers (exact Board::tick: 0.3s grace timers)
var _wheel_front_contacts: int = 0
var _wheel_back_contacts: int = 0
var _wheel_front_rail: bool = false
var _wheel_back_rail: bool = false
var _rail_grace_timer: float = 0.0
var _front_air_timer: float = 0.0
var _back_air_timer: float = 0.0
var _was_grounded: bool = false
var _left_ground_timer: float = 0.0
var _landed_debounce: float = 0.0
var _pre_impact_speed: float = 0.0

# Trick & flip tracking (single active discrete trick lock + single-slot pre-input buffer)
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
var _active_trick_type: String = ""
var _active_trick_elapsed: float = 0.0
var _active_trick_duration: float = 0.0
var _active_trick_spin_front: bool = true
var _buffered_trick_type: String = ""
var _buffered_trick_timer: float = 0.0
var _spin_anim_timer: float = 0.0
var _shove_anim_timer: float = 0.0
var _helicopter_timer: float = 0.0
var _feet_off_timer: float = 0.0
var _wallride_timer: float = 0.0
var _shield_anim_t: float = 0.0
var _smash_anim_timer: float = 0.0
var _smash_base_scale: float = 1.0
var _head_turn_pose: int = 0
var _head_turn_tick: float = 0.05
var _no_rider_hit_cooldown: float = 0.0
var _ragdoll_body_hit_cooldown: float = 0.0
var _ragdoll_body_hits: int = 0
var _helmet_save_cooldown: float = 0.0
var _dust_particle_frame_t: float = 0.0

# Hero & board special properties (synced from GameState store_items.json)
var _hero_has_stick: bool = false
var _hero_has_helmet: bool = false
var _hero_is_invincible: bool = false
var _hero_is_fragile: bool = false
var _board_is_cloud: bool = false
var _board_is_banana: bool = false

# Animated 7-frame dust puff pool
var _puff_frames: Array[Texture2D] = []
var _puff_pool: Array[Dictionary] = []
var _puff_cursor: int = 0

# Rope swing / Rope slide
var _active_rope_swing: Node2D = null
var _active_rope_slide: Node2D = null
var _rope_slide_progress: float = 0.0
var _rope_slide_speed: float = 480.0
var _rope_detach_cooldown: float = 0.0

# Cached skin textures
var _hero_tex: Dictionary = {}
var _board_tex: Dictionary = {}

const SPIN_BOARD_OFFSET_Y: float = -98.0
const STORE_TRICK_INDICES: Dictionary = {
	"BoardSlide": 0,
	"180": 1,
	"900": 1,
	"Manual": 2,
	"Reversed Manual": 2,
	"Indy": 3,
	"Pop shove it": 4,
	"Helicopter": 5,
	"Superman": 6,
	"Head Dive": 7,
}
const STICK_TEX: Texture2D = preload("res://assets/sprites/gameObjects/Stick.png")
const SHIELD_WAVE_TEX: Texture2D = preload("res://assets/sprites/gameObjects/onfire_QuarterWave.png")
const SHIELD_SMASH_TEX: Texture2D = preload("res://assets/sprites/gameObjects/onfire_smash.png")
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
	_apply_gravity_scale_to_all_bodies()
	_apply_linear_damp_to_all_bodies()
	_init_shield_fx_nodes()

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
	board_body.body_entered.connect(_on_board_contact)
	wheel_back.body_entered.connect(_on_board_contact)
	wheel_front.body_entered.connect(_on_board_contact)

	_anchor_y = standing_anchor_y
	torso_anchor_left.position.y = _anchor_y
	torso_anchor_right.position.y = _anchor_y
	_last_board_angle = board_body.global_rotation

	_init_puff_fx()
	stick_prop_sprite.texture = STICK_TEX
	apply_selected_skins()
	if not GameState.selection_changed.is_connected(apply_selected_skins):
		GameState.selection_changed.connect(apply_selected_skins)

	shield_aura.visible = false
	shield_bubble.visible = false
	shield_blast.visible = false
	shield_shatter_waves.visible = false
	shield_shatter_shards.visible = false
	smash_effect.visible = false
	fever_particles.emitting = false
	spark_particles.emitting = false
	cloud_trail_particles.emitting = false
	banana_trail_particles.emitting = false


func _apply_gravity_scale_to_all_bodies() -> void:
	for b: RigidBody2D in _all_bodies:
		if is_instance_valid(b):
			b.gravity_scale = gravity_scale_multiplier


func _apply_linear_damp_to_all_bodies() -> void:
	for b: RigidBody2D in _all_bodies:
		if is_instance_valid(b):
			b.linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
			b.linear_damp = linear_damp_override


func _clamp_vel(v: Vector2) -> Vector2:
	if max_speed_px <= 0.0:
		return v
	var sq := v.length_squared()
	var max_sq := max_speed_px * max_speed_px
	if sq > max_sq:
		return v * (max_speed_px / sqrt(sq))
	return v


# Exact Box2D b2Island::Solve per-substep translation clamp (b2_maxTranslation = 1.75 m at 120 Hz -> 1050 px/s)
func _enforce_speed_limit() -> void:
	if max_speed_px <= 0.0:
		return
	var max_sq := max_speed_px * max_speed_px
	for b: RigidBody2D in _all_bodies:
		if not is_instance_valid(b):
			continue
		var v := b.linear_velocity
		var sq := v.length_squared()
		if sq > max_sq:
			b.linear_velocity = v * (max_speed_px / sqrt(sq))


func _init_shield_fx_nodes() -> void:
	_shield_wave_nodes.clear()
	_shield_shard_nodes.clear()
	_shield_radial_dirs.clear()
	# Exact 8 radial directions from HeroShieldShard/Wave::getDirectionFromAngle (0, 45, ..., 315 deg CCW)
	var base_dir := Vector2(-1.0, -1.0).normalized()
	for i: int in range(8):
		_shield_radial_dirs.append(base_dir.rotated(-deg_to_rad(float(i) * 45.0)))
	if shield_shatter_waves != null:
		for child: Node in shield_shatter_waves.get_children():
			if child is Sprite2D:
				_shield_wave_nodes.append(child as Sprite2D)
	if shield_shatter_shards != null:
		for child: Node in shield_shatter_shards.get_children():
			if child is Sprite2D:
				_shield_shard_nodes.append(child as Sprite2D)


func get_focus_position() -> Vector2:
	if is_instance_valid(torso_body):
		return torso_body.global_position
	return global_position


func get_board_position() -> Vector2:
	if is_instance_valid(board_body):
		return board_body.global_position
	return global_position


func set_initial_velocity(vel: Vector2) -> void:
	var clamped_vel := _clamp_vel(vel)
	velocity = clamped_vel
	for b: RigidBody2D in _all_bodies:
		if is_instance_valid(b):
			b.linear_velocity = clamped_vel
			b.angular_velocity = 0.0
			b.sleeping = false


func respawn(pos: Vector2, initial_vel: Vector2, angle_deg: float = 0.0) -> void:
	var clamped_vel := _clamp_vel(initial_vel)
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
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY, clamped_vel)
		PhysicsServer2D.body_set_state(b.get_rid(), PhysicsServer2D.BODY_STATE_ANGULAR_VELOCITY, 0.0)
		b.global_transform = world_xf
		b.linear_velocity = clamped_vel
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
	_was_grounded = false
	on_rail = false
	_rail_grace_timer = 0.0
	_wheel_front_contacts = 0
	_wheel_back_contacts = 0
	_wheel_front_rail = false
	_wheel_back_rail = false
	_left_ground_timer = 1.0
	_landed_debounce = 0.0
	_front_air_timer = 0.5
	_back_air_timer = 0.5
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
	_fever_shield_intact = false
	_fever_breaking = false
	_fever_recovery_elapsed = FEVER_BREAK_RECOVERY_SEC
	_fever_bounce_cooldown = 0.0
	_shield_shatter_active = false
	_shield_shatter_elapsed = 0.0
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
	_active_trick_type = ""
	_active_trick_elapsed = 0.0
	_active_trick_duration = 0.0
	_active_trick_spin_front = true
	_buffered_trick_type = ""
	_buffered_trick_timer = 0.0
	_spin_anim_timer = 0.0
	_shove_anim_timer = 0.0
	_helicopter_timer = 0.0
	_feet_off_timer = 0.0
	_wallride_timer = 0.0
	_smash_anim_timer = 0.0
	_no_rider_hit_cooldown = 0.0
	_ragdoll_body_hit_cooldown = 0.0
	_ragdoll_body_hits = 0
	_helmet_save_cooldown = 0.0
	_active_rope_swing = null
	_active_rope_slide = null
	_rope_detach_cooldown = 0.0
	_set_bodies_visible_for_spin(false)
	_end_continuous_stunt()
	head_sprite.texture = _hero_tex.get("head")
	board_sprite.z_index = 3
	board_sprite.offset = Vector2.ZERO
	smash_effect.visible = false
	foot_right_sprite.texture = _hero_tex.get("foot_f")
	foot_right_sprite.flip_h = true
	SoundManager.stop_surface_loop()


func _load_tex_fallback(folder: String, candidates: Array[String]) -> Texture2D:
	for fn: String in candidates:
		var path := "res://assets/sprites/%s/%s" % [folder, fn]
		if ResourceLoader.exists(path):
			var t := load(path)
			if t is Texture2D:
				return t as Texture2D
	return null


func _init_puff_fx() -> void:
	_puff_frames.clear()
	for frame_idx: int in range(1, 8):
		var path: String = "res://assets/sprites/gameObjects/puff_f%d.png" % frame_idx
		if ResourceLoader.exists(path):
			var tex := load(path)
			if tex is Texture2D:
				_puff_frames.append(tex as Texture2D)
	if not _puff_frames.is_empty():
		dust_particles.texture = _puff_frames[0]

	_puff_pool.clear()
	if puff_fx_layer == null:
		return
	for child in puff_fx_layer.get_children():
		child.queue_free()
	for _i: int in range(6):
		var sp := Sprite2D.new()
		sp.visible = false
		sp.offset = Vector2(0.0, -48.0)
		sp.scale = Vector2(0.56, 0.56)
		if not _puff_frames.is_empty():
			sp.texture = _puff_frames[0]
		puff_fx_layer.add_child(sp)
		_puff_pool.append({
			"sprite": sp,
			"active": false,
			"elapsed": 0.0,
			"duration": 0.34,
		})


func _spawn_dust_puff(world_pos: Vector2, rot_rad: float = 0.0, scale_mult: float = 1.0) -> void:
	dust_particles.restart()
	if _puff_pool.is_empty() or _puff_frames.is_empty():
		return
	var slot: Dictionary = _puff_pool[_puff_cursor % _puff_pool.size()]
	_puff_cursor = (_puff_cursor + 1) % _puff_pool.size()
	var sp: Sprite2D = slot["sprite"] as Sprite2D
	if not is_instance_valid(sp):
		return
	sp.global_position = world_pos
	sp.global_rotation = rot_rad
	var s := 0.56 * scale_mult
	sp.scale = Vector2(s, s)
	sp.texture = _puff_frames[0]
	sp.modulate = Color(1.0, 1.0, 1.0, 0.92)
	sp.visible = true
	slot["active"] = true
	slot["elapsed"] = 0.0
	slot["duration"] = 0.34


func _update_puff_pool(delta: float) -> void:
	if _puff_frames.is_empty():
		return
	# Cycle trailing DustParticles texture across the 7 puff frames while emitting
	if dust_particles.emitting:
		_dust_particle_frame_t += delta * 18.0
		dust_particles.texture = _puff_frames[int(_dust_particle_frame_t) % _puff_frames.size()]
	for slot: Dictionary in _puff_pool:
		if not bool(slot["active"]):
			continue
		var sp: Sprite2D = slot["sprite"] as Sprite2D
		if not is_instance_valid(sp):
			slot["active"] = false
			continue
		var elapsed: float = float(slot["elapsed"]) + delta
		var dur: float = float(slot["duration"])
		slot["elapsed"] = elapsed
		if elapsed >= dur:
			slot["active"] = false
			sp.visible = false
			continue
		var ratio := clampf(elapsed / dur, 0.0, 1.0)
		var f_idx := clampi(int(ratio * float(_puff_frames.size())), 0, _puff_frames.size() - 1)
		sp.texture = _puff_frames[f_idx]
		sp.modulate = Color(1.0, 1.0, 1.0, lerpf(0.95, 0.0, maxf(0.0, (ratio - 0.55) / 0.45)))


# Exact TreeExplosion (0x551910 / 0x5521c0): twin mirrored onfire_smash.png halves expanding & fading over 0.5s
# Used ONLY when smashing DestructibleTrunk obstacles during Fever Mode!
func play_smash_effect(world_pos: Vector2 = Vector2.ZERO, scale_mult: float = 1.0) -> void:
	if not is_node_ready() or smash_effect == null:
		return
	var target_pos := world_pos if world_pos != Vector2.ZERO else get_focus_position()
	smash_effect.global_position = target_pos
	smash_effect.global_rotation = 0.0
	_smash_base_scale = clampf(scale_mult, 0.4, 1.6)
	_smash_anim_timer = TREE_EXPLOSION_DURATION_SEC
	smash_effect.scale = Vector2(0.08, 0.08) * _smash_base_scale
	smash_effect.modulate = Color(1.0, 1.0, 1.0, 1.0)
	smash_effect.visible = true


func _update_smash_effect(delta: float) -> void:
	if _smash_anim_timer <= 0.0 or smash_effect == null:
		return
	_smash_anim_timer -= delta
	if _smash_anim_timer <= 0.0:
		smash_effect.visible = false
		return
	var p := 1.0 - clampf(_smash_anim_timer / TREE_EXPLOSION_DURATION_SEC, 0.0, 1.0)
	var sc := lerpf(0.08, 0.56, p) * _smash_base_scale
	smash_effect.scale = Vector2(sc, sc)
	smash_effect.modulate = Color(1.0, 1.0, 1.0, 1.0 - p)


func has_helmet() -> bool:
	return _hero_has_helmet


func is_invincible_hero() -> bool:
	return _hero_is_invincible


func is_fragile_hero() -> bool:
	return _hero_is_fragile


func apply_selected_skins() -> void:
	var h_folder := GameState.get_hero_folder()
	var b_folder := GameState.get_board_folder()
	var hero_data := GameState.get_hero_data()
	var board_data := GameState.get_board_data()

	_hero_has_stick = bool(hero_data.get("Stick", false))
	_hero_has_helmet = bool(hero_data.get("Helmet", false))
	_hero_is_invincible = bool(hero_data.get("Invincible", false))
	_hero_is_fragile = bool(hero_data.get("Fragile", false))
	_board_is_cloud = bool(board_data.get("isCloud", false))
	_board_is_banana = bool(board_data.get("isBanana", false))

	_hero_tex = {
		"head": _load_tex_fallback(h_folder, ["head.png"]),
		"head_pain": _load_tex_fallback(h_folder, ["head_pain.png", "head_Pain.png", "head.png"]),
		"head_3q": _load_tex_fallback(h_folder, ["head_threequaters.png", "head.png"]),
		"head_3q_back": _load_tex_fallback(h_folder, ["head_threequatersBack.png", "head_threequaters.png", "head.png"]),
		"torso": _load_tex_fallback(h_folder, ["torso.png"]),
		"torso_back": _load_tex_fallback(h_folder, ["torsoBack.png", "torso.png"]),
		"arm_u_f": _load_tex_fallback(h_folder, ["ArmsShoulderLeft.png"]),
		"arm_l_f": _load_tex_fallback(h_folder, ["ArmsHandsLeft.png"]),
		"arm_u_b": _load_tex_fallback(h_folder, ["ArmsShoulderLeftBack.png", "ArmsShoulderLeft.png"]),
		"arm_l_b": _load_tex_fallback(h_folder, ["ArmsHandsLeftBack.png", "ArmsHandsLeft.png"]),
		"leg_u_f": _load_tex_fallback(h_folder, ["UpperLegLeft.png"]),
		"leg_l_f": _load_tex_fallback(h_folder, ["LowerLegLeft.png"]),
		"foot_f": _load_tex_fallback(h_folder, ["footLeft.png"]),
		"foot_right_slide": _load_tex_fallback(h_folder, ["footRightSlide.png", "footLeft.png"]),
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

	var spin_board_front: Array[Texture2D] = []
	var spin_board_back: Array[Texture2D] = []
	for frame_idx: int in range(1, 4):
		var f_name: String = "180BoardFront_Frame%d.png" % frame_idx
		var b_name: String = "180BoardBack_Frame%d.png" % frame_idx
		spin_board_front.append(_load_tex_fallback(b_folder, [f_name, "Board.png"]))
		spin_board_back.append(_load_tex_fallback(b_folder, [b_name, "Board.png"]))

	_board_tex = {
		"board": _load_tex_fallback(b_folder, ["Board.png"]),
		"slide": _load_tex_fallback(b_folder, ["BoardSlide.png", "Board.png"]),
		"flip1": _load_tex_fallback(b_folder, ["BoardFlip1.png", "Board.png"]),
		"flip2": _load_tex_fallback(b_folder, ["BoardFlip2.png", "Board.png"]),
		"flip3": _load_tex_fallback(b_folder, ["BoardFlip3.png", "Board.png"]),
		"spin_front": spin_board_front,
		"spin_back": spin_board_back,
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
	foot_right_sprite.flip_h = true
	stick_prop_sprite.texture = STICK_TEX
	stick_prop_sprite.visible = _hero_has_stick and (not spin_sprite.visible)
	board_sprite.texture = _board_tex["board"]
	board_sprite.offset = Vector2.ZERO
	wheel_back_sprite.texture = _board_tex["wheel"]
	wheel_front_sprite.texture = _board_tex["wheel"]
	wheel_back_fast.texture = _board_tex["wheel_fast"]
	wheel_front_fast.texture = _board_tex["wheel_fast"]
	cloud_trail_particles.emitting = false
	banana_trail_particles.emitting = false


# Exact Stuntman::startFeverMode / HeroShield::start (0x4a3d3c)
func set_fever_mode(active: bool) -> void:
	fever_active = active
	if active:
		_fever_shield_intact = true
		_fever_breaking = false
		_fever_recovery_elapsed = FEVER_BREAK_RECOVERY_SEC
		_shield_shatter_active = false
		_shield_shatter_elapsed = 0.0
		_shield_anim_t = 0.0
		if is_node_ready():
			shield_aura.visible = true
			shield_bubble.visible = true
			shield_bubble.rotation = 0.0
			shield_frame_l.texture = SHIELD_FLAMES[0]
			shield_frame_r.texture = SHIELD_FLAMES[0]
			shield_blast.visible = false
			shield_shatter_waves.visible = false
			shield_shatter_shards.visible = false
			fever_particles.emitting = false
		SoundManager.set_fever_loop(true)
	else:
		_fever_shield_intact = false
		_fever_breaking = false
		if is_node_ready():
			shield_bubble.visible = false
			fever_particles.emitting = false
			# Keep shield_aura visible until 1.2s shatter animation finishes cleanly
			if not _shield_shatter_active:
				shield_aura.visible = false
				shield_blast.visible = false
				shield_shatter_waves.visible = false
				shield_shatter_shards.visible = false
		SoundManager.set_fever_loop(false)


# Exact HeroShield::setFadingMode (0x4a3e04): hides bubble, flashes 4-quadrant blast for 0.3s,
# launches 8 radial HeroShieldWave + 8 radial HeroShieldShard fading out over 1.2s
func _start_shield_shatter() -> void:
	if not is_node_ready():
		return
	_shield_shatter_active = true
	_shield_shatter_elapsed = 0.0
	shield_aura.visible = true
	shield_aura.global_rotation = 0.0
	shield_bubble.visible = false
	fever_particles.emitting = false
	shield_blast.visible = true
	shield_blast.modulate = Color(1.0, 1.0, 1.0, 0.86)
	shield_shatter_waves.visible = true
	shield_shatter_shards.visible = true
	for i: int in range(_shield_wave_nodes.size()):
		var w: Sprite2D = _shield_wave_nodes[i]
		w.position = Vector2.ZERO
		w.modulate = Color(1.0, 1.0, 1.0, 1.0)
		w.visible = true
	for i: int in range(_shield_shard_nodes.size()):
		var sh: Sprite2D = _shield_shard_nodes[i]
		sh.position = Vector2.ZERO
		sh.modulate = Color(1.0, 1.0, 1.0, 1.0)
		sh.visible = true
	SoundManager.set_fever_loop(false)
	SoundManager.play_sfx("feverMode_exit", -2.0)


func _update_shield_effects(delta: float) -> void:
	if not is_node_ready() or shield_aura == null:
		return
	if not shield_aura.visible:
		return

	# Keep ShieldAura anchored cleanly in world-upright orientation around rider+board center
	shield_aura.global_position = torso_body.global_position + Vector2(0.0, 8.0)
	shield_aura.global_rotation = 0.0

	# 1. Active intact bubble (HeroShield::updateNormalMode: 10 FPS onfire_Frame1..5 aligned with velocity)
	if _fever_shield_intact and fever_active and shield_bubble.visible:
		_shield_anim_t += delta * 10.0
		var tex: Texture2D = SHIELD_FLAMES[int(_shield_anim_t) % SHIELD_FLAMES.size()]
		shield_frame_l.texture = tex
		shield_frame_r.texture = tex
		var v: Vector2 = torso_body.linear_velocity
		if v.length() >= SHIELD_ROTATE_MIN_SPEED_PX:
			# Bottom dome of onfire_Frame faces +Y; rotating by (v.angle() - PI/2) aims dome into travel direction
			# and streams trailing cyan flames cleanly behind the rider!
			shield_bubble.rotation = v.angle() - PI * 0.5
		else:
			shield_bubble.rotation = 0.0

	# 2. Shatter animation (HeroShield::updateFadeMode: 0.3s blast + 1.2s radial waves & shards)
	if _shield_shatter_active:
		_shield_shatter_elapsed += delta
		if _shield_shatter_elapsed >= SHIELD_BLAST_DURATION_SEC and shield_blast.visible:
			shield_blast.visible = false
		var fade_alpha := clampf(1.0 - (_shield_shatter_elapsed / SHIELD_SHATTER_DURATION_SEC), 0.0, 1.0)
		var wave_step := 320.0 * delta
		var shard_step := 210.0 * delta
		for i: int in range(mini(_shield_wave_nodes.size(), _shield_radial_dirs.size())):
			var w: Sprite2D = _shield_wave_nodes[i]
			w.position += _shield_radial_dirs[i] * wave_step
			w.modulate.a = fade_alpha
		for i: int in range(mini(_shield_shard_nodes.size(), _shield_radial_dirs.size())):
			var sh: Sprite2D = _shield_shard_nodes[i]
			sh.position += _shield_radial_dirs[i] * shard_step
			sh.modulate.a = fade_alpha
		if _shield_shatter_elapsed >= SHIELD_SHATTER_DURATION_SEC:
			_shield_shatter_active = false
			shield_blast.visible = false
			shield_shatter_waves.visible = false
			shield_shatter_shards.visible = false
			if not (_fever_shield_intact and fever_active):
				shield_aura.visible = false


func is_fever_shield_intact() -> bool:
	return fever_active and _fever_shield_intact


func can_smash_destructible() -> bool:
	var can_smash := fever_active or _hero_is_invincible or velocity.length() > 300.0
	if can_smash and (fever_active or _hero_is_invincible):
		play_smash_effect(board_body.global_position, 1.0)
	return can_smash


func _is_stunt_unlocked(stunt_id: String) -> bool:
	# Pack 0 (Parks) is the trick training pack — always allow practicing every stunt
	if GameState.current_pack_index == 0 or GameState.unlock_all_levels:
		return true
	if STORE_TRICK_INDICES.has(stunt_id):
		return GameState.is_trick_unlocked(int(STORE_TRICK_INDICES[stunt_id]))
	return true


func trigger_jump_input() -> void:
	_jump_pending_time = jump_buffer_time


func is_performing_discrete_trick() -> bool:
	return _active_trick_type != ""


func get_active_trick_type() -> String:
	return _active_trick_type


func get_active_trick_progress() -> float:
	if _active_trick_type == "" or _active_trick_duration <= 0.0001:
		return 0.0
	return clampf(_active_trick_elapsed / _active_trick_duration, 0.0, 1.0)


func get_buffered_trick_type() -> String:
	return _buffered_trick_type


func _can_unlock_trick_request(req_type: String) -> bool:
	match req_type:
		"spin":
			return _is_stunt_unlocked("180") or _is_stunt_unlocked("Helicopter")
		"shove":
			return _is_stunt_unlocked("Pop shove it")
		"feet_off":
			return _is_stunt_unlocked("No Feet")
	return false


func _clear_trick_buffer() -> void:
	_buffered_trick_type = ""
	_buffered_trick_timer = 0.0


func _sync_trick_visual_timers() -> void:
	var rem := maxf(0.0, _active_trick_duration - _active_trick_elapsed)
	_spin_anim_timer = rem if _active_trick_type == "spin" else 0.0
	_helicopter_timer = rem if _active_trick_type == "helicopter" else 0.0
	_shove_anim_timer = rem if _active_trick_type == "shove" else 0.0
	_feet_off_timer = rem if _active_trick_type == "feet_off" else 0.0


func _request_air_trick(req_type: String) -> void:
	if not is_alive or is_finished:
		return
	# Strictly forbid starting or pre-buffering air tricks while grounded or on ropes
	if is_grounded or _active_rope_swing != null or _active_rope_slide != null:
		return
	if not _can_unlock_trick_request(req_type):
		return
	# Single-slot discrete trick lock: wait for current trick (or active Grab) to end,
	# while storing the latest press in a single-slot pre-input buffer.
	if _active_trick_type != "" or _grab_active:
		_buffered_trick_type = req_type
		_buffered_trick_timer = trick_input_buffer_time
		return
	_start_discrete_trick(req_type)


func _start_discrete_trick(req_type: String) -> bool:
	if not is_alive or is_finished or is_grounded:
		return false
	if _active_rope_swing != null or _active_rope_slide != null:
		return false
	if _active_trick_type != "" or _grab_active:
		return false

	var resolved_type := ""
	var duration := 0.0
	match req_type:
		"spin":
			var norm_deg := absf(rad_to_deg(wrapf(board_body.global_rotation, -PI, PI)))
			if norm_deg > 110.0 and _is_stunt_unlocked("Helicopter"):
				resolved_type = "helicopter"
				duration = trick_duration_helicopter
			elif _is_stunt_unlocked("180"):
				resolved_type = "spin"
				duration = trick_duration_180
			else:
				return false
		"shove":
			if not _is_stunt_unlocked("Pop shove it"):
				return false
			resolved_type = "shove"
			duration = trick_duration_shove
		"feet_off":
			if not _is_stunt_unlocked("No Feet"):
				return false
			resolved_type = "feet_off"
			duration = trick_duration_feet_off
		_:
			return false

	_active_trick_type = resolved_type
	_active_trick_elapsed = 0.0
	_active_trick_duration = maxf(0.05, duration)
	_active_trick_spin_front = _facing_front
	_sync_trick_visual_timers()
	SoundManager.play_sfx("stunt_feedback_enter", -3.0)
	return true


func _complete_active_trick() -> void:
	var finished_type := _active_trick_type
	if finished_type == "":
		return
	_active_trick_type = ""
	_active_trick_elapsed = 0.0
	_active_trick_duration = 0.0
	_sync_trick_visual_timers()
	_did_trick_in_air = true

	match finished_type:
		"spin":
			_spins_180_in_jump += 1
			_facing_front = not _facing_front
			var deg_val := _spins_180_in_jump * 180
			var sid := "900" if deg_val >= 900 else "180"
			var label := "%d!" % deg_val if deg_val >= 360 else "SWITCH 180"
			stunt_performed.emit(sid, label, _spins_180_in_jump)
		"helicopter":
			stunt_performed.emit("Helicopter", "HELICOPTER", 1)
		"shove":
			stunt_performed.emit("Pop shove it", "POP SHOVE IT", 1)
		"feet_off":
			stunt_performed.emit("No Feet", "No Feet", 1)


func _cancel_active_trick() -> void:
	_active_trick_type = ""
	_active_trick_elapsed = 0.0
	_active_trick_duration = 0.0
	_sync_trick_visual_timers()


func _update_active_trick_and_buffer(delta: float) -> void:
	if _buffered_trick_timer > 0.0:
		_buffered_trick_timer = maxf(0.0, _buffered_trick_timer - delta)
		if _buffered_trick_timer <= 0.0:
			_buffered_trick_type = ""

	if _active_trick_type != "":
		_active_trick_elapsed += delta
		if _active_trick_elapsed >= _active_trick_duration:
			_complete_active_trick()
		else:
			_sync_trick_visual_timers()

	if _active_trick_type == "" and not _grab_active and _buffered_trick_type != "":
		var queued := _buffered_trick_type
		_clear_trick_buffer()
		_start_discrete_trick(queued)


func _trigger_trick_wipeout(reason: String) -> void:
	_cancel_active_trick()
	_clear_trick_buffer()
	if _grab_active:
		_end_grab_pose()
	air_time = 0.0
	if _hero_is_invincible:
		_apply_fever_bounce(ground_normal)
	elif fever_active:
		_break_fever_shield(ground_normal)
	else:
		bail(reason)


func trigger_spin_trick() -> void:
	if not is_alive or is_finished:
		return
	if on_rail and is_grounded:
		if not _boardslide_active and _is_stunt_unlocked("BoardSlide"):
			_boardslide_active = true
			_set_continuous_stunt("BoardSlide", "BOARDSLIDE")
			SoundManager.play_sfx("stunt_feedback_enter", -4.0)
		return
	_request_air_trick("spin")


func trigger_shove_trick() -> void:
	_request_air_trick("shove")


# Exact StuntFeetOff (NO_FEET_SS): mid-air two-feet-off-board kickout stunt
func trigger_feet_off_trick() -> void:
	_request_air_trick("feet_off")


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
	torso_body.linear_velocity = _clamp_vel(torso_body.linear_velocity + dv)
	board_body.linear_velocity = _clamp_vel(board_body.linear_velocity + dv * 0.8)
	wheel_back.linear_velocity = _clamp_vel(wheel_back.linear_velocity + dv * 0.8)
	wheel_front.linear_velocity = _clamp_vel(wheel_front.linear_velocity + dv * 0.8)
	for b: RigidBody2D in [head_body, upper_left_leg, upper_right_leg, lower_left_leg, lower_right_leg, upper_left_arm, upper_right_arm, lower_left_arm, lower_right_arm]:
		b.linear_velocity = _clamp_vel(b.linear_velocity + dv * 0.85)
	velocity = board_body.linear_velocity
	_spawn_dust_puff(board_body.to_global(Vector2(0.0, 26.0)), board_body.global_rotation, 1.05)


func apply_slowdown(target_spd: float) -> void:
	if not is_alive:
		return
	# Exact TriggerSlowdowner::Activate: plist "speed" is in Box2D m/s -> px/s = target_spd * PTM_RATIO (5.0)
	var cap := maxf(0.0, target_spd * PTM_RATIO)
	if max_speed_px > 0.0:
		cap = minf(cap, max_speed_px)
	var spd := board_body.linear_velocity.length()
	if spd > cap and spd > 1.0:
		var scale_f := 0.0 if cap <= 0.1 else (cap / spd)
		for b: RigidBody2D in _all_bodies:
			b.linear_velocity *= scale_f
		velocity = board_body.linear_velocity
	stunt_performed.emit("Catch SlowDowner", "SLOW DOWN!", 1)


func try_grab_rope_swing(rope: Node2D) -> void:
	if not is_alive or _rope_detach_cooldown > 0.0 or _active_rope_swing != null or _active_rope_slide != null:
		return
	if _active_trick_type != "":
		if get_active_trick_progress() >= trick_safe_finish_ratio:
			_complete_active_trick()
		else:
			_cancel_active_trick()
	_clear_trick_buffer()
	if _grab_active:
		_end_grab_pose()
	_active_rope_swing = rope
	rope.attach_rider(torso_body, velocity)
	_end_continuous_stunt()
	_set_continuous_stunt("Tarzan Rope", "TARZAN ROPE")
	SoundManager.play_sfx("grab_rope", -2.0)


func try_grab_rope_slide(slide: Node2D) -> void:
	if not is_alive or _rope_detach_cooldown > 0.0 or _active_rope_slide != null or _active_rope_swing != null:
		return
	if _active_trick_type != "":
		if get_active_trick_progress() >= trick_safe_finish_ratio:
			_complete_active_trick()
		else:
			_cancel_active_trick()
	_clear_trick_buffer()
	if _grab_active:
		_end_grab_pose()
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
	if _hero_is_invincible:
		_apply_fever_bounce(bounce_dir)
		SoundManager.play_sfx("break_wood", -2.0)
		return
	if fever_active:
		_break_fever_shield(bounce_dir)
		return
	SoundManager.play_sfx("hero_body_hit_spikes", -1.0)
	bail("spikes")


func hit_boundary() -> void:
	if not is_alive or is_finished:
		return
	SoundManager.play_hero_oob()
	bail("boundary")


# Exact Stuntman::endFeverMode + processContactWithNonDestructable:
# Shield absorbs ONE lethal hit, shatters immediately (HeroShield::setFadingMode),
# bounces rider safely, then after 0.4s triggers ScoreSystem::stopFeverMode (0.5s grace).
func _break_fever_shield(dir: Vector2) -> void:
	if _fever_shield_intact:
		_fever_shield_intact = false
		_fever_breaking = true
		_fever_recovery_elapsed = 0.0
		_start_shield_shatter()
		_apply_fever_bounce(dir)
		return
	# Already inside the 0.4s recovery + 0.5s post-break grace window: prevent insta-death, gentle safety bounce
	_apply_fever_bounce(dir)


func _apply_fever_bounce(dir: Vector2) -> void:
	if _fever_bounce_cooldown > 0.0:
		return
	_fever_bounce_cooldown = 0.28
	var safe_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.UP
	var bounce_v := (safe_dir * 0.65 + Vector2.UP * 0.75).normalized() * 260.0
	for b: RigidBody2D in _all_bodies:
		b.linear_velocity = Vector2(maxf(b.linear_velocity.x, 200.0), -absf(bounce_v.y))
	_spawn_dust_puff(board_body.to_global(Vector2(0.0, 24.0)), board_body.global_rotation, 1.05)


# Exact StuntmanSkeleton::KillSnowboarderNow — authentic multi-body ragdoll separation!
func bail(reason: String = "crash") -> void:
	if not is_alive:
		return
	is_alive = false
	_suspension_active = false
	_feet_attached = false
	_grab_active = false
	_grab_stunt_id = ""
	_boardslide_active = false
	_rail_grace_timer = 0.0
	_cancel_active_trick()
	_clear_trick_buffer()
	_wallride_timer = 0.0
	_no_rider_hit_cooldown = 0.12
	_ragdoll_body_hit_cooldown = 0.25
	_ragdoll_body_hits = 0
	_active_rope_swing = null
	_active_rope_slide = null
	_end_continuous_stunt()
	SoundManager.stop_surface_loop()
	spark_particles.emitting = false
	cloud_trail_particles.emitting = false
	banana_trail_particles.emitting = false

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
	board_sprite.offset = Vector2.ZERO
	board_sprite.texture = _board_tex.get("board", board_sprite.texture)
	_set_bodies_visible_for_spin(false)
	head_sprite.texture = _hero_tex.get("head_pain", _hero_tex.get("head"))

	# Small separation impulse so rider visually detaches cleanly from the deck
	var sep_v := Vector2(randf_range(-40.0, 70.0), -95.0)
	torso_body.apply_central_impulse(sep_v * torso_body.mass)
	head_body.apply_central_impulse((sep_v + Vector2(0.0, -40.0)) * head_body.mass)
	board_body.apply_torque_impulse(randf_range(-36000.0, 36000.0))

	if reason != "boundary":
		SoundManager.play_hero_pain()
		SoundManager.play_sfx("hero_body_hit_ground_%d" % randi_range(1, 2), -3.0)
	crashed.emit(reason)


func _on_board_contact(other: Node) -> void:
	if not (other is StaticBody2D):
		return
	if is_alive:
		if (fever_active or _hero_is_invincible) and other.is_in_group("destructibles"):
			play_smash_effect(board_body.global_position, 1.0)
		return
	# Exact Board::addContact: when bDetached == true, play groundNoRiderSound on terrain/rail bounce
	if _no_rider_hit_cooldown <= 0.0 and board_body.linear_velocity.length() > 45.0:
		_no_rider_hit_cooldown = 0.28
		SoundManager.play_sfx("skate_hit_ground_noRider", -4.0, randf_range(0.92, 1.08))


func _on_lethal_part_hit(other: Node, part_body: RigidBody2D, part_name: String) -> void:
	if not (other is StaticBody2D):
		return
	if not is_alive:
		# Ragdoll bounce thud (original Sounds.plist ID 10 randomizes hit_ground 1 & 2)
		if (part_name == "torso" or part_name == "head") and _ragdoll_body_hit_cooldown <= 0.0 and _ragdoll_body_hits < 2 and part_body.linear_velocity.length() > 65.0:
			_ragdoll_body_hit_cooldown = 0.34
			_ragdoll_body_hits += 1
			SoundManager.play_sfx("hero_body_hit_ground_%d" % randi_range(1, 2), -5.0, randf_range(0.94, 1.06))
		return
	if is_finished or _spawn_grace_timer > 0.0:
		return
	if other.is_in_group("rails"):
		return
	if (fever_active or _hero_is_invincible) and other.is_in_group("destructibles"):
		play_smash_effect(part_body.global_position, 1.0)
		return
	# Upper legs only cause wipeout if rider is strongly tilted/inverted
	if part_name == "upper_leg":
		var tilt_deg := absf(rad_to_deg(wrapf(board_body.global_rotation, -PI, PI)))
		if tilt_deg < 78.0:
			return
	var impact_spd := part_body.linear_velocity.length()
	var upside_down := absf(rad_to_deg(wrapf(torso_body.global_rotation, -PI, PI))) > 95.0
	var eff_wipeout_spd := wipeout_impact_speed_px * (0.72 if _hero_is_fragile else 1.0)
	var eff_head_spd := 65.0 * (0.75 if _hero_is_fragile else 1.0)

	# Helmet hero protection: absorbs moderate head impacts and nudges rider upright
	if part_name == "head" and _hero_has_helmet and not _hero_is_fragile:
		if impact_spd < wipeout_impact_speed_px * 1.65 and _helmet_save_cooldown <= 0.0:
			_helmet_save_cooldown = 0.5
			var up_dir := Vector2.UP
			torso_body.apply_central_impulse(up_dir * 120.0 * torso_body.mass)
			board_body.apply_central_impulse(up_dir * 90.0 * board_body.mass)
			SoundManager.play_sfx("skate_hit_ground", -3.0, 1.25)
			return

	if impact_spd > eff_wipeout_spd or (part_name == "head" and (impact_spd > eff_head_spd or upside_down)):
		if _hero_is_invincible:
			_apply_fever_bounce(Vector2.UP)
			return
		if fever_active:
			_break_fever_shield(Vector2.UP)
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
	# Exact Box2D b2Island::Solve hard velocity cap (b2_maxTranslation = 1.75 m at 120 Hz -> 1050 px/s)
	_enforce_speed_limit()
	# Always sync exported velocity, FX pools & foot sprites even while ragdolling!
	velocity = board_body.linear_velocity
	if _no_rider_hit_cooldown > 0.0:
		_no_rider_hit_cooldown -= delta
	if _ragdoll_body_hit_cooldown > 0.0:
		_ragdoll_body_hit_cooldown -= delta
	if _helmet_save_cooldown > 0.0:
		_helmet_save_cooldown -= delta
	_update_puff_pool(delta)
	_update_smash_effect(delta)
	_update_shield_effects(delta)
	_update_feet_sprites()
	_update_wheel_sprites()

	if not is_alive:
		_solve_ragdoll_limits(delta)
		return

	if _spawn_grace_timer > 0.0:
		_spawn_grace_timer -= delta
	if _fever_bounce_cooldown > 0.0:
		_fever_bounce_cooldown -= delta
	# Exact Stuntman::updateFeverMode: 0.4s after shield shatter -> calls ScoreSystem::stopFeverMode!
	if _fever_breaking:
		_fever_recovery_elapsed += delta
		if _fever_recovery_elapsed >= FEVER_BREAK_RECOVERY_SEC:
			_fever_breaking = false
			fever_shield_broken.emit()
	if _boost_cooldown > 0.0:
		_boost_cooldown -= delta
	if _rope_detach_cooldown > 0.0:
		_rope_detach_cooldown -= delta
	if _jump_cooldown > 0.0:
		_jump_cooldown -= delta
	if _jump_pending_time > 0.0:
		_jump_pending_time -= delta

	# Jump input (buffered independently of ground state)
	if Input.is_action_just_pressed("crouch_jump"):
		_jump_pending_time = jump_buffer_time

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

	# 1b. Read discrete keyboard trick inputs AFTER current-step wheel contact sampling
	# so grounded/on_rail checks always match this physics frame (never 1-frame stale).
	if Input.is_action_just_pressed("trick_spin"):
		trigger_spin_trick()
	if Input.is_action_just_pressed("trick_shove"):
		trigger_shove_trick()
	if Input.is_action_just_pressed("trick_feet_off"):
		trigger_feet_off_trick()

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
			# Exact Stuntman::tick: applies 5000 * dt (Box2D) along normalize(boardVel)
			var downhill_dot := vel_dir.dot(Vector2.DOWN)
			if downhill_dot > 0.02:
				board_body.apply_central_force(vel_dir * crouch_downhill_pump_force)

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

	# 6. Ground/Rail/Manual/Air/Grab trick logic & danger-threshold checks
	_update_tricks_and_landings(delta, lean, grab_held)
	if not is_alive:
		return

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
	var any_terrain_contact := false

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
					any_terrain_contact = true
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
	var any_rail_contact := _wheel_front_rail or _wheel_back_rail
	# Brief liftoff guard immediately after _execute_jump() while separating from the launch surface
	var taking_off := (_jump_cooldown > jump_cooldown_time - 0.06) and (
		board_body.linear_velocity.dot(ground_normal) > 35.0 or board_body.linear_velocity.y < -80.0
	)

	if any_rail_contact and not taking_off:
		_rail_grace_timer = rail_grace_time
	else:
		_rail_grace_timer = maxf(0.0, _rail_grace_timer - delta)

	if any_contact and not taking_off:
		_left_ground_timer = 0.0
		_landed_debounce += delta
		is_grounded = true
	else:
		_landed_debounce = 0.0
		_left_ground_timer += delta
		# Small 0.06s debounce on terrain (and rail_grace_time on rails) so seams/micro-bounces don't flicker
		var ground_grace := rail_grace_time if (_rail_grace_timer > 0.0 and not any_terrain_contact) else 0.06
		if _left_ground_timer > ground_grace or _jump_cooldown > jump_cooldown_time - 0.12:
			is_grounded = false

	# Original Board::HACKStopRailSlide 5-tick grace keeps rail state steady across curved rail seams
	# while dropping immediately when transitioning onto terrain or jumping off.
	on_rail = is_grounded and (any_rail_contact or (_rail_grace_timer > 0.0 and not any_terrain_contact))
	current_surface = surf
	if n_count > 0 and n_sum.length_squared() > 0.01:
		var target_n := n_sum.normalized()
		if not _was_grounded or ground_normal.dot(target_n) < 0.0:
			ground_normal = target_n
		else:
			ground_normal = ground_normal.lerp(target_n, minf(1.0, delta * 24.0)).normalized()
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
	var feet_off_k := _get_feet_off_blend()
	var target_seat := board_body.to_global(Vector2(0.0, _anchor_y - 5.5 * feet_off_k))
	_solve_implicit_linear_spring(board_body, torso_body, target_seat, 8.0, 0.78, 2200.0, delta, 1.0)

	# 3. Implicit torso-to-board upright alignment with athletic lean anticipation
	var target_torso_rel := lean * (0.16 if is_grounded else 0.08)
	_solve_implicit_angular_spring(board_body, torso_body, target_torso_rel, 9.0, 0.85, 8000.0, delta, 0.15)


# Smooth 0 -> 1 -> 0 envelope for StuntFeetOff ("No Feet") mid-air pose
func _get_feet_off_blend() -> float:
	if _active_trick_type != "feet_off":
		return 0.0
	return sin(get_active_trick_progress() * PI)


# Unconditionally stable implicit arm balance posture (replaces explicit PD + Godot PinJoint2D motors/limits!)
func _solve_arm_posture(delta: float, lean: float = 0.0) -> void:
	if not is_alive or _grab_active:
		return
	# Subtle natural athletic arm counterbalance when crouching, leaning, or kicking out No Feet
	var feet_off_k := _get_feet_off_blend()
	var crouch_spread := _crouch_ratio * 0.22 + feet_off_k * 0.75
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
	# Gentle outward knee bias during crouch or No Feet kickout so both knees open symmetrically
	var feet_off_k := _get_feet_off_blend()
	if _crouch_ratio > 0.05 or feet_off_k > 0.05:
		var knee_open := maxf(_crouch_ratio * 0.55, feet_off_k * 0.72)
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
	if ground_normal.y > 0.25:
		# Inverted on ceiling / rail underside: push cleanly away from the surface
		jump_dir = ground_normal.normalized()
	elif absf(slope_angle) < 0.628319 and not _grab_active:
		# Original Stuntman::jump: rotates jump dir by groundAngle if |angle| < 36 deg (0.628319 rad)
		jump_dir = Vector2.UP.rotated(slope_angle * 0.55)

	# Compute coherent upward velocity delta matching original jump height without tearing rider off board
	var jump_v := clampf(force_b2 * 1.12, 220.0, 375.0)
	for b: RigidBody2D in _all_bodies:
		var mult := 1.06 if b == torso_body else 1.0
		b.apply_central_impulse(jump_dir * (jump_v * mult * b.mass))

	is_grounded = false
	_was_grounded = false
	on_rail = false
	_rail_grace_timer = 0.0
	_wheel_front_contacts = 0
	_wheel_back_contacts = 0
	_wheel_front_rail = false
	_wheel_back_rail = false
	_left_ground_timer = 1.0
	_landed_debounce = 0.0
	_front_air_timer = 0.5
	_back_air_timer = 0.5
	_boardslide_active = false
	_clear_trick_buffer()
	_jump_cooldown = jump_cooldown_time
	_air_angle_accum = 0.0
	_backflips_in_jump = 0
	_frontflips_in_jump = 0
	_spins_180_in_jump = 0
	_did_trick_in_air = false
	_last_board_angle = board_body.global_rotation
	_end_continuous_stunt()
	SoundManager.play_hero_jump()
	_spawn_dust_puff(board_body.to_global(Vector2(0.0, 26.0)), slope_angle, 0.92)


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
		# Never carry an unconsumed air pre-input across a landing into a future jump.
		_clear_trick_buffer()

		# Danger-threshold check when touching ground/rail during a discrete air trick:
		# - Catching a grind rail with 180 / Pop Shove It completes into a grind (exact original Stunt180 / StuntKickFlip).
		# - Touching ground at/after trick_safe_finish_ratio ("near completion") completes & lands safely.
		# - Touching ground before trick_safe_finish_ratio wipes out (or shatters Fever shield / invincible bounce).
		if _active_trick_type != "":
			var progress := get_active_trick_progress()
			var can_catch_rail := on_rail and (_active_trick_type == "spin" or _active_trick_type == "shove")
			if can_catch_rail or progress >= trick_safe_finish_ratio:
				_complete_active_trick()
			else:
				_trigger_trick_wipeout("trick_landing")
				return

		# Original rule ("Release the button before landing"): landing on terrain while still holding Grab wipes out!
		if _grab_active:
			if not on_rail and grab_held:
				_trigger_trick_wipeout("grab_landing")
				return
			_end_grab_pose()

		if not _was_grounded and (air_time > 0.18 or _did_trick_in_air):
			_handle_landing()

		air_time = 0.0

		# Rail grind vs Wallride vs true 1-wheel Manual / Nose Manual!
		if on_rail:
			_wallride_timer = 0.0
			if grab_held and not _boardslide_active and _is_stunt_unlocked("BoardSlide"):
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

			var spd := board_body.linear_velocity.length()
			var slope_ang := ground_normal.angle() + PI * 0.5
			var pitch_deg := absf(rad_to_deg(wrapf(board_body.global_rotation - slope_ang, -PI, PI)))

			# Original StuntWallRide (WALLRIDE_SS): riding fast along a steep/near-vertical wall surface
			var steep_wall := absf(ground_normal.x) >= 0.72 and spd > 210.0 and _spawn_grace_timer <= 0.0
			var keep_wall := active_continuous_stunt == "Wallride" and absf(ground_normal.x) >= 0.58 and spd > 130.0
			if steep_wall or keep_wall:
				_wallride_timer += delta
				_manual_timer = 0.0
				if _wallride_timer >= 0.22 and active_continuous_stunt != "Wallride":
					_set_continuous_stunt("Wallride", "WALLRIDE")
					SoundManager.play_sfx("stunt_feedback_enter", -4.0)
					_spawn_dust_puff(board_body.to_global(Vector2(0.0, 26.0)), slope_ang, 0.85)
			else:
				_wallride_timer = 0.0
				if active_continuous_stunt == "Wallride":
					_end_continuous_stunt()

				# Authentic physical wheelie/manual detection (exact Board frontTimer/backTimer + true pitch angle!)
				var only_back := (_wheel_back_contacts > 0 and _front_air_timer > 0.30)
				var only_front := (_wheel_front_contacts > 0 and _back_air_timer > 0.30)
				if (only_back or only_front) and pitch_deg > 11.0 and spd > 130.0 and not is_crouching and _spawn_grace_timer <= 0.0 and _is_stunt_unlocked("Manual"):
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
		_wallride_timer = 0.0
		SoundManager.stop_surface_loop()
		if _was_grounded and (active_continuous_stunt in ["5050Grind", "BoardSlide", "Manual", "Reversed Manual", "Wallride"]):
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

		# Release Grab first if button lifted so a buffered discrete trick can chain immediately on this tick.
		if _grab_active and not grab_held:
			_end_grab_pose()

		# Advance single-slot discrete trick & consume any buffered pre-input on completion.
		_update_active_trick_and_buffer(delta)

		# Mid-air Grab Tricks with authentic physics arm pulling (Stuntman::createGrabPose)!
		# Blocked while a discrete trick is running so tricks never overlap.
		if grab_held and air_time > 0.08 and _active_trick_type == "":
			var norm_deg := rad_to_deg(wrapf(board_body.global_rotation, -PI, PI))
			var chosen_id := "Indy"
			var chosen_lbl := "INDY GRAB"
			if absf(norm_deg) > 115.0 and _is_stunt_unlocked("Head Dive"):
				chosen_id = "Head Dive"
				chosen_lbl = "HEAD DIVE"
			elif norm_deg > 35.0 and lean > 0.2 and _is_stunt_unlocked("Superman"):
				chosen_id = "Superman"
				chosen_lbl = "SUPERMAN"
			elif lean > 0.35:
				chosen_id = "NoseGrab"
				chosen_lbl = "NOSE GRAB"
			elif lean < -0.35:
				chosen_id = "TailGrab"
				chosen_lbl = "TAIL GRAB"
			elif not _is_stunt_unlocked("Indy"):
				if lean >= 0.0:
					chosen_id = "NoseGrab"
					chosen_lbl = "NOSE GRAB"
				else:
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
	var puff_scale := clampf(0.85 + air_time * 0.35, 0.85, 1.35)
	_spawn_dust_puff(board_body.to_global(Vector2(0.0, 26.0)), slope_angle, puff_scale)

	var is_perfect := angle_err_deg <= perfect_landing_angle_deg and (_did_trick_in_air or air_time > 0.65)
	var is_good := (not is_perfect) and angle_err_deg <= good_landing_max_angle_deg and (_did_trick_in_air or air_time > 0.45)
	if is_perfect:
		stunt_performed.emit("Perfect Landing", "PERFECT LANDING!", 1)
		SoundManager.play_sfx("stunt_feedback_paralel", -3.0)
	elif is_good:
		stunt_performed.emit("Good Landing", "GOOD LANDING", 1)
		SoundManager.play_sfx("stunt_feedback_enter", -5.0, 1.08)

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
		var feet_off_k := _get_feet_off_blend()
		var board_right := board_body.global_transform.x.normalized()
		var board_up := -board_body.global_transform.y.normalized()
		if feet_off_k > 0.001:
			# StuntFeetOff ("No Feet") visual kickout above & outside the deck
			var lift := board_up * (14.0 * feet_off_k)
			var spread := board_right * (10.5 * feet_off_k)
			foot_left_sprite.global_position = foot_anchor_left.global_position + lift - spread
			foot_right_sprite.global_position = foot_anchor_right.global_position + lift + spread
			foot_left_sprite.global_rotation = board_body.global_rotation - 0.42 * feet_off_k
			foot_right_sprite.global_rotation = board_body.global_rotation + 0.42 * feet_off_k
		else:
			foot_left_sprite.global_position = foot_anchor_left.global_position
			foot_right_sprite.global_position = foot_anchor_right.global_position
			foot_left_sprite.global_rotation = board_body.global_rotation
			foot_right_sprite.global_rotation = board_body.global_rotation

		# Boardslide / 50-50 rail stance swaps right foot to hero's footRightSlide.png
		var rail_slide_pose := _boardslide_active or active_continuous_stunt == "BoardSlide" or active_continuous_stunt == "5050Grind"
		var base_foot: Texture2D = _hero_tex.get("foot_f") if _facing_front else _hero_tex.get("foot_b")
		foot_left_sprite.texture = base_foot
		if rail_slide_pose and _hero_tex.get("foot_right_slide") != null:
			foot_right_sprite.texture = _hero_tex.get("foot_right_slide")
			foot_right_sprite.flip_h = false
		else:
			foot_right_sprite.texture = base_foot
			foot_right_sprite.flip_h = true
	else:
		foot_left_sprite.global_position = lower_left_leg.to_global(Vector2(0.0, 8.0))
		foot_right_sprite.global_position = lower_right_leg.to_global(Vector2(0.0, 8.0))
		foot_left_sprite.global_rotation = lower_left_leg.global_rotation
		foot_right_sprite.global_rotation = lower_right_leg.global_rotation
		var rag_foot: Texture2D = _hero_tex.get("foot_f") if _facing_front else _hero_tex.get("foot_b")
		foot_left_sprite.texture = rag_foot
		foot_right_sprite.texture = rag_foot
		foot_right_sprite.flip_h = true


# Exact Board::updateWheels + setCorrectWheelSprites (fast-blur swap by true angular speed)
func _update_wheel_sprites() -> void:
	var hide_for_3d_board := _boardslide_active or _grab_active or (_active_trick_type in ["spin", "helicopter", "shove"])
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
	stick_prop_sprite.visible = show_rig and _hero_has_stick
	spin_sprite.visible = spinning


func _update_visual_effects(delta: float, _lean: float) -> void:
	# Special board trails (Cloud board mist trail & Banana board golden sparkle trail)
	var moving_fast := is_alive and board_body.linear_velocity.length() > 55.0
	cloud_trail_particles.emitting = _board_is_cloud and moving_fast
	banana_trail_particles.emitting = _board_is_banana and moving_fast

	# 180 / Helicopter synchronized hero + board spin frames (read-only from active trick state)
	var is_spinning := (_active_trick_type == "spin") or (_active_trick_type == "helicopter")
	if is_spinning:
		var use_front := _active_trick_spin_front
		var phase := 0
		if _active_trick_type == "spin":
			var spin_prog := get_active_trick_progress()
			phase = clampi(int(spin_prog * 3.0), 0, 2)
		elif _active_trick_type == "helicopter":
			var heli_elapsed := _active_trick_elapsed
			phase = int(heli_elapsed * 18.0) % 3
			use_front = (int(heli_elapsed * 6.0) % 2) == 0

		_set_bodies_visible_for_spin(true)
		var hero_key: String = ("spin_f%d" if use_front else "spin_b%d") % (phase + 1)
		spin_sprite.texture = _hero_tex.get(hero_key) as Texture2D

		var board_frames: Array = _board_tex.get("spin_front" if use_front else "spin_back", [])
		if phase < board_frames.size() and board_frames[phase] != null:
			board_sprite.texture = board_frames[phase] as Texture2D
			board_sprite.offset = Vector2(0.0, SPIN_BOARD_OFFSET_Y)
		else:
			board_sprite.texture = _board_tex["board"]
			board_sprite.offset = Vector2.ZERO
	else:
		_set_bodies_visible_for_spin(false)
		torso_sprite.texture = _hero_tex["torso"] if _facing_front else _hero_tex["torso_back"]
		var feet_off_k := _get_feet_off_blend()
		board_sprite.offset = Vector2(0.0, 24.0 * feet_off_k)

		# Board sprite swap (Pop Shove-It / Boardslide / Grab / Normal)
		if _active_trick_type == "shove":
			var p := get_active_trick_progress()
			var b_frames: Array = [_board_tex["flip1"], _board_tex["flip2"], _board_tex["flip3"]]
			board_sprite.texture = b_frames[clampi(int(p * 3.0), 0, 2)] as Texture2D
		elif _boardslide_active or _grab_active:
			board_sprite.texture = _board_tex["slide"]
		else:
			board_sprite.texture = _board_tex["board"]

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
			head_sprite.texture = _hero_tex["head_3q"] if _facing_front else _hero_tex["head_3q_back"]
		else:
			head_sprite.texture = _hero_tex["head"]
		head_sprite.flip_h = (_head_turn_pose < 2)
