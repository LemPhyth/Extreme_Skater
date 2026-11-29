extends Node

# Reusable automated input-simulation + real-rendered keyframe screenshot probe.
# Run with Windows Godot 4.6.3 OpenGL3 Compatibility (NOT --headless, because Dummy renderer cannot capture pixels):
#
#   godot_console --path <project_dir> --rendering-driver opengl3 --windowed --resolution 1280x720 res://tests/CaptureProbe.tscn -- \
#     --scene=res://scenes/main/GameRoot.tscn --pack=1 --level=0 --scenario=gameplay_basic --out-dir=C:/path/to/out
#
# Supported arguments (after `--`):
#   --scene=<res://...>        Target scene to mount and drive (default: res://scenes/main/GameRoot.tscn)
#   --pack=<int>               GameState.current_pack_index (default: 1 = Jungle Adventures)
#   --level=<int>              GameState.current_level_index (default: 0)
#   --scenario=<name>          Built-in test playbook:
#                                smoke           : mount scene, wait 0.6s, capture 1 frame
#                                gameplay_basic  : spawn, roll, crouch-jump, flip, grab, capture 4 keyframes + telemetry
#                                menu_main       : MainMenu + open Scores modal
#                                store_tabs      : StoreMenu cycling all 5 category tabs
#                                pause_check     : GameRoot -> trigger pause_game -> capture PauseMenu
#   --steps-file=<abs_or_res>  Optional JSON file containing custom array of step dicts:
#                                {"wait": 0.4}
#                                {"press": "crouch_jump"} / {"release": "crouch_jump"}
#                                {"tap": "trick_spin", "hold": 0.1}
#                                {"click": [x, y]}
#                                {"snap": "label_name"}
#   --out-dir=<path>           Output directory for PNG screenshots & probe_report.json (default: user://probe_shots)
#   --timeout=<sec>            Hard watchdog timeout before forced quit (default: 25.0)

var _target_scene_path: String = "res://scenes/main/GameRoot.tscn"
var _pack_index: int = 1
var _level_index: int = 0
var _scenario: String = "gameplay_basic"
var _steps_file: String = ""
var _out_dir: String = ""
var _timeout_sec: float = 25.0

var _mounted_scene: Node = null
var _captures: Array[Dictionary] = []
var _failed: bool = false
var _fail_reasons: Array[String] = []
var _start_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_ms = Time.get_ticks_msec()
	_parse_args()

	# Hard safety watchdog so probe can never hang indefinitely
	var watchdog := get_tree().create_timer(_timeout_sec, true, false, true)
	watchdog.timeout.connect(func():
		push_error("CaptureProbe: Watchdog timeout reached after %.1fs" % _timeout_sec)
		_failed = true
		_fail_reasons.append("Watchdog timeout")
		_finish_and_quit()
	)

	if _out_dir == "":
		_out_dir = ProjectSettings.globalize_path("user://probe_shots")
	DirAccess.make_dir_recursive_absolute(_out_dir)

	call_deferred("_execute_probe")


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_target_scene_path = arg.substr(8).strip_edges()
		elif arg.begins_with("--pack="):
			_pack_index = int(arg.substr(7))
		elif arg.begins_with("--level="):
			_level_index = int(arg.substr(8))
		elif arg.begins_with("--scenario="):
			_scenario = arg.substr(11).strip_edges().to_lower()
		elif arg.begins_with("--steps-file="):
			_steps_file = arg.substr(13).strip_edges()
		elif arg.begins_with("--out-dir="):
			_out_dir = arg.substr(10).strip_edges()
		elif arg.begins_with("--timeout="):
			_timeout_sec = maxf(3.0, float(arg.substr(10)))


func _execute_probe() -> void:
	print("=== EXTREME SKATER CAPTURE PROBE ===")
	print("Scene: %s | Pack: %d | Level: %d | Scenario: %s" % [_target_scene_path, _pack_index, _level_index, _scenario])
	print("OutDir: %s" % _out_dir)

	# Configure GameState cleanly (without overwriting user save unless desired)
	GameState.current_pack_index = _pack_index
	GameState.current_level_index = _level_index
	GameState.music_enabled = false
	GameState.sfx_enabled = false

	if not ResourceLoader.exists(_target_scene_path):
		_failed = true
		_fail_reasons.append("Target scene missing: " + _target_scene_path)
		_finish_and_quit()
		return

	var packed := load(_target_scene_path) as PackedScene
	if packed == null:
		_failed = true
		_fail_reasons.append("Failed to load PackedScene: " + _target_scene_path)
		_finish_and_quit()
		return

	_mounted_scene = packed.instantiate()
	add_child(_mounted_scene)

	# Let initial layout/physics settle for 3 rendered frames
	for _i in range(3):
		await get_tree().process_frame

	var steps := _resolve_steps()
	for step in steps:
		await _run_step(step)

	_finish_and_quit()


func _resolve_steps() -> Array:
	if _steps_file != "":
		var f := FileAccess.open(_steps_file, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Array:
				return parsed
		_failed = true
		_fail_reasons.append("Could not parse --steps-file: " + _steps_file)
		return []

	match _scenario:
		"smoke":
			return [
				{"wait": 0.6},
				{"snap": "01_smoke"},
			]
		"gameplay_basic":
			return [
				{"wait": 0.45},
				{"snap": "01_spawn"},
				{"press": "crouch_hold"},
				{"wait": 0.55},
				{"release": "crouch_hold"},
				{"tap": "crouch_jump", "hold": 0.12},
				{"wait": 0.22},
				{"press": "lean_left"},
				{"press": "grab_trick"},
				{"wait": 0.35},
				{"snap": "02_midair_trick"},
				{"release": "grab_trick"},
				{"release": "lean_left"},
				{"wait": 0.65},
				{"snap": "03_landing_roll"},
			]
		"menu_main":
			return [
				{"wait": 0.5},
				{"snap": "01_main_menu"},
			]
		"store_tabs":
			return [
				{"wait": 0.4},
				{"snap": "01_store_tricks"},
				{"click": [256, 224]},
				{"wait": 0.3},
				{"snap": "02_store_riders"},
				{"click": [256, 354]},
				{"wait": 0.3},
				{"snap": "03_store_boards"},
				{"click": [256, 484]},
				{"wait": 0.3},
				{"snap": "04_store_skips"},
				{"click": [256, 614]},
				{"wait": 0.3},
				{"snap": "05_store_coins"},
			]
		"pause_check":
			return [
				{"wait": 0.5},
				{"snap": "01_gameplay"},
				{"tap": "pause_game", "hold": 0.08},
				{"wait": 0.25},
				{"snap": "02_paused"},
			]
		_:
			return [
				{"wait": 0.5},
				{"snap": "01_default"},
			]


func _run_step(step: Dictionary) -> void:
	if step.has("wait"):
		var dur := maxf(0.02, float(step["wait"]))
		await get_tree().create_timer(dur, true, false, false).timeout
	elif step.has("press"):
		_send_action(str(step["press"]), true)
	elif step.has("release"):
		_send_action(str(step["release"]), false)
	elif step.has("tap"):
		var act := str(step["tap"])
		var hold := float(step.get("hold", 0.08))
		_send_action(act, true)
		await get_tree().create_timer(hold, true, false, false).timeout
		_send_action(act, false)
	elif step.has("click"):
		var xy: Array = step["click"]
		if xy.size() >= 2:
			await _send_click(Vector2(float(xy[0]), float(xy[1])))
	elif step.has("snap"):
		await _capture_frame(str(step["snap"]))


func _send_action(action_name: String, pressed: bool) -> void:
	if not InputMap.has_action(action_name):
		push_warning("CaptureProbe: Unknown InputMap action: " + action_name)
		return
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


func _send_click(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	Input.parse_input_event(down)
	await get_tree().create_timer(0.06, true, false, false).timeout
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)


func _capture_frame(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_failed = true
		_fail_reasons.append("Empty viewport image for " + label)
		return

	var filename := "%s.png" % label
	var full_path := _out_dir.path_join(filename)
	var err := img.save_png(full_path)
	if err != OK:
		_failed = true
		_fail_reasons.append("Failed to save PNG (%d): %s" % [err, full_path])
		return

	# Sample grid pixels to ensure rendered frame is NOT blank/solid-black
	var w := img.get_width()
	var h := img.get_height()
	var non_black := 0
	var samples := 0
	var min_luma := 1.0
	var max_luma := 0.0
	for gy in range(8):
		for gx in range(12):
			var px := clampi(int((float(gx) + 0.5) * float(w) / 12.0), 0, w - 1)
			var py := clampi(int((float(gy) + 0.5) * float(h) / 8.0), 0, h - 1)
			var c := img.get_pixel(px, py)
			var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if luma > 0.02:
				non_black += 1
			min_luma = minf(min_luma, luma)
			max_luma = maxf(max_luma, luma)
			samples += 1

	var non_black_ratio := float(non_black) / float(maxi(1, samples))
	var contrast := max_luma - min_luma
	var is_valid_frame := non_black_ratio > 0.05 and contrast > 0.03
	if not is_valid_frame:
		_failed = true
		_fail_reasons.append("Frame '%s' appears blank/black (non_black=%.2f, contrast=%.3f)" % [label, non_black_ratio, contrast])

	var telemetry := _collect_telemetry()
	var rec := {
		"label": label,
		"path": full_path,
		"width": w,
		"height": h,
		"non_black_ratio": snappedf(non_black_ratio, 0.001),
		"contrast": snappedf(contrast, 0.001),
		"valid": is_valid_frame,
		"telemetry": telemetry,
	}
	_captures.append(rec)
	print("[SNAP] %s -> %s (%dx%d, non_black=%.1f%%, contrast=%.3f) %s" % [
		label, full_path, w, h, non_black_ratio * 100.0, contrast, JSON.stringify(telemetry)
	])


func _collect_telemetry() -> Dictionary:
	var out: Dictionary = {"paused": get_tree().paused}
	if _mounted_scene != null and is_instance_valid(_mounted_scene):
		var skater_node: Node = _mounted_scene.get_node_or_null("Skater")
		if skater_node != null and skater_node is Skater:
			var sk := skater_node as Skater
			var pos := sk.get_focus_position()
			out["skater_pos"] = [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)]
			out["skater_vel"] = [snappedf(sk.velocity.x, 0.1), snappedf(sk.velocity.y, 0.1)]
			out["skater_alive"] = sk.is_alive
			out["skater_grounded"] = sk.is_grounded
			out["active_stunt"] = sk.active_continuous_stunt
		var score_node: Node = _mounted_scene.get_node_or_null("ScoreSystem")
		if score_node != null and score_node is ScoreSystem:
			var ss := score_node as ScoreSystem
			out["score"] = int(ss.total_score)
			out["combo"] = int(ss.combo_score)
			out["multiplier"] = ss.multiplier
	return out


func _finish_and_quit() -> void:
	# Release any held actions cleanly before exit
	for act in ["lean_left", "lean_right", "crouch_hold", "crouch_jump", "grab_trick", "trick_spin", "trick_shove", "trick_feet_off"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			_send_action(act, false)

	var report := {
		"scene": _target_scene_path,
		"pack": _pack_index,
		"level": _level_index,
		"scenario": _scenario,
		"elapsed_ms": Time.get_ticks_msec() - _start_ms,
		"passed": not _failed and not _captures.is_empty(),
		"fail_reasons": _fail_reasons,
		"captures": _captures,
	}
	var report_path := _out_dir.path_join("probe_report.json")
	var f := FileAccess.open(report_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()

	print("PROBE REPORT: %s | passed=%s | captures=%d" % [report_path, str(report["passed"]), _captures.size()])
	get_tree().paused = false
	if _mounted_scene != null and is_instance_valid(_mounted_scene):
		_mounted_scene.queue_free()
	get_tree().quit(0 if report["passed"] else 1)
