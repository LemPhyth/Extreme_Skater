extends Control

signal pause_requested()
signal restart_requested()
signal grab_pressed(is_down: bool)
signal jump_pressed()
signal spin_pressed()
signal shove_pressed()

const FEVER_FLAMES := [
	preload("res://assets/sprites/InGameMenus/FeverModeFlame1.png"),
	preload("res://assets/sprites/InGameMenus/FeverModeFlame2.png"),
	preload("res://assets/sprites/InGameMenus/FeverModeFlame3.png"),
	preload("res://assets/sprites/InGameMenus/FeverModeFlame4.png"),
]
const TEX_PERFECT := preload("res://assets/sprites/InGameMenus/Perfect.png")
const TEX_BACKFLIP := preload("res://assets/sprites/InGameMenus/BackFlip.png")
const TEX_FRONTFLIP := preload("res://assets/sprites/InGameMenus/FrontFlip.png")
const TEX_COMBO := preload("res://assets/sprites/InGameMenus/Combo.png")

@onready var score_label: Label = $ScoreBlock/ScoreLabel
@onready var level_title_label: Label = $ScoreBlock/LevelTitleLabel
@onready var coins_label: Label = $ScoreBlock/SubRow/CoinsLabel
@onready var fever_medallion: Control = $FeverMedallion
@onready var fever_flame: TextureRect = $FeverMedallion/FeverFlame
@onready var fever_rider: TextureRect = $FeverMedallion/FeverRider
@onready var fever_orbs: Array[TextureRect] = [
	$FeverMedallion/Orbs/Orb0,
	$FeverMedallion/Orbs/Orb1,
	$FeverMedallion/Orbs/Orb2,
	$FeverMedallion/Orbs/Orb3,
	$FeverMedallion/Orbs/Orb4,
	$FeverMedallion/Orbs/Orb5,
	$FeverMedallion/Orbs/Orb6,
	$FeverMedallion/Orbs/Orb7,
]
@onready var stunt_cluster: Control = $StuntCluster
@onready var stunt_dash: TextureRect = $StuntCluster/StuntDash
@onready var stunt_banner: Label = $StuntCluster/StuntBanner
@onready var combo_label: Label = $StuntCluster/ComboLabel
@onready var stunt_badge: TextureRect = $StuntCluster/StuntBadge
@onready var toast_label: Label = $CenterToast
@onready var tutorial_panel: TextureRect = $TutorialBanner
@onready var tutorial_label: Label = $TutorialBanner/TutorialLabel
@onready var mission_banner: TextureRect = $MissionBanner
@onready var mission_text: Label = $MissionBanner/MissionText
@onready var pause_btn: TextureButton = $TopRight/PauseButton
@onready var retry_btn: TextureButton = $TopRight/RetryButton
@onready var grab_btn: TextureButton = $GrabButton
@onready var controls_hint: Label = $ControlsHint

var _toast_timer: float = 0.0
var _tutorial_timer: float = 0.0
var _mission_timer: float = 0.0
var _badge_timer: float = 0.0
var _hint_timer: float = 6.5
var _flame_t: float = 0.0
var _fever_active: bool = false
var _fever_ratio: float = 0.0


func _ready() -> void:
	pause_btn.pressed.connect(func(): pause_requested.emit())
	retry_btn.pressed.connect(func(): restart_requested.emit())
	grab_btn.button_down.connect(func(): grab_pressed.emit(true))
	grab_btn.button_up.connect(func(): grab_pressed.emit(false))

	toast_label.visible = false
	tutorial_panel.visible = false
	mission_banner.visible = false
	stunt_dash.visible = false
	stunt_badge.visible = false
	stunt_banner.text = ""
	combo_label.text = ""
	fever_flame.visible = false
	update_fever(0.0, false)


func setup_level(title: String, _missions: Array, _bank_coins: int) -> void:
	level_title_label.text = title.to_upper()
	score_label.text = "0"
	coins_label.text = "0"
	stunt_banner.text = ""
	combo_label.text = ""
	stunt_dash.visible = false
	stunt_badge.visible = false
	_hint_timer = 6.5
	controls_hint.visible = true
	controls_hint.modulate.a = 0.85
	update_fever(0.0, false)
	show_toast(title.to_upper(), Color(1.0, 0.92, 0.42))


func update_score(total: int, combo: int, mult: int) -> void:
	score_label.text = str(total)
	if combo > 0:
		combo_label.text = "%d x%d" % [combo, mult]
		if mult >= 3 and _badge_timer <= 0.0:
			_pop_stunt_badge(TEX_COMBO, 0.9)
	else:
		combo_label.text = ""


func update_stunt_banner(banner: String, _combo: int, _mult: int) -> void:
	stunt_banner.text = banner
	stunt_dash.visible = banner != ""
	var up := banner.to_upper()
	if "BACKFLIP" in up:
		_pop_stunt_badge(TEX_BACKFLIP, 1.1)
	elif "FRONTFLIP" in up:
		_pop_stunt_badge(TEX_FRONTFLIP, 1.1)


func update_run_coins(run_coins: int) -> void:
	coins_label.text = str(run_coins)


func update_fever(ratio: float, active: bool) -> void:
	_fever_ratio = clampf(ratio, 0.0, 1.0)
	_fever_active = active
	fever_flame.visible = active
	fever_rider.modulate = Color(0.65, 1.0, 1.0, 1.0) if active else Color(0.85, 0.94, 1.0, 0.72 + _fever_ratio * 0.28)

	var lit_float := 8.0 if active else (_fever_ratio * 8.0)
	for i in range(fever_orbs.size()):
		var orb := fever_orbs[i]
		var fill := clampf(lit_float - float(i), 0.0, 1.0)
		orb.visible = fill > 0.02
		orb.modulate.a = fill


func show_toast(msg: String, color: Color = Color.WHITE) -> void:
	if msg.to_upper() == "PERFECT!":
		_pop_stunt_badge(TEX_PERFECT, 1.15)
		return
	toast_label.text = msg
	toast_label.modulate = color
	toast_label.visible = true
	toast_label.scale = Vector2(0.76, 0.76)
	_toast_timer = 1.6
	var tw := create_tween()
	tw.tween_property(toast_label, "scale", Vector2.ONE, 0.16)


func _pop_stunt_badge(tex: Texture2D, duration: float = 1.1) -> void:
	stunt_badge.texture = tex
	stunt_badge.visible = true
	stunt_badge.scale = Vector2(0.72, 0.72)
	stunt_badge.modulate.a = 1.0
	_badge_timer = duration
	var tw := create_tween()
	tw.tween_property(stunt_badge, "scale", Vector2.ONE, 0.14)


func show_tutorial(msg: String) -> void:
	tutorial_label.text = msg
	tutorial_panel.visible = true
	_tutorial_timer = 4.5


func show_mission_complete(_slot: int, desc: String) -> void:
	mission_text.text = desc
	mission_banner.visible = true
	mission_banner.position.y = -92.0
	_mission_timer = 3.4
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mission_banner, "position:y", 10.0, 0.30)
	var stw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	stw.tween_property(stunt_cluster, "position:y", 104.0, 0.22)


func hide_overlays_for_modal() -> void:
	mission_banner.visible = false
	_mission_timer = 0.0
	tutorial_panel.visible = false
	_tutorial_timer = 0.0
	stunt_cluster.position.y = 18.0


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false
	if _badge_timer > 0.0:
		_badge_timer -= delta
		if _badge_timer <= 0.0:
			stunt_badge.visible = false
	if _tutorial_timer > 0.0:
		_tutorial_timer -= delta
		if _tutorial_timer <= 0.0:
			tutorial_panel.visible = false
	if _mission_timer > 0.0:
		_mission_timer -= delta
		if _mission_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(mission_banner, "position:y", -96.0, 0.24)
			tw.tween_callback(func(): mission_banner.visible = false)
			var stw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			stw.tween_property(stunt_cluster, "position:y", 18.0, 0.24)
	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer < 1.2:
			controls_hint.modulate.a = clampf(_hint_timer / 1.2, 0.0, 0.85)
		if _hint_timer <= 0.0:
			controls_hint.visible = false

	if _fever_active:
		_flame_t += delta * 12.0
		fever_flame.texture = FEVER_FLAMES[int(_flame_t) % FEVER_FLAMES.size()]
		var pulse := 1.0 + sin(_flame_t * 0.7) * 0.05
		fever_medallion.scale = Vector2(pulse, pulse)
	else:
		fever_medallion.scale = Vector2.ONE
