extends Control

signal resume_requested()
signal retry_requested()
signal skip_requested()
signal menu_requested()

@onready var title_label: Label = $CenterCard/LevelLabel
@onready var mission_rows: Array[HBoxContainer] = [
	$CenterCard/MissionsBox/Row0,
	$CenterCard/MissionsBox/Row1,
	$CenterCard/MissionsBox/Row2,
]
@onready var change_rider_btn: TextureButton = $CenterCard/LoadoutRow/ChangeRiderBtn
@onready var change_board_btn: TextureButton = $CenterCard/LoadoutRow/ChangeBoardBtn
@onready var status_hint_label: Label = $CenterCard/StatusHintLabel
@onready var resume_btn: TextureButton = $CenterCard/ButtonsRow/ResumeBtn
@onready var retry_btn: TextureButton = $CenterCard/ButtonsRow/RetryBtn
@onready var skip_btn: TextureButton = $CenterCard/ButtonsRow/SkipBtn
@onready var skip_count_label: Label = $CenterCard/ButtonsRow/SkipBtn/SkipBadge/SkipCount
@onready var menu_btn: TextureButton = $CenterCard/ButtonsRow/MenuBtn

var _is_tutorial_pack: bool = false
var _opened_frame: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	resume_btn.pressed.connect(func(): resume_requested.emit())
	retry_btn.pressed.connect(func(): retry_requested.emit())
	skip_btn.pressed.connect(_on_skip_pressed)
	menu_btn.pressed.connect(func(): menu_requested.emit())
	change_rider_btn.pressed.connect(_on_change_rider_pressed)
	change_board_btn.pressed.connect(_on_change_board_pressed)

	var all_btns: Array[TextureButton] = [
		resume_btn, retry_btn, skip_btn, menu_btn, change_rider_btn, change_board_btn
	]
	for btn: TextureButton in all_btns:
		btn.mouse_entered.connect(func():
			if not btn.disabled:
				btn.scale = Vector2(1.06, 1.06)
		)
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	# Standalone preview support when mounted directly (not inside GameRoot/UiLayer)
	var p: Node = get_parent()
	if p == get_tree().root or (p != null and p.name == "CaptureProbe"):
		process_mode = Node.PROCESS_MODE_ALWAYS
		call_deferred(
			"open_menu",
			"Rocky Mountain",
			["Experience death!", "Pull off 5 perfect landings.", "Finish the stage without dying."],
			[true, false, false]
		)


func open_menu(level_name: String, missions: Array, done_flags: Array) -> void:
	title_label.text = "%02d  %s" % [GameState.current_level_index + 1, level_name.to_upper()]
	for i: int in range(3):
		var row: HBoxContainer = mission_rows[i]
		var chk: TextureRect = row.get_node("Check")
		var txt: Label = row.get_node("Text")
		var desc: String = str(missions[i]) if i < missions.size() else ""
		var done: bool = i < done_flags.size() and bool(done_flags[i])
		if desc == "":
			row.visible = false
		else:
			row.visible = true
			chk.visible = done
			txt.text = desc if done else ("- " + desc)
			txt.modulate = Color(0.74, 1.0, 0.56) if done else Color(1, 0.96, 0.88)

	_is_tutorial_pack = (GameState.current_pack_index == 0)
	if _is_tutorial_pack:
		# Pack 0 (Parks tutorial): block skips without consuming any ticket; clicking shows original warning
		skip_btn.disabled = false
		skip_btn.modulate = Color(0.55, 0.50, 0.48, 0.72)
		skip_btn.tooltip_text = str(GameState.texts.get("cannot_skips_tutorial", "You cannot use skips in the tutorial"))
	else:
		var can_skip: bool = GameState.skips > 0 and GameState.has_next_level()
		skip_btn.disabled = not can_skip
		skip_btn.modulate = Color.WHITE if can_skip else Color(0.55, 0.52, 0.5, 0.75)
		skip_btn.tooltip_text = ""

	skip_count_label.text = str(GameState.skips)
	_refresh_loadout_label()
	_opened_frame = Engine.get_process_frames()
	visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel"):
		if event is InputEventKey and (event as InputEventKey).echo:
			return
		get_viewport().set_input_as_handled()
		resume_requested.emit()


func _on_skip_pressed() -> void:
	if _is_tutorial_pack:
		SoundManager.play_click()
		var msg: String = str(GameState.texts.get("cannot_skips_tutorial", "You cannot use skips in the tutorial"))
		_flash_status_hint(msg, Color(1.0, 0.54, 0.36, 1.0))
		var stw := create_tween()
		stw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		stw.tween_property(skip_btn, "rotation", 0.08, 0.05)
		stw.tween_property(skip_btn, "rotation", -0.08, 0.06)
		stw.tween_property(skip_btn, "rotation", 0.0, 0.05)
		return
	skip_requested.emit()


func _on_change_rider_pressed() -> void:
	SoundManager.play_click()
	var unlocked: Array[int] = []
	for i: int in range(GameState.heroes.size()):
		if GameState.is_hero_unlocked(i):
			unlocked.append(i)
	if unlocked.is_empty():
		unlocked.append(0)
	var cur_pos: int = unlocked.find(GameState.selected_hero)
	var next_idx: int = unlocked[(cur_pos + 1) % unlocked.size()]
	GameState.buy_or_select_hero(next_idx)
	var rider_name: String = str(GameState.get_hero_data().get("Name", "Rider"))
	var suffix: String = " (Unlock more in Store)" if unlocked.size() <= 1 else ""
	_flash_status_hint("RIDER: %s%s" % [rider_name.to_upper(), suffix], Color(0.62, 1.0, 0.72, 1.0))


func _on_change_board_pressed() -> void:
	SoundManager.play_click()
	var unlocked: Array[int] = []
	for i: int in range(GameState.boards.size()):
		if GameState.is_board_unlocked(i):
			unlocked.append(i)
	if unlocked.is_empty():
		unlocked.append(0)
	var cur_pos: int = unlocked.find(GameState.selected_board)
	var next_idx: int = unlocked[(cur_pos + 1) % unlocked.size()]
	GameState.buy_or_select_board(next_idx)
	var board_name: String = str(GameState.get_board_data().get("Name", "Starter"))
	var suffix: String = " (Unlock more in Store)" if unlocked.size() <= 1 else ""
	_flash_status_hint("BOARD: %s%s" % [board_name.to_upper(), suffix], Color(0.58, 0.94, 1.0, 1.0))


func _refresh_loadout_label() -> void:
	var rider_name: String = str(GameState.get_hero_data().get("Name", "Rider")).to_upper()
	var board_name: String = str(GameState.get_board_data().get("Name", "Starter")).to_upper()
	status_hint_label.text = "RIDER: %s   |   BOARD: %s" % [rider_name, board_name]
	status_hint_label.modulate = Color(1.0, 0.94, 0.66, 1.0)
	status_hint_label.scale = Vector2.ONE


func _flash_status_hint(msg: String, color: Color) -> void:
	status_hint_label.text = msg
	status_hint_label.modulate = color
	status_hint_label.scale = Vector2(1.08, 1.08)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(status_hint_label, "scale", Vector2.ONE, 0.22)
