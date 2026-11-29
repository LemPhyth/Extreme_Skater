extends Control
class_name LoadingOverlay

const MIN_DISPLAY_DURATION := 0.42
const BAR_LEFT_PCT := 3.2
const BAR_RIGHT_PCT := 96.8

@onready var logo_art: TextureRect = $CenterStack/LogoArt
@onready var title_label: Label = $CenterStack/Plaque/VBox/TitleLabel
@onready var subtitle_label: Label = $CenterStack/Plaque/VBox/SubtitleLabel
@onready var progress_bar: TextureProgressBar = $CenterStack/Plaque/VBox/BarContainer/LoadingBar
@onready var percent_label: Label = $CenterStack/Plaque/VBox/PercentLabel

var _target_scene: String = ""
var _loading: bool = false
var _elapsed: float = 0.0
var _displayed_ratio: float = 0.0
var _standalone_preview: bool = false
var _t: float = 0.0


func _ready() -> void:
	z_index = 120
	var parent_node := get_parent()
	_standalone_preview = parent_node == get_tree().root or (parent_node != null and parent_node.name == "CaptureProbe")
	if _standalone_preview:
		visible = true
		modulate.a = 1.0
		title_label.text = str(GameState.texts.get("loading", "Loading...")).to_upper()
		subtitle_label.text = "JUNGLE ADVENTURES · ROCKY MOUNTAIN"
		_set_bar_ratio(0.66)
		set_process(true)
	else:
		visible = false
		set_process(false)


func is_loading() -> bool:
	return _loading


func transition_to_scene(scene_path: String, title_text: String = "", subtitle_text: String = "") -> void:
	if _loading:
		return
	_target_scene = scene_path
	_loading = true
	_elapsed = 0.0
	_displayed_ratio = 0.05

	var default_loading := str(GameState.texts.get("loading", "Loading...")).to_upper()
	title_label.text = title_text if title_text != "" else default_loading
	subtitle_label.text = subtitle_text if subtitle_text != "" else default_loading
	_set_bar_ratio(_displayed_ratio)

	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.16)

	var err := ResourceLoader.load_threaded_request(_target_scene, "PackedScene")
	if err != OK:
		# Fallback immediately after brief visual feedback
		push_warning("LoadingOverlay: threaded request returned %d for %s" % [err, _target_scene])
	set_process(true)


func _set_bar_ratio(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	if r <= 0.002:
		progress_bar.value = 0.0
	elif r >= 0.995:
		progress_bar.value = 100.0
	else:
		progress_bar.value = lerpf(BAR_LEFT_PCT, BAR_RIGHT_PCT, r)
	percent_label.text = "%d%%" % int(round(r * 100.0))


func _process(delta: float) -> void:
	_t += delta
	var pulse := 1.0 + sin(_t * 3.0) * 0.02
	logo_art.scale = Vector2(pulse, pulse)

	if _standalone_preview:
		var demo_r := 0.66 + sin(_t * 1.4) * 0.14
		_set_bar_ratio(demo_r)
		return

	if not _loading or _target_scene == "":
		set_process(false)
		return

	_elapsed += delta
	var prog_arr: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_scene, prog_arr)
	var real_ratio := 0.0
	if prog_arr.size() > 0:
		real_ratio = clampf(float(prog_arr[0]), 0.0, 1.0)

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var time_ratio := clampf(_elapsed / maxf(MIN_DISPLAY_DURATION, 0.1), 0.0, 0.92)
			var target_r := maxf(real_ratio * 0.95, minf(time_ratio, 0.88))
			_displayed_ratio = move_toward(_displayed_ratio, target_r, delta * 1.65)
			_set_bar_ratio(_displayed_ratio)

		ResourceLoader.THREAD_LOAD_LOADED:
			var min_gate := clampf(_elapsed / MIN_DISPLAY_DURATION, 0.0, 1.0)
			_displayed_ratio = move_toward(_displayed_ratio, min_gate, delta * 2.8)
			_set_bar_ratio(_displayed_ratio)
			if _displayed_ratio >= 0.995 and _elapsed >= MIN_DISPLAY_DURATION:
				_loading = false
				set_process(false)
				var packed := ResourceLoader.load_threaded_get(_target_scene) as PackedScene
				if packed != null:
					get_tree().change_scene_to_packed(packed)
				else:
					get_tree().change_scene_to_file(_target_scene)

		_:
			# Fallback for invalid/failed threaded status
			_displayed_ratio = move_toward(_displayed_ratio, 1.0, delta * 2.6)
			_set_bar_ratio(_displayed_ratio)
			if _displayed_ratio >= 0.995:
				_loading = false
				set_process(false)
				get_tree().change_scene_to_file(_target_scene)
