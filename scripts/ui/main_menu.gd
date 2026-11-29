extends Control

const ConfirmPopupScript := preload("res://scripts/ui/confirm_popup.gd")
const LoadingOverlayScript := preload("res://scripts/ui/loading_overlay.gd")

@onready var rider_art: TextureRect = $LeftDiorama/RiderArt
@onready var energy_ball: TextureRect = $LeftDiorama/EnergyBall
@onready var light_rays: TextureRect = $LeftDiorama/LightRays
@onready var debris_upper: TextureRect = $LeftDiorama/DebrisUpperFg
@onready var debris_lower: TextureRect = $LeftDiorama/DebrisLowerFg
@onready var logo_art: TextureRect = $RightSignpost/LogoArt
@onready var logo_spark: TextureRect = $RightSignpost/LogoArt/LogoSpark
@onready var play_btn: TextureButton = $RightSignpost/PlayButton
@onready var store_btn: TextureButton = $RightSignpost/StoreButton
@onready var options_btn: TextureButton = $RightSignpost/OptionsButton
@onready var new_tricks_btn: TextureButton = $NewTricksButton
@onready var new_tricks_badge: Label = $NewTricksButton/ReadyLabel
@onready var bottom_trunk: Control = $BottomTrunk
@onready var intro_btn: TextureButton = $BottomTrunk/IntroButton
@onready var scores_btn: TextureButton = $BottomTrunk/ScoresButton
@onready var free_coins_btn: TextureButton = $FreeCoinsButton
@onready var coins_label: Label = $CoinsBadge/CoinsLabel
@onready var free_coins_toast: Label = $FreeCoinsToast
@onready var hero_status_label: Label = $BottomTrunk/HeroStatusLabel
@onready var scores_modal: ColorRect = $ScoresModal
@onready var scores_frame: Control = $ScoresModal/Frame
@onready var scores_stats_label: Label = $ScoresModal/Frame/VBox/StatsPanel/StatsLabel
@onready var close_scores_btn: Button = $ScoresModal/Frame/VBox/CloseScoresBtn
@onready var close_scores_icon: TextureButton = $ScoresModal/Frame/CloseIconBtn
@onready var confirm_popup: ConfirmPopupScript = $ConfirmPopup
@onready var loading_overlay: LoadingOverlayScript = $LoadingOverlay

var _t: float = 0.0
var _rider_base_x: float = 0.0
var _rider_base_y: float = 0.0
var _debris_upper_base_y: float = 0.0
var _debris_lower_base_y: float = 0.0
var _toast_timer: float = 0.0
var _enter_done: bool = false
var _can_unlock_new_trick: bool = false
var _new_tricks_hovered: bool = false


func _ready() -> void:
	get_tree().paused = false
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)
	SoundManager.play_music("MenusMusic")

	_rider_base_x = rider_art.position.x
	_rider_base_y = rider_art.position.y
	_debris_upper_base_y = debris_upper.position.y
	_debris_lower_base_y = debris_lower.position.y

	play_btn.pressed.connect(_on_play)
	store_btn.pressed.connect(_on_store)
	options_btn.pressed.connect(_on_options)
	new_tricks_btn.pressed.connect(_on_new_tricks)
	intro_btn.pressed.connect(_on_intro)
	scores_btn.pressed.connect(_on_scores)
	free_coins_btn.pressed.connect(_on_free_coins)
	close_scores_btn.pressed.connect(_close_scores_modal)
	close_scores_icon.pressed.connect(_close_scores_modal)
	GameState.coins_changed.connect(func(_c: int): _refresh_info())

	for btn: TextureButton in [play_btn, store_btn, options_btn, intro_btn, scores_btn, free_coins_btn, close_scores_icon]:
		_wire_hover_pop(btn)

	new_tricks_btn.mouse_entered.connect(func():
		_new_tricks_hovered = true
		var tw := create_tween()
		tw.tween_property(new_tricks_btn, "scale", Vector2(1.07, 1.07), 0.1)
	)
	new_tricks_btn.mouse_exited.connect(func():
		_new_tricks_hovered = false
		var tw := create_tween()
		tw.tween_property(new_tricks_btn, "scale", Vector2.ONE, 0.1)
	)
	new_tricks_btn.button_down.connect(func(): new_tricks_btn.scale = Vector2(0.95, 0.95))
	new_tricks_btn.button_up.connect(func(): new_tricks_btn.scale = Vector2.ONE)

	_refresh_info()
	_animate_skater_enter()
	_animate_logo_enter()
	_animate_buttons_enter()


func _animate_skater_enter() -> void:
	rider_art.position = Vector2(_rider_base_x - 140.0, _rider_base_y + 24.0)
	rider_art.scale = Vector2(0.88, 0.88)
	rider_art.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(rider_art, "position", Vector2(_rider_base_x, _rider_base_y), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(rider_art, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(rider_art, "modulate:a", 1.0, 0.22)
	tw.chain().tween_callback(func(): _enter_done = true)


func _animate_logo_enter() -> void:
	var target_y := logo_art.position.y
	logo_art.position.y = target_y - 84.0
	logo_art.scale = Vector2(0.76, 0.76)
	logo_art.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(logo_art, "position:y", target_y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo_art, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(logo_art, "modulate:a", 1.0, 0.20)


func _animate_buttons_enter() -> void:
	var signpost_btns: Array[Control] = [play_btn, store_btn, options_btn]
	for i in range(signpost_btns.size()):
		var btn := signpost_btns[i]
		var target_x := btn.position.x
		btn.position.x = target_x + 120.0
		btn.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(btn, "position:x", target_x, 0.24).set_delay(0.05 + float(i) * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "modulate:a", 1.0, 0.18).set_delay(0.05 + float(i) * 0.05)

	var nt_y := new_tricks_btn.position.y
	new_tricks_btn.position.y = nt_y - 60.0
	new_tricks_btn.modulate.a = 0.0
	var tw_nt := create_tween().set_parallel(true)
	tw_nt.tween_property(new_tricks_btn, "position:y", nt_y, 0.24).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw_nt.tween_property(new_tricks_btn, "modulate:a", 1.0, 0.18).set_delay(0.12)

	var trunk_y := bottom_trunk.position.y
	bottom_trunk.position.y = trunk_y + 72.0
	var tw_tr := create_tween()
	tw_tr.tween_property(bottom_trunk, "position:y", trunk_y, 0.26).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _wire_hover_pop(btn: TextureButton) -> void:
	btn.mouse_entered.connect(func():
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.1)
	)
	btn.mouse_exited.connect(func():
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.1)
	)
	btn.button_down.connect(func():
		btn.scale = Vector2(0.96, 0.96)
	)
	btn.button_up.connect(func():
		btn.scale = Vector2.ONE
	)


func _check_affordable_trick() -> Dictionary:
	var best_cost := 99999999
	var best_name := ""
	var any_locked := false
	for i in range(GameState.tricks.size()):
		if GameState.is_trick_unlocked(i):
			continue
		any_locked = true
		var tr: Dictionary = GameState.tricks[i]
		var cost := int(str(tr.get("Coins", "0")))
		if cost > 0 and cost < best_cost:
			best_cost = cost
			best_name = str(tr.get("Name", "Trick"))
	return {
		"any_locked": any_locked,
		"affordable": any_locked and GameState.coins >= best_cost,
		"name": best_name,
		"cost": best_cost,
	}


func _refresh_info() -> void:
	coins_label.text = str(GameState.coins)
	var hero_name := str(GameState.get_hero_data().get("Name", "Rider"))
	var board_name := str(GameState.get_board_data().get("Name", "Starter"))
	hero_status_label.text = "RIDER: %s  |  BOARD: %s" % [hero_name.to_upper(), board_name.to_upper()]

	var trick_info := _check_affordable_trick()
	_can_unlock_new_trick = bool(trick_info["affordable"])
	new_tricks_btn.visible = true
	if _can_unlock_new_trick:
		new_tricks_badge.visible = true
		new_tricks_badge.text = "UNLOCK %s!" % str(trick_info["name"]).to_upper()
		new_tricks_btn.modulate = Color(1.06, 1.04, 0.94, 1.0)
	elif bool(trick_info["any_locked"]):
		new_tricks_badge.visible = false
		new_tricks_btn.modulate = Color(0.96, 0.94, 0.92, 1.0)
	else:
		new_tricks_badge.visible = false
		new_tricks_btn.modulate = Color(0.88, 0.94, 0.88, 0.95)


func _process(delta: float) -> void:
	_t += delta
	if _enter_done:
		rider_art.position.y = _rider_base_y + sin(_t * 2.2) * 7.0
		rider_art.rotation = sin(_t * 1.4) * 0.018
	var pulse := 1.0 + sin(_t * 3.0) * 0.035
	energy_ball.scale = Vector2(pulse, pulse)
	light_rays.modulate.a = 0.72 + sin(_t * 2.6) * 0.22
	debris_upper.position.y = _debris_upper_base_y + sin(_t * 1.9 + 0.8) * 5.0
	debris_lower.position.y = _debris_lower_base_y + cos(_t * 1.7) * 4.0

	logo_spark.rotation = _t * 1.1
	var sp := 0.82 + absf(sin(_t * 2.8)) * 0.42
	logo_spark.scale = Vector2(sp, sp)
	logo_spark.modulate.a = 0.65 + absf(sin(_t * 2.8)) * 0.35

	if _enter_done and _can_unlock_new_trick and not _new_tricks_hovered:
		var nt_pulse := 1.0 + sin(_t * 5.2) * 0.045
		new_tricks_btn.scale = Vector2(nt_pulse, nt_pulse)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			free_coins_toast.visible = false


func _on_play() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/PackSelect.tscn")


func _on_store() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/StoreMenu.tscn")


func _on_new_tricks() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().root.set_meta("store_initial_tab", 0)
	get_tree().change_scene_to_file("res://scenes/ui/StoreMenu.tscn")


func _on_options() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/OptionsMenu.tscn")


func _on_intro() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	GameState.current_pack_index = 0
	GameState.current_level_index = 0
	loading_overlay.transition_to_scene("res://scenes/main/GameRoot.tscn", "PARKS · 01", "BOARDSLIDE")


func _on_free_coins() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_sfx("coin_gold", -3.0)
	GameState.add_coins(500)
	free_coins_toast.text = "+500 COINS!"
	free_coins_toast.visible = true
	_toast_timer = 1.6
	_refresh_info()


func _close_scores_modal() -> void:
	SoundManager.play_click()
	scores_modal.visible = false


func _on_scores() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	var total_stars := 0
	var max_stars := 0
	var total_done := 0
	var total_lvls := 0
	var total_best := 0
	for i in range(GameState.packs.size()):
		var pack: Dictionary = GameState.packs[i]
		if bool(pack.get("is_coming", false)):
			continue
		var st := GameState.get_pack_star_stats(i)
		total_stars += int(st["earned"])
		max_stars += int(st["total"])
		total_done += int(st["completed"])
		total_lvls += int(st["levels"])
		for lv in pack.get("levels", []):
			total_best += int(GameState.get_level_progress(lv["id"]).get("best_score", 0))

	scores_stats_label.text = (
		"LEVELS COMPLETED: %d / %d\n"
		+ "MISSIONS EARNED: %d / %d\n"
		+ "TOTAL BEST SCORE: %d\n"
		+ "RIDERS UNLOCKED: %d / %d\n"
		+ "BOARDS UNLOCKED: %d / %d\n"
		+ "TRICKS UNLOCKED: %d / %d\n"
		+ "COINS: %d   |   SKIPS: %d"
	) % [
		total_done, total_lvls,
		total_stars, max_stars,
		total_best,
		GameState.unlocked_heroes.size(), GameState.heroes.size(),
		GameState.unlocked_boards.size(), GameState.boards.size(),
		GameState.unlocked_tricks.size(), GameState.tricks.size(),
		GameState.coins, GameState.skips
	]
	scores_modal.visible = true
	scores_frame.scale = Vector2(0.82, 0.82)
	var tw := create_tween()
	tw.tween_property(scores_frame, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		if scores_modal.visible:
			_close_scores_modal()
		else:
			SoundManager.play_click()
			var title_t := str(GameState.texts.get("confirm", "Confirm"))
			var body_t := str(GameState.texts.get("exit_question", "Do you want to exit?"))
			confirm_popup.open_confirm(title_t, body_t, func(): get_tree().quit())
