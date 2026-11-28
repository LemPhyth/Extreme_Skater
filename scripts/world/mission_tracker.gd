class_name MissionTracker
extends Node

signal mission_completed(slot_index: int, description: String)

# Evaluates the 3 level missions parsed from each official level's achievement graph
# (Simple Type 13, Counter Type 14, Sequence Type 15, During Type 16, Group Type 17,
#  Timer Type 18, AwesomeArea Type 21, Test Type 24)

var mission_descriptions: Array[String] = ["", "", ""]
var mission_completed_flags: Array[bool] = [false, false, false]

var _nodes: Dictionary = {} # entity_id -> dict
var _root_slots: Array[int] = [-1, -1, -1] # difficulty 1, 2, 3 -> root achievement entity_id
var _stunt_counts_run: Dictionary = {}
var _continuous_durations: Dictionary = {}
var _active_stunts: Dictionary = {}
var _active_awesome_ids: Dictionary = {}
var _visited_awesome_ids: Dictionary = {}
var _fever_active: bool = false
var _fever_gained_during: Dictionary = {}
var _seq_progress: Dictionary = {} # node_id -> next index
var _max_speed_reached: float = 0.0
var _total_score: int = 0
var _deaths: int = 0


func setup(descriptions: Array, mission_graph_json: String) -> void:
	mission_descriptions = ["", "", ""]
	for i in range(mini(3, descriptions.size())):
		mission_descriptions[i] = str(descriptions[i])
	mission_completed_flags = [false, false, false]
	_nodes.clear()
	_root_slots = [-1, -1, -1]
	reset_run_counters()

	if mission_graph_json != "":
		var parsed: Variant = JSON.parse_string(mission_graph_json)
		if parsed is Dictionary:
			for k in parsed.keys():
				var id_int := int(k)
				var item: Dictionary = parsed[k]
				_nodes[id_int] = item
				var diff: int = int(item.get("difficulty", 0))
				if diff >= 1 and diff <= 3:
					_root_slots[diff - 1] = id_int


func reset_run_counters() -> void:
	_stunt_counts_run.clear()
	_continuous_durations.clear()
	_active_stunts.clear()
	_active_awesome_ids.clear()
	_visited_awesome_ids.clear()
	_fever_gained_during.clear()
	_seq_progress.clear()
	_max_speed_reached = 0.0


func on_stunt_performed(stunt_id: String, count: int = 1) -> void:
	_stunt_counts_run[stunt_id] = int(_stunt_counts_run.get(stunt_id, 0)) + maxi(1, count)
	_stunt_counts_run["Trick"] = int(_stunt_counts_run.get("Trick", 0)) + 1
	if stunt_id in ["BackFlip", "FrontFlip", "180", "900", "Pop shove it", "Helicopter", "Indy", "NoseGrab", "TailGrab", "Superman", "Head Dive"]:
		_stunt_counts_run["Air Trick"] = int(_stunt_counts_run.get("Air Trick", 0)) + 1
	_evaluate_all()


func on_continuous_started(stunt_id: String) -> void:
	_active_stunts[stunt_id] = 0.0
	_stunt_counts_run[stunt_id] = int(_stunt_counts_run.get(stunt_id, 0)) + 1
	_stunt_counts_run["Trick"] = int(_stunt_counts_run.get("Trick", 0)) + 1
	_evaluate_all()


func on_continuous_ended(stunt_id: String) -> void:
	_active_stunts.erase(stunt_id)


func on_fever_activated() -> void:
	_fever_active = true
	_stunt_counts_run["Gain FeverMode"] = int(_stunt_counts_run.get("Gain FeverMode", 0)) + 1
	for sid in _active_stunts.keys():
		_fever_gained_during[sid] = true
	_evaluate_all()


func on_fever_deactivated() -> void:
	_fever_active = false


func on_awesome_area_entered(area_id: int) -> void:
	_active_awesome_ids[area_id] = true
	_visited_awesome_ids[area_id] = true
	_evaluate_all()


func on_awesome_area_exited(area_id: int) -> void:
	_active_awesome_ids.erase(area_id)


func on_player_died() -> void:
	_deaths += 1
	_stunt_counts_run["Die"] = int(_stunt_counts_run.get("Die", 0)) + 1
	_evaluate_all()


func update_stats(delta: float, speed_px: float, score: int) -> void:
	_total_score = score
	if speed_px > _max_speed_reached:
		_max_speed_reached = speed_px
	if not _active_stunts.is_empty():
		for sid in _active_stunts.keys():
			_active_stunts[sid] = float(_active_stunts[sid]) + delta
			var prev_best: float = float(_continuous_durations.get(sid, 0.0))
			if float(_active_stunts[sid]) > prev_best:
				_continuous_durations[sid] = float(_active_stunts[sid])
		_evaluate_all()


func _evaluate_all() -> void:
	for slot in range(3):
		if mission_completed_flags[slot]:
			continue
		var root_id := _root_slots[slot]
		var done := false
		if root_id != -1 and _nodes.has(root_id):
			done = _eval_node(root_id)
		elif mission_descriptions[slot] != "":
			done = _eval_fallback_text(mission_descriptions[slot])
		if done:
			mission_completed_flags[slot] = true
			SoundManager.play_sfx("mission_clear", -2.0)
			mission_completed.emit(slot, mission_descriptions[slot])


func _eval_node(node_id: int) -> bool:
	if not _nodes.has(node_id):
		return false
	var n: Dictionary = _nodes[node_id]
	var t: int = int(n.get("Type", 0))
	match t:
		13: # Simple stunt
			var st: String = str(n.get("stuntType", ""))
			return int(_stunt_counts_run.get(st, 0)) >= 1
		14: # Counter (do linked achievement N times)
			var needed: int = maxi(1, int(n.get("numberTimes", 1)))
			var links: Array = n.get("links", [])
			if links.is_empty():
				return false
			var sub_id: int = int(links[0])
			if _nodes.has(sub_id) and int(_nodes[sub_id].get("Type", 0)) == 13:
				var st: String = str(_nodes[sub_id].get("stuntType", ""))
				return int(_stunt_counts_run.get(st, 0)) >= needed
			return _eval_node(sub_id)
		15: # Sequence (all linked nodes satisfied)
			var links: Array = n.get("links", [])
			if links.is_empty():
				return false
			for lid in links:
				if not _eval_node(int(lid)):
					return false
			return true
		16: # During (e.g. Gain Extreme Power during Boardslide)
			var links: Array = n.get("links", [])
			var during_what: int = int(n.get("duringWhat", 0))
			if during_what == 18: # BoardSlide
				if bool(_fever_gained_during.get("BoardSlide", false)):
					return true
			if not links.is_empty():
				for lid in links:
					if _eval_node(int(lid)) and (_fever_active or not _active_stunts.is_empty()):
						return true
			return false
		17: # Group (AND / OR of links)
			var links: Array = n.get("links", [])
			if links.is_empty():
				return false
			var is_or: bool = bool(n.get("isOr", false))
			if is_or:
				for lid in links:
					if _eval_node(int(lid)):
						return true
				return false
			for lid in links:
				if not _eval_node(int(lid)):
					return false
			return true
		18: # Timer (hold linked stunt for X seconds)
			var secs: float = float(n.get("seconds", 3.0))
			var links: Array = n.get("links", [])
			if links.is_empty():
				return false
			var sub_id: int = int(links[0])
			if _nodes.has(sub_id) and int(_nodes[sub_id].get("Type", 0)) == 13:
				var st: String = str(_nodes[sub_id].get("stuntType", ""))
				return float(_continuous_durations.get(st, 0.0)) >= secs
			return _eval_node(sub_id)
		21: # Awesome Area
			var areas: Array = n.get("areas", [])
			for aid in areas:
				if _visited_awesome_ids.has(int(aid)):
					return true
			return false
		24: # Test (score, speed, fever, no-death, etc.)
			var test_type: int = int(n.get("testType", 0))
			var test_val: float = float(n.get("testValue", 0.0))
			match test_type:
				0: # Score target
					return float(_total_score) >= test_val
				2, 3: # Speed target (original units -> approx * 24 px/s)
					return _max_speed_reached >= test_val * 22.0
				4, 5: # Fever active during linked node
					var links: Array = n.get("links", [])
					if links.is_empty():
						return _fever_active
					for lid in links:
						if _eval_node(int(lid)) and _fever_active:
							return true
					return false
				_:
					return _total_score >= int(test_val)
	return false


func _eval_fallback_text(desc: String) -> bool:
	var low := desc.to_lower()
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
	return false
