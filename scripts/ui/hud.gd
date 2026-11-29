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
# Exact InGameMenus-x2.plist trimmed sizes & Y-down offsets for FeverModeFlame1..4 (at medallion scale 0.85)
const FEVER_MEDALLION_CENTER := Vector2(72.0, 72.0)
const FEVER_MEDALLION_SCALE := 0.85
const FEVER_FLAME_SIZES := [
	Vector2(101.0, 110.0),
	Vector2(97.0, 110.0),
	Vector2(101.0, 108.0),
	Vector2(107.0, 110.0),
]
const FEVER_FLAME_OFFSETS := [
	Vector2(11.0, -14.0),
	Vector2(9.0, -14.0),
	Vector2(11.0, -15.0),
	Vector2(13.0, -14.0),
]
const TEX_PERFECT := preload("res://assets/sprites/InGameMenus/Perfect.png")
const TEX_BACKFLIP := preload("res://assets/sprites/InGameMenus/BackFlip.png")
const TEX_FRONTFLIP := preload("res://assets/sprites/InGameMenus/FrontFlip.png")
const TEX_COMBO := preload("res://assets/sprites/InGameMenus/Combo.png")

@onready var score_label: Label = $ScoreBlock/ScoreLabel
@onready var level_title_label: Label = $ScoreBlock/LevelTitleLabel
@onready var coins_label: Label = $ScoreBlock/SubRow/CoinsLabel
@onready var timer_label: Label = $RunTimerPanel/TimerRow/TimerLabel
@onready var fever_medallion: Control = $FeverMedallion
@onready var fever_base: TextureRect = $FeverMedallion/FeverBase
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
@onready var mission_check: TextureRect = $MissionBanner/MissionCheck
@onready var mission_text: Label = $MissionBanner/MissionText
@onready var mission_effect: TextureRect = $MissionBanner/MissionEffect
@onready var pause_btn: TextureButton = $TopRight/PauseButton
@onready var retry_btn: TextureButton = $TopRight/RetryButton
@onready var grab_btn: TextureButton = $GrabButton
@onready var grab_click_light: TextureRect = $GrabButton/ClickLight
@onready var help_btn: TextureButton = $HelpButton
@onready var help_circle: TextureRect = $HelpButton/HelpCircle
@onready var help_card: TextureRect = $HelpCard
@onready var controls_hint: Label = $ControlsHint

var _toast_timer: float = 0.0
var _tutorial_timer: float = 0.0
var _mission_timer: float = 0.0
var _badge_timer: float = 0.0
var _hint_timer: float = 7.5
var _flame_t: float = 0.0
var _fever_active: bool = false
var _fever_ratio: float = 0.0
var _fever_flash_timer: float = 0.0
var _fever_pop_tween: Tween = null
var _grab_btn_down: bool = false
var _grab_pulse_t: float = 0.0
var _help_card_open: bool = false
var _fallback_elapsed: float = 0.0
var _external_time_driven: bool = false
var _modal_hidden: bool = false


func _ready() -> void:
	pause_btn.pressed.connect(func(): pause_requested.emit())
	retry_btn.pressed.connect(func(): restart_requested.emit())
	grab_btn.button_down.connect(_on_grab_down)
	grab_btn.button_up.connect(_on_grab_up)
	help_btn.pressed.connect(_toggle_help_card)
	help_btn.mouse_entered.connect(func(): help_btn.scale = Vector2(1.08, 1.08))
	help_btn.mouse_exited.connect(func(): help_btn.scale = Vector2.ONE)

	toast_label.visible = false
	tutorial_panel.visible = false
	mission_banner.visible = false
	mission_effect.visible = false
	stunt_dash.visible = false
	stunt_badge.visible = false
	stunt_banner.text = ""
	combo_label.text = ""
	fever_flame.visible = false
	grab_click_light.visible = false
	help_card.visible = false
	update_fever(0.0, false)
	_set_timer_text(0.0)


func _on_grab_down() -> void:
	_grab_btn_down = true
	grab_pressed.emit(true)


func _on_grab_up() -> void:
	_grab_btn_down = false
	grab_pressed.emit(false)


func _toggle_help_card() -> void:
	SoundManager.play_click()
	_help_card_open = not _help_card_open
	help_card.visible = _help_card_open
	if _help_card_open:
		controls_hint.visible = true
		controls_hint.modulate.a = 0.92
		_hint_timer = 7.5


func setup_level(title: String, _missions: Array, _bank_coins: int) -> void:
	level_title_label.text = title.to_upper()
	score_label.text = "0"
	coins_label.text = "0"
	stunt_banner.text = ""
	combo_label.text = ""
	stunt_dash.visible = false
	stunt_badge.visible = false
	_hint_timer = 7.5
	_help_card_open = false
	help_card.visible = false
	controls_hint.visible = true
	controls_hint.modulate.a = 0.88
	_fallback_elapsed = 0.0
	_external_time_driven = false
	_modal_hidden = false
	_set_timer_text(0.0)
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


func update_run_time(elapsed_sec: float) -> void:
	_external_time_driven = true
	_set_timer_text(elapsed_sec)


func _set_timer_text(elapsed_sec: float) -> void:
	var clamped: float = maxf(0.0, elapsed_sec)
	var total_tenths: int = int(floor(clamped * 10.0))
	var mins: int = total_tenths / 600
	var secs: int = (total_tenths % 600) / 10
	var tenths: int = total_tenths % 10
	timer_label.text = "%02d:%02d.%d" % [mins, secs, tenths]


# Exact HudLayer::updateFeverMode: (0x4a5dfc..0x4a6134):
# - Discrete 8 segments: floor(ratio * 8) lit at full opacity; 0..7 when charging, all 8 when active
# - When active: hides FeverRider, shows FeverFlame ON TOP, plays 3.0->1.0 pop (0.1s + 0.4s) & 1.0s flash!
func update_fever(ratio: float, active: bool) -> void:
	var was_active: bool = _fever_active
	_fever_ratio = clampf(ratio, 0.0, 1.0)
	_fever_active = active

	if active:
		fever_rider.visible = false
		fever_flame.visible = true
		for orb: TextureRect in fever_orbs:
			orb.visible = true
			orb.modulate = Color.WHITE
		if not was_active:
			_flame_t = 0.0
			_apply_fever_flame_frame(0)
			_trigger_fever_activation_fx()
	else:
		fever_rider.visible = true
		fever_rider.modulate = Color.WHITE
		fever_flame.visible = false
		fever_flame.scale = Vector2.ONE
		fever_base.modulate = Color.WHITE
		fever_flame.modulate = Color.WHITE
		_fever_flash_timer = 0.0
		if _fever_pop_tween != null and _fever_pop_tween.is_valid():
			_fever_pop_tween.kill()
			_fever_pop_tween = null
		var lit_bars: int = clampi(int(floor(_fever_ratio * 8.0 + 0.0001)), 0, 8)
		for i: int in range(fever_orbs.size()):
			var orb: TextureRect = fever_orbs[i]
			orb.visible = i < lit_bars
			orb.modulate = Color.WHITE


func _apply_fever_flame_frame(frame_idx: int) -> void:
	var idx: int = frame_idx % FEVER_FLAMES.size()
	fever_flame.texture = FEVER_FLAMES[idx]
	var sz: Vector2 = FEVER_FLAME_SIZES[idx] * FEVER_MEDALLION_SCALE
	var center: Vector2 = FEVER_MEDALLION_CENTER + FEVER_FLAME_OFFSETS[idx] * FEVER_MEDALLION_SCALE
	var pos: Vector2 = center - sz * 0.5
	fever_flame.position = pos
	fever_flame.size = sz
	fever_flame.pivot_offset = FEVER_MEDALLION_CENTER - pos


func _trigger_fever_activation_fx() -> void:
	if _fever_pop_tween != null and _fever_pop_tween.is_valid():
		_fever_pop_tween.kill()
	fever_flame.scale = Vector2.ONE
	_fever_pop_tween = create_tween()
	_fever_pop_tween.tween_property(fever_flame, "scale", Vector2(3.0, 3.0), 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fever_pop_tween.tween_property(fever_flame, "scale", Vector2.ONE, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_fever_flash_timer = 1.0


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
	SoundManager.play_sfx("achievement_feedback_enter", -2.5)

	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mission_banner, "position:y", 10.0, 0.30)

	# Pop GreenSlash checkmark
	mission_check.scale = Vector2(0.2, 0.2)
	mission_check.modulate.a = 0.0
	var ctw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ctw.tween_interval(0.16)
	ctw.tween_property(mission_check, "modulate:a", 1.0, 0.12)
	ctw.parallel().tween_property(mission_check, "scale", Vector2(1.18, 1.18), 0.18)
	ctw.tween_property(mission_check, "scale", Vector2.ONE, 0.14)

	# Sweep AchievementsEffect luminous streak across banner
	mission_effect.visible = true
	mission_effect.position.x = -36.0
	mission_effect.scale = Vector2(0.7, 0.9)
	mission_effect.modulate = Color(1.0, 0.96, 0.72, 0.0)
	var etw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	etw.tween_interval(0.14)
	etw.tween_property(mission_effect, "modulate:a", 0.96, 0.12)
	etw.parallel().tween_property(mission_effect, "position:x", 440.0, 0.56)
	etw.parallel().tween_property(mission_effect, "scale", Vector2(1.25, 1.1), 0.26)
	etw.tween_property(mission_effect, "modulate:a", 0.0, 0.18)
	etw.tween_callback(func(): mission_effect.visible = false)

	var stw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	stw.tween_property(stunt_cluster, "position:y", 104.0, 0.22)


func hide_overlays_for_modal() -> void:
	_modal_hidden = true
	mission_banner.visible = false
	mission_effect.visible = false
	_mission_timer = 0.0
	tutorial_panel.visible = false
	_tutorial_timer = 0.0
	_help_card_open = false
	help_card.visible = false
	stunt_cluster.position.y = 18.0


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not _external_time_driven and not _modal_hidden:
		_fallback_elapsed += delta
		_set_timer_text(_fallback_elapsed)

	# Gentle rotation on HelpIcon_Circle badge
	help_circle.rotation += delta * 0.65
	help_btn.modulate.a = 1.0 if _help_card_open else 0.85

	# GrabButton visual touch/key press highlight using ClickLight.png
	var grab_active: bool = _grab_btn_down or (InputMap.has_action("grab_trick") and Input.is_action_pressed("grab_trick"))
	if grab_active:
		_grab_pulse_t += delta * 10.0
		grab_click_light.visible = true
		grab_click_light.modulate = Color(1.0, 0.95, 0.65, 0.92)
		var g_scale: float = 1.04 + sin(_grab_pulse_t) * 0.08
		grab_click_light.scale = Vector2(g_scale, g_scale)
		grab_btn.scale = grab_btn.scale.lerp(Vector2(0.93, 0.93), minf(1.0, delta * 18.0))
		grab_btn.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		if grab_click_light.visible:
			grab_click_light.modulate.a = maxf(0.0, grab_click_light.modulate.a - delta * 6.0)
			if grab_click_light.modulate.a <= 0.02:
				grab_click_light.visible = false
		grab_btn.scale = grab_btn.scale.lerp(Vector2.ONE, minf(1.0, delta * 14.0))
		grab_btn.modulate = Color(1.0, 1.0, 1.0, 0.88)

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
	if _hint_timer > 0.0 and not _help_card_open:
		_hint_timer -= delta
		if _hint_timer < 1.2:
			controls_hint.modulate.a = clampf(_hint_timer / 1.2, 0.0, 0.88)
		if _hint_timer <= 0.0:
			controls_hint.visible = false

	if _fever_active:
		# Exact 10 FPS (0.1s delay in HudLayer::createFeverModeStuff)
		_flame_t += delta * 10.0
		_apply_fever_flame_frame(int(_flame_t) % FEVER_FLAMES.size())
		if _fever_flash_timer > 0.0:
			_fever_flash_timer = maxf(0.0, _fever_flash_timer - delta)
			var flash_k: float = (0.5 + 0.5 * sin(_fever_flash_timer * TAU * 4.0)) * clampf(_fever_flash_timer, 0.0, 1.0)
			var boost_col := Color(1.0 + 0.75 * flash_k, 1.0 + 0.85 * flash_k, 1.0 + 0.95 * flash_k, 1.0)
			fever_base.modulate = boost_col
			fever_flame.modulate = boost_col
		else:
			fever_base.modulate = Color.WHITE
			fever_flame.modulate = Color.WHITE
		fever_medallion.scale = Vector2.ONE
	else:
		fever_medallion.scale = Vector2.ONE
