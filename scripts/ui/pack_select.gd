extends Control

const CARD_WIDTH := 656.0
const CARD_STRIDE := 710.0

@onready var track: Control = $CarouselViewport/CarouselTrack
@onready var back_btn: TextureButton = $BottomLeftPost/BackButton
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var coins_label: Label = $CoinsBadge/CoinsLabel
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


func _ready() -> void:
	SoundManager.play_music("MenusMusic")
	back_btn.pressed.connect(_on_back)
	prev_arrow.pressed.connect(func(): focus_pack(_active_idx - 1))
	next_arrow.pressed.connect(func(): focus_pack(_active_idx + 1))
	coins_label.text = str(GameState.coins)

	for btn in [back_btn, prev_arrow, next_arrow]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	for i in range(mini(pack_cards.size(), GameState.packs.size())):
		var card := pack_cards[i]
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


func _on_card_clicked(idx: int) -> void:
	if idx != _active_idx:
		focus_pack(idx)
		return
	if idx >= GameState.packs.size():
		return
	var pack: Dictionary = GameState.packs[idx]
	if bool(pack.get("is_coming", false)):
		SoundManager.play_click()
		return
	_select_pack(idx)


func focus_pack(idx: int, instant: bool = false) -> void:
	var clamped := clampi(idx, 0, pack_cards.size() - 1)
	if not instant and clamped != _active_idx:
		SoundManager.play_click()
	_active_idx = clamped

	var center_x := (1280.0 - CARD_WIDTH) * 0.5
	var target_x := center_x - float(_active_idx) * CARD_STRIDE
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	if instant:
		track.position.x = target_x
	else:
		_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(track, "position:x", target_x, 0.28)

	prev_arrow.visible = _active_idx > 0
	next_arrow.visible = _active_idx < pack_cards.size() - 1
	for i in range(dots.size()):
		dots[i].modulate = Color(1.0, 0.94, 0.42) if i == _active_idx else Color(0.84, 0.78, 0.72)


func _select_pack(pack_idx: int) -> void:
	SoundManager.play_click()
	GameState.current_pack_index = pack_idx
	GameState.current_level_index = 0
	get_tree().change_scene_to_file("res://scenes/ui/LevelSelect.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		focus_pack(_active_idx - 1)
	elif event.is_action_pressed("ui_right"):
		focus_pack(_active_idx + 1)
	elif event.is_action_pressed("ui_accept"):
		_on_card_clicked(_active_idx)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_back()


func _on_back() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
