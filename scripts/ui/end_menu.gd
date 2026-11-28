extends Control

signal next_requested()
signal retry_requested()
signal menu_requested()

const TEX_AWESOME := preload("res://assets/sprites/InGameMenus/FinishingLevel_Awesome.png")
const TEX_GREAT := preload("res://assets/sprites/InGameMenus/FinishingLevel_Great.png")
const TEX_GOOD := preload("res://assets/sprites/InGameMenus/FinishingLevel_Good.png")

@onready var grade_tex: TextureRect = $CenterCard/GradeTex
@onready var best_badge: TextureRect = $CenterCard/NewBestTex
@onready var level_label: Label = $CenterCard/LevelLabel
@onready var score_label: Label = $CenterCard/StatsRow/ScoreCol/ScoreLabel
@onready var best_label: Label = $CenterCard/StatsRow/ScoreCol/BestLabel
@onready var coins_added_label: Label = $CenterCard/StatsRow/CaughtCol/CoinsAddedLabel
@onready var total_coins_label: Label = $CenterCard/StatsRow/TotalCol/TotalCoinsLabel
@onready var mission_rows: Array[HBoxContainer] = [
	$CenterCard/MissionsBox/Row0,
	$CenterCard/MissionsBox/Row1,
	$CenterCard/MissionsBox/Row2,
]
@onready var next_btn: TextureButton = $CenterCard/ButtonsRow/NextBtn
@onready var retry_btn: TextureButton = $CenterCard/ButtonsRow/RetryBtn
@onready var menu_btn: TextureButton = $CenterCard/ButtonsRow/MenuBtn


func _ready() -> void:
	next_btn.pressed.connect(func(): next_requested.emit())
	retry_btn.pressed.connect(func(): retry_requested.emit())
	menu_btn.pressed.connect(func(): menu_requested.emit())

	for btn in [menu_btn, retry_btn, next_btn]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)


func show_results(
	level_name: String,
	score: int,
	best_score: int,
	is_new_best: bool,
	missions: Array,
	done_flags: Array,
	coins_added: int,
	has_next: bool
) -> void:
	var stars := 0
	for i in range(3):
		var row := mission_rows[i]
		var chk: TextureRect = row.get_node("IconWrap/Check")
		var glow: TextureRect = row.get_node("IconWrap/Glow")
		var txt: Label = row.get_node("Text")
		var desc: String = str(missions[i]) if i < missions.size() else ""
		var done: bool = i < done_flags.size() and bool(done_flags[i])
		if done:
			stars += 1
		if desc == "":
			row.visible = false
		else:
			row.visible = true
			row.get_node("IconWrap").visible = done
			glow.visible = done
			txt.text = desc if done else ("- " + desc)
			txt.modulate = Color(1.0, 0.94, 0.45) if done else Color(0.84, 0.82, 0.78)

	if stars >= 3 or score >= 3500:
		grade_tex.texture = TEX_AWESOME
	elif stars >= 1 or score >= 1200:
		grade_tex.texture = TEX_GREAT
	else:
		grade_tex.texture = TEX_GOOD

	level_label.text = "%02d  %s" % [GameState.current_level_index + 1, level_name.to_upper()]
	score_label.text = str(score)
	best_label.text = "BEST: %d" % best_score
	best_badge.visible = is_new_best
	coins_added_label.text = "+%d" % coins_added
	total_coins_label.text = str(GameState.coins)
	next_btn.visible = has_next
	visible = true

	grade_tex.scale = Vector2(0.45, 0.45)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(grade_tex, "scale", Vector2.ONE, 0.34)
	if is_new_best:
		best_badge.scale = Vector2(1.8, 1.8)
		var btw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		btw.tween_property(best_badge, "scale", Vector2.ONE, 0.45)
