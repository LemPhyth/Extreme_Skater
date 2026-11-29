extends Control

const ConfirmPopupScript := preload("res://scripts/ui/confirm_popup.gd")

const TEX_ON := preload("res://assets/sprites/Menus/WideButtonText_On.png")
const TEX_ON_DIS := preload("res://assets/sprites/Menus/WideButtonText_OnDisable.png")
const TEX_OFF := preload("res://assets/sprites/Menus/WideButtonText_Off.png")
const TEX_OFF_DIS := preload("res://assets/sprites/Menus/WideButtonText_OffDisable.png")

@onready var music_sign: TextureButton = $LeftSignpost/MusicSign
@onready var music_on: TextureRect = $LeftSignpost/MusicSign/MusicOn
@onready var music_off: TextureRect = $LeftSignpost/MusicSign/MusicOff
@onready var sound_sign: TextureButton = $LeftSignpost/SoundSign
@onready var sound_on: TextureRect = $LeftSignpost/SoundSign/SoundOn
@onready var sound_off: TextureRect = $LeftSignpost/SoundSign/SoundOff
@onready var back_btn: TextureButton = $LeftSignpost/BackButton
@onready var vulture_art: Control = $LeftSignpost/VultureArt
@onready var unlock_btn: Button = $ControlsCard/VBox/PortButtonsRow/UnlockBtn
@onready var bonus_coins_btn: Button = $ControlsCard/VBox/PortButtonsRow/BonusCoinsBtn
@onready var credits_viewport: Control = $CreditsCard/CreditsViewport
@onready var credits_track: VBoxContainer = $CreditsCard/CreditsViewport/CreditsTrack
@onready var confirm_popup: ConfirmPopupScript = $ConfirmPopup

var _t: float = 0.0
var _credits_y: float = 26.0


func _ready() -> void:
	SoundManager.play_music("MenusMusic")
	back_btn.pressed.connect(_on_back)
	music_sign.pressed.connect(func():
		if confirm_popup.is_open():
			return
		SoundManager.play_click()
		GameState.set_music_enabled(not GameState.music_enabled)
		_refresh()
	)
	sound_sign.pressed.connect(func():
		if confirm_popup.is_open():
			return
		GameState.set_sfx_enabled(not GameState.sfx_enabled)
		SoundManager.play_click()
		_refresh()
	)
	unlock_btn.pressed.connect(_on_unlock_all_pressed)
	bonus_coins_btn.pressed.connect(_on_bonus_coins_pressed)

	for btn: TextureButton in [music_sign, sound_sign, back_btn]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.04, 1.04))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)
		btn.button_down.connect(func(): btn.scale = Vector2(0.96, 0.96))
		btn.button_up.connect(func(): btn.scale = Vector2.ONE)

	_credits_y = 18.0
	_refresh()


func _clean_text(key: String, fallback: String) -> String:
	return str(GameState.texts.get(key, fallback)).replace("\\n", "\n").strip_edges()


func _on_unlock_all_pressed() -> void:
	if confirm_popup.is_open():
		return
	SoundManager.play_click()
	var confirm_title := _clean_text("confirm", "Confirm")
	if not GameState.unlock_all_levels:
		var line1 := _clean_text("you_can_unlock_all_levels", "You can unlock all levels")
		var line2 := _clean_text("play_no_extra_cost", "Or just play your way through at no extra cost!")
		confirm_popup.open_confirm(confirm_title, "%s now?\n%s" % [line1, line2], func():
			GameState.set_unlock_all_levels(true)
			_refresh()
		)
	else:
		confirm_popup.open_confirm(confirm_title, "Restore normal level unlock progression?", func():
			GameState.set_unlock_all_levels(false)
			_refresh()
		)


func _on_bonus_coins_pressed() -> void:
	if confirm_popup.is_open():
		return
	SoundManager.play_click()
	var confirm_title := _clean_text("confirm", "Confirm")
	confirm_popup.open_confirm(confirm_title, "Add +1,000 bonus coins to your wallet?", func():
		SoundManager.play_sfx("coin_gold", -3.0)
		GameState.add_coins(1000)
		_refresh()
	)


func _refresh() -> void:
	music_on.texture = TEX_ON if GameState.music_enabled else TEX_ON_DIS
	music_off.texture = TEX_OFF_DIS if GameState.music_enabled else TEX_OFF
	sound_on.texture = TEX_ON if GameState.sfx_enabled else TEX_ON_DIS
	sound_off.texture = TEX_OFF_DIS if GameState.sfx_enabled else TEX_OFF
	unlock_btn.text = "UNLOCK ALL 78 LEVELS: " + ("ON" if GameState.unlock_all_levels else "OFF")
	bonus_coins_btn.text = "+1000 COINS (NOW: %d)" % GameState.coins


func _process(delta: float) -> void:
	_t += delta
	vulture_art.rotation = sin(_t * 1.6) * 0.025
	_credits_y -= delta * 26.0
	var track_h := maxf(credits_track.size.y, 440.0)
	if _credits_y < -track_h:
		_credits_y = credits_viewport.size.y + 12.0
	credits_track.position.y = _credits_y


func _unhandled_input(event: InputEvent) -> void:
	if confirm_popup.is_open():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_back()


func _on_back() -> void:
	if confirm_popup.is_open():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
