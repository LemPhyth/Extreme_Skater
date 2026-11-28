extends Node2D

const SKATER_SCENE: PackedScene = preload("res://scenes/player/Skater.tscn")

@onready var level_holder: Node2D = $LevelHolder
@onready var skater: Skater = $Skater
@onready var camera: Camera2D = $GameCamera
@onready var score_system: ScoreSystem = $ScoreSystem
@onready var mission_tracker: MissionTracker = $MissionTracker
@onready var hud: Control = $UiLayer/Hud
@onready var pause_menu: Control = $UiLayer/PauseMenu
@onready var end_menu: Control = $UiLayer/EndMenu

var current_level_node: LevelScene = null
var current_level_meta: Dictionary = {}
var active_checkpoint: Checkpoint = null
var active_camera_zones: Array[CameraZone] = []

var coins_collected_in_run: int = 0
var gold_coins_in_run: int = 0
var level_finished: bool = false
var _respawn_timer: float = 0.0
var _shake_amount: float = 0.0
var _base_zoom: float = 1.25


func _ready() -> void:
	get_tree().paused = false
	SoundManager.play_music("inGameMusic")
	_connect_core_signals()
	load_current_level()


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


func _connect_core_signals() -> void:
	if skater != null:
		_connect_skater_signals(skater)

	score_system.score_changed.connect(func(tot: int, combo: int, mult: int):
		hud.update_score(tot, combo, mult)
	)
	score_system.stunt_banner_updated.connect(func(banner: String, combo: int, mult: int):
		hud.update_stunt_banner(banner, combo, mult)
	)
	score_system.fever_changed.connect(func(ratio: float, active: bool):
		hud.update_fever(ratio, active)
	)
	score_system.fever_activated.connect(func():
		if is_instance_valid(skater):
			skater.set_fever_mode(true)
		mission_tracker.on_fever_activated()
		hud.show_toast("EXTREME POWER!", Color(0.35, 0.95, 1.0))
	)
	score_system.fever_deactivated.connect(func():
		if is_instance_valid(skater):
			skater.set_fever_mode(false)
		mission_tracker.on_fever_deactivated()
	)
	mission_tracker.mission_completed.connect(func(slot: int, desc: String):
		hud.show_mission_complete(slot, desc)
	)

	hud.pause_requested.connect(_toggle_pause)
	hud.restart_requested.connect(restart_level_full)
	hud.grab_pressed.connect(func(down: bool):
		if is_instance_valid(skater):
			skater.touch_grab_held = down
	)
	hud.jump_pressed.connect(func():
		if is_instance_valid(skater):
			skater.trigger_jump_input()
	)
	hud.spin_pressed.connect(func():
		if is_instance_valid(skater):
			skater.trigger_spin_trick()
	)
	hud.shove_pressed.connect(func():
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
	pause_menu.visible = false
	end_menu.visible = false
	level_finished = false
	_respawn_timer = 0.0
	active_checkpoint = null
	active_camera_zones.clear()
	coins_collected_in_run = 0
	gold_coins_in_run = 0

	for c in level_holder.get_children():
		c.queue_free()

	current_level_meta = GameState.get_current_level()
	var scene_path: String = str(current_level_meta.get("scene_path", "res://scenes/levels/parks/p0_01.tscn"))
	if not ResourceLoader.exists(scene_path):
		push_error("GameRoot: Missing level scene: " + scene_path)
		return

	var packed: PackedScene = load(scene_path)
	var inst := packed.instantiate()
	level_holder.add_child(inst)
	current_level_node = inst as LevelScene

	score_system.reset_all()

	var m_texts: Array = current_level_meta.get("missions", ["", "", ""])
	var graph_json := current_level_node.mission_graph_json if current_level_node != null else "{}"
	mission_tracker.setup(m_texts, graph_json)

	_wire_level_entities(inst)
	_spawn_skater_at_start()

	var title := str(current_level_meta.get("name", "Extreme Skater"))
	hud.setup_level(title, m_texts, GameState.coins)
	hud.update_run_coins(0)
	camera.global_position = skater.get_focus_position() + Vector2(140.0, -20.0)
	camera.zoom = Vector2(_base_zoom, _base_zoom)


func _wire_level_entities(root_node: Node) -> void:
	var lvl_id := str(current_level_meta.get("id", ""))
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Checkpoint:
			n.activated.connect(_on_checkpoint_activated)
		elif n is CoinToken:
			n.setup_for_level(lvl_id)
			n.collected.connect(_on_coin_collected)
		elif n is GoalGate:
			n.reached.connect(_on_goal_reached)
		elif n is AwesomeArea:
			n.entered_awesome.connect(_on_awesome_entered)
			n.exited_awesome.connect(_on_awesome_exited)
		elif n is CameraZone:
			n.player_entered_zone.connect(_on_camera_zone_entered)
			n.player_exited_zone.connect(_on_camera_zone_exited)
		elif n is TutorialTrigger:
			n.tutorial_triggered.connect(func(_tid: int, msg: String): hud.show_tutorial(msg))
		for child in n.get_children():
			stack.append(child)


# Replace Skater with a fresh multi-body scene instance (exact Stuntman::unloadEntity -> createPlayer)
func _recreate_skater_at(pos: Vector2, initial_vel: Vector2, angle_deg: float) -> void:
	var keep_fever := false
	if is_instance_valid(skater):
		keep_fever = skater.fever_active and not level_finished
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
	skater.set_fever_mode(keep_fever)
	skater.apply_selected_skins()


func _spawn_skater_at_start() -> void:
	var pos := current_level_node.get_spawn_position() if current_level_node != null else Vector2.ZERO
	var vel := current_level_node.spawn_velocity if current_level_node != null else Vector2(180.0, 0.0)
	var ang := current_level_node.spawn_angle_deg if current_level_node != null else 0.0
	_recreate_skater_at(pos, vel, ang)
	skater.set_fever_mode(false)


func _respawn_at_checkpoint_or_start() -> void:
	active_camera_zones.clear()
	if active_checkpoint != null and is_instance_valid(active_checkpoint):
		_recreate_skater_at(active_checkpoint.get_respawn_position(), active_checkpoint.spawn_velocity, active_checkpoint.spawn_angle_deg)
	else:
		_spawn_skater_at_start()
	score_system.cancel_combo_on_crash()


func restart_level_full() -> void:
	SoundManager.play_click()
	load_current_level()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if not level_finished:
			_toggle_pause()
	elif event.is_action_pressed("restart_level"):
		if not get_tree().paused:
			restart_level_full()


func _process(delta: float) -> void:
	if _respawn_timer > 0.0 and not level_finished:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_at_checkpoint_or_start()

	if is_instance_valid(skater) and skater.is_alive and not level_finished:
		mission_tracker.update_stats(delta, skater.velocity.length(), int(score_system.total_score + score_system.combo_score * score_system.multiplier))

	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if not is_instance_valid(skater):
		return
	var focus := skater.get_focus_position()
	var target_pos := focus + Vector2(160.0, -25.0) + skater.velocity * 0.25
	var target_zoom := _base_zoom

	var spd := skater.velocity.length()
	var spd_zoom_offset := clampf((spd - 260.0) / 950.0, 0.0, 0.42)
	target_zoom -= spd_zoom_offset

	if not active_camera_zones.is_empty():
		var z := active_camera_zones[active_camera_zones.size() - 1]
		if is_instance_valid(z):
			target_zoom = clampf(z.zoom_factor * 1.25, 0.52, 1.75)
			if z.cam_type == 1:
				target_pos = target_pos.lerp(z.get_focus_position(), 0.45)

	camera.global_position = camera.global_position.lerp(target_pos, minf(1.0, delta * 6.0))
	var z_val := lerpf(camera.zoom.x, clampf(target_zoom, 0.5, 1.75), minf(1.0, delta * 3.2))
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
	_shake_amount = 14.0
	score_system.cancel_combo_on_crash()
	mission_tracker.on_player_died()
	hud.show_toast("WIPEOUT!", Color(1.0, 0.35, 0.3))
	_respawn_timer = 1.35


func _on_checkpoint_activated(cp: Checkpoint) -> void:
	active_checkpoint = cp
	hud.show_toast("CHECKPOINT!", Color(0.45, 1.0, 0.5))


func _on_coin_collected(coin: CoinToken, is_gold: bool) -> void:
	var val := 10 if is_gold else 2
	coins_collected_in_run += val
	if is_gold:
		gold_coins_in_run += 1
		var lvl_id := str(current_level_meta.get("id", ""))
		if coin.token_id != "":
			GameState.mark_token_collected(lvl_id, coin.token_id)
	score_system.add_coin_score(is_gold)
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
	if is_instance_valid(skater):
		skater.is_finished = true
	score_system.flush_combo(true)
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)

	var final_score := int(score_system.total_score)
	var lvl_id := str(current_level_meta.get("id", ""))
	var res := GameState.record_level_result(
		lvl_id,
		final_score,
		mission_tracker.mission_completed_flags,
		coins_collected_in_run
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
		int(res.get("total_coins_added", coins_collected_in_run)),
		GameState.has_next_level()
	)


func _toggle_pause() -> void:
	if pause_menu.visible:
		_resume_game()
	else:
		SoundManager.play_click()
		SoundManager.stop_surface_loop()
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
	get_tree().paused = false


func _skip_level() -> void:
	if GameState.use_skip_current_level():
		SoundManager.play_click()
		GameState.advance_to_next_level()
		get_tree().paused = false
		load_current_level()


func _load_next_level() -> void:
	SoundManager.play_click()
	if GameState.advance_to_next_level():
		load_current_level()
	else:
		_return_to_level_select()


func _return_to_level_select() -> void:
	SoundManager.play_click()
	SoundManager.stop_surface_loop()
	SoundManager.set_fever_loop(false)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/LevelSelect.tscn")
