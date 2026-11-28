extends Control

const LEVEL_CARD_SCENE: PackedScene = preload("res://scenes/ui/LevelCard.tscn")
const CARD_WIDTH := 660.0
const CARD_STRIDE := 714.0

@onready var track: Control = $CarouselViewport/CarouselTrack
@onready var back_btn: TextureButton = $BottomLeftPost/BackButton
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var jump_back_btn: Button = $NavBar/JumpBackBtn
@onready var jump_fwd_btn: Button = $NavBar/JumpFwdBtn
@onready var world_status_label: Label = $NavBar/WorldStatusLabel
@onready var play_hint: Label = $PlayHint
@onready var coins_label: Label = $CoinsBadge/CoinsLabel

var _pack: Dictionary = {}
var _levels: Array = []
var _cards: Array[Control] = []
var _active_idx: int = 0
var _slide_tween: Tween = null


func _ready() -> void:
	SoundManager.play_music("MenusMusic")
	back_btn.pressed.connect(_on_back)
	prev_arrow.pressed.connect(func(): focus_level(_active_idx - 1))
	next_arrow.pressed.connect(func(): focus_level(_active_idx + 1))
	jump_back_btn.pressed.connect(func(): focus_level(_active_idx - 5))
	jump_fwd_btn.pressed.connect(func(): focus_level(_active_idx + 5))
	coins_label.text = str(GameState.coins)

	for btn in [back_btn, prev_arrow, next_arrow]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	_pack = GameState.get_current_pack()
	_levels = _pack.get("levels", [])
	_build_cards()

	var start_idx := clampi(GameState.current_level_index, 0, maxi(0, _levels.size() - 1))
	focus_level(start_idx, true)


func _build_cards() -> void:
	for c in track.get_children():
		c.queue_free()
	_cards.clear()

	track.custom_minimum_size.x = maxf(1280.0, float(_levels.size()) * CARD_STRIDE + 600.0)
	for i in range(_levels.size()):
		var lv: Dictionary = _levels[i]
		var card: Control = LEVEL_CARD_SCENE.instantiate() as Control
		card.position = Vector2(float(i) * CARD_STRIDE, 0.0)
		_populate_card(card, i, lv)
		var idx := i
		var click_btn: Button = card.get_node("ClickArea")
		click_btn.pressed.connect(func(): _on_card_clicked(idx))
		track.add_child(card)
		_cards.append(card)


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
	if idx != _active_idx:
		focus_level(idx)
		return
	if not GameState.is_level_unlocked(GameState.current_pack_index, idx):
		SoundManager.play_click()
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

	var center_x := (1280.0 - CARD_WIDTH) * 0.5
	var target_x := center_x - float(_active_idx) * CARD_STRIDE
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if instant:
		track.position.x = target_x
	else:
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(track, "position:x", target_x, 0.26)

	var world_name := str(_pack.get("world_name", "LEVELS")).to_upper()
	world_status_label.text = "%s  ·  %02d / %02d" % [world_name, _active_idx + 1, _levels.size()]
	var unlocked := GameState.is_level_unlocked(GameState.current_pack_index, _active_idx)
	play_hint.text = "CLICK CENTER CARD OR PRESS ENTER TO SKATE" if unlocked else "COMPLETE PREVIOUS LEVEL (OR ENABLE UNLOCK ALL IN OPTIONS)"

	prev_arrow.visible = _active_idx > 0
	next_arrow.visible = _active_idx < _levels.size() - 1
	jump_back_btn.disabled = _active_idx <= 0
	jump_fwd_btn.disabled = _active_idx >= _levels.size() - 1


func _start_level(idx: int) -> void:
	SoundManager.play_click()
	GameState.current_level_index = idx
	get_tree().change_scene_to_file("res://scenes/main/GameRoot.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		focus_level(_active_idx - 1)
	elif event.is_action_pressed("ui_right"):
		focus_level(_active_idx + 1)
	elif event.is_action_pressed("ui_accept"):
		_on_card_clicked(_active_idx)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_back()


func _on_back() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/PackSelect.tscn")
