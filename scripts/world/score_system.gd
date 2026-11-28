class_name ScoreSystem
extends Node

signal score_changed(total_score: int, combo_score: int, multiplier: int)
signal stunt_banner_updated(text: String, combo_score: int, multiplier: int)
signal fever_changed(ratio: float, active: bool)
signal fever_activated()
signal fever_deactivated()

const FEVER_THRESHOLD := 1000.0
const FEVER_DURATION := 10.0
const COMBO_TIMEOUT := 2.4

const STUNT_POINTS := {
	"BackFlip": 250,
	"FrontFlip": 250,
	"180": 150,
	"900": 800,
	"Pop shove it": 200,
	"Helicopter": 450,
	"Perfect Landing": 150,
	"Catch SlowDowner": 100,
	"BoardSlide": 180,
	"5050Grind": 120,
	"Manual": 110,
	"Reversed Manual": 140,
	"Indy": 160,
	"NoseGrab": 170,
	"TailGrab": 170,
	"Superman": 320,
	"Head Dive": 340,
	"RopeSlide": 180,
	"Tarzan Rope": 200,
}

var total_score: float = 0.0
var combo_score: float = 0.0
var multiplier: int = 1
var combo_timer: float = 0.0
var combo_stunts: Array[String] = []

var active_continuous_id: String = ""
var active_continuous_label: String = ""
var active_continuous_elapsed: float = 0.0

var fever_meter: float = 0.0
var fever_active: bool = false
var fever_time_left: float = 0.0


func reset_all() -> void:
	total_score = 0.0
	combo_score = 0.0
	multiplier = 1
	combo_timer = 0.0
	combo_stunts.clear()
	active_continuous_id = ""
	active_continuous_label = ""
	active_continuous_elapsed = 0.0
	fever_meter = 0.0
	if fever_active:
		fever_active = false
		fever_deactivated.emit()
	fever_time_left = 0.0
	score_changed.emit(0, 0, 1)
	fever_changed.emit(0.0, false)
	stunt_banner_updated.emit("", 0, 1)


func add_instant_stunt(stunt_id: String, display_name: String, count: int = 1) -> void:
	var base: float = float(STUNT_POINTS.get(stunt_id, 150))
	var pts := base * maxf(1.0, float(count) * 0.85)
	combo_score += pts
	multiplier = mini(12, multiplier + 1)
	combo_timer = COMBO_TIMEOUT
	if combo_stunts.is_empty() or combo_stunts[combo_stunts.size() - 1] != display_name:
		combo_stunts.append(display_name)
		if combo_stunts.size() > 3:
			combo_stunts.pop_front()
	_add_fever(pts * 0.65)
	_emit_updates()


func add_awesome_bonus(bonus_name: String, points: int) -> void:
	var pts := float(maxi(points, 100))
	combo_score += pts
	multiplier = mini(12, multiplier + 1)
	combo_timer = COMBO_TIMEOUT
	var lbl := bonus_name.to_upper() if bonus_name != "" else "AWESOME!"
	combo_stunts.append(lbl)
	if combo_stunts.size() > 3:
		combo_stunts.pop_front()
	_add_fever(pts * 0.5)
	_emit_updates()


func add_coin_score(is_gold: bool) -> void:
	var pts := 100.0 if is_gold else 25.0
	total_score += pts
	_add_fever(pts * 0.6)
	score_changed.emit(int(total_score), int(combo_score), multiplier)


func start_continuous_stunt(stunt_id: String, display_name: String) -> void:
	active_continuous_id = stunt_id
	active_continuous_label = display_name
	active_continuous_elapsed = 0.0
	combo_timer = COMBO_TIMEOUT
	multiplier = mini(12, multiplier + 1)
	if combo_stunts.is_empty() or combo_stunts[combo_stunts.size() - 1] != display_name:
		combo_stunts.append(display_name)
		if combo_stunts.size() > 3:
			combo_stunts.pop_front()
	_emit_updates()


func end_continuous_stunt(stunt_id: String) -> void:
	if active_continuous_id == stunt_id:
		active_continuous_id = ""
		active_continuous_label = ""
		active_continuous_elapsed = 0.0


func flush_combo(success: bool) -> void:
	if combo_score > 0.0:
		if success:
			var gained := combo_score * float(multiplier)
			total_score += gained
			SoundManager.play_sfx("stunt_feedback_exit", -4.0)
		combo_score = 0.0
		multiplier = 1
		combo_timer = 0.0
		combo_stunts.clear()
		_emit_updates()


func cancel_combo_on_crash() -> void:
	active_continuous_id = ""
	active_continuous_label = ""
	active_continuous_elapsed = 0.0
	flush_combo(false)
	if fever_active:
		fever_active = false
		fever_time_left = 0.0
		fever_meter = 0.0
		fever_deactivated.emit()
		fever_changed.emit(0.0, false)


func _add_fever(amount: float) -> void:
	if fever_active:
		fever_time_left = minf(FEVER_DURATION, fever_time_left + amount * 0.0025)
		fever_changed.emit(fever_time_left / FEVER_DURATION, true)
		return
	fever_meter = minf(FEVER_THRESHOLD, fever_meter + amount)
	if fever_meter >= FEVER_THRESHOLD:
		fever_active = true
		fever_time_left = FEVER_DURATION
		SoundManager.play_sfx("feverMode_enter", -2.0)
		fever_activated.emit()
		fever_changed.emit(1.0, true)
	else:
		fever_changed.emit(fever_meter / FEVER_THRESHOLD, false)


func _process(delta: float) -> void:
	if active_continuous_id != "":
		active_continuous_elapsed += delta
		var rate: float = float(STUNT_POINTS.get(active_continuous_id, 140))
		var add_pts := rate * delta
		combo_score += add_pts
		combo_timer = COMBO_TIMEOUT
		_add_fever(add_pts * 0.72)
		_emit_updates()
	elif combo_score > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			flush_combo(true)

	if fever_active:
		fever_time_left -= delta
		if fever_time_left <= 0.0:
			fever_active = false
			fever_meter = 0.0
			fever_time_left = 0.0
			SoundManager.play_sfx("feverMode_exit", -3.0)
			fever_deactivated.emit()
			fever_changed.emit(0.0, false)
		else:
			fever_changed.emit(fever_time_left / FEVER_DURATION, true)


func _emit_updates() -> void:
	score_changed.emit(int(total_score), int(combo_score), multiplier)
	var banner := " + ".join(combo_stunts) if not combo_stunts.is_empty() else ""
	stunt_banner_updated.emit(banner, int(combo_score), multiplier)
