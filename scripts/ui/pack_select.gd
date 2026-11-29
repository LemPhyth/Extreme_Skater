extends Control

const ConfirmPopupScript := preload("res://scripts/ui/confirm_popup.gd")

const CARD_WIDTH := 656.0
const CARD_STRIDE := 710.0
const DRAG_CLICK_THRESHOLD := 14.0
const WHEEL_COOLDOWN := 0.12

@onready var track: Control = $CarouselViewport/CarouselTrack
@onready var back_btn: TextureButton = $BottomLeftPost/BackButton
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var coins_label: Label = $CoinsBadge/CoinsLabel
@onready var confirm_popup: ConfirmPopupScript = $ConfirmPopup
@onready var pack_cards: Array[Control] = [
	$CarouselViewport/CarouselTrack/PackCard0,
	$CarouselViewport/CarouselTrack/PackCard1,
	$CarouselViewport/CarouselTrack/PackCard2,
	$CarouselViewport/CarouselTrack/PackCard3,
]
@onready var dots: Array[Button] = [
	$DotsRow/Dot0,
	$DotsRow/Dot1,
	$DotsRow/Dot2,
	$DotsRow/Dot3,
]

var _active_idx: int = 0
var _slide_tween: Tween = null
var _is_dragging: bool = false
var _drag_start_x: float = 0.0
var _track_start_x: float = 0.0
var _drag_total_dx: float = 0.0
var _suppress_click: bool = false
var _wheel_cd: float = 0.0


func _ready() -> void:
	SoundManager.play_music("MenusMusic")
	back_btn.pressed.connect(_on_back)
	prev_arrow.pressed.connect(func(): focus_pack(_active_idx - 1))
	next_arrow.pressed.connect(func(): focus_pack(_active_idx + 1))
	coins_label.text = str(GameState.coins)

	for btn: TextureButton in [back_btn, prev_arrow, next_arrow]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	for i in range(mini(pack_cards.size(), GameState.packs.size())):
		var card := pack_cards[i]
		card.pivot_offset = Vector2(CARD_WIDTH * 0.5, 254.0)
		var pack: Dictionary = GameState.packs[i]
		var stats := GameState.get_pack_star_stats(i)
		var is_coming := bool(pack.get("is_coming", false))
		var title_lbl: Label = card.get_node("Title")
		var stats_lbl: Label = card.get_node("Stats")
		var lock_overlay: TextureRect = card.get_node("LockOverlay")
		var click_btn: Button = card.get_node("ClickArea")

		title_lbl.text = str(pack.get("world_name", "")).to_upper()
		lock_overlay.visible = is_coming
		if is_coming:
			stats_lbl.text = "COMING SOON"
		else:
			stats_lbl.text = "★ %d / %d   |   %d / %d LEVELS" % [
				stats["earned"], stats["total"], stats["completed"], stats["levels"]
			]

		var idx := i
		click_btn.pressed.connect(func(): _on_card_clicked(idx))
		dots[i].pressed.connect(func(): focus_pack(idx))

	_active_idx = clampi(GameState.current_pack_index, 0, pack_cards.size() - 1)
	focus_pack(_active_idx, true)
	_update_coverflow_visuals()


func _process(delta: float) -> void:
	if _wheel_cd > 0.0:
		_wheel_cd = maxf(0.0, _wheel_cd - delta)
	if _is_dragging or (_slide_tween != null and _slide_tween.is_valid()):
		_update_coverflow_visuals()


func _center_x() -> float:
	return (1280.0 - CARD_WIDTH) * 0.5


func _update_coverflow_visuals() -> void:
	var viewport_center := 640.0
	for i in range(pack_cards.size()):
		var card := pack_cards[i]
		var card_center_x := track.position.x + card.position.x + CARD_WIDTH * 0.5
		var dist := clampf(absf(card_center_x - viewport_center) / CARD_STRIDE, 0.0, 1.4)
		var t := clampf(dist, 0.0, 1.0)
		var sc := lerpf(1.03, 0.85, t)
		card.scale = Vector2(sc, sc)
		card.modulate = Color(
			lerpf(1.0, 0.66, t),
			lerpf(1.0, 0.62, t),
			lerpf(1.0, 0.58, t),
			lerpf(1.0, 0.86, t)
		)
		card.z_index = 5 if dist < 0.45 else 1


func _on_card_clicked(idx: int) -> void:
	if confirm_popup.is_open():
		return
	if _suppress_click:
		_suppress_click = false
		return
	if idx != _active_idx:
		focus_pack(idx)
		return
	if idx >= GameState.packs.size():
		return
	var pack: Dictionary = GameState.packs[idx]
	if bool(pack.get("is_coming", false)):
		SoundManager.play_click()
		confirm_popup.open_locked_level(true)
		return
	_select_pack(idx)


func focus_pack(idx: int, instant: bool = false) -> void:
	var clamped := clampi(idx, 0, pack_cards.size() - 1)
	if not instant and clamped != _active_idx:
		SoundManager.play_click()
	_active_idx = clamped

	var target_x := _center_x() - float(_active_idx) * CARD_STRIDE
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if instant:
		track.position.x = target_x
		_update_coverflow_visuals()
	else:
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(track, "position:x", target_x, 0.28)
		_slide_tween.finished.connect(_update_coverflow_visuals)

	prev_arrow.visible = _active_idx > 0
	next_arrow.visible = _active_idx < pack_cards.size() - 1
	for i in range(dots.size()):
		dots[i].modulate = Color(1.0, 0.94, 0.42) if i == _active_idx else Color(0.84, 0.78, 0.72)


func _select_pack(pack_idx: int) -> void:
	SoundManager.play_click()
	GameState.current_pack_index = pack_idx
	GameState.current_level_index = 0
	get_tree().change_scene_to_file("res://scenes/ui/LevelSelect.tscn")


func _input(event: InputEvent) -> void:
	if confirm_popup.is_open():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT):
			if _wheel_cd <= 0.0:
				_wheel_cd = WHEEL_COOLDOWN
				focus_pack(_active_idx - 1)
			return
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT):
			if _wheel_cd <= 0.0:
				_wheel_cd = WHEEL_COOLDOWN
				focus_pack(_active_idx + 1)
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.position.y >= 20.0 and mb.position.y <= 560.0 and mb.position.x >= 76.0 and mb.position.x <= 1204.0:
					_is_dragging = true
					_drag_start_x = mb.position.x
					_track_start_x = track.position.x
					_drag_total_dx = 0.0
					_suppress_click = false
					if _slide_tween != null and _slide_tween.is_valid():
						_slide_tween.kill()
			elif _is_dragging:
				_is_dragging = false
				var dx := mb.position.x - _drag_start_x
				if absf(_drag_total_dx) > DRAG_CLICK_THRESHOLD:
					_suppress_click = true
					var min_x := _center_x() - float(pack_cards.size() - 1) * CARD_STRIDE
					var max_x := _center_x()
					var cur_idx_f := (_center_x() - clampf(track.position.x, min_x, max_x)) / CARD_STRIDE
					var target := int(round(cur_idx_f))
					if target == _active_idx and absf(dx) > 62.0:
						target = _active_idx + (-1 if dx > 0.0 else 1)
					focus_pack(target)
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _drag_start_x
		_drag_total_dx = maxf(_drag_total_dx, absf(dx))
		var raw_x := _track_start_x + dx
		var min_x := _center_x() - float(pack_cards.size() - 1) * CARD_STRIDE
		var max_x := _center_x()
		if raw_x > max_x:
			raw_x = max_x + (raw_x - max_x) * 0.35
		elif raw_x < min_x:
			raw_x = min_x + (raw_x - min_x) * 0.35
		track.position.x = raw_x
		_update_coverflow_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if confirm_popup.is_open():
		return
	if event.is_action_pressed("ui_left"):
		focus_pack(_active_idx - 1)
	elif event.is_action_pressed("ui_right"):
		focus_pack(_active_idx + 1)
	elif event.is_action_pressed("ui_accept"):
		_on_card_clicked(_active_idx)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_back()


func _on_back() -> void:
	if confirm_popup.is_open():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
