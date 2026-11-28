extends Node

const MUSIC_DIR := "res://assets/audio/music/"
const SFX_DIR := "res://assets/audio/sfx/"

var _music_player: AudioStreamPlayer
var _fever_player: AudioStreamPlayer
var _loop_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _stream_cache: Dictionary = {}
var _current_music: String = ""
var _current_loop: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.volume_db = -8.0
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)

	_fever_player = AudioStreamPlayer.new()
	_fever_player.name = "FeverLoopPlayer"
	_fever_player.volume_db = -6.0
	add_child(_fever_player)
	_fever_player.finished.connect(func():
		if _fever_player.stream != null and GameState.sfx_enabled:
			_fever_player.play()
	)

	_loop_player = AudioStreamPlayer.new()
	_loop_player.name = "SurfaceLoopPlayer"
	_loop_player.volume_db = -14.0
	add_child(_loop_player)
	_loop_player.finished.connect(func():
		if _current_loop != "" and GameState.sfx_enabled:
			_loop_player.play()
	)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_players.append(p)

	GameState.settings_changed.connect(_apply_settings)
	_apply_settings()


func _on_music_finished() -> void:
	if _current_music != "" and GameState.music_enabled:
		_music_player.play()


func _apply_settings() -> void:
	if not GameState.music_enabled:
		_music_player.stop()
	elif _current_music != "" and not _music_player.playing:
		_music_player.play()

	if not GameState.sfx_enabled:
		_loop_player.stop()
		_fever_player.stop()


func _load_stream(full_path: String) -> AudioStream:
	if _stream_cache.has(full_path):
		return _stream_cache[full_path]
	if not ResourceLoader.exists(full_path):
		return null
	var st: AudioStream = load(full_path)
	if st != null:
		_stream_cache[full_path] = st
	return st


func play_music(track_name: String) -> void:
	var file := track_name if track_name.ends_with(".mp3") else track_name + ".mp3"
	if _current_music == file and _music_player.playing:
		return
	_current_music = file
	var st := _load_stream(MUSIC_DIR + file)
	if st == null:
		return
	_music_player.stream = st
	if GameState.music_enabled:
		_music_player.play()


func stop_music() -> void:
	_current_music = ""
	_music_player.stop()


func play_sfx(sfx_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not GameState.sfx_enabled:
		return
	var file := sfx_name if sfx_name.ends_with(".mp3") else sfx_name + ".mp3"
	var st := _load_stream(SFX_DIR + file)
	if st == null:
		st = _load_stream(MUSIC_DIR + file)
	if st == null:
		return
	var p := _sfx_players[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_players.size()
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func play_click() -> void:
	play_sfx("click", -4.0)


func play_hero_jump() -> void:
	var arch := GameState.get_hero_voice_archetype()
	play_sfx("hero_jump_" + arch, -3.0, randf_range(0.95, 1.05))


func play_hero_pain() -> void:
	var arch := GameState.get_hero_voice_archetype()
	var n := randi_range(1, 3)
	play_sfx("hero_pain_%s_%d" % [arch, n], -2.0)


func play_hero_oob() -> void:
	var arch := GameState.get_hero_voice_archetype()
	var file := "hero_outOfBounds_female" if arch == "female" else "hero_outOfBounds_male"
	play_sfx(file, -2.0)


func set_surface_loop(loop_name: String, speed_ratio: float = 1.0) -> void:
	if not GameState.sfx_enabled or loop_name == "" or speed_ratio <= 0.05:
		if _loop_player.playing:
			_loop_player.stop()
		_current_loop = ""
		return
	var file := loop_name if loop_name.ends_with(".mp3") else loop_name + ".mp3"
	if _current_loop != file or not _loop_player.playing:
		_current_loop = file
		var st := _load_stream(SFX_DIR + file)
		if st == null:
			return
		_loop_player.stream = st
		_loop_player.play()
	_loop_player.volume_db = lerpf(-22.0, -9.0, clampf(speed_ratio, 0.0, 1.0))
	_loop_player.pitch_scale = lerpf(0.85, 1.25, clampf(speed_ratio, 0.0, 1.0))


func stop_surface_loop() -> void:
	_current_loop = ""
	_loop_player.stop()


func set_fever_loop(active: bool) -> void:
	if not active or not GameState.sfx_enabled:
		if _fever_player.playing:
			_fever_player.stop()
		return
	if not _fever_player.playing:
		var st := _load_stream(MUSIC_DIR + "feverMode_loop.mp3")
		if st != null:
			_fever_player.stream = st
			_fever_player.play()
