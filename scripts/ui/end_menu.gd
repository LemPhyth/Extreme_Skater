extends Control

signal next_requested()
signal retry_requested()
signal menu_requested()

const TEX_AWESOME := preload("res://assets/sprites/InGameMenus/FinishingLevel_Awesome.png")
const TEX_GREAT := preload("res://assets/sprites/InGameMenus/FinishingLevel_Great.png")
const TEX_GOOD := preload("res://assets/sprites/InGameMenus/FinishingLevel_Good.png")

const COINS_GAIN_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame1.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame2.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame3.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame4.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame5.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame6.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame7.png"),
	preload("res://assets/sprites/InGameMenus/CoinsGainFrame8.png"),
]

const COINS_TOTAL_FRAMES: Array[Texture2D] = [
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame1.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame2.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame3.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame4.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame5.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame6.png"),
	preload("res://assets/sprites/InGameMenus/CoinsTotalFrame7.png"),
]

const NEW_BEST_GIB_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/InGameMenus/NewBestScoreGib1.png"),
	preload("res://assets/sprites/InGameMenus/NewBestScoreGib2.png"),
	preload("res://assets/sprites/InGameMenus/NewBestScoreGib3.png"),
]

@onready var grade_tex: TextureRect = $CenterCard/GradeTex
@onready var best_badge: TextureRect = $CenterCard/NewBestTex
@onready var level_label: Label = $CenterCard/LevelLabel
@onready var score_label: Label = $CenterCard/StatsRow/ScoreCol/ScoreLabel
@onready var best_label: Label = $CenterCard/StatsRow/ScoreCol/BestLabel
@onready var caught_icon_wrap: Control = $CenterCard/StatsRow/CaughtCol/CaughtIconWrap
@onready var coins_gain_anim: TextureRect = $CenterCard/StatsRow/CaughtCol/CaughtIconWrap/CoinsGainAnim
@onready var coins_added_label: Label = $CenterCard/StatsRow/CaughtCol/CoinsAddedLabel
@onready var total_icon_wrap: Control = $CenterCard/StatsRow/TotalCol/TotalIconWrap
@onready var coins_total_anim: TextureRect = $CenterCard/StatsRow/TotalCol/TotalIconWrap/CoinsTotalAnim
@onready var total_coins_label: Label = $CenterCard/StatsRow/TotalCol/TotalCoinsLabel
@onready var mission_rows: Array[HBoxContainer] = [
	$CenterCard/MissionsBox/Row0,
	$CenterCard/MissionsBox/Row1,
	$CenterCard/MissionsBox/Row2,
]
@onready var mission_effects: Array[TextureRect] = [
	$CenterCard/MissionEffectsLayer/RowEffect0,
	$CenterCard/MissionEffectsLayer/RowEffect1,
	$CenterCard/MissionEffectsLayer/RowEffect2,
]
@onready var change_rider_btn: TextureButton = $CenterCard/LoadoutRow/ChangeRiderBtn
@onready var change_board_btn: TextureButton = $CenterCard/LoadoutRow/ChangeBoardBtn
@onready var loadout_hint_label: Label = $CenterCard/LoadoutHintLabel
@onready var next_btn: TextureButton = $CenterCard/ButtonsRow/NextBtn
@onready var retry_btn: TextureButton = $CenterCard/ButtonsRow/RetryBtn
@onready var menu_btn: TextureButton = $CenterCard/ButtonsRow/MenuBtn
@onready var gibs_layer: Control = $GibsLayer

# Score count-up animation state
var _score_anim_active: bool = false
var _score_anim_elapsed: float = 0.0
var _score_anim_duration: float = 0.85
var _score_target: int = 0
var _score_tick_accum: float = 0.0

# Caught-coins 8-frame animation state
var _gain_anim_active: bool = false
var _gain_anim_t: float = 0.0
var _gain_anim_loops_target: int = 2
var _gain_coins_target: int = 0

# Total-coins 7-frame animation state
var _total_anim_delay: float = 0.0
var _total_anim_active: bool = false
var _total_anim_t: float = 0.0
var _total_coins_start: int = 0
var _total_coins_target: int = 0

# NewBestScoreGib physics particles
var _gibs: Array[Dictionary] = []
var _active_tweens: Array[Tween] = []


func _ready() -> void:
	next_btn.pressed.connect(func(): next_requested.emit())
	retry_btn.pressed.connect(func(): retry_requested.emit())
	menu_btn.pressed.connect(func(): menu_requested.emit())
	change_rider_btn.pressed.connect(_on_change_rider_pressed)
	change_board_btn.pressed.connect(_on_change_board_pressed)

	var all_btns: Array[TextureButton] = [
		menu_btn, retry_btn, next_btn, change_rider_btn, change_board_btn
	]
	for btn: TextureButton in all_btns:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.06, 1.06))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	# Standalone preview support when mounted directly (e.g. CaptureProbe --scene=EndMenu.tscn --scenario=smoke)
	var p: Node = get_parent()
	if p == get_tree().root or (p != null and p.name == "CaptureProbe"):
		call_deferred(
			"show_results",
			"Rocky Mountain",
			4250,
			4250,
			true,
			["Experience death!", "Pull off 5 perfect landings.", "Finish the stage without dying."],
			[true, true, false],
			120,
			true
		)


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
	_clear_animations()

	var stars: int = 0
	var completed_order: int = 0
	for i: int in range(3):
		var row: HBoxContainer = mission_rows[i]
		var icon_wrap: Control = row.get_node("IconWrap")
		var glow: TextureRect = row.get_node("IconWrap/Glow")
		var txt: Label = row.get_node("Text")
		var eff: TextureRect = mission_effects[i]
		eff.visible = false

		var desc: String = str(missions[i]) if i < missions.size() else ""
		var done: bool = i < done_flags.size() and bool(done_flags[i])
		if done:
			stars += 1
		if desc == "":
			row.visible = false
		else:
			row.visible = true
			icon_wrap.visible = done
			glow.visible = done
			txt.text = desc if done else ("- " + desc)
			txt.modulate = Color(1.0, 0.94, 0.45) if done else Color(0.84, 0.82, 0.78)
			if done:
				var delay_sec: float = 0.20 + float(completed_order) * 0.26
				_play_mission_row_effect(icon_wrap, glow, eff, delay_sec)
				completed_order += 1

	if stars >= 3 or score >= 3500:
		grade_tex.texture = TEX_AWESOME
	elif stars >= 1 or score >= 1200:
		grade_tex.texture = TEX_GREAT
	else:
		grade_tex.texture = TEX_GOOD

	level_label.text = "%02d  %s" % [GameState.current_level_index + 1, level_name.to_upper()]
	best_label.text = "BEST: %d" % best_score
	best_badge.visible = is_new_best
	next_btn.visible = has_next
	_refresh_loadout_label()
	visible = true

	# Score count-up from 0 -> final score with tick SFX
	_score_target = maxi(0, score)
	_score_anim_elapsed = 0.0
	_score_tick_accum = 0.0
	_score_anim_duration = clampf(0.55 + float(_score_target) / 8000.0, 0.55, 1.15)
	if _score_target > 0:
		score_label.text = "0"
		_score_anim_active = true
	else:
		score_label.text = "0"
		_score_anim_active = false

	# Coins gained 8-frame spinning fountain animation
	_gain_coins_target = maxi(0, coins_added)
	_gain_anim_t = 0.0
	_gain_anim_loops_target = 2 if _gain_coins_target > 0 else 1
	_gain_anim_active = true
	coins_gain_anim.visible = true
	coins_gain_anim.texture = COINS_GAIN_FRAMES[0]
	coins_gain_anim.modulate = Color.WHITE
	coins_added_label.text = "+0"

	# Total coins 7-frame stack animation + total_coins SFX (starts cleanly as gain finishes)
	_total_coins_target = maxi(0, GameState.coins)
	_total_coins_start = maxi(0, _total_coins_target - _gain_coins_target)
	total_coins_label.text = str(_total_coins_start)
	coins_total_anim.visible = false
	_total_anim_active = false
	_total_anim_t = 0.0
	_total_anim_delay = 0.45

	# Grade stamp pop-in
	grade_tex.scale = Vector2(0.45, 0.45)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(grade_tex, "scale", Vector2.ONE, 0.34)
	_active_tweens.append(tw)

	# New best score stamp + wooden splinter gib burst + crowd cheer SFX
	if is_new_best:
		SoundManager.play_sfx("new_high_score_crowd", -2.0)
		best_badge.scale = Vector2(1.85, 1.85)
		var btw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		btw.tween_property(best_badge, "scale", Vector2.ONE, 0.48)
		_active_tweens.append(btw)
		call_deferred("_spawn_new_best_gibs")


func _play_mission_row_effect(icon_wrap: Control, glow: TextureRect, eff: TextureRect, delay_sec: float) -> void:
	icon_wrap.scale = Vector2(0.25, 0.25)
	glow.modulate.a = 0.2
	var itw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	itw.tween_interval(delay_sec)
	itw.tween_property(icon_wrap, "scale", Vector2(1.22, 1.22), 0.16)
	itw.parallel().tween_property(glow, "modulate:a", 1.0, 0.14)
	itw.tween_property(icon_wrap, "scale", Vector2.ONE, 0.14)
	_active_tweens.append(itw)

	eff.visible = false
	eff.position.x = -24.0
	eff.scale = Vector2(0.65, 0.85)
	eff.modulate = Color(1.0, 0.95, 0.68, 0.0)
	var etw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	etw.tween_interval(delay_sec)
	etw.tween_callback(func(): eff.visible = true)
	etw.tween_property(eff, "modulate:a", 0.95, 0.10)
	etw.parallel().tween_property(eff, "position:x", 480.0, 0.44)
	etw.parallel().tween_property(eff, "scale", Vector2(1.3, 1.12), 0.22)
	etw.tween_property(eff, "modulate:a", 0.0, 0.16)
	etw.tween_callback(func(): eff.visible = false)
	_active_tweens.append(etw)


func _spawn_new_best_gibs() -> void:
	if not is_inside_tree():
		return
	var origin: Vector2 = best_badge.global_position + best_badge.size * 0.5 - gibs_layer.global_position
	var count: int = 15
	for i: int in range(count):
		var tex: Texture2D = NEW_BEST_GIB_TEXTURES[i % NEW_BEST_GIB_TEXTURES.size()]
		var sp := TextureRect.new()
		sp.texture = tex
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var sz: Vector2 = tex.get_size() * randf_range(0.75, 1.18)
		sp.size = sz
		sp.pivot_offset = sz * 0.5
		sp.position = origin - sz * 0.5 + Vector2(randf_range(-42.0, 42.0), randf_range(-18.0, 18.0))
		sp.rotation = randf_range(-PI, PI)
		gibs_layer.add_child(sp)

		var angle: float = randf_range(-PI * 0.92, -PI * 0.08)
		var speed: float = randf_range(210.0, 490.0)
		var vel := Vector2(cos(angle) * speed, sin(angle) * speed - randf_range(40.0, 120.0))
		_gibs.append({
			"node": sp,
			"vel": vel,
			"rot_speed": randf_range(-9.5, 9.5),
			"life": 0.0,
			"max_life": randf_range(1.25, 1.85),
		})


func _process(delta: float) -> void:
	if not visible:
		return

	# 1. Score roll-up + beat-synced score tick SFX
	if _score_anim_active:
		_score_anim_elapsed += delta
		var progress: float = clampf(_score_anim_elapsed / _score_anim_duration, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - progress, 2.2)
		var display_score: int = int(round(float(_score_target) * eased))
		score_label.text = str(display_score)

		_score_tick_accum += delta
		if _score_tick_accum >= 0.065:
			_score_tick_accum = 0.0
			SoundManager.play_sfx("stunt_feedback_score_tick", -7.0, lerpf(0.92, 1.24, progress))

		if progress >= 1.0:
			score_label.text = str(_score_target)
			_score_anim_active = false

	# 2. CoinsGainFrame1..8 spinning coin fountain animation
	if _gain_anim_active:
		_gain_anim_t += delta
		var fps: float = 14.0
		var total_frames: int = COINS_GAIN_FRAMES.size() * _gain_anim_loops_target
		var idx: int = int(floor(_gain_anim_t * fps))
		var gain_progress: float = clampf(float(idx) / float(maxi(1, total_frames - 1)), 0.0, 1.0)
		coins_added_label.text = "+%d" % int(round(float(_gain_coins_target) * gain_progress))

		if idx < total_frames:
			coins_gain_anim.texture = COINS_GAIN_FRAMES[idx % COINS_GAIN_FRAMES.size()]
			var bounce: float = 1.0 + sin(_gain_anim_t * 16.0) * 0.08
			caught_icon_wrap.scale = Vector2(bounce, bounce)
		else:
			_gain_anim_active = false
			coins_added_label.text = "+%d" % _gain_coins_target
			caught_icon_wrap.scale = Vector2.ONE
			coins_gain_anim.visible = false

	# 3. CoinsTotalFrame1..7 coin pile stack animation + total_coins SFX
	if _total_anim_delay > 0.0:
		_total_anim_delay -= delta
		if _total_anim_delay <= 0.0:
			_total_anim_active = true
			_total_anim_t = 0.0
			coins_total_anim.visible = true
			coins_total_anim.texture = COINS_TOTAL_FRAMES[0]
			coins_total_anim.modulate = Color.WHITE
			SoundManager.play_sfx("total_coins", -2.5)

	if _total_anim_active:
		_total_anim_t += delta
		var tfps: float = 10.5
		var tidx: int = int(floor(_total_anim_t * tfps))
		var tprog: float = clampf(float(tidx) / float(maxi(1, COINS_TOTAL_FRAMES.size() - 1)), 0.0, 1.0)
		var cur_total: int = int(round(lerpf(float(_total_coins_start), float(_total_coins_target), tprog)))
		total_coins_label.text = str(cur_total)

		if tidx < COINS_TOTAL_FRAMES.size():
			coins_total_anim.texture = COINS_TOTAL_FRAMES[tidx]
			var tscale: float = 1.0 + sin(tprog * PI) * 0.10
			total_icon_wrap.scale = Vector2(tscale, tscale)
		else:
			_total_anim_active = false
			total_coins_label.text = str(_total_coins_target)
			total_icon_wrap.scale = Vector2.ONE
			coins_total_anim.visible = false

	# 4. NewBestScoreGib1..3 gravity + rotation wooden splinters
	if not _gibs.is_empty():
		var gravity: float = 980.0
		var i: int = _gibs.size() - 1
		while i >= 0:
			var g: Dictionary = _gibs[i]
			var sp: TextureRect = g["node"]
			if not is_instance_valid(sp):
				_gibs.remove_at(i)
				i -= 1
				continue
			var life: float = float(g["life"]) + delta
			var max_life: float = float(g["max_life"])
			g["life"] = life
			var vel: Vector2 = g["vel"]
			vel.y += gravity * delta
			g["vel"] = vel
			sp.position += vel * delta
			sp.rotation += float(g["rot_speed"]) * delta
			if life > max_life * 0.65:
				var fade: float = clampf(1.0 - (life - max_life * 0.65) / (max_life * 0.35), 0.0, 1.0)
				sp.modulate.a = fade
			if life >= max_life:
				sp.queue_free()
				_gibs.remove_at(i)
			i -= 1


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
	_flash_loadout_hint("RIDER: %s%s" % [rider_name.to_upper(), suffix], Color(0.62, 1.0, 0.72, 1.0))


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
	_flash_loadout_hint("BOARD: %s%s" % [board_name.to_upper(), suffix], Color(0.58, 0.94, 1.0, 1.0))


func _refresh_loadout_label() -> void:
	var rider_name: String = str(GameState.get_hero_data().get("Name", "Rider")).to_upper()
	var board_name: String = str(GameState.get_board_data().get("Name", "Starter")).to_upper()
	loadout_hint_label.text = "RIDER: %s   |   BOARD: %s" % [rider_name, board_name]
	loadout_hint_label.modulate = Color(1.0, 0.94, 0.66, 1.0)
	loadout_hint_label.scale = Vector2.ONE


func _flash_loadout_hint(msg: String, color: Color) -> void:
	loadout_hint_label.text = msg
	loadout_hint_label.modulate = color
	loadout_hint_label.scale = Vector2(1.08, 1.08)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(loadout_hint_label, "scale", Vector2.ONE, 0.22)
	_active_tweens.append(tw)


func _clear_animations() -> void:
	for tw: Tween in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()
	for g: Dictionary in _gibs:
		var sp: TextureRect = g["node"]
		if is_instance_valid(sp):
			sp.queue_free()
	_gibs.clear()
	_score_anim_active = false
	_gain_anim_active = false
	_total_anim_active = false
	_total_anim_delay = 0.0
	caught_icon_wrap.scale = Vector2.ONE
	total_icon_wrap.scale = Vector2.ONE
