extends Node2D

const SKATER_SCENE: PackedScene = preload("res://scenes/player/Skater.tscn")
const TUTORIAL_OVERLAY_PATH: String = "res://scenes/ui/TutorialOverlay.tscn"

@onready var level_holder: Node2D = $LevelHolder
@onready var skater: Skater = $Skater
@onready var camera: Camera2D = $GameCamera
@onready var score_system: ScoreSystem = $ScoreSystem
@onready var mission_tracker: MissionTracker = $MissionTracker
@onready var ui_layer: CanvasLayer = $UiLayer
@onready var hud: Control = $UiLayer/Hud
@onready var pause_menu: Control = $UiLayer/PauseMenu
@onready var end_menu: Control = $UiLayer/EndMenu

var current_level_node: LevelScene = null
var current_level_meta: Dictionary = {}
var active_checkpoint: Checkpoint = null
var _checkpoint_fever_meter: float = 0.0
var active_camera_zones: Array[CameraZone] = []

var coins_collected_in_run: int = 0
var gold_coins_in_run: int = 0
var level_finished: bool = false
var _run_elapsed_time: float = 0.0
var _run_token_count: int = 0
var _run_deaths: int = 0
var _respawn_timer: float = 0.0
var _shake_amount: float = 0.0
var _base_zoom: float = 1.25
var _tutorial_overlay: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = false
	Engine.time_scale = 1.0
	SoundManager.play_music("inGameMusic")
	_mount_optional_tutorial_overlay()
	_connect_core_signals()
	load_current_level()


func _exit_tree() -> void:
	if GameState.selection_changed.is_connected(_on_selection_changed):
		GameState.selection_changed.disconnect(_on_selection_changed)
	Engine.time_scale = 1.0


func _mount_optional_tutorial_overlay() -> void:
	if not ResourceLoader.exists(TUTORIAL_OVERLAY_PATH):
		return
	var packed: PackedScene = load(TUTORIAL_OVERLAY_PATH) as PackedScene
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	if inst == null:
		return
	inst.name = "TutorialOverlay"
	ui_layer.add_child(inst)
	# Keep TutorialOverlay above HUD and below PauseMenu/EndMenu so modal menus are never obscured
	var pause_idx: int = pause_menu.get_index()
	ui_layer.move_child(inst, pause_idx)
	_tutorial_overlay = inst
	if _tutorial_overlay.has_method("hide_tutorial"):
		_tutorial_overlay.hide_tutorial()


func _show_tutorial_for_trigger(tid: int, msg: String) -> void:
	if _tutorial_overlay != null and is_instance_valid(_tutorial_overlay) and _tutorial_overlay.has_method("show_tutorial"):
		_tutorial_overlay.show_tutorial(tid, msg)
	else:
		hud.show_tutorial(msg)


func _hide_tutorial_overlay() -> void:
	if _tutorial_overlay != null and is_instance_valid(_tutorial_overlay) and _tutorial_overlay.has_method("hide_tutorial"):
		_tutorial_overlay.hide_tutorial()


func _on_selection_changed() -> void:
	if is_instance_valid(skater):
		skater.apply_selected_skins()


func _connect_skater_signals(s: Skater) -> void:
	if not s.stunt_performed.is_connected(_on_stunt_performed):
		s.stunt_performed.connect(_on_stunt_performed)
	if not s.continuous_stunt_started.is_connected(_on_continuous_started):
		s.continuous_stunt_started.connect(_on_continuous_started)
	if not s.continuous_stunt_ended.is_connected(_on_continuous_ended):
		s.continuous_stunt_ended.connect(_on_continuous_ended)
	if not s.landed.is_connected(_on_skater_landed):
		s.landed.connect(_on_skater_landed)
	if not s.crashed.is_connected(_on_skater_crashed):
		s.crashed.connect(_on_skater_crashed)
	if not s.fever_shield_broken.is_connected(_on_fever_shield_broken):
		s.fever_shield_broken.connect(_on_fever_shield_broken)


func _connect_core_signals() -> void:
	if skater != null:
		_connect_skater_signals(skater)

	if not GameState.selection_changed.is_connected(_on_selection_changed):
		GameState.selection_changed.connect(_on_selection_changed)

	score_system.score_changed.connect(func(tot: int, combo: int, mult: int) -> void:
		hud.update_score(tot, combo, mult)
	)
	score_system.stunt_banner_updated.connect(func(banner: String, combo: int, mult: int) -> void:
		hud.update_stunt_banner(banner, combo, mult)
	)
	score_system.fever_changed.connect(func(ratio: float, active: bool) -> void:
		hud.update_fever(ratio, active)
	)
	score_system.fever_activated.connect(func() -> void:
		if is_instance_valid(skater):
			skater.set_fever_mode(true)
		mission_tracker.on_fever_activated()
		hud.show_toast("EXTREME POWER!", Color(0.35, 0.95, 1.0))
	)
	score_system.fever_deactivated.connect(func() -> void:
		if is_instance_valid(skater):
			skater.set_fever_mode(false)
		mission_tracker.on_fever_deactivated()
	)
	score_system.combo_committed.connect(func(combo_total: float, new_total_score: int) -> void:
		mission_tracker.on_combo_committed(combo_total, new_total_score)
	)
	mission_tracker.mission_completed.connect(func(slot: int, desc: String) -> void:
		hud.show_mission_complete(slot, desc)
	)

	hud.pause_requested.connect(_toggle_pause)
	hud.restart_requested.connect(restart_level_full)
	hud.grab_pressed.connect(func(down: bool) -> void:
		if is_instance_valid(skater):
			skater.touch_grab_held = down
	)
	hud.jump_pressed.connect(func() -> void:
		if is_instance_valid(skater):
			skater.trigger_jump_input()
	)
	hud.spin_pressed.connect(func() -> void:
		if is_instance_valid(skater):
			skater.trigger_spin_trick()
	)
	hud.shove_pressed.connect(func() -> void:
		if is_instance_valid(skater):
			skater.trigger_shove_trick()
	)

	pause_menu.resume_requested.connect(_resume_game)
	pause_menu.retry_requested.connect(restart_level_full)
	pause_menu.skip_requested.connect(_skip_level)
	pause_menu.menu_requested.connect(_return_to_level_select)

	end_menu.next_requested.connect(_load_next_level)
	end_menu.retry_requested.connect(restart_level_full)
	end_menu.menu_requested.connect(_return_to_level_select)


func load_current_level() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	pause_menu.visible = false
	end_menu.visible = false
	_hide_tutorial_overlay()
	level_finished = false
	_run_elapsed_time = 0.0
	_run_token_count = 0
	_run_deaths = 0
	_respawn_timer = 0.0
	active_checkpoint = null
	_checkpoint_fever_meter = 0.0
	active_camera_zones.clear()
	coins_collected_in_run = 0
	gold_coins_in_run = 0

	for c: Node in level_holder.get_children():
		c.queue_free()

	current_level_meta = GameState.get_current_level()
	var scene_path: String = str(current_level_meta.get("scene_path", "res://scenes/levels/parks/p0_01.tscn"))
	if not ResourceLoader.exists(scene_path):
		push_error("GameRoot: Missing level scene: " + scene_path)
		return

	var packed: PackedScene = load(scene_path) as PackedScene
	var inst: Node = packed.instantiate()
	level_holder.add_child(inst)
	current_level_node = inst as LevelScene

	score_system.reset_all()

	var m_texts: Array = current_level_meta.get("missions", ["", "", ""])
	var graph_json: String = current_level_node.mission_graph_json if current_level_node != null else "{}"
	mission_tracker.setup(m_texts, graph_json)

	_wire_level_entities(inst)
	_spawn_skater_at_start()

	var title: String = str(current_level_meta.get("name", "Extreme Skater"))
	hud.setup_level(title, m_texts, GameState.coins)
	hud.update_run_coins(0)
	if hud != null and hud.has_method("update_run_time"):
		hud.update_run_time(0.0)
	camera.global_position = skater.get_focus_position() + Vector2(140.0, -20.0)
	camera.zoom = Vector2(_base_zoom, _base_zoom)


func _wire_level_entities(root_node: Node) -> void:
	var lvl_id: String = str(current_level_meta.get("id", ""))
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Checkpoint:
			(n as Checkpoint).activated.connect(_on_checkpoint_activated)
		elif n is CoinToken:
			var ct: CoinToken = n as CoinToken
			ct.setup_for_level(lvl_id)
			ct.collected.connect(_on_coin_collected)
		elif n is GoalGate:
			(n as GoalGate).reached.connect(_on_goal_reached)
		elif n is AwesomeArea:
			var aa: AwesomeArea = n as AwesomeArea
			aa.entered_awesome.connect(_on_awesome_entered)
			aa.exited_awesome.connect(_on_awesome_exited)
		elif n is CameraZone:
			var cz: CameraZone = n as CameraZone
			cz.player_entered_zone.connect(_on_camera_zone_entered)
			cz.player_exited_zone.connect(_on_camera_zone_exited)
		elif n is TutorialTrigger:
			(n as TutorialTrigger).tutorial_triggered.connect(_show_tutorial_for_trigger)
		for child: Node in n.get_children():
			stack.append(child)


# Replace Skater with a fresh multi-body scene instance (exact Stuntman::unloadEntity -> createPlayer)
func _recreate_skater_at(pos: Vector2, initial_vel: Vector2, angle_deg: float) -> void:
	if is_instance_valid(skater):
		remove_child(skater)
		skater.queue_free()

	var fresh: Skater = SKATER_SCENE.instantiate() as Skater
	fresh.name = "Skater"
	fresh.position = pos
	fresh.rotation = deg_to_rad(angle_deg)
	add_child(fresh)
	skater = fresh
	_connect_skater_signals(skater)
	skater.set_initial_velocity(initial_vel)
	skater.set_fever_mode(false)
	skater.apply_selected_skins()


func _spawn_skater_at_start() -> void:
	var pos: Vector2 = current_level_node.get_spawn_position() if current_level_node != null else Vector2.ZERO
	var vel: Vector2 = current_level_node.spawn_velocity if current_level_node != null else Vector2(180.0, 0.0)
	var ang: float = current_level_node.spawn_angle_deg if current_level_node != null else 0.0
	_recreate_skater_at(pos, vel, ang)
	skater.set_fever_mode(false)


func _respawn_at_checkpoint_or_start() -> void:
	active_camera_zones.clear()
	score_system.cancel_combo_on_crash()
	if active_checkpoint != null and is_instance_valid(active_checkpoint):
		_recreate_skater_at(active_checkpoint.get_respawn_position(), active_checkpoint.spawn_velocity, active_checkpoint.spawn_angle_deg)
		# Exact Game::reload: restores SavePoint.feverModePoints (re-activates shield if saved >= 600!)
		score_system.restore_fever_meter(_checkpoint_fever_meter)
	else:
		_spawn_skater_at_start()
		score_system.reset_fever_mode()


func restart_level_full() -> void:
	SoundManager.play_click()
	_hide_tutorial_overlay()
	load_current_level()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if not level_finished:
			get_viewport().set_input_as_handled()
			_toggle_pause()
	elif event.is_action_pressed("restart_level"):
		if not get_tree().paused:
			get_viewport().set_input_as_handled()
			restart_level_full()


func _process(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	if not level_finished:
		_run_elapsed_time += delta
		if hud != null and hud.has_method("update_run_time"):
			hud.update_run_time(_run_elapsed_time)

	if _respawn_timer > 0.0 and not level_finished:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_at_checkpoint_or_start()

	if is_instance_valid(skater) and skater.is_alive and not level_finished:
		var spd: float = skater.velocity.length()
		score_system.set_rider_speed(spd)
		var live_combo: float = score_system.get_live_combo_total()
		var live_total: int = int(score_system.total_score + live_combo)
		mission_tracker.update_stats(
			delta,
			spd,
			live_total,
			skater.is_grounded,
			live_combo,
			_run_elapsed_time,
			_run_token_count
		)

	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if not is_instance_valid(skater):
		return
	var focus: Vector2 = skater.get_focus_position()
	var target_pos: Vector2 = focus + Vector2(160.0, -25.0) + skater.velocity * 0.25
	var target_zoom: float = _base_zoom

	var spd: float = skater.velocity.length()
	var spd_zoom_offset: float = clampf((spd - 260.0) / 950.0, 0.0, 0.42)
	target_zoom -= spd_zoom_offset

	if not active_camera_zones.is_empty():
		var z: CameraZone = active_camera_zones[active_camera_zones.size() - 1]
		if is_instance_valid(z):
			target_zoom = clampf(z.zoom_factor * 1.25, 0.52, 1.75)
			if z.cam_type == 1:
				target_pos = target_pos.lerp(z.get_focus_position(), 0.45)

	camera.global_position = camera.global_position.lerp(target_pos, minf(1.0, delta * 6.0))
	var z_val: float = lerpf(camera.zoom.x, clampf(target_zoom, 0.5, 1.75), minf(1.0, delta * 3.2))
	camera.zoom = Vector2(z_val, z_val)

	if _shake_amount > 0.0:
		_shake_amount = maxf(0.0, _shake_amount - delta * 35.0)
		camera.offset = Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
	else:
		camera.offset = Vector2.ZERO


func _on_stunt_performed(stunt_id: String, display_name: String, count: int) -> void:
	score_system.add_instant_stunt(stunt_id, display_name, count)
	mission_tracker.on_stunt_performed(stunt_id, count)


func _on_continuous_started(stunt_id: String, display_name: String) -> void:
	score_system.start_continuous_stunt(stunt_id, display_name)
	mission_tracker.on_continuous_started(stunt_id)


func _on_continuous_ended(stunt_id: String) -> void:
	score_system.end_continuous_stunt(stunt_id)
	mission_tracker.on_continuous_ended(stunt_id)


func _on_skater_landed(was_perfect: bool, _air_time: float) -> void:
	if was_perfect:
		hud.show_toast("PERFECT!", Color(1.0, 0.92, 0.3))


func _on_skater_crashed(_reason: String) -> void:
	_run_deaths += 1
	_shake_amount = 14.0
	score_system.cancel_combo_on_crash()
	mission_tracker.on_player_died()
	hud.show_toast("WIPEOUT!", Color(1.0, 0.35, 0.3))
	_respawn_timer = 1.35


func _on_fever_shield_broken() -> void:
	score_system.stop_fever_mode()


func _on_checkpoint_activated(cp: Checkpoint) -> void:
	active_checkpoint = cp
	_checkpoint_fever_meter = score_system.fever_meter
	hud.show_toast("CHECKPOINT!", Color(0.45, 1.0, 0.5))


func _on_coin_collected(coin: CoinToken, is_gold: bool) -> void:
	_run_token_count += 1
	var val: int = 10 if is_gold else 2
	coins_collected_in_run += val
	if is_gold:
		gold_coins_in_run += 1
		var lvl_id: String = str(current_level_meta.get("id", ""))
		if coin.token_id != "":
			GameState.mark_token_collected(lvl_id, coin.token_id)
	score_system.add_coin_score(is_gold)
	mission_tracker.on_coin_collected(_run_token_count, is_gold)
	hud.update_run_coins(coins_collected_in_run)


func _on_awesome_entered(area: AwesomeArea) -> void:
	if area.bonus_points > 0 or area.bonus_name != "":
		score_system.add_awesome_bonus(area.bonus_name, area.bonus_points)
	mission_tracker.on_awesome_area_entered(area.entity_id)


func _on_awesome_exited(area: AwesomeArea) -> void:
	mission_tracker.on_awesome_area_exited(area.entity_id)


func _on_camera_zone_entered(zone: CameraZone) -> void:
	if not active_camera_zones.has(zone):
		active_camera_zones.append(zone)


func _on_camera_zone_exited(zone: CameraZone) -> void:
	active_camera_zones.erase(zone)


func _on_goal_reached() -> void:
	if level_finished:
		return
	level_finished = true
	Engine.time_scale = 1.0
	_hide_tutorial_overlay()
	if is_instance_valid(skater):
		skater.is_finished = true
	score_system.flush_combo(true)
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)

	var final_score: int = int(score_system.total_score)
	# Evaluate all finish-line missions (Type 24 score/coins/time/no-death) BEFORE recording results!
	mission_tracker.on_goal_reached(_run_elapsed_time, _run_token_count, final_score, _run_deaths)

	var score_coins: int = ScoreSystem.calculate_score_coins(final_score)
	var run_coins_for_save: int = coins_collected_in_run + score_coins
	var lvl_id: String = str(current_level_meta.get("id", ""))
	var res: Dictionary = GameState.record_level_result(
		lvl_id,
		final_score,
		mission_tracker.mission_completed_flags,
		run_coins_for_save
	)
	if bool(res.get("is_new_best", false)):
		SoundManager.play_sfx("new_best_score", -2.0)

	hud.hide_overlays_for_modal()
	end_menu.show_results(
		str(current_level_meta.get("name", "")),
		final_score,
		int(res.get("best_score", final_score)),
		bool(res.get("is_new_best", false)),
		current_level_meta.get("missions", ["", "", ""]),
		res.get("missions", [false, false, false]),
		int(res.get("total_coins_added", run_coins_for_save)),
		GameState.has_next_level()
	)


func _toggle_pause() -> void:
	if pause_menu.visible:
		_resume_game()
	else:
		SoundManager.play_click()
		SoundManager.stop_surface_loop()
		_hide_tutorial_overlay()
		Engine.time_scale = 1.0
		get_tree().paused = true
		hud.hide_overlays_for_modal()
		pause_menu.open_menu(
			str(current_level_meta.get("name", "")),
			current_level_meta.get("missions", ["", "", ""]),
			mission_tracker.mission_completed_flags
		)


func _resume_game() -> void:
	SoundManager.play_click()
	pause_menu.visible = false
	Engine.time_scale = 1.0
	get_tree().paused = false


func _skip_level() -> void:
	if GameState.use_skip_current_level():
		SoundManager.play_click()
		_hide_tutorial_overlay()
		GameState.advance_to_next_level()
		get_tree().paused = false
		load_current_level()


func _load_next_level() -> void:
	SoundManager.play_click()
	_hide_tutorial_overlay()
	if GameState.advance_to_next_level():
		load_current_level()
	else:
		_return_to_level_select()


func _return_to_level_select() -> void:
	SoundManager.play_click()
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)
	_hide_tutorial_overlay()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/LevelSelect.tscn")
