class_name ScoreSystem
extends Node

signal score_changed(total_score: int, combo_score: int, multiplier: int)
signal stunt_banner_updated(text: String, combo_score: int, multiplier: int)
signal fever_changed(ratio: float, active: bool)
signal fever_activated()
signal fever_deactivated()
signal combo_committed(combo_total: float, new_total_score: int)

# Exact original libextremeskater.so ScoreSystem constants:
# - Fever threshold: 600.0 (ScoreSystem::tick: 0x4fb830, no passive decay, no 10s duration timer!)
# - Fever ends ONLY when shield shatters on a lethal hit (0.4s Stuntman recovery -> stopFeverMode -> 0.5s grace)
# - Multiplier cap: 7 (ScoreSystem::incScoreMultiplier: 0x4fb6d0), Combo timeout: 2.5s
const FEVER_THRESHOLD: float = 600.0
const FEVER_POST_BREAK_GRACE: float = 0.5
const FEVER_COIN_POINTS: float = 15.0 # Exact Game::catchStar: addScore:15.0
const GRIND_MIN_SPEED_PX: float = 100.0 # Exact 20.0 m/s * PTM_RATIO(5.0)
const COMBO_TIMEOUT: float = 2.5
const MAX_MULTIPLIER: int = 7
const MAX_TOTAL_SCORE: float = 30000.0

# Exact original ScoreSystem::getBonusFromStunt (0x4f9dd4) fever point table (10..150, threshold 600.0).
# Continuous tricks tick at rate * delta; instant tricks add once per trigger.
const FEVER_STUNT_POINTS: Dictionary = {
	"Good Landing": 10.0,
	"5050Grind": 10.0,
	"180": 15.0,
	"360": 15.0,
	"540": 15.0,
	"720": 15.0,
	"900": 15.0,
	"Perfect Landing": 20.0,
	"Manual": 30.0,
	"Reversed Manual": 50.0,
	"BoardSlide": 30.0,
	"Wallride": 30.0,
	"No Feet": 30.0,
	"BackFlip": 30.0,
	"FrontFlip": 30.0,
	"TailGrab": 30.0,
	"NoseGrab": 30.0,
	"Indy": 50.0,
	"Pop shove it": 60.0,
	"RopeSlide": 30.0,
	"Tarzan Rope": 30.0,
	"Helicopter": 100.0,
	"Head Dive": 130.0,
	"Superman": 150.0,
	"Catch SlowDowner": 0.0,
}

# Level score point tiers (preserved to keep Type 24 score missions 2991..5996 / 1503 & EndMenu grade bands balanced)
const STUNT_POINTS: Dictionary = {
	"Good Landing": 80,
	"5050Grind": 110,
	"Catch SlowDowner": 100,
	"180": 140,
	"360": 260,
	"540": 390,
	"720": 560,
	"900": 800,
	"Perfect Landing": 150,
	"Manual": 120,
	"Reversed Manual": 160,
	"BoardSlide": 180,
	"Wallride": 180,
	"No Feet": 210,
	"BackFlip": 240,
	"FrontFlip": 240,
	"TailGrab": 160,
	"NoseGrab": 160,
	"Indy": 190,
	"Pop shove it": 230,
	"RopeSlide": 180,
	"Tarzan Rope": 200,
	"Helicopter": 400,
	"Head Dive": 380,
	"Superman": 420,
}

var total_score: float = 0.0
var combo_score: float = 0.0
var multiplier: int = 1
var combo_timer: float = 0.0
var combo_stunts: Array[String] = []
var max_single_combo_score: float = 0.0

var active_continuous_id: String = ""
var active_continuous_label: String = ""
var active_continuous_elapsed: float = 0.0

var fever_meter: float = 0.0
var fever_active: bool = false
var fever_grace_time_left: float = 0.0
var _rider_speed_px: float = 200.0


# Exact original EndMenu::calculateScoreCoins: formula from libextremeskater.so (0x47b6cc):
# clamp(floor(log10(score * 0.001 + 1.0) * 24.0), 0, 30)
static func calculate_score_coins(score: float) -> int:
	if score <= 0.0:
		return 0
	var log10_val: float = log(score * 0.001 + 1.0) / log(10.0)
	return clampi(int(floor(log10_val * 24.0)), 0, 30)


# Exact original EndMenu::getBonusCoins: (0x47ea84): Good=5, Great=10, Awesome=15
static func calculate_rank_bonus_coins(stars: int, score: int) -> int:
	if stars >= 3 or score >= 3500:
		return 15
	if stars >= 1 or score >= 1200:
		return 10
	return 5


func get_live_combo_total() -> float:
	return combo_score * float(multiplier)


func set_rider_speed(speed_px: float) -> void:
	_rider_speed_px = maxf(0.0, speed_px)


func is_in_fever_grace() -> bool:
	return fever_grace_time_left > 0.0


func get_fever_ratio() -> float:
	return clampf(fever_meter / FEVER_THRESHOLD, 0.0, 1.0)


func reset_all() -> void:
	total_score = 0.0
	combo_score = 0.0
	multiplier = 1
	combo_timer = 0.0
	combo_stunts.clear()
	max_single_combo_score = 0.0
	active_continuous_id = ""
	active_continuous_label = ""
	active_continuous_elapsed = 0.0
	_rider_speed_px = 200.0
	reset_fever_mode()
	score_changed.emit(0, 0, 1)
	stunt_banner_updated.emit("", 0, 1)


# Exact ScoreSystem::resetFeverMode (0x4fb7a8): immediate full reset (used on level start / full retry)
func reset_fever_mode() -> void:
	var was_active: bool = fever_active
	fever_meter = 0.0
	fever_grace_time_left = 0.0
	fever_active = false
	if was_active:
		fever_deactivated.emit()
	fever_changed.emit(0.0, false)


# Exact Game::reload: checkpoint restoration (restores SavePoint.feverModePoints!)
func restore_fever_meter(saved_meter: float) -> void:
	fever_grace_time_left = 0.0
	fever_meter = clampf(saved_meter, 0.0, FEVER_THRESHOLD)
	if fever_meter >= FEVER_THRESHOLD:
		var was_active: bool = fever_active
		fever_active = true
		if not was_active:
			fever_activated.emit()
		fever_changed.emit(1.0, true)
	else:
		var was_active: bool = fever_active
		fever_active = false
		if was_active:
			fever_deactivated.emit()
		fever_changed.emit(get_fever_ratio(), false)


# Exact ScoreSystem::stopFeverMode (0x4fb7b4): called 0.4s after shield shatter!
# Immediately resets fever_meter = 0.0 and starts 0.5s post-break rebound invulnerability grace.
func stop_fever_mode() -> void:
	if not fever_active and fever_meter <= 0.0:
		return
	fever_meter = 0.0
	if fever_active:
		fever_grace_time_left = FEVER_POST_BREAK_GRACE
	else:
		fever_grace_time_left = 0.0
	# Immediately update HUD so the 8 orbs & flame clear upon shield break!
	fever_changed.emit(0.0, false)


func add_instant_stunt(stunt_id: String, display_name: String, count: int = 1) -> void:
	var was_empty_combo: bool = combo_score <= 0.0 and active_continuous_id == ""
	var prev_mult: int = multiplier
	var base: float = float(STUNT_POINTS.get(stunt_id, 150))
	var pts: float = base * maxf(1.0, float(count) * 0.85)
	combo_score += pts
	multiplier = mini(MAX_MULTIPLIER, multiplier + 1)
	combo_timer = COMBO_TIMEOUT
	if combo_stunts.is_empty() or combo_stunts[combo_stunts.size() - 1] != display_name:
		combo_stunts.append(display_name)
		if combo_stunts.size() > 3:
			combo_stunts.pop_front()
	if was_empty_combo or multiplier > prev_mult:
		var pitch: float = clampf(0.95 + float(multiplier) * 0.04, 0.95, 1.35)
		SoundManager.play_sfx("stunt_feedback_combo_enter", -4.5, pitch)
	_update_peak_combo()

	# Exact ScoreSystem::performedStunt:Num: adds getBonusFromStunt(stunt) directly to feverModeScore
	var fever_pts: float = float(FEVER_STUNT_POINTS.get(stunt_id, 30.0))
	if fever_pts > 0.0:
		_add_fever(fever_pts)
	_emit_updates()


func add_awesome_bonus(bonus_name: String, points: int) -> void:
	var was_empty_combo: bool = combo_score <= 0.0 and active_continuous_id == ""
	var prev_mult: int = multiplier
	var pts: float = float(maxi(points, 100))
	combo_score += pts
	multiplier = mini(MAX_MULTIPLIER, multiplier + 1)
	combo_timer = COMBO_TIMEOUT
	var lbl: String = bonus_name.to_upper() if bonus_name != "" else "AWESOME!"
	combo_stunts.append(lbl)
	if combo_stunts.size() > 3:
		combo_stunts.pop_front()
	if was_empty_combo or multiplier > prev_mult:
		var pitch: float = clampf(0.95 + float(multiplier) * 0.04, 0.95, 1.35)
		SoundManager.play_sfx("stunt_feedback_combo_enter", -4.5, pitch)
	_update_peak_combo()

	# Exact ScoreSystem::performAwesomeAreaStunt: adds area.points directly to feverModeScore
	if points > 0:
		_add_fever(float(points))
	_emit_updates()


func add_coin_score(is_gold: bool) -> void:
	var pts: float = 100.0 if is_gold else 25.0
	total_score = minf(MAX_TOTAL_SCORE, total_score + pts)
	# Exact Game::catchStar: calls [scoreSystem addScore:15.0] -> +15.0 to feverModeScore
	_add_fever(FEVER_COIN_POINTS)
	score_changed.emit(int(total_score), int(combo_score), multiplier)


func start_continuous_stunt(stunt_id: String, display_name: String) -> void:
	var was_empty_combo: bool = combo_score <= 0.0 and active_continuous_id == ""
	var prev_mult: int = multiplier
	active_continuous_id = stunt_id
	active_continuous_label = display_name
	active_continuous_elapsed = 0.0
	combo_timer = COMBO_TIMEOUT
	multiplier = mini(MAX_MULTIPLIER, multiplier + 1)
	if combo_stunts.is_empty() or combo_stunts[combo_stunts.size() - 1] != display_name:
		combo_stunts.append(display_name)
		if combo_stunts.size() > 3:
			combo_stunts.pop_front()
	if was_empty_combo or multiplier > prev_mult:
		var pitch: float = clampf(0.95 + float(multiplier) * 0.04, 0.95, 1.35)
		SoundManager.play_sfx("stunt_feedback_combo_enter", -4.5, pitch)
	_emit_updates()


func end_continuous_stunt(stunt_id: String) -> void:
	if active_continuous_id == stunt_id:
		active_continuous_id = ""
		active_continuous_label = ""
		active_continuous_elapsed = 0.0


func flush_combo(success: bool) -> void:
	if combo_score > 0.0:
		var gained: float = 0.0
		if success:
			gained = combo_score * float(multiplier)
			if gained > max_single_combo_score:
				max_single_combo_score = gained
			total_score = minf(MAX_TOTAL_SCORE, total_score + gained)
			SoundManager.play_sfx("stunt_feedback_score_tick", -4.5)
			SoundManager.play_sfx("stunt_feedback_exit", -4.0)
		combo_score = 0.0
		multiplier = 1
		combo_timer = 0.0
		combo_stunts.clear()
		_emit_updates()
		if success and gained > 0.0:
			combo_committed.emit(gained, int(total_score))


func cancel_combo_on_crash() -> void:
	active_continuous_id = ""
	active_continuous_label = ""
	active_continuous_elapsed = 0.0
	flush_combo(false)
	if fever_active:
		fever_active = false
		fever_grace_time_left = 0.0
		fever_meter = 0.0
		fever_deactivated.emit()
		fever_changed.emit(0.0, false)


func _update_peak_combo() -> void:
	var live_total: float = combo_score * float(multiplier)
	if live_total > max_single_combo_score:
		max_single_combo_score = live_total


func _add_fever(amount: float) -> void:
	if amount <= 0.0:
		return
	# While shield is intact & active (not in post-break grace), meter stays full at 600.0
	if fever_active and fever_grace_time_left <= 0.0:
		fever_meter = FEVER_THRESHOLD
		return
	fever_meter = minf(FEVER_THRESHOLD, fever_meter + amount)
	if fever_meter >= FEVER_THRESHOLD and not fever_active:
		fever_active = true
		fever_grace_time_left = 0.0
		SoundManager.play_sfx("feverMode_enter", -2.0)
		fever_activated.emit()
		fever_changed.emit(1.0, true)
	else:
		# During 0.5s post-break grace, HUD still displays newly earned fever progress (not flaming!)
		var hud_active: bool = fever_active and fever_grace_time_left <= 0.0
		fever_changed.emit(get_fever_ratio(), hud_active)


func _process(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	if active_continuous_id != "":
		active_continuous_elapsed += delta
		# Exact ScoreSystem::tick: 5050Grind only scores when rider speed >= 20 m/s (100 px/s)
		var allow_tick: bool = true
		if active_continuous_id == "5050Grind" and _rider_speed_px < GRIND_MIN_SPEED_PX:
			allow_tick = false
		if allow_tick:
			var rate: float = float(STUNT_POINTS.get(active_continuous_id, 140))
			var add_pts: float = rate * delta
			combo_score += add_pts
			combo_timer = COMBO_TIMEOUT
			_update_peak_combo()
			var fever_rate: float = float(FEVER_STUNT_POINTS.get(active_continuous_id, 30.0))
			if fever_rate > 0.0:
				_add_fever(fever_rate * delta)
			_emit_updates()
	elif combo_score > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			flush_combo(true)

	# Exact ScoreSystem::tick: post-break grace timer (0.5s after stopFeverMode)
	# Notice there is NO passive decay and NO 10s duration limit!
	if fever_grace_time_left > 0.0:
		fever_grace_time_left -= delta
		if fever_grace_time_left <= 0.0:
			fever_grace_time_left = 0.0
			if fever_active:
				fever_active = false
				fever_deactivated.emit()
				# If player somehow refilled >= 600 during grace, immediately activate fresh shield
				if fever_meter >= FEVER_THRESHOLD:
					fever_active = true
					SoundManager.play_sfx("feverMode_enter", -2.0)
					fever_activated.emit()
					fever_changed.emit(1.0, true)
				else:
					fever_changed.emit(get_fever_ratio(), false)


func _emit_updates() -> void:
	score_changed.emit(int(total_score), int(combo_score), multiplier)
	var banner: String = " + ".join(combo_stunts) if not combo_stunts.is_empty() else ""
	stunt_banner_updated.emit(banner, int(combo_score), multiplier)
