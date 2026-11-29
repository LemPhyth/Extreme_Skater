class_name MissionTracker
extends Node

signal mission_completed(slot_index: int, description: String)

# 1:1 hierarchical state-machine evaluator for Extreme Skater's official mission graphs
# across all 78 levels:
#   Type 13: SimpleLevelAchievement (instant & continuous stunts, wildcards Trick / Air Trick)
#   Type 14: CounterComposedLevelAchievement (repeat any child subgraph N times)
#   Type 15: SequenceComposedLevelAchievement (strict ordered indexTurn state machine)
#   Type 16: DuringComposedLevelAchievement (duringWhat 2/5/6/7/8/9/15/16/17/18/21/22/23)
#   Type 17: GroupComposedLevelAchievement (AND / OR over arbitrary child subgraphs)
#   Type 18: TimeCounterComposedLevelAchievement (isExpire=false: hold/perform for N sec)
#            & TimerComposedLevelAchievement (isExpire=true: finish child within N sec window)
#   Type 21: AwesomeAreaAchievement (requires visiting ALL listed area IDs while enabled)
#   Type 24: TestComposedLevelAchievement (testType 0..5 evaluated when linked child completes
#            and at goal line via on_goal_reached)

const GRAB_STUNTS: Array[String] = ["Indy", "NoseGrab", "TailGrab"]
const SPIN_STUNTS: Array[String] = ["180", "360", "540", "720", "900"]
const NON_STUNT_EVENTS: Array[String] = [
	"Die",
	"Gain FeverMode",
	"Catch Token",
	"Catch Boost",
	"Catch SlowDowner",
]
const AIR_STUNTS: Array[String] = [
	"BackFlip",
	"FrontFlip",
	"180",
	"360",
	"540",
	"720",
	"900",
	"Pop shove it",
	"Helicopter",
	"Indy",
	"NoseGrab",
	"TailGrab",
	"Superman",
	"Head Dive",
	"No Feet",
]

# Maps duringWhat integer codes (verified against libextremeskater.so) to matching stunt IDs.
# Code 2 is a situation (in mid-air: not is_grounded), handled separately from stunts.
const DURING_STUNT_MAP: Dictionary = {
	5: ["Indy", "NoseGrab", "TailGrab"], # Any grab trick
	6: ["NoseGrab"],
	7: ["Indy"],
	8: ["Manual"],
	9: ["Reversed Manual"],
	15: ["BackFlip"],
	16: ["FrontFlip"],
	17: ["5050Grind"],
	18: ["BoardSlide"],
	21: ["Helicopter"],
	22: ["Head Dive"],
	23: ["Superman"],
}

var mission_descriptions: Array[String] = ["", "", ""]
var mission_completed_flags: Array[bool] = [false, false, false]

# Parsed mission graph topology
var _nodes: Dictionary = {} # node_id (int) -> Dictionary
var _root_slots: Array[int] = [-1, -1, -1] # slot 0..2 -> root node_id
var _parent_of: Dictionary = {} # node_id (int) -> parent node_id (int, -1 if root)
var _root_slot_of: Dictionary = {} # root node_id (int) -> slot (0..2)
var _under_hold_timer: Dictionary = {} # node_id (int) -> bool (descendant of T18 isExpire=false)

# Per-node runtime state
var _state: Dictionary = {} # node_id (int) -> Dictionary

# Run-wide telemetry & active conditions
var _stunt_counts_run: Dictionary = {}
var _continuous_durations: Dictionary = {}
var _active_stunts: Dictionary = {} # stunt_id -> held seconds
var _instant_active_windows: Dictionary = {} # stunt_id -> remaining active seconds (e.g. instant Helicopter burst)
var _active_awesome_ids: Dictionary = {} # area_id -> true
var _visited_awesome_ids: Dictionary = {} # area_id -> true

var _is_grounded: bool = true
var _fever_active: bool = false
var _max_speed_reached: float = 0.0
var _total_score: int = 0
var _current_combo_score: float = 0.0
var _max_single_combo_score: float = 0.0
var _run_elapsed_time: float = 0.0
var _run_coin_tokens_count: int = 0
var _deaths: int = 0


func setup(descriptions: Array, mission_graph_json: String) -> void:
	mission_descriptions = ["", "", ""]
	for i: int in range(mini(3, descriptions.size())):
		mission_descriptions[i] = str(descriptions[i])
	mission_completed_flags = [false, false, false]

	_nodes.clear()
	_root_slots = [-1, -1, -1]
	_parent_of.clear()
	_root_slot_of.clear()
	_under_hold_timer.clear()
	_state.clear()

	if mission_graph_json != "":
		var parsed: Variant = JSON.parse_string(mission_graph_json)
		if parsed is Dictionary:
			var parsed_dict: Dictionary = parsed as Dictionary
			for k: Variant in parsed_dict.keys():
				var id_int: int = int(k)
				var raw_item: Variant = parsed_dict[k]
				if raw_item is Dictionary:
					var item: Dictionary = raw_item as Dictionary
					_nodes[id_int] = item
					_parent_of[id_int] = -1
					var diff: int = int(item.get("difficulty", 0))
					if diff >= 1 and diff <= 3:
						_root_slots[diff - 1] = id_int
						_root_slot_of[id_int] = diff - 1

			for nid: int in _nodes.keys():
				var n: Dictionary = _nodes[nid]
				var links: Array = n.get("links", [])
				for lk: Variant in links:
					var cid: int = int(lk)
					if _nodes.has(cid):
						_parent_of[cid] = nid

			for nid: int in _nodes.keys():
				_under_hold_timer[nid] = _compute_under_hold_timer(nid)
				_state[nid] = _make_node_state()

	reset_run_counters()


func _compute_under_hold_timer(node_id: int) -> bool:
	var cur: int = int(_parent_of.get(node_id, -1))
	var guard: int = 0
	while cur != -1 and guard < 16:
		guard += 1
		if _nodes.has(cur):
			var pn: Dictionary = _nodes[cur]
			if int(pn.get("Type", 0)) == 18 and not bool(pn.get("isExpire", false)):
				return true
		cur = int(_parent_of.get(cur, -1))
	return false


func _make_node_state() -> Dictionary:
	return {
		"enabled": false,
		"completed": false,
		"count": 0,
		"index_turn": 0,
		"during_started": false,
		"elapsed": 0.0,
		"is_counting": false,
		"visited_areas": {},
		"simple_active": false,
	}


func reset_run_counters() -> void:
	_stunt_counts_run.clear()
	_continuous_durations.clear()
	_active_stunts.clear()
	_instant_active_windows.clear()
	_active_awesome_ids.clear()
	_visited_awesome_ids.clear()
	_is_grounded = true
	_fever_active = false
	_max_speed_reached = 0.0
	_total_score = 0
	_current_combo_score = 0.0
	_max_single_combo_score = 0.0
	_run_elapsed_time = 0.0
	_run_coin_tokens_count = 0
	_deaths = 0

	for nid: int in _nodes.keys():
		_state[nid] = _make_node_state()

	for slot: int in range(3):
		var rid: int = _root_slots[slot]
		if rid != -1 and _nodes.has(rid) and not mission_completed_flags[slot]:
			_enable_node(rid)


# --- Public Gameplay Event Hooks ---

func on_stunt_performed(stunt_id: String, count: int = 1) -> void:
	var inc: int = maxi(1, count)
	_stunt_counts_run[stunt_id] = int(_stunt_counts_run.get(stunt_id, 0)) + inc
	if _is_actual_stunt(stunt_id):
		_stunt_counts_run["Trick"] = int(_stunt_counts_run.get("Trick", 0)) + 1
		if _is_air_stunt(stunt_id):
			_stunt_counts_run["Air Trick"] = int(_stunt_counts_run.get("Air Trick", 0)) + 1

	# Open a short active window for stunts that can serve as a During condition or Hold timer
	# even when triggered via instant stunt_performed (e.g. Helicopter in Skater.gd).
	var opened_window: bool = false
	if stunt_id == "Helicopter" and not _active_stunts.has("Helicopter"):
		var was_windowed: bool = _instant_active_windows.has("Helicopter")
		_instant_active_windows["Helicopter"] = 0.60
		opened_window = not was_windowed

	if opened_window:
		_dispatch_during_stunt_started(stunt_id)

	_dispatch_simple_instant_stunt(stunt_id)
	_check_fallback_missions()


func on_continuous_started(stunt_id: String) -> void:
	var already_active: bool = _active_stunts.has(stunt_id)
	_instant_active_windows.erase(stunt_id)
	if not already_active:
		_active_stunts[stunt_id] = 0.0
	_stunt_counts_run[stunt_id] = int(_stunt_counts_run.get(stunt_id, 0)) + 1
	if _is_actual_stunt(stunt_id):
		_stunt_counts_run["Trick"] = int(_stunt_counts_run.get("Trick", 0)) + 1
		if _is_air_stunt(stunt_id):
			_stunt_counts_run["Air Trick"] = int(_stunt_counts_run.get("Air Trick", 0)) + 1

	_dispatch_during_stunt_started(stunt_id)
	_dispatch_simple_continuous_started(stunt_id)
	_check_fallback_missions()


func on_continuous_ended(stunt_id: String) -> void:
	var had_active: bool = _active_stunts.has(stunt_id)
	_active_stunts.erase(stunt_id)
	_instant_active_windows.erase(stunt_id)
	if had_active:
		_dispatch_simple_continuous_ended(stunt_id)
		_dispatch_during_stunt_ended(stunt_id)


func on_grounded_changed(grounded: bool) -> void:
	if _is_grounded == grounded:
		return
	_is_grounded = grounded
	if not grounded:
		_dispatch_during_situation_started(2)
	else:
		_dispatch_during_situation_ended(2)


func on_fever_activated() -> void:
	_fever_active = true
	_stunt_counts_run["Gain FeverMode"] = int(_stunt_counts_run.get("Gain FeverMode", 0)) + 1
	_dispatch_simple_instant_stunt("Gain FeverMode")
	_check_fallback_missions()


func on_fever_deactivated() -> void:
	_fever_active = false


func on_coin_collected(tokens_count_in_run: int = -1, _is_gold: bool = true) -> void:
	if tokens_count_in_run >= 0:
		_run_coin_tokens_count = tokens_count_in_run
	else:
		_run_coin_tokens_count += 1
	_stunt_counts_run["Catch Token"] = int(_stunt_counts_run.get("Catch Token", 0)) + 1
	_dispatch_simple_instant_stunt("Catch Token")


func on_boost_caught() -> void:
	_stunt_counts_run["Catch Boost"] = int(_stunt_counts_run.get("Catch Boost", 0)) + 1
	_dispatch_simple_instant_stunt("Catch Boost")


func on_combo_committed(combo_total: float, new_total_score: int) -> void:
	_total_score = maxi(_total_score, new_total_score)
	if combo_total > _max_single_combo_score:
		_max_single_combo_score = combo_total
	_current_combo_score = 0.0
	_check_pending_single_trick_score_tests()


func on_awesome_area_entered(area_id: int) -> void:
	_active_awesome_ids[area_id] = true
	_visited_awesome_ids[area_id] = true
	_dispatch_awesome_area_entered(area_id)


func on_awesome_area_exited(area_id: int) -> void:
	_active_awesome_ids.erase(area_id)


func on_player_died() -> void:
	_deaths += 1
	_stunt_counts_run["Die"] = int(_stunt_counts_run.get("Die", 0)) + 1
	_dispatch_simple_instant_stunt("Die")

	# End all active continuous stunts, instant windows, air state, and fever
	var active_keys: Array = _active_stunts.keys()
	_active_stunts.clear()
	for sid_v: Variant in active_keys:
		var sid: String = str(sid_v)
		_dispatch_simple_continuous_ended(sid)
		_dispatch_during_stunt_ended(sid)

	var win_keys: Array = _instant_active_windows.keys()
	_instant_active_windows.clear()
	for sid_v: Variant in win_keys:
		var sid: String = str(sid_v)
		_dispatch_simple_continuous_ended(sid)
		_dispatch_during_stunt_ended(sid)

	if not _is_grounded:
		_is_grounded = true
		_dispatch_during_situation_ended(2)

	_active_awesome_ids.clear()
	_fever_active = false
	_current_combo_score = 0.0

	# Reset unfinished single-run / sequence / during / timer mission progress without revoking completed missions
	for slot: int in range(3):
		if mission_completed_flags[slot]:
			continue
		var rid: int = _root_slots[slot]
		if rid == -1 or not _nodes.has(rid):
			continue
		var low_desc: String = mission_descriptions[slot].to_lower()
		var requires_single_go: bool = ("in 1 go" in low_desc) or ("without dying" in low_desc)
		var root_type: int = int(_nodes[rid].get("Type", 0))
		if requires_single_go or root_type in [15, 16, 18]:
			_disable_node(rid)
			_enable_node(rid)
		else:
			_reset_volatile_subtrees(rid)


func on_goal_reached(elapsed_sec: float, coins_count: int, total_score: int, deaths: int) -> void:
	_run_elapsed_time = elapsed_sec
	_run_coin_tokens_count = coins_count
	_total_score = total_score
	_deaths = deaths

	for slot: int in range(3):
		if mission_completed_flags[slot]:
			continue
		var rid: int = _root_slots[slot]
		if rid == -1 or not _nodes.has(rid):
			continue
		var n: Dictionary = _nodes[rid]
		if int(n.get("Type", 0)) != 24:
			continue
		var st: Dictionary = _state[rid]
		if not bool(st["enabled"]):
			continue
		var tt: int = int(n.get("testType", 0))
		var tv: float = float(n.get("testValue", 0.0))
		var links: Array = n.get("links", [])

		# Finish-line Type 24 checks (score / coins / time / no-death) whose trigger child is a finish-area T21
		# or has no linked child. Never bypass non-goal compound children like T16 (e.g. p0_08 Devil's Mouth).
		var is_goal_test: bool = false
		if tt in [0, 2, 3, 4]:
			if links.is_empty():
				is_goal_test = true
			else:
				var first_child_id: int = int(links[0])
				if _nodes.has(first_child_id) and int(_nodes[first_child_id].get("Type", 0)) == 21:
					is_goal_test = true
		elif tt == 1:
			# Final combo flush at the goal line may satisfy a single-trick score target
			is_goal_test = true

		if is_goal_test and _check_test_condition(tt, tv):
			st["completed"] = true
			st["enabled"] = false
			for lk: Variant in links:
				_disable_node(int(lk))
			_complete_node(rid)


func update_stats(
	delta: float,
	speed_px: float,
	score: int,
	is_grounded: bool = true,
	current_combo_score: float = 0.0,
	run_elapsed_sec: float = -1.0,
	coins_count: int = -1
) -> void:
	_total_score = score
	_current_combo_score = current_combo_score
	if current_combo_score > _max_single_combo_score:
		_max_single_combo_score = current_combo_score
	if speed_px > _max_speed_reached:
		_max_speed_reached = speed_px
	if run_elapsed_sec >= 0.0:
		_run_elapsed_time = run_elapsed_sec
	else:
		_run_elapsed_time += delta
	if coins_count >= 0:
		_run_coin_tokens_count = coins_count

	on_grounded_changed(is_grounded)

	if not _active_stunts.is_empty():
		for sid_v: Variant in _active_stunts.keys():
			var sid: String = str(sid_v)
			var dur: float = float(_active_stunts[sid]) + delta
			_active_stunts[sid] = dur
			var prev_best: float = float(_continuous_durations.get(sid, 0.0))
			if dur > prev_best:
				_continuous_durations[sid] = dur

	if not _instant_active_windows.is_empty():
		var expired_wins: Array[String] = []
		for sid_v: Variant in _instant_active_windows.keys():
			var sid: String = str(sid_v)
			var rem: float = float(_instant_active_windows[sid]) - delta
			if rem <= 0.0:
				expired_wins.append(sid)
			else:
				_instant_active_windows[sid] = rem
		for sid: String in expired_wins:
			_instant_active_windows.erase(sid)
			_dispatch_simple_continuous_ended(sid)
			_dispatch_during_stunt_ended(sid)

	_tick_timers(delta)
	_check_pending_single_trick_score_tests()


# --- Graph Enable / Disable / Lifecycle ---

func _enable_node(node_id: int) -> void:
	if not _nodes.has(node_id):
		return
	var n: Dictionary = _nodes[node_id]
	var st: Dictionary = _state[node_id]
	var t: int = int(n.get("Type", 0))

	st["enabled"] = true
	st["completed"] = false
	st["count"] = 0
	st["index_turn"] = 0
	st["during_started"] = false
	st["elapsed"] = 0.0
	st["is_counting"] = false
	st["visited_areas"] = {}
	st["simple_active"] = false

	var links: Array = n.get("links", [])
	match t:
		13:
			# If a continuous stunt is ALREADY being held when a non-hold-timer T13 becomes enabled
			# (e.g. entering a sequence entry trigger while already Boardsliding/Grabbing), satisfy it!
			if not bool(_under_hold_timer.get(node_id, false)):
				var target_stunt: String = str(n.get("stuntType", ""))
				for active_sid_v: Variant in _active_stunts.keys():
					if _stunt_matches_simple(target_stunt, str(active_sid_v)):
						_notify_parent_started(node_id)
						st["completed"] = true
						st["enabled"] = false
						_complete_node(node_id)
						return
		14: # Counter
			for lk: Variant in links:
				_enable_node(int(lk))
		15: # Sequence: enable ONLY step 0
			for lk: Variant in links:
				_disable_node(int(lk))
			if not links.is_empty():
				_enable_node(int(links[0]))
		16: # During: children stay disabled until the duringWhat state/stunt is active
			for lk: Variant in links:
				_disable_node(int(lk))
			var dw: int = int(n.get("duringWhat", 0))
			if _is_during_condition_active(dw):
				_activate_during(node_id)
		17: # Group (AND / OR)
			for lk: Variant in links:
				_enable_node(int(lk))
		18: # Timer / TimeCounter
			for lk: Variant in links:
				_enable_node(int(lk))
		21: # AwesomeArea
			pass
		24: # Test
			for lk: Variant in links:
				_enable_node(int(lk))


func _disable_node(node_id: int) -> void:
	if not _nodes.has(node_id):
		return
	var n: Dictionary = _nodes[node_id]
	var st: Dictionary = _state[node_id]
	st["enabled"] = false
	st["completed"] = false
	st["count"] = 0
	st["index_turn"] = 0
	st["during_started"] = false
	st["elapsed"] = 0.0
	st["is_counting"] = false
	st["visited_areas"] = {}
	st["simple_active"] = false

	var links: Array = n.get("links", [])
	for lk: Variant in links:
		_disable_node(int(lk))


func _reset_volatile_subtrees(node_id: int) -> void:
	if not _nodes.has(node_id):
		return
	var n: Dictionary = _nodes[node_id]
	var st: Dictionary = _state[node_id]
	if not bool(st["enabled"]):
		return
	var t: int = int(n.get("Type", 0))
	if t in [15, 16, 18]:
		_disable_node(node_id)
		_enable_node(node_id)
		return
	var links: Array = n.get("links", [])
	for lk: Variant in links:
		_reset_volatile_subtrees(int(lk))


func _notify_parent_started(child_id: int) -> void:
	var pid: int = int(_parent_of.get(child_id, -1))
	if pid == -1 or not _nodes.has(pid):
		return
	var pn: Dictionary = _nodes[pid]
	var pst: Dictionary = _state[pid]
	if not bool(pst["enabled"]):
		return
	var pt: int = int(pn.get("Type", 0))
	match pt:
		14: # Counter
			if int(pst["count"]) == 0:
				_notify_parent_started(pid)
		15: # Sequence: only step 0 propagates start up to parent (e.g. T18 isExpire=true)
			var links: Array = pn.get("links", [])
			if int(pst["index_turn"]) == 0 and not links.is_empty() and int(links[0]) == child_id:
				_notify_parent_started(pid)
		16: # During
			_notify_parent_started(pid)
		17: # Group
			_notify_parent_started(pid)
		18: # Timer / TimeCounter
			var is_expire: bool = bool(pn.get("isExpire", false))
			if is_expire:
				pst["elapsed"] = 0.0
				pst["is_counting"] = true
				_notify_parent_started(pid)
			else:
				if not bool(pst["is_counting"]):
					pst["elapsed"] = 0.0
					pst["is_counting"] = true
					_notify_parent_started(pid)
		24: # Test
			_notify_parent_started(pid)


func _notify_parent_hold_aborted(child_id: int) -> void:
	var pid: int = int(_parent_of.get(child_id, -1))
	if pid == -1 or not _nodes.has(pid):
		return
	var pn: Dictionary = _nodes[pid]
	var pst: Dictionary = _state[pid]
	if not bool(pst["enabled"]):
		return
	var pt: int = int(pn.get("Type", 0))
	if pt == 17:
		# If an OR group still has another matching continuous child active, keep holding
		if bool(pn.get("isOr", false)):
			var links: Array = pn.get("links", [])
			for lk: Variant in links:
				var sid_node: int = int(lk)
				if _state.has(sid_node) and bool(_state[sid_node]["simple_active"]):
					return
		_notify_parent_hold_aborted(pid)
	elif pt == 18 and not bool(pn.get("isExpire", false)):
		if not bool(pst["is_counting"]):
			return
		pst["is_counting"] = false
		var target_secs: float = float(pn.get("seconds", 1.0))
		if float(pst["elapsed"]) >= target_secs:
			pst["completed"] = true
			pst["enabled"] = false
			for lk: Variant in pn.get("links", []):
				_disable_node(int(lk))
			_complete_node(pid)
		else:
			pst["elapsed"] = 0.0
			for lk: Variant in pn.get("links", []):
				_disable_node(int(lk))
				_enable_node(int(lk))


func _complete_node(node_id: int) -> void:
	if _root_slot_of.has(node_id):
		var slot: int = int(_root_slot_of[node_id])
		if not mission_completed_flags[slot]:
			mission_completed_flags[slot] = true
			SoundManager.play_sfx("mission_clear", -2.0)
			mission_completed.emit(slot, mission_descriptions[slot])
		return

	var pid: int = int(_parent_of.get(node_id, -1))
	if pid == -1 or not _nodes.has(pid):
		return
	var pn: Dictionary = _nodes[pid]
	var pst: Dictionary = _state[pid]
	if not bool(pst["enabled"]):
		return

	var pt: int = int(pn.get("Type", 0))
	var links: Array = pn.get("links", [])
	match pt:
		14: # Counter
			if _are_all_children_completed(pid):
				var needed: int = maxi(1, int(round(float(pn.get("numberTimes", 1)))))
				var cur_cnt: int = int(pst["count"]) + 1
				pst["count"] = cur_cnt
				if cur_cnt >= needed:
					pst["completed"] = true
					pst["enabled"] = false
					for lk: Variant in links:
						_disable_node(int(lk))
					_complete_node(pid)
				else:
					for lk: Variant in links:
						_disable_node(int(lk))
						_enable_node(int(lk))
		15: # Sequence
			var idx: int = int(pst["index_turn"])
			if idx >= links.size() or int(links[idx]) != node_id:
				return
			idx += 1
			pst["index_turn"] = idx
			if idx >= links.size():
				pst["completed"] = true
				pst["enabled"] = false
				_complete_node(pid)
			else:
				_enable_node(int(links[idx]))
		16: # During
			if not bool(pst["during_started"]):
				return
			if _are_all_children_completed(pid):
				pst["completed"] = true
				pst["enabled"] = false
				for lk: Variant in links:
					_disable_node(int(lk))
				_complete_node(pid)
		17: # Group (AND / OR)
			var is_or: bool = bool(pn.get("isOr", false))
			if is_or or _are_all_children_completed(pid):
				pst["completed"] = true
				pst["enabled"] = false
				for lk: Variant in links:
					_disable_node(int(lk))
				_complete_node(pid)
		18: # Timer
			var is_expire: bool = bool(pn.get("isExpire", false))
			if is_expire:
				var limit: float = float(pn.get("seconds", 1.0))
				if bool(pst["is_counting"]) and float(pst["elapsed"]) <= limit and _are_all_children_completed(pid):
					pst["is_counting"] = false
					pst["completed"] = true
					pst["enabled"] = false
					for lk: Variant in links:
						_disable_node(int(lk))
					_complete_node(pid)
				else:
					pst["is_counting"] = false
					pst["elapsed"] = 0.0
					for lk: Variant in links:
						_disable_node(int(lk))
						_enable_node(int(lk))
			else:
				# Hold timer child completed early -> check if elapsed already reached target
				var target_secs: float = float(pn.get("seconds", 1.0))
				pst["is_counting"] = false
				if float(pst["elapsed"]) >= target_secs:
					pst["completed"] = true
					pst["enabled"] = false
					for lk: Variant in links:
						_disable_node(int(lk))
					_complete_node(pid)
				else:
					pst["elapsed"] = 0.0
					for lk: Variant in links:
						_disable_node(int(lk))
						_enable_node(int(lk))
		24: # Test
			if _are_all_children_completed(pid):
				var tt: int = int(pn.get("testType", 0))
				var tv: float = float(pn.get("testValue", 0.0))
				if _check_test_condition(tt, tv):
					pst["completed"] = true
					pst["enabled"] = false
					for lk: Variant in links:
						_disable_node(int(lk))
					_complete_node(pid)
				else:
					# Test failed at this trigger -> reset child so it can be re-attempted
					pst["completed"] = false
					for lk: Variant in links:
						_disable_node(int(lk))
						_enable_node(int(lk))


func _are_all_children_completed(node_id: int) -> bool:
	var n: Dictionary = _nodes[node_id]
	var links: Array = n.get("links", [])
	if links.is_empty():
		return false
	for lk: Variant in links:
		var cid: int = int(lk)
		if not _state.has(cid) or not bool(_state[cid]["completed"]):
			return false
	return true


# --- Event Dispatchers ---

func _dispatch_simple_instant_stunt(stunt_id: String) -> void:
	# Snapshot currently enabled matching T13 nodes so newly-enabled sequence siblings
	# don't double-consume the exact same single stunt event in the same call.
	var matched_ids: Array[int] = []
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 13:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		var target: String = str(n.get("stuntType", ""))
		if _stunt_matches_simple(target, stunt_id):
			matched_ids.append(nid)

	for nid: int in matched_ids:
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		if bool(_under_hold_timer.get(nid, false)):
			# If an instant stunt opens an active window (e.g. Helicopter burst) under a hold timer,
			# start counting instead of instantly completing a 0-second hold!
			if _instant_active_windows.has(stunt_id):
				st["simple_active"] = true
				_notify_parent_started(nid)
			continue
		_notify_parent_started(nid)
		if not bool(st["enabled"]):
			continue
		st["completed"] = true
		st["enabled"] = false
		_complete_node(nid)


func _dispatch_simple_continuous_started(stunt_id: String) -> void:
	var matched_ids: Array[int] = []
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 13:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		var target: String = str(n.get("stuntType", ""))
		if _stunt_matches_simple(target, stunt_id):
			matched_ids.append(nid)

	for nid: int in matched_ids:
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		if bool(_under_hold_timer.get(nid, false)):
			st["simple_active"] = true
			_notify_parent_started(nid)
		else:
			_notify_parent_started(nid)
			if not bool(st["enabled"]):
				continue
			st["completed"] = true
			st["enabled"] = false
			_complete_node(nid)


func _dispatch_simple_continuous_ended(stunt_id: String) -> void:
	var matched_ids: Array[int] = []
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 13:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or not bool(st["simple_active"]):
			continue
		var target: String = str(n.get("stuntType", ""))
		if _stunt_matches_simple(target, stunt_id):
			matched_ids.append(nid)

	for nid: int in matched_ids:
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		# If another active stunt still satisfies this T13 (e.g. Air Trick switching Indy -> NoseGrab), keep active
		var target: String = str(_nodes[nid].get("stuntType", ""))
		var still_held: bool = false
		for active_sid_v: Variant in _active_stunts.keys():
			if _stunt_matches_simple(target, str(active_sid_v)):
				still_held = true
				break
		if still_held:
			continue
		st["simple_active"] = false
		_notify_parent_hold_aborted(nid)


func _dispatch_during_situation_started(situation_code: int) -> void:
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 16:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or bool(st["during_started"]):
			continue
		if int(n.get("duringWhat", 0)) == situation_code:
			_activate_during(nid)


func _dispatch_during_situation_ended(situation_code: int) -> void:
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 16:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or not bool(st["during_started"]):
			continue
		if int(n.get("duringWhat", 0)) == situation_code:
			_deactivate_during(nid)


func _dispatch_during_stunt_started(stunt_id: String) -> void:
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 16:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or bool(st["during_started"]):
			continue
		var dw: int = int(n.get("duringWhat", 0))
		if _stunt_matches_during(dw, stunt_id):
			_activate_during(nid)


func _dispatch_during_stunt_ended(stunt_id: String) -> void:
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 16:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or not bool(st["during_started"]):
			continue
		var dw: int = int(n.get("duringWhat", 0))
		if _stunt_matches_during(dw, stunt_id) and not _is_during_condition_active(dw):
			_deactivate_during(nid)


func _activate_during(node_id: int) -> void:
	var n: Dictionary = _nodes[node_id]
	var st: Dictionary = _state[node_id]
	st["during_started"] = true
	st["completed"] = false
	var links: Array = n.get("links", [])
	for lk: Variant in links:
		_enable_node(int(lk))
	_notify_parent_started(node_id)


func _deactivate_during(node_id: int) -> void:
	var n: Dictionary = _nodes[node_id]
	var st: Dictionary = _state[node_id]
	st["during_started"] = false
	st["completed"] = false
	var links: Array = n.get("links", [])
	for lk: Variant in links:
		_disable_node(int(lk))


func _dispatch_awesome_area_entered(area_id: int) -> void:
	var matched_ids: Array[int] = []
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 21:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		var areas: Array = n.get("areas", [])
		for a_v: Variant in areas:
			if int(a_v) == area_id:
				var visited: Dictionary = st["visited_areas"]
				if not visited.has(area_id):
					matched_ids.append(nid)
				break

	for nid: int in matched_ids:
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		var n: Dictionary = _nodes[nid]
		var areas: Array = n.get("areas", [])
		var visited: Dictionary = st["visited_areas"]
		visited[area_id] = true
		_notify_parent_started(nid)
		if not bool(st["enabled"]):
			continue
		if visited.size() >= areas.size():
			st["completed"] = true
			st["enabled"] = false
			_complete_node(nid)


func _tick_timers(delta: float) -> void:
	if delta <= 0.0:
		return
	var timer_ids: Array[int] = []
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) == 18:
			var st: Dictionary = _state[nid]
			if bool(st["enabled"]) and bool(st["is_counting"]):
				timer_ids.append(nid)

	for nid: int in timer_ids:
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]) or not bool(st["is_counting"]):
			continue
		var n: Dictionary = _nodes[nid]
		var is_expire: bool = bool(n.get("isExpire", false))
		var target_secs: float = float(n.get("seconds", 1.0))
		var elapsed: float = float(st["elapsed"]) + delta
		st["elapsed"] = elapsed

		if is_expire:
			if elapsed > target_secs:
				# Countdown expired: reset window and child progress so player can retry
				st["is_counting"] = false
				st["elapsed"] = 0.0
				for lk: Variant in n.get("links", []):
					_disable_node(int(lk))
					_enable_node(int(lk))
		else:
			if elapsed >= target_secs:
				# Sustained hold/duration target reached!
				st["is_counting"] = false
				st["completed"] = true
				st["enabled"] = false
				for lk: Variant in n.get("links", []):
					_disable_node(int(lk))
				_complete_node(nid)


func _check_pending_single_trick_score_tests() -> void:
	# Re-evaluate any enabled Type 24 (testType == 1: single trick/combo score >= testValue)
	# so continuous tricks or multi-trick combos that cross the threshold mid-trick or on commit
	# complete reliably (e.g. p1_07 s2 "Score 1500 points in 1 trick.").
	var best_single: float = maxf(_max_single_combo_score, _current_combo_score)
	if best_single <= 0.0:
		return
	for nid: int in _nodes.keys():
		var n: Dictionary = _nodes[nid]
		if int(n.get("Type", 0)) != 24:
			continue
		var st: Dictionary = _state[nid]
		if not bool(st["enabled"]):
			continue
		if int(n.get("testType", 0)) != 1:
			continue
		var tv: float = float(n.get("testValue", 0.0))
		if best_single >= tv:
			st["completed"] = true
			st["enabled"] = false
			for lk: Variant in n.get("links", []):
				_disable_node(int(lk))
			_complete_node(nid)


# --- Matching & Condition Helpers ---

func _is_actual_stunt(stunt_id: String) -> bool:
	return stunt_id != "" and not (stunt_id in NON_STUNT_EVENTS)


func _is_air_stunt(stunt_id: String) -> bool:
	if not _is_actual_stunt(stunt_id):
		return false
	return (stunt_id in AIR_STUNTS) or (not _is_grounded)


func _stunt_matches_simple(expected_type: String, incoming_id: String) -> bool:
	if expected_type == incoming_id:
		return true
	if expected_type == "Trick":
		return _is_actual_stunt(incoming_id)
	if expected_type == "Air Trick":
		return _is_air_stunt(incoming_id)
	# Original SimpleLevelAchievement groups 180..900 spins and Indy/TailGrab/NoseGrab
	if expected_type == "180" and (incoming_id in SPIN_STUNTS):
		return true
	if (expected_type in GRAB_STUNTS) and (incoming_id in GRAB_STUNTS):
		return true
	return false


func _stunt_matches_during(during_what: int, stunt_id: String) -> bool:
	if not DURING_STUNT_MAP.has(during_what):
		return false
	var allowed: Array = DURING_STUNT_MAP[during_what]
	return stunt_id in allowed


func _is_during_condition_active(during_what: int) -> bool:
	if during_what == 2:
		return not _is_grounded
	if not DURING_STUNT_MAP.has(during_what):
		return false
	var allowed: Array = DURING_STUNT_MAP[during_what]
	for s_v: Variant in allowed:
		var s: String = str(s_v)
		if _active_stunts.has(s) or _instant_active_windows.has(s):
			return true
	return false


func _check_test_condition(test_type: int, test_val: float) -> bool:
	match test_type:
		0: # Total run score >= testValue
			return float(_total_score) >= test_val
		1: # Single trick / combo score >= testValue
			return maxf(_max_single_combo_score, _current_combo_score) >= test_val
		2: # Coin tokens collected count in run >= testValue
			return _run_coin_tokens_count >= int(round(test_val))
		3: # Run elapsed time <= testValue seconds
			return _run_elapsed_time <= test_val
		4: # Finish without dying (deaths == 0; original checks deaths < testValue where testValue == 1)
			var max_allowed: int = maxi(1, int(round(test_val)))
			return _deaths < max_allowed
		5: # Fever shield currently active
			return _fever_active
		_:
			return float(_total_score) >= test_val


func _check_fallback_missions() -> void:
	for slot: int in range(3):
		if mission_completed_flags[slot]:
			continue
		var rid: int = _root_slots[slot]
		if rid != -1 and _nodes.has(rid):
			continue
		if mission_descriptions[slot] != "" and _eval_fallback_text(mission_descriptions[slot]):
			mission_completed_flags[slot] = true
			SoundManager.play_sfx("mission_clear", -2.0)
			mission_completed.emit(slot, mission_descriptions[slot])


func _eval_fallback_text(desc: String) -> bool:
	var low: String = desc.to_lower()
	if "boardslide" in low and int(_stunt_counts_run.get("BoardSlide", 0)) > 0:
		return true
	if "180" in low and int(_stunt_counts_run.get("180", 0)) > 0:
		return true
	if "backflip" in low and int(_stunt_counts_run.get("BackFlip", 0)) > 0:
		return true
	if "manual" in low and int(_stunt_counts_run.get("Manual", 0)) > 0:
		return true
	if "indy" in low and int(_stunt_counts_run.get("Indy", 0)) > 0:
		return true
	if "pop shove" in low and int(_stunt_counts_run.get("Pop shove it", 0)) > 0:
		return true
	if "helicopter" in low and int(_stunt_counts_run.get("Helicopter", 0)) > 0:
		return true
	if "superman" in low and int(_stunt_counts_run.get("Superman", 0)) > 0:
		return true
	if "head dive" in low and int(_stunt_counts_run.get("Head Dive", 0)) > 0:
		return true
	if "no feet" in low and int(_stunt_counts_run.get("No Feet", 0)) > 0:
		return true
	if "wallride" in low and int(_stunt_counts_run.get("Wallride", 0)) > 0:
		return true
	return false
