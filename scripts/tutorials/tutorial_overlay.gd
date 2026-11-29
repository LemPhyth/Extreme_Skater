extends Control

const TutorialCatalog := preload("res://scripts/tutorials/tutorial_catalog.gd")

# Interactive visual tutorial overlay for Extreme Skater (M6).
# Public contract (ARCHITECTURE_LOCK.md §3.3):
#   show_tutorial(tutorial_type: int, fallback_msg: String = "") -> void
#   hide_tutorial() -> void
#   is_showing() -> bool

const DISMISS_GRACE_REAL_SEC := 0.35
const MAX_SLOWMO_REAL_SEC := 0.85
const INGAME_CARD_SCALE := Vector2(0.76, 0.76)

@onready var preview_backdrop: ColorRect = $PreviewBackdrop
@onready var preview_header: Label = $PreviewBackdrop/PreviewHeader
@onready var card_root: Control = $CardRoot
@onready var accent_strip: ColorRect = $CardRoot/AccentStrip
@onready var timer_fill: ColorRect = $CardRoot/TimerTrack/TimerFill

@onready var device_pivot: Control = $CardRoot/DemoStage/DevicePivot
@onready var screen_clip: Control = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip
@onready var sky_bg: ColorRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/SkyBg
@onready var tunnel_bar: ColorRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/TunnelBar
@onready var rope_line: Line2D = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RopeLine
@onready var ground_layer: Control = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/GroundLayer
@onready var ground_tiles: Array[TextureRect] = [
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/GroundLayer/Ground1,
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/GroundLayer/Ground2,
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/GroundLayer/Ground3,
]
@onready var rail_layer: Control = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RailLayer
@onready var rail_tiles: Array[TextureRect] = [
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RailLayer/Rail0,
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RailLayer/Rail1,
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RailLayer/Rail2,
	$CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RailLayer/Rail3,
]
@onready var heli_sprite: TextureRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/HeliSprite
@onready var shield_glow: TextureRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/ShieldGlow
@onready var rider_pivot: Control = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RiderPivot
@onready var board_sprite: TextureRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RiderPivot/BoardSprite
@onready var rider_sprite: TextureRect = $CardRoot/DemoStage/DevicePivot/DeviceFrame/ScreenClip/RiderPivot/RiderSprite
@onready var left_hand_sprite: TextureRect = $CardRoot/DemoStage/DevicePivot/LeftHandSprite

@onready var tilt_arrow_sprite: TextureRect = $CardRoot/DemoStage/GestureOverlay/TiltArrowSprite
@onready var drag_light_sprite: TextureRect = $CardRoot/DemoStage/GestureOverlay/DragLightSprite
@onready var click_light_sprite: TextureRect = $CardRoot/DemoStage/GestureOverlay/ClickLightSprite
@onready var finger_sprite: TextureRect = $CardRoot/DemoStage/GestureOverlay/FingerSprite
@onready var arrow_primary: TextureRect = $CardRoot/DemoStage/GestureOverlay/ArrowPrimary
@onready var arrow_secondary: TextureRect = $CardRoot/DemoStage/GestureOverlay/ArrowSecondary
@onready var callout_single: TextureRect = $CardRoot/DemoStage/GestureOverlay/CalloutSingle
@onready var callout_hold_wave: Control = $CardRoot/DemoStage/GestureOverlay/CalloutHoldWave
@onready var letter_h: TextureRect = $CardRoot/DemoStage/GestureOverlay/CalloutHoldWave/LetterH
@onready var letter_o: TextureRect = $CardRoot/DemoStage/GestureOverlay/CalloutHoldWave/LetterO
@onready var letter_ld: TextureRect = $CardRoot/DemoStage/GestureOverlay/CalloutHoldWave/LetterLd
@onready var callout_hold_your_finger: HBoxContainer = $CardRoot/DemoStage/GestureOverlay/CalloutHoldYourFinger

@onready var category_label: Label = $CardRoot/InfoColumn/HeaderRow/CategoryPanel/CategoryLabel
@onready var title_label: Label = $CardRoot/InfoColumn/HeaderRow/TitleLabel
@onready var dismiss_button: Button = $CardRoot/InfoColumn/HeaderRow/DismissButton
@onready var line1_label: Label = $CardRoot/InfoColumn/BalloonFrame/BalloonMargin/BalloonVBox/Line1Label
@onready var line2_label: Label = $CardRoot/InfoColumn/BalloonFrame/BalloonMargin/BalloonVBox/Line2Label
@onready var line3_label: Label = $CardRoot/InfoColumn/BalloonFrame/BalloonMargin/BalloonVBox/Line3Label
@onready var keycap_label: Label = $CardRoot/InfoColumn/FooterRow/KeyCapPanel/KeyCapLabel
@onready var pc_desc_label: Label = $CardRoot/InfoColumn/FooterRow/PcDescLabel

var _is_showing: bool = false
var _standalone_preview: bool = false
var _card_base_scale: Vector2 = Vector2.ONE
var _preview_idx: int = 0
var _current_type: int = 28
var _current_demo: String = "stunt_180"
var _dismiss_actions: Array[String] = []
var _anim_time: float = 0.0
var _shown_real_time: float = 0.0
var _auto_hide_duration: float = 5.2
var _slowmo_remaining: float = 0.0
var _card_tween: Tween = null

# Cached textures loaded cleanly via TutorialCatalog
var _tex_rider: Texture2D
var _tex_rider_crouch: Texture2D
var _tex_rider_5050: Texture2D
var _tex_rider_rope: Texture2D
var _tex_180_back: Texture2D
var _tex_board_full: Texture2D
var _tex_rail_awesome: Texture2D
var _tex_rail_specific: Texture2D
var _tex_word_crouch: Texture2D
var _tex_word_jump: Texture2D
var _tex_word_hold: Texture2D
var _tex_180_riders: Array[Texture2D] = []
var _tex_180_boards: Array[Texture2D] = []


func _ready() -> void:
	_preload_catalog_textures()
	dismiss_button.pressed.connect(hide_tutorial)

	_standalone_preview = _detect_standalone_preview()
	_apply_card_layout_mode()
	if _standalone_preview:
		preview_backdrop.visible = true
		_preview_idx = 0
		show_tutorial(TutorialCatalog.ACTIVE_TUTORIAL_IDS[_preview_idx])
	else:
		preview_backdrop.visible = false
		visible = false
		_is_showing = false


func _apply_card_layout_mode() -> void:
	card_root.pivot_offset = Vector2(384.0, 127.0)
	if _standalone_preview:
		_card_base_scale = Vector2.ONE
		card_root.anchor_left = 0.5
		card_root.anchor_right = 0.5
		card_root.anchor_top = 0.0
		card_root.anchor_bottom = 0.0
		card_root.offset_left = -384.0
		card_root.offset_right = 384.0
		card_root.offset_top = 132.0
		card_root.offset_bottom = 386.0
	else:
		# Compact 0.76x card docked bottom-center above ControlsHint (y≈473..666, x≈348..932)
		# Zero overlap with top StuntCluster/StuntBadge/MissionBanner, mid skater/world signs,
		# bottom-left HelpButton, bottom-right GrabButton, and bottom ControlsHint.
		_card_base_scale = INGAME_CARD_SCALE
		card_root.anchor_left = 0.5
		card_root.anchor_right = 0.5
		card_root.anchor_top = 1.0
		card_root.anchor_bottom = 1.0
		card_root.offset_left = -384.0
		card_root.offset_right = 384.0
		card_root.offset_top = -277.5
		card_root.offset_bottom = -23.5
	card_root.scale = _card_base_scale


func _exit_tree() -> void:
	_restore_time_scale()
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()


func _detect_standalone_preview() -> bool:
	var p: Node = get_parent()
	if p == null:
		return false
	if p == get_tree().root:
		return true
	if p.name == "CaptureProbe":
		return true
	return false


func _preload_catalog_textures() -> void:
	_tex_rider = TutorialCatalog.load_texture(TutorialCatalog.TEX_RIDER)
	_tex_rider_crouch = TutorialCatalog.load_texture(TutorialCatalog.TEX_RIDER_CROUCH)
	_tex_rider_5050 = TutorialCatalog.load_texture(TutorialCatalog.TEX_RIDER_5050)
	_tex_rider_rope = TutorialCatalog.load_texture(TutorialCatalog.TEX_RIDER_ROPE_GRAB)
	_tex_180_back = TutorialCatalog.load_texture(TutorialCatalog.TEX_180_BACK)
	_tex_board_full = TutorialCatalog.load_texture(TutorialCatalog.TEX_BOARD_FULL)
	_tex_rail_awesome = TutorialCatalog.load_texture(TutorialCatalog.TEX_RAIL_AWESOME)
	_tex_rail_specific = TutorialCatalog.load_texture(TutorialCatalog.TEX_RAIL_SPECIFIC)
	_tex_word_crouch = TutorialCatalog.load_texture(TutorialCatalog.TEX_WORD_CROUCH_NOW)
	_tex_word_jump = TutorialCatalog.load_texture(TutorialCatalog.TEX_WORD_JUMP_HERE)
	_tex_word_hold = TutorialCatalog.load_texture(TutorialCatalog.TEX_WORD_HOLD)

	_tex_180_riders.clear()
	for p: String in TutorialCatalog.FRAMES_180_RIDER:
		_tex_180_riders.append(TutorialCatalog.load_texture(p))
	_tex_180_boards.clear()
	for p: String in TutorialCatalog.FRAMES_180_BOARD:
		_tex_180_boards.append(TutorialCatalog.load_texture(p))

	# Ensure ground tile textures are synced from catalog
	for i: int in range(mini(ground_tiles.size(), TutorialCatalog.GROUND_TILES.size())):
		var gtex: Texture2D = TutorialCatalog.load_texture(TutorialCatalog.GROUND_TILES[i])
		if gtex != null:
			ground_tiles[i].texture = gtex


func is_showing() -> bool:
	return _is_showing


func show_tutorial(tutorial_type: int, fallback_msg: String = "") -> void:
	var def: Dictionary = TutorialCatalog.get_definition(tutorial_type)
	var lines: Array[String] = TutorialCatalog.get_resolved_lines(tutorial_type, fallback_msg)

	_current_type = tutorial_type
	_current_demo = str(def.get("demo", "tip_coins"))
	_anim_time = 0.0
	_shown_real_time = 0.0
	_auto_hide_duration = float(def.get("duration", 5.0))

	_dismiss_actions.clear()
	var raw_actions: Array = def.get("dismiss_actions", ["tutorial_continue"])
	for a: Variant in raw_actions:
		_dismiss_actions.append(str(a))
	if not _dismiss_actions.has("tutorial_continue"):
		_dismiss_actions.append("tutorial_continue")

	# Populate text & styling
	var accent: Color = def.get("accent", TutorialCatalog.COLOR_STUNT) as Color
	accent_strip.color = accent
	timer_fill.color = accent
	category_label.text = str(def.get("category", "TUTORIAL"))
	category_label.add_theme_color_override("font_color", accent)
	var title_txt: String = str(def.get("title", "TUTORIAL"))
	title_label.text = title_txt
	var title_sz: int = 20 if title_txt.length() <= 11 else (17 if title_txt.length() <= 15 else 15)
	title_label.add_theme_font_size_override("font_size", title_sz)
	keycap_label.text = str(def.get("pc_key", "SPACE"))
	pc_desc_label.text = str(def.get("pc_desc", "Press SPACE to continue"))

	var l1: String = lines[0] if lines.size() > 0 else ""
	var l2: String = lines[1] if lines.size() > 1 else ""
	var l3: String = lines[2] if lines.size() > 2 else ""

	line1_label.text = l1
	line1_label.visible = l1 != ""
	line2_label.text = l2
	line2_label.visible = l2 != ""
	line3_label.text = l3
	line3_label.visible = l3 != ""

	# Adaptive font sizes so 2-line and 3-line original texts fit cleanly inside TextBallon
	var has_three: bool = l3 != ""
	var max_len: int = maxi(l1.length(), maxi(l2.length(), l3.length()))
	if max_len >= 32:
		line1_label.add_theme_font_size_override("font_size", 15)
		line2_label.add_theme_font_size_override("font_size", 15)
		line3_label.add_theme_font_size_override("font_size", 14)
	elif has_three:
		line1_label.add_theme_font_size_override("font_size", 17)
		line2_label.add_theme_font_size_override("font_size", 16)
		line3_label.add_theme_font_size_override("font_size", 15)
	else:
		line1_label.add_theme_font_size_override("font_size", 19)
		line2_label.add_theme_font_size_override("font_size", 18)
		line3_label.add_theme_font_size_override("font_size", 16)

	if _standalone_preview:
		preview_header.text = "EXTREME SKATER  ·  TUTORIAL #%d (%s)" % [tutorial_type, title_label.text]

	_configure_demo_stage(_current_demo)
	_update_demo_animation(0.0)

	# Non-blocking entry animation + optional ultra-brief gentle slow-mo (never pauses tree!)
	visible = true
	_is_showing = true
	timer_fill.anchor_right = 1.0

	if not _standalone_preview:
		var slow_target: float = float(def.get("slow_mo", 1.0))
		if slow_target < 0.99:
			Engine.time_scale = clampf(slow_target, 0.72, 1.0)
			_slowmo_remaining = MAX_SLOWMO_REAL_SEC
		else:
			_restore_time_scale()
	else:
		_restore_time_scale()

	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	card_root.modulate.a = 0.0
	card_root.scale = _card_base_scale * 0.92
	_card_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_card_tween.tween_property(card_root, "modulate:a", 1.0, 0.20)
	_card_tween.tween_property(card_root, "scale", _card_base_scale, 0.24)


func hide_tutorial() -> void:
	_restore_time_scale()
	if not _is_showing and not visible:
		return
	_is_showing = false
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	if not is_inside_tree():
		visible = false
		return
	_card_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_card_tween.tween_property(card_root, "modulate:a", 0.0, 0.16)
	_card_tween.tween_property(card_root, "scale", _card_base_scale * 0.95, 0.16)
	_card_tween.chain().tween_callback(func() -> void:
		if not _is_showing:
			visible = false
	)


func _restore_time_scale() -> void:
	_slowmo_remaining = 0.0
	if not is_equal_approx(Engine.time_scale, 1.0):
		Engine.time_scale = 1.0


func _input(event: InputEvent) -> void:
	if not _is_showing:
		return
	if not event.is_pressed() or event.is_echo():
		return

	if _standalone_preview:
		if event.is_action_pressed("lean_right"):
			_preview_idx = (_preview_idx + 1) % TutorialCatalog.ACTIVE_TUTORIAL_IDS.size()
			show_tutorial(TutorialCatalog.ACTIVE_TUTORIAL_IDS[_preview_idx])
		elif event.is_action_pressed("lean_left"):
			_preview_idx = (_preview_idx - 1 + TutorialCatalog.ACTIVE_TUTORIAL_IDS.size()) % TutorialCatalog.ACTIVE_TUTORIAL_IDS.size()
			show_tutorial(TutorialCatalog.ACTIVE_TUTORIAL_IDS[_preview_idx])
		return

	# Any gameplay action immediately restores full time_scale so controls stay crisp
	for act_all: String in ["crouch_jump", "crouch_hold", "grab_trick", "trick_spin", "trick_shove", "trick_feet_off", "lean_left", "lean_right", "tutorial_continue"]:
		if InputMap.has_action(act_all) and event.is_action_pressed(act_all):
			_restore_time_scale()
			break

	# Do NOT consume gameplay input events — let Skater execute the move seamlessly!
	if _shown_real_time < DISMISS_GRACE_REAL_SEC:
		return

	for act: String in _dismiss_actions:
		if InputMap.has_action(act) and event.is_action_pressed(act):
			hide_tutorial()
			return


func _process(delta: float) -> void:
	if not _is_showing:
		return

	# Compute real (unscaled) elapsed delta so slow-mo never stretches timers
	var ts: float = maxf(Engine.time_scale, 0.1)
	var real_delta: float = minf(delta / ts, 0.1)

	_anim_time += real_delta
	_shown_real_time += real_delta

	if _slowmo_remaining > 0.0:
		_slowmo_remaining -= real_delta
		if _slowmo_remaining <= 0.0:
			_restore_time_scale()

	_update_demo_animation(_anim_time)

	if not _standalone_preview:
		var remain_ratio: float = clampf(1.0 - (_shown_real_time / maxf(_auto_hide_duration, 1.0)), 0.0, 1.0)
		timer_fill.anchor_right = remain_ratio
		if _shown_real_time >= _auto_hide_duration:
			hide_tutorial()
	else:
		timer_fill.anchor_right = 1.0


func _configure_demo_stage(demo: String) -> void:
	# Reset all animated layers to clean defaults before enabling demo-specific actors
	device_pivot.rotation = 0.0
	device_pivot.scale = Vector2.ONE
	sky_bg.color = Color(0.32, 0.78, 0.98, 1.0)
	tunnel_bar.visible = false
	rope_line.visible = false
	ground_layer.visible = false
	rail_layer.visible = false
	heli_sprite.visible = false
	shield_glow.visible = false
	board_sprite.visible = false
	left_hand_sprite.visible = false

	tilt_arrow_sprite.visible = false
	drag_light_sprite.visible = false
	click_light_sprite.visible = false
	finger_sprite.visible = false
	arrow_primary.visible = false
	arrow_secondary.visible = false
	callout_single.visible = false
	callout_hold_wave.visible = false
	callout_hold_your_finger.visible = false

	rider_pivot.position = Vector2(31.0, 26.0)
	rider_pivot.rotation = 0.0
	rider_pivot.scale = Vector2.ONE
	rider_sprite.texture = _tex_rider
	rider_sprite.flip_h = false
	rider_sprite.position = Vector2(8.0, 4.0)
	rider_sprite.size = Vector2(72.0, 80.0)
	rider_sprite.modulate = Color.WHITE
	board_sprite.texture = _tex_board_full
	board_sprite.position = Vector2(8.0, 58.0)
	board_sprite.rotation = 0.0
	board_sprite.scale = Vector2.ONE

	arrow_primary.rotation = 0.0
	arrow_secondary.rotation = 0.0
	finger_sprite.rotation = 0.0
	drag_light_sprite.rotation = 0.0
	drag_light_sprite.modulate = Color.WHITE
	click_light_sprite.modulate = Color.WHITE

	match demo:
		"stunt_180":
			board_sprite.visible = true
			finger_sprite.visible = true
			drag_light_sprite.visible = true
		"stunt_boardslide":
			_set_rail_texture(_tex_rail_awesome)
			rail_layer.visible = true
			finger_sprite.visible = true
			drag_light_sprite.visible = true
		"stunt_manual":
			ground_layer.visible = true
			left_hand_sprite.visible = true
			tilt_arrow_sprite.visible = true
		"stunt_indy":
			left_hand_sprite.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
			arrow_primary.visible = true
			callout_hold_your_finger.visible = true
		"stunt_pop_shove":
			ground_layer.visible = true
			board_sprite.visible = true
			finger_sprite.visible = true
			drag_light_sprite.visible = true
		"stunt_helicopter":
			board_sprite.visible = true
			left_hand_sprite.visible = true
			tilt_arrow_sprite.visible = true
			heli_sprite.visible = true
			finger_sprite.visible = true
			drag_light_sprite.visible = true
		"stunt_superman":
			left_hand_sprite.visible = true
			tilt_arrow_sprite.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
		"stunt_head_dive":
			left_hand_sprite.visible = true
			tilt_arrow_sprite.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
		"move_lean":
			left_hand_sprite.visible = true
			tilt_arrow_sprite.visible = true
		"move_jump":
			ground_layer.visible = true
			finger_sprite.visible = true
			drag_light_sprite.visible = true
			arrow_primary.visible = true
			callout_single.texture = _tex_word_jump
			callout_single.visible = true
		"move_crouch":
			ground_layer.visible = true
			tunnel_bar.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
			callout_single.texture = _tex_word_crouch
			callout_single.visible = true
			callout_hold_wave.visible = true
		"rope_slide":
			rope_line.visible = true
			rope_line.points = PackedVector2Array([Vector2(0.0, 26.0), Vector2(172.0, 62.0)])
			finger_sprite.visible = true
			click_light_sprite.visible = true
			arrow_primary.visible = true
			callout_single.texture = _tex_word_hold
			callout_single.visible = true
			callout_hold_wave.visible = true
		"rope_jump":
			rope_line.visible = true
			rope_line.points = PackedVector2Array([Vector2(0.0, 44.0), Vector2(172.0, 58.0)])
			left_hand_sprite.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
			drag_light_sprite.visible = true
			callout_single.texture = _tex_word_jump
			callout_single.visible = true
		"move_grab":
			finger_sprite.visible = true
			click_light_sprite.visible = true
			arrow_primary.visible = true
			callout_hold_your_finger.visible = true
		"move_release_grab":
			ground_layer.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
			arrow_primary.visible = true
		"tarzan_swing":
			rope_line.visible = true
			finger_sprite.visible = true
			click_light_sprite.visible = true
			arrow_primary.visible = true
			callout_hold_wave.visible = true
		"fever_shield":
			sky_bg.color = Color(0.18, 0.56, 0.78, 1.0)
			ground_layer.visible = true
			shield_glow.visible = true
			arrow_primary.visible = true
		"tip_rail":
			_set_rail_texture(_tex_rail_specific)
			rail_layer.visible = true
			arrow_primary.visible = true
		"tip_flip":
			tilt_arrow_sprite.visible = true
		"tip_boost", "tip_slow", "tip_coins":
			ground_layer.visible = true
			arrow_primary.visible = true
		"tip_paths":
			arrow_primary.visible = true
			arrow_secondary.visible = true
		"tip_heli":
			heli_sprite.visible = true
			arrow_primary.visible = true


func _set_rail_texture(tex: Texture2D) -> void:
	if tex == null:
		return
	for tile: TextureRect in rail_tiles:
		tile.texture = tex


func _scroll_ground(t: float, speed: float) -> void:
	var offset: float = fmod(t * speed, 468.0)
	for i: int in range(ground_tiles.size()):
		var x: float = float(i) * 156.0 - offset
		if x <= -156.0:
			x += 468.0
		ground_tiles[i].position.x = x


func _scroll_rail(t: float, speed: float) -> void:
	var offset: float = fmod(t * speed, 64.0)
	for i: int in range(rail_tiles.size()):
		rail_tiles[i].position.x = float(i) * 64.0 - offset


func _animate_hold_wave(t: float) -> void:
	letter_h.position.y = sin(t * 7.5) * 4.5
	letter_o.position.y = 4.0 + sin(t * 7.5 - 0.9) * 4.5
	letter_ld.position.y = sin(t * 7.5 - 1.8) * 4.5


func _animate_click_pulse(t: float, center: Vector2, active: bool) -> void:
	if not active:
		click_light_sprite.modulate.a = 0.0
		return
	var p: float = fmod(t * 1.9, 1.0)
	click_light_sprite.position = center - Vector2(30.0, 30.0)
	click_light_sprite.scale = Vector2.ONE * lerpf(0.65, 1.32, p)
	click_light_sprite.modulate = Color(1.0, 0.96, 0.65, (1.0 - p) * 0.95)


func _animate_h_swipe(t: float, y_pos: float) -> void:
	var phase: float = fmod(t, 1.6)
	var swipe_p: float = clampf((phase - 0.25) / 0.65, 0.0, 1.0)
	var ease_p: float = 1.0 - pow(1.0 - swipe_p, 2.0)
	var tip_x: float = lerpf(82.0, 206.0, ease_p)
	var alpha: float = 1.0 if phase < 1.15 else clampf((1.45 - phase) / 0.30, 0.0, 1.0)
	finger_sprite.position = Vector2(tip_x - 92.0, y_pos - 16.0)
	finger_sprite.modulate.a = alpha
	drag_light_sprite.rotation = PI * 0.5
	drag_light_sprite.position = Vector2(lerpf(96.0, 182.0, ease_p) - 18.0, y_pos - 43.0)
	drag_light_sprite.scale = Vector2(0.85, 1.15)
	drag_light_sprite.modulate = Color(1.0, 0.96, 0.55, alpha * (0.35 + 0.65 * sin(swipe_p * PI)))


func _animate_v_swipe(t: float, x_pos: float, down_then_up: bool = false) -> void:
	var phase: float = fmod(t, 1.7)
	var tip_y: float = 160.0
	var trail_a: float = 0.0
	if down_then_up:
		if phase < 0.45:
			var p1: float = phase / 0.45
			tip_y = lerpf(104.0, 168.0, p1)
			trail_a = sin(p1 * PI)
		elif phase < 1.05:
			var p2: float = (phase - 0.45) / 0.60
			tip_y = lerpf(168.0, 72.0, p2)
			trail_a = sin(p2 * PI)
		else:
			tip_y = 72.0
	else:
		var p: float = clampf((phase - 0.25) / 0.65, 0.0, 1.0)
		tip_y = lerpf(166.0, 72.0, 1.0 - pow(1.0 - p, 2.0))
		trail_a = sin(p * PI)

	var alpha: float = 1.0 if phase < 1.25 else clampf((1.55 - phase) / 0.30, 0.0, 1.0)
	finger_sprite.position = Vector2(x_pos - 92.0, tip_y - 16.0)
	finger_sprite.modulate.a = alpha
	drag_light_sprite.rotation = 0.0
	drag_light_sprite.position = Vector2(x_pos - 18.0, tip_y - 26.0)
	drag_light_sprite.scale = Vector2(0.9, 1.1)
	drag_light_sprite.modulate = Color(1.0, 0.96, 0.55, alpha * clampf(trail_a, 0.15, 1.0))


func _update_demo_animation(t: float) -> void:
	match _current_demo:
		"stunt_180":
			# Authentic 180 spin cycle using 180Frame1..3, 180Back, 180BoardFrame1..3, BoardFull
			var cycle: float = fmod(t, 2.2)
			var bob_y: float = sin(t * 2.8) * 8.0
			rider_pivot.position = Vector2(31.0, 26.0 + bob_y)
			rider_sprite.position = Vector2(8.0, 0.0)
			rider_sprite.size = Vector2(72.0, 72.0)
			board_sprite.position = Vector2(8.0, 58.0)
			if cycle < 0.36:
				rider_sprite.texture = _tex_rider
				board_sprite.visible = false
			elif cycle < 0.60:
				rider_sprite.texture = _tex_180_riders[0]
				board_sprite.texture = _tex_180_boards[0]
				board_sprite.visible = true
			elif cycle < 0.84:
				rider_sprite.texture = _tex_180_riders[1]
				board_sprite.texture = _tex_180_boards[1]
				board_sprite.visible = true
			elif cycle < 1.08:
				rider_sprite.texture = _tex_180_riders[2]
				board_sprite.texture = _tex_180_boards[2]
				board_sprite.visible = true
			elif cycle < 1.56:
				rider_sprite.texture = _tex_180_back
				board_sprite.texture = _tex_board_full
				board_sprite.visible = true
			elif cycle < 1.78:
				rider_sprite.texture = _tex_180_riders[2]
				board_sprite.texture = _tex_180_boards[2]
				board_sprite.visible = true
			elif cycle < 2.00:
				rider_sprite.texture = _tex_180_riders[1]
				board_sprite.texture = _tex_180_boards[1]
				board_sprite.visible = true
			else:
				rider_sprite.texture = _tex_180_riders[0]
				board_sprite.texture = _tex_180_boards[0]
				board_sprite.visible = true
			_animate_h_swipe(t, 146.0)

		"stunt_boardslide":
			_scroll_rail(t, 125.0)
			var cycle: float = fmod(t, 2.4)
			var grind_vib: float = sin(t * 32.0) * 1.4
			rider_pivot.position = Vector2(31.0, 36.0 + grind_vib)
			board_sprite.position = Vector2(8.0, 58.0)
			if cycle < 0.45:
				rider_sprite.texture = _tex_rider_crouch
				board_sprite.visible = false
			elif cycle < 0.62:
				rider_sprite.texture = _tex_180_riders[0]
				board_sprite.texture = _tex_180_boards[0]
				board_sprite.visible = true
			elif cycle < 0.78:
				rider_sprite.texture = _tex_180_riders[1]
				board_sprite.texture = _tex_180_boards[1]
				board_sprite.visible = true
			elif cycle < 2.05:
				rider_sprite.texture = _tex_rider_5050
				board_sprite.visible = false
			else:
				rider_sprite.texture = _tex_180_riders[2]
				board_sprite.texture = _tex_180_boards[2]
				board_sprite.visible = true
			_animate_h_swipe(t, 148.0)

		"stunt_manual":
			_scroll_ground(t, 110.0)
			var sway: float = sin(t * 2.1)
			device_pivot.rotation = deg_to_rad(sway * 13.0)
			tilt_arrow_sprite.rotation = deg_to_rad(sway * 10.0)
			tilt_arrow_sprite.modulate.a = 0.72 + 0.25 * absf(sway)
			rider_pivot.position = Vector2(31.0, 34.0 - absf(sway) * 5.0)
			rider_pivot.rotation = deg_to_rad(-sway * 22.0)
			rider_sprite.texture = _tex_rider

		"stunt_indy":
			var cycle: float = fmod(t, 2.0)
			var arc_y: float = -sin(clampf(cycle / 1.8, 0.0, 1.0) * PI) * 20.0
			rider_pivot.position = Vector2(31.0, 36.0 + arc_y)
			var holding: bool = cycle >= 0.35 and cycle <= 1.55
			rider_sprite.texture = _tex_rider_crouch if holding else _tex_rider
			board_sprite.visible = false
			var pop: float = 1.0 + sin(t * 6.0) * 0.05
			callout_hold_your_finger.scale = Vector2(pop, pop)
			var tap_pt: Vector2 = Vector2(184.0, 134.0)
			finger_sprite.position = tap_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if holding else 14.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, tap_pt, holding)
			arrow_primary.position = Vector2(102.0, 120.0 + sin(t * 6.5) * 4.0)
			arrow_primary.rotation = 0.0

		"stunt_pop_shove":
			_scroll_ground(t, 105.0)
			var cycle: float = fmod(t, 2.0)
			var air: float = 0.0
			if cycle >= 0.35 and cycle <= 1.55:
				var p: float = (cycle - 0.35) / 1.20
				air = sin(p * PI)
				rider_sprite.texture = _tex_180_riders[0]
				board_sprite.visible = true
				var frame_i: int = int(p * 6.0) % 3
				board_sprite.texture = _tex_180_boards[frame_i] if p < 0.85 else _tex_board_full
				board_sprite.position = Vector2(8.0, 64.0 + sin(p * PI) * 8.0)
				board_sprite.rotation = deg_to_rad(sin(p * TAU) * 12.0)
			else:
				rider_sprite.texture = _tex_rider_crouch if cycle < 0.35 else _tex_rider
				board_sprite.visible = false
			rider_pivot.position = Vector2(31.0, 34.0 - air * 28.0)
			_animate_v_swipe(t, 194.0, true)

		"stunt_helicopter":
			var cycle: float = fmod(t, 2.4)
			var tilt_deg: float = lerpf(0.0, 180.0, clampf(cycle / 0.55, 0.0, 1.0)) if cycle < 1.95 else lerpf(180.0, 360.0, (cycle - 1.95) / 0.45)
			device_pivot.rotation = deg_to_rad(sin(t * 2.2) * 13.0)
			tilt_arrow_sprite.rotation = t * 1.4
			tilt_arrow_sprite.modulate.a = 0.72
			heli_sprite.position = Vector2(28.0 + sin(t * 2.5) * 7.0, 6.0 + cos(t * 5.0) * 3.0)
			heli_sprite.rotation = deg_to_rad(sin(t * 2.5) * 4.0)
			rider_pivot.position = Vector2(31.0, 44.0 + sin(t * 4.0) * 4.0)
			rider_pivot.rotation = deg_to_rad(tilt_deg)
			var spin_idx: int = int(t * 9.0) % 4
			if spin_idx < 3:
				rider_sprite.texture = _tex_180_riders[spin_idx]
				board_sprite.texture = _tex_180_boards[spin_idx]
			else:
				rider_sprite.texture = _tex_180_back
				board_sprite.texture = _tex_board_full
			_animate_h_swipe(t, 148.0)

		"stunt_superman":
			var cycle: float = fmod(t, 2.2)
			var active: bool = cycle >= 0.45 and cycle <= 1.75
			var tilt_a: float = 18.0 if active else lerpf(0.0, 18.0, clampf(cycle / 0.45, 0.0, 1.0))
			device_pivot.rotation = deg_to_rad(tilt_a * 0.65)
			tilt_arrow_sprite.rotation = deg_to_rad(tilt_a * 0.5)
			tilt_arrow_sprite.modulate.a = 0.78
			rider_pivot.position = Vector2(31.0, 30.0 + sin(t * 3.5) * 5.0)
			rider_pivot.rotation = deg_to_rad(68.0 if active else 25.0)
			rider_sprite.texture = _tex_rider_rope if active else _tex_rider
			var tap_pt: Vector2 = Vector2(184.0, 138.0)
			finger_sprite.position = tap_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if active else 14.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, tap_pt, active)

		"stunt_head_dive":
			var cycle: float = fmod(t, 2.2)
			var active: bool = cycle >= 0.50 and cycle <= 1.75
			var rot_deg: float = 180.0 if active else lerpf(0.0, 180.0, clampf(cycle / 0.50, 0.0, 1.0))
			device_pivot.rotation = deg_to_rad(sin(t * 2.6) * 12.0)
			tilt_arrow_sprite.rotation = deg_to_rad(rot_deg * 0.35)
			tilt_arrow_sprite.modulate.a = 0.78
			rider_pivot.position = Vector2(31.0, 30.0 + (sin(t * 14.0) * 3.0 if active else 0.0))
			rider_pivot.rotation = deg_to_rad(rot_deg)
			rider_sprite.texture = _tex_rider_rope if active else _tex_rider
			var tap_pt: Vector2 = Vector2(184.0, 138.0)
			finger_sprite.position = tap_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if active else 14.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, tap_pt, active)

		"move_lean":
			var sway: float = sin(t * 2.5)
			device_pivot.rotation = deg_to_rad(sway * 16.0)
			tilt_arrow_sprite.rotation = deg_to_rad(sway * 14.0)
			tilt_arrow_sprite.modulate.a = 0.75 + 0.25 * absf(sway)
			rider_pivot.position = Vector2(31.0, 28.0 + cos(t * 2.5) * 5.0)
			rider_pivot.rotation = deg_to_rad(sway * 44.0)
			rider_sprite.texture = _tex_rider

		"move_jump":
			_scroll_ground(t, 120.0)
			var cycle: float = fmod(t, 1.7)
			if cycle < 0.30:
				rider_sprite.texture = _tex_rider_crouch
				rider_pivot.position = Vector2(31.0, 38.0)
			elif cycle < 1.25:
				var p: float = (cycle - 0.30) / 0.95
				rider_sprite.texture = _tex_rider
				rider_pivot.position = Vector2(31.0, 34.0 - sin(p * PI) * 34.0)
				rider_pivot.rotation = deg_to_rad(-sin(p * PI) * 14.0)
			else:
				rider_sprite.texture = _tex_rider
				rider_pivot.position = Vector2(31.0, 34.0)
				rider_pivot.rotation = 0.0
			callout_single.position.y = 6.0 + sin(t * 6.5) * 3.0
			arrow_primary.position = Vector2(36.0, 110.0 + sin(t * 7.0) * 5.0)
			arrow_primary.rotation = deg_to_rad(-90.0)
			_animate_v_swipe(t, 194.0, false)

		"move_crouch":
			_scroll_ground(t, 130.0)
			var cycle: float = fmod(t, 2.0)
			var crouched: bool = cycle >= 0.35 and cycle <= 1.55
			rider_sprite.texture = _tex_rider_crouch if crouched else _tex_rider
			rider_pivot.position = Vector2(31.0, 40.0 if crouched else 32.0)
			var hold_pt: Vector2 = Vector2(186.0, 138.0)
			finger_sprite.position = hold_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if crouched else 14.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, hold_pt, crouched)
			callout_single.position.y = 6.0 + sin(t * 5.5) * 2.5
			_animate_hold_wave(t)

		"rope_slide":
			var cycle: float = fmod(t, 2.2)
			var p: float = clampf(cycle / 1.9, 0.0, 1.0)
			var holding: bool = p >= 0.12 and p <= 0.88
			rider_sprite.texture = _tex_rider_rope if holding else _tex_rider
			var rx: float = lerpf(4.0, 62.0, p)
			var ry: float = lerpf(20.0, 48.0, p) + (0.0 if holding else 14.0)
			rider_pivot.position = Vector2(rx, ry)
			var hold_pt: Vector2 = Vector2(184.0, 140.0)
			finger_sprite.position = hold_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if holding else 12.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, hold_pt, holding)
			arrow_primary.position = Vector2(36.0 + sin(t * 6.0) * 4.0, 126.0)
			_animate_hold_wave(t)

		"rope_jump":
			var cycle: float = fmod(t, 2.0)
			var p: float = cycle / 2.0
			if p < 0.45:
				var rp: float = p / 0.45
				rider_sprite.texture = _tex_rider_rope
				rider_pivot.position = Vector2(lerpf(6.0, 36.0, rp), lerpf(36.0, 42.0, rp))
			else:
				var jp: float = (p - 0.45) / 0.55
				rider_sprite.texture = _tex_rider
				rider_pivot.position = Vector2(lerpf(36.0, 62.0, jp), 42.0 - sin(jp * PI) * 34.0)
			_animate_click_pulse(t, Vector2(68.0, 134.0), true)
			_animate_v_swipe(t, 194.0, false)
			callout_single.position.y = 6.0 + sin(t * 6.0) * 3.0

		"move_grab":
			var cycle: float = fmod(t, 2.0)
			var holding: bool = cycle >= 0.35 and cycle <= 1.55
			rider_sprite.texture = _tex_rider_crouch if holding else _tex_rider
			rider_pivot.position = Vector2(31.0, 28.0 + sin(t * 3.2) * 10.0)
			rider_pivot.rotation = deg_to_rad(sin(t * 3.2) * 14.0)
			var hold_pt: Vector2 = Vector2(186.0, 136.0)
			finger_sprite.position = hold_pt - Vector2(92.0, 16.0) + Vector2(0.0, 0.0 if holding else 14.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, hold_pt, holding)
			arrow_primary.position = Vector2(102.0, 122.0 + sin(t * 6.5) * 4.0)

		"move_release_grab":
			_scroll_ground(t, 105.0)
			var cycle: float = fmod(t, 2.0)
			var released: bool = cycle >= 0.95
			rider_sprite.texture = _tex_rider if released else _tex_rider_crouch
			var fall_y: float = lerpf(4.0, 34.0, clampf(cycle / 1.45, 0.0, 1.0))
			rider_pivot.position = Vector2(31.0, fall_y)
			var tap_pt: Vector2 = Vector2(184.0, 134.0)
			var lift_off: float = lerpf(0.0, 24.0, clampf((cycle - 0.95) / 0.35, 0.0, 1.0)) if released else 0.0
			finger_sprite.position = tap_pt - Vector2(92.0, 16.0) + Vector2(lift_off * 0.5, lift_off)
			finger_sprite.modulate.a = 1.0 if not released else 0.65
			_animate_click_pulse(t, tap_pt, not released)
			arrow_primary.position = Vector2(170.0, 62.0 + sin(t * 7.0) * 4.0)
			arrow_primary.rotation = deg_to_rad(-90.0)

		"tarzan_swing":
			var ang: float = sin(t * 2.6) * 0.55
			var anchor: Vector2 = Vector2(74.0, 4.0)
			var rope_len: float = 66.0
			var hand_pos: Vector2 = anchor + Vector2(sin(ang) * rope_len, cos(ang) * rope_len)
			rope_line.points = PackedVector2Array([anchor, hand_pos])
			rider_sprite.texture = _tex_rider_rope
			rider_pivot.position = hand_pos - Vector2(44.0, 14.0)
			rider_pivot.rotation = -ang * 0.75
			var hold_pt: Vector2 = Vector2(186.0, 138.0)
			finger_sprite.position = hold_pt - Vector2(92.0, 16.0)
			finger_sprite.modulate.a = 1.0
			_animate_click_pulse(t, hold_pt, true)
			arrow_primary.position = Vector2(36.0 + sin(t * 5.5) * 4.0, 128.0)
			_animate_hold_wave(t)

		"fever_shield":
			_scroll_ground(t, 145.0)
			rider_sprite.texture = _tex_rider_crouch if _current_type == 25 else _tex_rider
			rider_pivot.position = Vector2(31.0, 34.0 + sin(t * 9.0) * 2.5)
			rider_sprite.modulate = Color(0.84, 0.98, 1.0, 1.0)
			var pulse: float = 0.94 + sin(t * 7.5) * 0.14
			shield_glow.scale = Vector2(pulse, pulse)
			shield_glow.position = Vector2(20.0, 22.0 + sin(t * 9.0) * 2.5)
			shield_glow.modulate = Color(0.28, 0.95, 1.0, 0.65 + 0.3 * sin(t * 7.5))
			arrow_primary.position = Vector2(36.0 + sin(t * 6.0) * 5.0, 48.0)

		"tip_rail":
			_scroll_rail(t, 120.0)
			rider_sprite.texture = _tex_rider
			rider_pivot.position = Vector2(31.0, 34.0 + sin(t * 28.0) * 1.4)
			arrow_primary.position = Vector2(36.0 + sin(t * 6.0) * 5.0, 124.0)

		"tip_flip":
			rider_sprite.texture = _tex_rider
			rider_pivot.position = Vector2(31.0, 28.0 + sin(t * 3.0) * 6.0)
			rider_pivot.rotation = -t * 3.4
			tilt_arrow_sprite.rotation = -t * 1.8
			tilt_arrow_sprite.modulate.a = 0.78

		"tip_boost":
			_scroll_ground(t, 210.0)
			rider_sprite.texture = _tex_rider_crouch
			rider_pivot.position = Vector2(31.0 + sin(t * 8.0) * 4.0, 36.0)
			arrow_primary.position = Vector2(182.0 + sin(t * 10.0) * 8.0, 96.0)

		"tip_slow":
			_scroll_ground(t, 55.0)
			rider_sprite.texture = _tex_rider
			var hop: float = maxf(0.0, sin(t * 3.0))
			rider_pivot.position = Vector2(31.0, 34.0 - hop * 20.0)
			arrow_primary.position = Vector2(182.0, 80.0 - hop * 12.0)
			arrow_primary.rotation = deg_to_rad(-45.0)

		"tip_paths":
			rider_sprite.texture = _tex_rider
			rider_pivot.position = Vector2(22.0, 30.0 + sin(t * 4.0) * 5.0)
			var p: float = sin(t * 6.0) * 6.0
			arrow_primary.position = Vector2(182.0 + p, 64.0 - p * 0.4)
			arrow_primary.rotation = deg_to_rad(-28.0)
			arrow_secondary.position = Vector2(182.0 - p, 124.0 - p * 0.4)
			arrow_secondary.rotation = deg_to_rad(28.0)

		"tip_heli":
			heli_sprite.position = Vector2(28.0 + sin(t * 2.5) * 6.0, 8.0 + cos(t * 6.0) * 3.0)
			var drop_p: float = fmod(t, 2.0) / 2.0
			rider_sprite.texture = _tex_rider
			rider_pivot.position = Vector2(31.0, lerpf(28.0, 72.0, drop_p))
			arrow_primary.position = Vector2(184.0, 96.0 + sin(t * 7.0) * 6.0)
			arrow_primary.rotation = deg_to_rad(90.0)

		_:
			# tip_coins & graceful default
			_scroll_ground(t, 115.0)
			rider_sprite.texture = _tex_rider
			rider_pivot.position = Vector2(31.0, 34.0 - absf(sin(t * 3.2)) * 16.0)
			arrow_primary.position = Vector2(182.0 + sin(t * 6.0) * 5.0, 92.0)
