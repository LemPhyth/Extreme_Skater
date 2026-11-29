extends SceneTree

# Headless comprehensive validator for Extreme Skater (Godot 4.6.3)
# Usage:
#   godot_console --headless --path <project_dir> --script res://tests/verify_project.gd -- [--module=all] [--json-out=<path>] [--strict-orphans] [--skip-level-inst]

const ASSETS_ROOT := "res://assets"
const SCRIPTS_ROOT := "res://scripts"
const SCENES_ROOT := "res://scenes"
const STORE_ITEMS_PATH := "res://resources/data/store_items.json"

# Non-gameplay / DLC / legacy mobile SDK assets explicitly documented in GAP_REPORT.md §3.2 B
const EXCLUDED_DIR_PREFIXES := [
	"res://assets/sprites/SpritesVolcano/",
	"res://assets/sprites/MoreGames/",
]

const EXCLUDED_EXACT_ASSETS := {
	"res://assets/textures/ui/Pack3-x2.png": "Pack 3 Coming Soon (0 levels in 1.0.7)",
	"res://assets/sprites/Menus/MainMenu_News_Counter.png": "Legacy Miniclip News SDK",
	"res://assets/sprites/Menus/MenuNewsButton.png": "Legacy Miniclip News SDK",
	"res://assets/sprites/Menus/MoreGames.png": "Legacy Miniclip MoreGames SDK",
	"res://assets/sprites/Menus/News.png": "Legacy Miniclip News SDK",
	"res://assets/sprites/InGameMenus/InGameMenuNewsButton.png": "Legacy Miniclip News SDK",
	"res://assets/sprites/InGameMenus/NewsButton.png": "Legacy Miniclip News SDK",
	"res://assets/sprites/InGameMenus/RateLaterButton.png": "Legacy Mobile Rate Popup",
	"res://assets/sprites/InGameMenus/RateNowButton.png": "Legacy Mobile Rate Popup",
	"res://assets/sprites/Popups/GotoFacebook.png": "Legacy Facebook SDK",
	"res://assets/sprites/Popups/RateLaterButton.png": "Legacy Mobile Rate Popup",
	"res://assets/sprites/Popups/RateNowButton.png": "Legacy Mobile Rate Popup",
	"res://assets/sprites/florestSprites/Knot_handles.png": "Unused original sheet extra (not in .so)",
	"res://assets/sprites/florestSprites/Volture_Back.png": "Unused original sheet extra (not in .so)",
	"res://assets/sprites/florestSprites/Volture_Front.png": "Unused original sheet extra (not in .so)",
	"res://assets/sprites/florestSprites/Volture_Right.png": "Unused original sheet extra (not in .so)",
	"res://assets/sprites/sasquash/HeadBack.png": "Unused original sheet extra (not in .so)",
}

var _module_filter: String = "all"
var _json_out: String = ""
var _strict_orphans: bool = false
var _skip_level_inst: bool = false

var _errors: Array[String] = []
var _warnings: Array[String] = []


func _init() -> void:
	_parse_args()
	call_deferred("_run")


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--module="):
			_module_filter = arg.substr(9).strip_edges().to_lower()
		elif arg.begins_with("--json-out="):
			_json_out = arg.substr(11).strip_edges()
		elif arg == "--strict-orphans":
			_strict_orphans = true
		elif arg == "--skip-level-inst":
			_skip_level_inst = true


func _matches_module(path: String) -> bool:
	if _module_filter == "" or _module_filter == "all":
		return true
	var p := path.to_lower()
	match _module_filter:
		"player":
			return "/player/" in p
		"world":
			return "/world/" in p or "/main/" in p
		"entities":
			return "/entities/" in p
		"ui":
			return "/ui/" in p
		"levels":
			return "/levels/" in p
		"tutorials":
			return "/tutorials/" in p or "tutorial" in p
		"autoload":
			return "/autoload/" in p
		_:
			return _module_filter in p


func _collect_files(dir_path: String, extensions: PackedStringArray, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not fn.begins_with("."):
			var full := dir_path.path_join(fn)
			if d.current_is_dir():
				_collect_files(full, extensions, out)
			else:
				if not fn.ends_with(".import") and not fn.ends_with(".uid"):
					if extensions.is_empty():
						out.append(full)
					else:
						for ext in extensions:
							if fn.ends_with(ext):
								out.append(full)
								break
		fn = d.get_next()
	d.list_dir_end()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	print("=== EXTREME SKATER HEADLESS VERIFIER ===")
	print("Module filter: %s | Strict orphans: %s" % [_module_filter, str(_strict_orphans)])

	var scripts_checked := _validate_scripts()
	var scenes_checked := _validate_scenes()
	var asset_report := _audit_assets()

	var elapsed := Time.get_ticks_msec() - t0
	var summary := {
		"module": _module_filter,
		"elapsed_ms": elapsed,
		"scripts_checked": scripts_checked,
		"scenes_checked": scenes_checked,
		"errors_count": _errors.size(),
		"warnings_count": _warnings.size(),
		"errors": _errors,
		"warnings": _warnings,
		"assets": asset_report,
	}

	print("\n--- VALIDATION SUMMARY ---")
	print("Scripts checked: %d | Scenes checked: %d | Elapsed: %d ms" % [scripts_checked, scenes_checked, elapsed])
	print("Assets total: %d | Used: %d (%.1f%%)" % [
		asset_report["total"], asset_report["used"], asset_report["used_pct"]
	])
	print("Actionable orphans: %d | Actionable coverage: %.1f%% | Excluded non-gameplay: %d" % [
		asset_report["actionable_orphans_count"],
		asset_report["actionable_coverage_pct"],
		asset_report["excluded_orphans_count"],
	])
	if asset_report["actionable_orphans_count"] > 0:
		print("Actionable orphans by folder:")
		var by_dir: Dictionary = asset_report["actionable_orphans_by_dir"]
		var keys := by_dir.keys()
		keys.sort()
		for k in keys:
			var arr: Array = by_dir[k]
			print("  %s (%d): %s" % [k, arr.size(), ", ".join(arr.slice(0, 8)) + (" ..." if arr.size() > 8 else "")])

	if not _warnings.is_empty():
		print("\nWarnings (%d):" % _warnings.size())
		for w in _warnings.slice(0, 30):
			print("  [WARN] " + w)

	if not _errors.is_empty():
		print("\nErrors (%d):" % _errors.size())
		for e in _errors.slice(0, 50):
			print("  [ERR]  " + e)

	if _json_out != "":
		var out_path := _json_out
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(summary, "  "))
			f.close()
			print("Wrote JSON report: " + out_path)
		else:
			push_error("Failed to write JSON report to: " + out_path)

	var exit_code := 0
	if not _errors.is_empty():
		exit_code = 1
	elif _strict_orphans and int(asset_report["actionable_orphans_count"]) > 0:
		print("[FAIL] --strict-orphans enabled and %d actionable orphans remain." % asset_report["actionable_orphans_count"])
		exit_code = 2

	print("RESULT: %s (exit=%d)" % ["PASS" if exit_code == 0 else "FAIL", exit_code])
	quit(exit_code)


func _validate_scripts() -> int:
	var files: Array[String] = []
	_collect_files(SCRIPTS_ROOT, PackedStringArray([".gd"]), files)
	files.sort()
	var checked := 0
	for path in files:
		if not _matches_module(path):
			continue
		checked += 1
		var res := ResourceLoader.load(path)
		if res == null:
			_errors.append("Failed to load script: " + path)
			continue
		if not (res is GDScript):
			_errors.append("Resource is not GDScript: " + path)
			continue
		var gs := res as GDScript
		if not gs.can_instantiate() and not gs.is_tool():
			# Abstract or parse-failed scripts: verify source compiles cleanly
			var err := gs.reload(false)
			if err != OK:
				_errors.append("Script compile error (%d): %s" % [err, path])
	return checked


func _validate_scenes() -> int:
	var files: Array[String] = []
	_collect_files(SCENES_ROOT, PackedStringArray([".tscn"]), files)
	files.sort()

	var rx_ext := RegEx.new()
	rx_ext.compile('\\[ext_resource[^\\]]*path="(res://[^"]+)"')

	var checked := 0
	for path in files:
		if not _matches_module(path):
			continue
		checked += 1

		# 1. Static ext_resource path existence check
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			_errors.append("Cannot read scene file: " + path)
			continue
		var raw := f.get_as_text()
		f.close()
		for m in rx_ext.search_all(raw):
			var dep := m.get_string(1)
			if not ResourceLoader.exists(dep) and not FileAccess.file_exists(dep):
				_errors.append("Broken ext_resource in %s -> %s" % [path, dep])

		# 2. Load PackedScene
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			_errors.append("Failed to load PackedScene: " + path)
			continue

		# 3. Instantiate and verify internal NodePaths (joints, scripts)
		var is_level := "/scenes/levels/" in path
		if is_level and _skip_level_inst:
			continue
		var inst := packed.instantiate()
		if inst == null:
			_errors.append("Failed to instantiate scene: " + path)
			continue
		_validate_node_tree(inst, path)
		inst.free()
	return checked


func _validate_node_tree(root_node: Node, scene_path: String) -> void:
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Joint2D:
			var j := n as Joint2D
			if not j.node_a.is_empty() and not j.has_node(j.node_a):
				_errors.append("Broken Joint2D.node_a in %s (%s -> %s)" % [scene_path, j.name, str(j.node_a)])
			if not j.node_b.is_empty() and not j.has_node(j.node_b):
				_errors.append("Broken Joint2D.node_b in %s (%s -> %s)" % [scene_path, j.name, str(j.node_b)])
		for c in n.get_children():
			stack.append(c)


func _is_excluded_asset(res_path: String) -> bool:
	if EXCLUDED_EXACT_ASSETS.has(res_path):
		return true
	for pref in EXCLUDED_DIR_PREFIXES:
		if res_path.begins_with(pref):
			return true
	if res_path.ends_with("/head_threequatersBack.png"):
		return true
	return false


func _audit_assets() -> Dictionary:
	var all_assets: Array[String] = []
	_collect_files(ASSETS_ROOT, PackedStringArray(), all_assets)
	all_assets.sort()
	var asset_set: Dictionary = {}
	for a in all_assets:
		asset_set[a] = true

	var used_set: Dictionary = {}

	# Collect all code/scene/tres text to discover both static AND dynamic references
	var scan_files: Array[String] = []
	_collect_files(SCENES_ROOT, PackedStringArray([".tscn"]), scan_files)
	_collect_files(SCRIPTS_ROOT, PackedStringArray([".gd"]), scan_files)
	_collect_files("res://resources", PackedStringArray([".tres"]), scan_files)

	var rx_res := RegEx.new()
	rx_res.compile("res://assets/[A-Za-z0-9_./\\- ]+")
	var rx_quoted := RegEx.new()
	rx_quoted.compile('"([^"\\n]+)"')
	var rx_sfx_call := RegEx.new()
	rx_sfx_call.compile("(?:play_sfx|set_surface_loop)\\(([^\\n\\)]+)\\)")
	var rx_mus_call := RegEx.new()
	rx_mus_call.compile("play_music\\(([^\\n\\)]+)\\)")

	var all_gd_strings: Dictionary = {}
	var sfx_literals: Dictionary = {}
	var music_literals: Dictionary = {}
	var gd_corpus := ""

	for fp in scan_files:
		var f := FileAccess.open(fp, FileAccess.READ)
		if f == null:
			continue
		var txt := f.get_as_text()
		f.close()

		# 1. Direct static res://assets/... references
		for m in rx_res.search_all(txt):
			var p := m.get_string(0).strip_edges().trim_suffix('"').trim_suffix("'").trim_suffix(")")
			if asset_set.has(p):
				used_set[p] = true

		# 2. Script dynamic reference discovery
		if fp.ends_with(".gd"):
			gd_corpus += "\n" + txt
			for m in rx_quoted.search_all(txt):
				all_gd_strings[m.get_string(1)] = true
			for m in rx_sfx_call.search_all(txt):
				for q in rx_quoted.search_all(m.get_string(1)):
					sfx_literals[q.get_string(1)] = true
			for m in rx_mus_call.search_all(txt):
				for q in rx_quoted.search_all(m.get_string(1)):
					music_literals[q.get_string(1)] = true

	# 3. Expand dynamic hero/board/trick references strictly from filenames actually referenced in .gd code!
	var store_file := FileAccess.open(STORE_ITEMS_PATH, FileAccess.READ)
	if store_file != null:
		var store_data: Variant = JSON.parse_string(store_file.get_as_text())
		store_file.close()
		if store_data is Dictionary:
			var hero_folders: Array[String] = []
			for h in store_data.get("Heroes", []):
				var skins: Array = h.get("Skins", [])
				if skins.size() > 0:
					hero_folders.append(str(skins[0].get("File", "")))
			var board_folders: Array[String] = []
			for b in store_data.get("Boards", []):
				board_folders.append(str(b.get("File", "")))

			# Any PNG filename string mentioned in scripts (or %d frame pattern matching 1..8)
			var expanded_pngs: Dictionary = {}
			var rx_fmt_png := RegEx.new()
			rx_fmt_png.compile("^([A-Za-z0-9_\\-]+)%d([A-Za-z0-9_\\-]*\\.png)$")
			for s in all_gd_strings.keys():
				var st := str(s)
				if st.ends_with(".png"):
					var fm := rx_fmt_png.search(st)
					if fm != null:
						for n in range(1, 9):
							expanded_pngs["%s%d%s" % [fm.get_string(1), n, fm.get_string(2)]] = true
					else:
						expanded_pngs[st.get_file()] = true

			# Match hero folder files ONLY if script actually references that filename
			for hf in hero_folders:
				for fn in expanded_pngs.keys():
					var cand := "res://assets/sprites/%s/%s" % [hf, fn]
					if asset_set.has(cand):
						used_set[cand] = true

			# Match board folder files ONLY if script actually references that filename
			for bf in board_folders:
				for fn in expanded_pngs.keys():
					var cand := "res://assets/sprites/%s/%s" % [bf, fn]
					if asset_set.has(cand):
						used_set[cand] = true

			# Match TricksSheet/%s.png if store_menu or tutorial references TricksSheet/%s
			if "TricksSheet/%s.png" in gd_corpus:
				for tr in store_data.get("Tricks", []):
					var cand := "res://assets/sprites/TricksSheet/%s.png" % str(tr.get("Store Image", ""))
					if asset_set.has(cand):
						used_set[cand] = true

	# 4. Expand dynamic sprite folders for format strings like "res://assets/sprites/<Folder>/%s%d.png"
	var rx_dyn_folder := RegEx.new()
	rx_dyn_folder.compile('"res://assets/(sprites|textures)/([A-Za-z0-9_\\-]+)/([A-Za-z0-9_\\-]+)%d([A-Za-z0-9_\\-]*\\.png)"')
	for m in rx_dyn_folder.search_all(gd_corpus):
		for n in range(1, 10):
			var cand := "res://assets/%s/%s/%s%d%s" % [m.get_string(1), m.get_string(2), m.get_string(3), n, m.get_string(4)]
			if asset_set.has(cand):
				used_set[cand] = true

	# 5. Expand audio references (direct literals + format patterns found in scripts)
	for s in sfx_literals.keys():
		var name: String = str(s)
		if "%d" in name:
			for n: int in range(1, 5):
				var fn: String = name.replace("%d", str(n))
				if not fn.ends_with(".mp3"):
					fn += ".mp3"
				for sub: String in ["sfx", "music"]:
					var cand: String = "res://assets/audio/%s/%s" % [sub, fn]
					if asset_set.has(cand):
						used_set[cand] = true
		else:
			var fn: String = name if name.ends_with(".mp3") else name + ".mp3"
			for sub: String in ["sfx", "music"]:
				var cand: String = "res://assets/audio/%s/%s" % [sub, fn]
				if asset_set.has(cand):
					used_set[cand] = true

	for m_name in music_literals.keys():
		var fn: String = str(m_name)
		if not fn.ends_with(".mp3"):
			fn += ".mp3"
		var cand: String = "res://assets/audio/music/" + fn
		if asset_set.has(cand):
			used_set[cand] = true

	# Dynamic voice archetypes in SoundManager.gd
	if '"hero_jump_"' in gd_corpus or "hero_jump_" in gd_corpus:
		for arch: String in ["male", "female", "monkey", "monster", "samurai"]:
			var p: String = "res://assets/audio/sfx/hero_jump_%s.mp3" % arch
			if asset_set.has(p):
				used_set[p] = true
	if "hero_pain_%s_%d" in gd_corpus:
		for arch: String in ["male", "female", "monkey", "monster", "samurai"]:
			for n: int in range(1, 4):
				var p: String = "res://assets/audio/sfx/hero_pain_%s_%d.mp3" % [arch, n]
				if asset_set.has(p):
					used_set[p] = true
	for special_audio: String in ["hero_outOfBounds_female", "hero_outOfBounds_male", "feverMode_loop.mp3"]:
		if special_audio in gd_corpus:
			var fn: String = special_audio if special_audio.ends_with(".mp3") else special_audio + ".mp3"
			for sub: String in ["sfx", "music"]:
				var p: String = "res://assets/audio/%s/%s" % [sub, fn]
				if asset_set.has(p):
					used_set[p] = true

	var actionable_orphans: Array[String] = []
	var excluded_orphans: Array[String] = []
	var actionable_by_dir: Dictionary = {}

	for a in all_assets:
		if used_set.has(a):
			continue
		if _is_excluded_asset(a):
			excluded_orphans.append(a)
		else:
			actionable_orphans.append(a)
			var rel := a.trim_prefix("res://assets/")
			var dir_k := rel.get_base_dir()
			if not actionable_by_dir.has(dir_k):
				actionable_by_dir[dir_k] = []
			actionable_by_dir[dir_k].append(rel.get_file())

	var total := all_assets.size()
	var used_cnt := used_set.size()
	var actionable_total := total - excluded_orphans.size()
	var used_pct := (100.0 * float(used_cnt) / float(maxi(1, total)))
	var actionable_pct := (100.0 * float(used_cnt) / float(maxi(1, actionable_total)))

	return {
		"total": total,
		"used": used_cnt,
		"used_pct": snappedf(used_pct, 0.1),
		"actionable_total": actionable_total,
		"actionable_orphans_count": actionable_orphans.size(),
		"actionable_coverage_pct": snappedf(actionable_pct, 0.1),
		"excluded_orphans_count": excluded_orphans.size(),
		"actionable_orphans_by_dir": actionable_by_dir,
		"actionable_orphans": actionable_orphans,
		"excluded_orphans": excluded_orphans,
	}
