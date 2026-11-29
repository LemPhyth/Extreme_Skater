extends Control

const ConfirmPopupScript := preload("res://scripts/ui/confirm_popup.gd")
const LoadingOverlayScript := preload("res://scripts/ui/loading_overlay.gd")
const LEVEL_CARD_SCENE: PackedScene = preload("res://scenes/ui/LevelCard.tscn")
const CARD_WIDTH := 660.0
const CARD_STRIDE := 714.0
const DRAG_CLICK_THRESHOLD := 14.0
const WHEEL_COOLDOWN := 0.12

@onready var track: Control = $CarouselViewport/CarouselTrack
@onready var back_btn: TextureButton = $BottomLeftPost/BackButton
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var jump_back_btn: Button = $NavBar/JumpBackBtn
@onready var jump_fwd_btn: Button = $NavBar/JumpFwdBtn
@onready var world_status_label: Label = $NavBar/WorldStatusLabel
@onready var play_hint: Label = $PlayHint
@onready var coins_label: Label = $CoinsBadge/CoinsLabel
@onready var confirm_popup: ConfirmPopupScript = $ConfirmPopup
@onready var loading_overlay: LoadingOverlayScript = $LoadingOverlay

var _pack: Dictionary = {}
var _levels: Array = []
var _cards: Array[Control] = []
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
	prev_arrow.pressed.connect(func(): focus_level(_active_idx - 1))
	next_arrow.pressed.connect(func(): focus_level(_active_idx + 1))
	jump_back_btn.pressed.connect(func(): focus_level(_active_idx - 5))
	jump_fwd_btn.pressed.connect(func(): focus_level(_active_idx + 5))
	coins_label.text = str(GameState.coins)

	for btn: TextureButton in [back_btn, prev_arrow, next_arrow]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	_pack = GameState.get_current_pack()
	_levels = _pack.get("levels", [])
	_build_cards()

	var start_idx := clampi(GameState.current_level_index, 0, maxi(0, _levels.size() - 1))
	focus_level(start_idx, true)
	_update_coverflow_visuals()


func _process(delta: float) -> void:
	if _wheel_cd > 0.0:
		_wheel_cd = maxf(0.0, _wheel_cd - delta)
	if _is_dragging or (_slide_tween != null and _slide_tween.is_valid()):
		_update_coverflow_visuals()


func _center_x() -> float:
	return (1280.0 - CARD_WIDTH) * 0.5


func _build_cards() -> void:
	for c in track.get_children():
		c.queue_free()
	_cards.clear()

	track.custom_minimum_size.x = maxf(1280.0, float(_levels.size()) * CARD_STRIDE + 600.0)
	for i in range(_levels.size()):
		var lv: Dictionary = _levels[i]
		var card: Control = LEVEL_CARD_SCENE.instantiate() as Control
		card.position = Vector2(float(i) * CARD_STRIDE, 0.0)
		card.pivot_offset = Vector2(CARD_WIDTH * 0.5, 254.0)
		_populate_card(card, i, lv)
		var idx := i
		var click_btn: Button = card.get_node("ClickArea")
		click_btn.pressed.connect(func(): _on_card_clicked(idx))
		track.add_child(card)
		_cards.append(card)


func _update_coverflow_visuals() -> void:
	var viewport_center := 640.0
	for i in range(_cards.size()):
		var card := _cards[i]
		var card_center_x := track.position.x + card.position.x + CARD_WIDTH * 0.5
		var dist := clampf(absf(card_center_x - viewport_center) / CARD_STRIDE, 0.0, 1.5)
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


func _populate_card(card: Control, idx: int, lv: Dictionary) -> void:
	var unlocked := GameState.is_level_unlocked(GameState.current_pack_index, idx)
	var prog := GameState.get_level_progress(lv["id"])
	var missions: Array = lv.get("missions", ["", "", ""])
	var done_arr: Array = prog.get("missions", [false, false, false])
	var collected: Array = prog.get("collected_tokens", [])
	var best_score := int(prog.get("best_score", 0))

	card.get_node("NumberLabel").text = "%02d" % (idx + 1)
	card.get_node("NameLabel").text = str(lv.get("name", "LEVEL")).to_upper()
	card.get_node("ScoreValue").text = str(best_score)

	var stars := 0
	for m in done_arr:
		if bool(m):
			stars += 1
	card.get_node("StatsRight/TokensLabel").text = "%d  (★%d/3)" % [collected.size(), stars]

	for r in range(3):
		var row: HBoxContainer = card.get_node("MissionsBox/Row%d" % r)
		var chk: TextureRect = row.get_node("Check")
		var txt: Label = row.get_node("Text")
		var desc: String = str(missions[r]) if r < missions.size() else ""
		var done: bool = r < done_arr.size() and bool(done_arr[r])
		if desc == "":
			row.visible = false
		else:
			row.visible = true
			chk.visible = done
			txt.text = desc if done else ("- " + desc)
			txt.modulate = Color(0.76, 1.0, 0.56) if done else Color(1, 0.98, 0.94)

	var lock_overlay: TextureRect = card.get_node("LockOverlay")
	lock_overlay.visible = not unlocked
	card.get_node("DarkRecess").visible = unlocked
	card.get_node("MissionsBox").visible = unlocked
	card.get_node("ScoreHeader").visible = unlocked
	card.get_node("ScoreValue").visible = unlocked
	card.get_node("StatsRight").visible = unlocked


func _on_card_clicked(idx: int) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	if _suppress_click:
		_suppress_click = false
		return
	if idx != _active_idx:
		focus_level(idx)
		return
	if not GameState.is_level_unlocked(GameState.current_pack_index, idx):
		SoundManager.play_click()
		confirm_popup.open_locked_level(false)
		return
	_start_level(idx)


func focus_level(idx: int, instant: bool = false) -> void:
	if _levels.is_empty():
		return
	var clamped := clampi(idx, 0, _levels.size() - 1)
	if not instant and clamped != _active_idx:
		SoundManager.play_click()
	_active_idx = clamped
	GameState.current_level_index = clamped

	var target_x := _center_x() - float(_active_idx) * CARD_STRIDE
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if instant:
		track.position.x = target_x
		_update_coverflow_visuals()
	else:
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(track, "position:x", target_x, 0.26)
		_slide_tween.finished.connect(_update_coverflow_visuals)

	var world_name := str(_pack.get("world_name", "LEVELS")).to_upper()
	world_status_label.text = "%s  ·  %02d / %02d" % [world_name, _active_idx + 1, _levels.size()]
	var unlocked := GameState.is_level_unlocked(GameState.current_pack_index, _active_idx)
	play_hint.text = "DRAG / SCROLL TO BROWSE  ·  CLICK CENTER CARD TO SKATE" if unlocked else "LEVEL LOCKED  ·  COMPLETE PREVIOUS LEVEL TO UNLOCK"

	prev_arrow.visible = _active_idx > 0
	next_arrow.visible = _active_idx < _levels.size() - 1
	jump_back_btn.disabled = _active_idx <= 0
	jump_fwd_btn.disabled = _active_idx >= _levels.size() - 1


func _start_level(idx: int) -> void:
	if loading_overlay.is_loading():
		return
	SoundManager.play_click()
	GameState.current_level_index = idx
	var world_name := str(_pack.get("world_name", "SKATE")).to_upper()
	var lv_name := ""
	if idx >= 0 and idx < _levels.size():
		lv_name = str(_levels[idx].get("name", "LEVEL")).to_upper()
	loading_overlay.transition_to_scene("res://scenes/main/GameRoot.tscn", "%s · %02d" % [world_name, idx + 1], lv_name)


func _input(event: InputEvent) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading() or _levels.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT):
			if _wheel_cd <= 0.0:
				_wheel_cd = WHEEL_COOLDOWN
				focus_level(_active_idx - 1)
			return
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT):
			if _wheel_cd <= 0.0:
				_wheel_cd = WHEEL_COOLDOWN
				focus_level(_active_idx + 1)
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
					var min_x := _center_x() - float(_levels.size() - 1) * CARD_STRIDE
					var max_x := _center_x()
					var cur_idx_f := (_center_x() - clampf(track.position.x, min_x, max_x)) / CARD_STRIDE
					var target := int(round(cur_idx_f))
					if target == _active_idx and absf(dx) > 62.0:
						target = _active_idx + (-1 if dx > 0.0 else 1)
					focus_level(target)
	elif event is InputEventMouseMotion and _is_dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - _drag_start_x
		_drag_total_dx = maxf(_drag_total_dx, absf(dx))
		var raw_x := _track_start_x + dx
		var min_x := _center_x() - float(_levels.size() - 1) * CARD_STRIDE
		var max_x := _center_x()
		if raw_x > max_x:
			raw_x = max_x + (raw_x - max_x) * 0.35
		elif raw_x < min_x:
			raw_x = min_x + (raw_x - min_x) * 0.35
		track.position.x = raw_x
		_update_coverflow_visuals()


func _unhandled_input(event: InputEvent) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	if event.is_action_pressed("ui_left"):
		focus_level(_active_idx - 1)
	elif event.is_action_pressed("ui_right"):
		focus_level(_active_idx + 1)
	elif event.is_action_pressed("ui_accept"):
		_on_card_clicked(_active_idx)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_back()


func _on_back() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/PackSelect.tscn")
