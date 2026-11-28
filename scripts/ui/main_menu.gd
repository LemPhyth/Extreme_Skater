extends Control

@onready var rider_art: TextureRect = $LeftDiorama/RiderArt
@onready var energy_ball: TextureRect = $LeftDiorama/EnergyBall
@onready var light_rays: TextureRect = $LeftDiorama/LightRays
@onready var debris_upper: TextureRect = $LeftDiorama/DebrisUpperFg
@onready var debris_lower: TextureRect = $LeftDiorama/DebrisLowerFg
@onready var logo_spark: TextureRect = $RightSignpost/LogoArt/LogoSpark
@onready var play_btn: TextureButton = $RightSignpost/PlayButton
@onready var store_btn: TextureButton = $RightSignpost/StoreButton
@onready var options_btn: TextureButton = $RightSignpost/OptionsButton
@onready var intro_btn: TextureButton = $BottomTrunk/IntroButton
@onready var scores_btn: TextureButton = $BottomTrunk/ScoresButton
@onready var free_coins_btn: TextureButton = $FreeCoinsButton
@onready var coins_label: Label = $CoinsBadge/CoinsLabel
@onready var free_coins_toast: Label = $FreeCoinsToast
@onready var hero_status_label: Label = $BottomTrunk/HeroStatusLabel
@onready var scores_modal: ColorRect = $ScoresModal
@onready var scores_stats_label: Label = $ScoresModal/Frame/VBox/StatsLabel
@onready var close_scores_btn: Button = $ScoresModal/Frame/VBox/CloseScoresBtn

var _t: float = 0.0
var _rider_base_y: float = 0.0
var _debris_upper_base_y: float = 0.0
var _debris_lower_base_y: float = 0.0
var _toast_timer: float = 0.0


func _ready() -> void:
	get_tree().paused = false
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)
	SoundManager.play_music("MenusMusic")

	_rider_base_y = rider_art.position.y
	_debris_upper_base_y = debris_upper.position.y
	_debris_lower_base_y = debris_lower.position.y

	play_btn.pressed.connect(_on_play)
	store_btn.pressed.connect(_on_store)
	options_btn.pressed.connect(_on_options)
	intro_btn.pressed.connect(_on_intro)
	scores_btn.pressed.connect(_on_scores)
	free_coins_btn.pressed.connect(_on_free_coins)
	close_scores_btn.pressed.connect(func():
		SoundManager.play_click()
		scores_modal.visible = false
	)
	GameState.coins_changed.connect(func(_c: int): _refresh_info())

	for btn in [play_btn, store_btn, options_btn, intro_btn, scores_btn, free_coins_btn]:
		_wire_hover_pop(btn)

	_refresh_info()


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


func _refresh_info() -> void:
	coins_label.text = str(GameState.coins)
	var hero_name := str(GameState.get_hero_data().get("Name", "Rider"))
	var board_name := str(GameState.get_board_data().get("Name", "Starter"))
	hero_status_label.text = "RIDER: %s  |  BOARD: %s" % [hero_name.to_upper(), board_name.to_upper()]


func _process(delta: float) -> void:
	_t += delta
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

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			free_coins_toast.visible = false


func _on_play() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/PackSelect.tscn")


func _on_store() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/StoreMenu.tscn")


func _on_options() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/OptionsMenu.tscn")


func _on_intro() -> void:
	SoundManager.play_click()
	GameState.current_pack_index = 0
	GameState.current_level_index = 0
	get_tree().change_scene_to_file("res://scenes/main/GameRoot.tscn")


func _on_free_coins() -> void:
	SoundManager.play_sfx("coin_gold", -3.0)
	GameState.add_coins(500)
	free_coins_toast.text = "+500 COINS!"
	free_coins_toast.visible = true
	_toast_timer = 1.6
	_refresh_info()


func _on_scores() -> void:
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
		+ "COINS: %d   |   SKIPS: %d"
	) % [
		total_done, total_lvls,
		total_stars, max_stars,
		total_best,
		GameState.unlocked_heroes.size(), GameState.heroes.size(),
		GameState.unlocked_boards.size(), GameState.boards.size(),
		GameState.coins, GameState.skips
	]
	scores_modal.visible = true
