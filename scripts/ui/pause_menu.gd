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
@onready var resume_btn: TextureButton = $CenterCard/ButtonsRow/ResumeBtn
@onready var retry_btn: TextureButton = $CenterCard/ButtonsRow/RetryBtn
@onready var skip_btn: TextureButton = $CenterCard/ButtonsRow/SkipBtn
@onready var skip_count_label: Label = $CenterCard/ButtonsRow/SkipBtn/SkipBadge/SkipCount
@onready var menu_btn: TextureButton = $CenterCard/ButtonsRow/MenuBtn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	resume_btn.pressed.connect(func(): resume_requested.emit())
	retry_btn.pressed.connect(func(): retry_requested.emit())
	skip_btn.pressed.connect(func(): skip_requested.emit())
	menu_btn.pressed.connect(func(): menu_requested.emit())

	for btn in [resume_btn, retry_btn, skip_btn, menu_btn]:
		btn.mouse_entered.connect(func():
			if not btn.disabled:
				btn.scale = Vector2(1.06, 1.06)
		)
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)


func open_menu(level_name: String, missions: Array, done_flags: Array) -> void:
	title_label.text = "%02d  %s" % [GameState.current_level_index + 1, level_name.to_upper()]
	for i in range(3):
		var row := mission_rows[i]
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

	var can_skip := GameState.skips > 0 and GameState.has_next_level()
	skip_btn.disabled = not can_skip
	skip_btn.modulate = Color.WHITE if can_skip else Color(0.55, 0.52, 0.5, 0.75)
	skip_count_label.text = str(GameState.skips)
	visible = true
