extends Control
class_name ConfirmPopup

signal confirmed()
signal cancelled()

enum Mode { CONFIRM, NOTICE, NOT_ENOUGH_COINS, TRAIN_STUNT }

@onready var dim_overlay: ColorRect = $DimOverlay
@onready var window: Control = $Window
@onready var close_btn: TextureButton = $Window/CloseButton
@onready var title_label: Label = $Window/ContentVBox/TitleLabel
@onready var free_coins_banner: TextureRect = $Window/ContentVBox/FreeCoinsBanner
@onready var body_label: Label = $Window/ContentVBox/BodyLabel
@onready var yes_btn: TextureButton = $Window/ButtonsRow/YesButton
@onready var no_btn: TextureButton = $Window/ButtonsRow/NoButton
@onready var ok_btn: Button = $Window/ButtonsRow/OkButton
@onready var standalone_bg: TextureRect = $StandaloneBg

var _mode: int = Mode.CONFIRM
var _on_yes: Callable = Callable()
var _on_no: Callable = Callable()
var _anim_tween: Tween = null
var _is_open: bool = false


func _ready() -> void:
	z_index = 100
	yes_btn.pressed.connect(_handle_yes)
	no_btn.pressed.connect(_handle_no)
	ok_btn.pressed.connect(_handle_yes)
	close_btn.pressed.connect(_handle_no)

	for btn: TextureButton in [yes_btn, no_btn, close_btn]:
		_wire_pop(btn)

	# Standalone preview mode when opened directly (e.g., CaptureProbe smoke check)
	var parent_node := get_parent()
	var is_standalone := parent_node == get_tree().root or (parent_node != null and parent_node.name == "CaptureProbe")
	standalone_bg.visible = is_standalone
	if is_standalone:
		open_not_enough_coins(250, "Board Slide")
	else:
		visible = false
		_is_open = false


func _wire_pop(btn: TextureButton) -> void:
	btn.mouse_entered.connect(func():
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.08)
	)
	btn.mouse_exited.connect(func():
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.08)
	)
	btn.button_down.connect(func():
		btn.scale = Vector2(0.95, 0.95)
	)
	btn.button_up.connect(func():
		btn.scale = Vector2.ONE
	)


func is_open() -> bool:
	return _is_open and visible


func _clean_text(key: String, fallback: String) -> String:
	var raw := str(GameState.texts.get(key, fallback))
	return raw.replace("\\n", "\n").strip_edges()


func open_confirm(title_text: String, body_text: String, on_yes: Callable = Callable(), on_no: Callable = Callable()) -> void:
	_mode = Mode.CONFIRM
	_on_yes = on_yes
	_on_no = on_no
	title_label.text = title_text
	body_label.text = body_text
	free_coins_banner.visible = false
	yes_btn.visible = true
	no_btn.visible = true
	ok_btn.visible = false
	close_btn.visible = true
	_show_animated()


func open_notice(title_text: String, body_text: String, on_ok: Callable = Callable()) -> void:
	_mode = Mode.NOTICE
	_on_yes = on_ok
	_on_no = on_ok
	title_label.text = title_text
	body_label.text = body_text
	ok_btn.text = _clean_text("ok", "OK")
	free_coins_banner.visible = false
	yes_btn.visible = false
	no_btn.visible = false
	ok_btn.visible = true
	close_btn.visible = true
	_show_animated()


func open_not_enough_coins(cost: int, item_name: String, on_go_coins: Callable = Callable(), on_cancel: Callable = Callable()) -> void:
	_mode = Mode.NOT_ENOUGH_COINS
	_on_yes = on_go_coins
	_on_no = on_cancel
	title_label.text = _clean_text("not_enough_coins", "Not enough Coins!")
	var do_want := _clean_text("do_you_want_to", "Do you want to")
	var buy_now := _clean_text("buy_coins_now", "buy some coins now?")
	var coins_word := _clean_text("coins", "coins")
	if cost > 0 and item_name != "":
		body_label.text = "%s requires %d %s.\n%s %s" % [item_name, cost, coins_word, do_want, buy_now]
	else:
		body_label.text = "%s %s" % [do_want, buy_now]
	free_coins_banner.visible = true
	yes_btn.visible = true
	no_btn.visible = true
	ok_btn.visible = false
	close_btn.visible = true
	_show_animated()


func open_train_stunt(trick_name: String, on_practice: Callable = Callable(), on_skip: Callable = Callable()) -> void:
	_mode = Mode.TRAIN_STUNT
	_on_yes = on_practice
	_on_no = on_skip
	var unlocked_prefix := _clean_text("you_have_unlocked", "You have unlocked")
	title_label.text = "%s %s!" % [unlocked_prefix, trick_name]
	body_label.text = _clean_text("want_to_practice", "Do you want to\npractice the stunt now?")
	free_coins_banner.visible = false
	yes_btn.visible = true
	no_btn.visible = true
	ok_btn.visible = false
	close_btn.visible = true
	_show_animated()


func open_locked_level(is_coming_soon: bool = false, on_ok: Callable = Callable()) -> void:
	if is_coming_soon:
		var title_t := _clean_text("area_is_locked", "This area is locked!")
		var body_t := "Lava Mountain is coming soon!\nExplore Parks, Jungle & Urban stages."
		open_notice(title_t, body_t, on_ok)
	else:
		var title_t := _clean_text("level_still_locked", "This level is still locked")
		var body_t := _clean_text("play_previous_levels", "You need to play your way through the previous levels!")
		open_notice(title_t, body_t, on_ok)


func _show_animated() -> void:
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	visible = true
	_is_open = true
	dim_overlay.modulate.a = 0.0
	window.scale = Vector2(0.76, 0.76)
	window.modulate.a = 0.0
	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(dim_overlay, "modulate:a", 1.0, 0.16)
	_anim_tween.tween_property(window, "modulate:a", 1.0, 0.16)
	_anim_tween.tween_property(window, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close_popup() -> void:
	if not _is_open:
		visible = false
		return
	_is_open = false
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	_anim_tween = create_tween().set_parallel(true)
	_anim_tween.tween_property(dim_overlay, "modulate:a", 0.0, 0.12)
	_anim_tween.tween_property(window, "modulate:a", 0.0, 0.12)
	_anim_tween.tween_property(window, "scale", Vector2(0.84, 0.84), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_anim_tween.chain().tween_callback(func():
		if not _is_open:
			visible = false
	)


func _handle_yes() -> void:
	if not _is_open:
		return
	SoundManager.play_click()
	var cb := _on_yes
	_on_yes = Callable()
	_on_no = Callable()
	close_popup()
	confirmed.emit()
	if cb.is_valid():
		cb.call()


func _handle_no() -> void:
	if not _is_open:
		return
	SoundManager.play_click()
	var cb := _on_no
	_on_yes = Callable()
	_on_no = Callable()
	close_popup()
	cancelled.emit()
	if cb.is_valid():
		cb.call()


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_handle_yes()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		_handle_no()
