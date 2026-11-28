extends Node

signal coins_changed(new_coins: int)
signal selection_changed()
signal settings_changed()

const SAVE_PATH := "user://savegame.json"
const LEVELS_CONFIG_PATH := "res://resources/data/levels_config.json"
const STORE_ITEMS_PATH := "res://resources/data/store_items.json"
const TEXTS_PATH := "res://resources/data/texts.json"

var packs: Array = []
var heroes: Array = []
var boards: Array = []
var tricks: Array = []
var texts: Dictionary = {}

# Persistent player state
var coins: int = 0
var skips: int = 1
var selected_hero: int = 0
var selected_board: int = 0
var selected_trick: int = 0
var unlocked_heroes: Array = [0]
var unlocked_boards: Array = [0]
var unlocked_tricks: Array = []
var level_progress: Dictionary = {}

# Settings
var music_enabled: bool = true
var sfx_enabled: bool = true
var unlock_all_levels: bool = false

# Active navigation / gameplay selection
var current_pack_index: int = 0
var current_level_index: int = 0


func _ready() -> void:
	_load_static_data()
	load_data()
	_ensure_default_unlocks()


func _load_static_data() -> void:
	var cfg: Variant = _read_json(LEVELS_CONFIG_PATH)
	if cfg is Dictionary and cfg.has("packs"):
		packs = cfg["packs"]

	var store: Variant = _read_json(STORE_ITEMS_PATH)
	if store is Dictionary:
		heroes = store.get("Heroes", [])
		boards = store.get("Boards", [])
		tricks = store.get("Tricks", [])

	var t: Variant = _read_json(TEXTS_PATH)
	if t is Dictionary:
		texts = t


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("GameState: Missing JSON file: " + path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed != null else {}


func _ensure_default_unlocks() -> void:
	if not unlocked_heroes.has(0):
		unlocked_heroes.append(0)
	if not unlocked_boards.has(0):
		unlocked_boards.append(0)
	# Unlock the first level of every playable pack (Parks, Jungle Adventures, Urban Mayhem)
	for pack in packs:
		if pack.get("is_coming", false):
			continue
		var lvls: Array = pack.get("levels", [])
		if lvls.size() > 0:
			var first_id: String = lvls[0]["id"]
			if not level_progress.has(first_id):
				level_progress[first_id] = _make_empty_progress(true)
			else:
				level_progress[first_id]["unlocked"] = true


func _make_empty_progress(is_unlocked: bool = false) -> Dictionary:
	return {
		"unlocked": is_unlocked,
		"completed": false,
		"best_score": 0,
		"missions": [false, false, false],
		"collected_tokens": []
	}


func get_level_progress(level_id: String) -> Dictionary:
	if not level_progress.has(level_id):
		level_progress[level_id] = _make_empty_progress(false)
	return level_progress[level_id]


func is_level_unlocked(pack_idx: int, level_idx: int) -> bool:
	if unlock_all_levels:
		return true
	if pack_idx < 0 or pack_idx >= packs.size():
		return false
	var lvls: Array = packs[pack_idx].get("levels", [])
	if level_idx < 0 or level_idx >= lvls.size():
		return false
	if level_idx == 0:
		return true
	var lvl_id: String = lvls[level_idx]["id"]
	return bool(get_level_progress(lvl_id).get("unlocked", false))


func get_current_pack() -> Dictionary:
	if current_pack_index >= 0 and current_pack_index < packs.size():
		return packs[current_pack_index]
	return {}


func get_current_level() -> Dictionary:
	var pack := get_current_pack()
	var lvls: Array = pack.get("levels", [])
	if current_level_index >= 0 and current_level_index < lvls.size():
		return lvls[current_level_index]
	return {}


func has_next_level() -> bool:
	var pack := get_current_pack()
	var lvls: Array = pack.get("levels", [])
	return current_level_index + 1 < lvls.size()


func advance_to_next_level() -> bool:
	if has_next_level():
		current_level_index += 1
		return true
	return false


func get_hero_data(idx: int = -1) -> Dictionary:
	var i := selected_hero if idx < 0 else idx
	if i >= 0 and i < heroes.size():
		return heroes[i]
	return {}


func get_board_data(idx: int = -1) -> Dictionary:
	var i := selected_board if idx < 0 else idx
	if i >= 0 and i < boards.size():
		return boards[i]
	return {}


func get_hero_folder(idx: int = -1) -> String:
	var h := get_hero_data(idx)
	var skins: Array = h.get("Skins", [])
	if skins.size() > 0:
		return str(skins[0].get("File", "rider"))
	return "rider"


func get_board_folder(idx: int = -1) -> String:
	var b := get_board_data(idx)
	return str(b.get("File", "BoardDefault"))


func get_hero_voice_archetype() -> String:
	var h := get_hero_data()
	if bool(h.get("isFemale", false)):
		return "female"
	if bool(h.get("isMonkeys", false)):
		return "monkey"
	if bool(h.get("isMonster", false)):
		return "monster"
	if bool(h.get("isSamurai", false)):
		return "samurai"
	return "male"


func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	coins_changed.emit(coins)
	save_data()


func is_token_collected(level_id: String, token_id: String) -> bool:
	var prog := get_level_progress(level_id)
	var collected: Array = prog.get("collected_tokens", [])
	return collected.has(token_id)


func mark_token_collected(level_id: String, token_id: String) -> bool:
	var prog := get_level_progress(level_id)
	var collected: Array = prog.get("collected_tokens", [])
	if not collected.has(token_id):
		collected.append(token_id)
		prog["collected_tokens"] = collected
		return true
	return false


func record_level_result(level_id: String, score: int, missions_done: Array, coins_earned: int) -> Dictionary:
	var prog := get_level_progress(level_id)
	var old_best: int = int(prog.get("best_score", 0))
	var is_new_best := score > old_best
	if is_new_best:
		prog["best_score"] = score
	prog["completed"] = true
	prog["unlocked"] = true

	var prev_missions: Array = prog.get("missions", [false, false, false])
	var newly_completed_stars := 0
	for i in range(3):
		var done_now: bool = i < missions_done.size() and bool(missions_done[i])
		if done_now and not bool(prev_missions[i]):
			newly_completed_stars += 1
		if done_now:
			prev_missions[i] = true
	prog["missions"] = prev_missions

	# Bonus coins for newly earned stars (original game rewards missions!)
	var star_bonus := newly_completed_stars * 50
	var total_added := coins_earned + star_bonus
	if total_added > 0:
		coins += total_added
		coins_changed.emit(coins)

	# Unlock next level in pack
	var pack := get_current_pack()
	var lvls: Array = pack.get("levels", [])
	if current_level_index + 1 < lvls.size():
		var next_id: String = lvls[current_level_index + 1]["id"]
		var next_prog := get_level_progress(next_id)
		next_prog["unlocked"] = true

	save_data()
	return {
		"is_new_best": is_new_best,
		"best_score": prog["best_score"],
		"star_bonus": star_bonus,
		"total_coins_added": total_added,
		"missions": prev_missions
	}


func is_hero_unlocked(idx: int) -> bool:
	if unlocked_heroes.has(idx):
		return true
	var h := get_hero_data(idx)
	return int(h.get("Coins", 0)) <= 0


func is_board_unlocked(idx: int) -> bool:
	if unlocked_boards.has(idx):
		return true
	var b := get_board_data(idx)
	return int(str(b.get("Coins", "0"))) <= 0


func buy_or_select_hero(idx: int) -> bool:
	if idx < 0 or idx >= heroes.size():
		return false
	if is_hero_unlocked(idx):
		selected_hero = idx
		selection_changed.emit()
		save_data()
		return true
	var cost: int = int(heroes[idx].get("Coins", 0))
	if coins >= cost:
		coins -= cost
		unlocked_heroes.append(idx)
		selected_hero = idx
		coins_changed.emit(coins)
		selection_changed.emit()
		save_data()
		return true
	return false


func buy_or_select_board(idx: int) -> bool:
	if idx < 0 or idx >= boards.size():
		return false
	if is_board_unlocked(idx):
		selected_board = idx
		selection_changed.emit()
		save_data()
		return true
	var cost: int = int(str(boards[idx].get("Coins", "0")))
	if coins >= cost:
		coins -= cost
		unlocked_boards.append(idx)
		selected_board = idx
		coins_changed.emit(coins)
		selection_changed.emit()
		save_data()
		return true
	return false


func is_trick_unlocked(idx: int) -> bool:
	if unlocked_tricks.has(idx):
		return true
	if idx < 0 or idx >= tricks.size():
		return false
	var lvl_num := int(str(tricks[idx].get("TrainLevelNumber", "1")))
	var park_id := "p0_%02d_Export" % clampi(lvl_num, 1, 8)
	if bool(get_level_progress(park_id).get("completed", false)):
		return true
	return int(str(tricks[idx].get("Coins", "0"))) <= 0


func buy_trick(idx: int) -> bool:
	if idx < 0 or idx >= tricks.size():
		return false
	if is_trick_unlocked(idx):
		return true
	var cost: int = int(str(tricks[idx].get("Coins", "0")))
	if coins >= cost:
		coins -= cost
		unlocked_tricks.append(idx)
		var lvl_num := int(str(tricks[idx].get("TrainLevelNumber", "1")))
		var park_id := "p0_%02d_Export" % clampi(lvl_num, 1, 8)
		get_level_progress(park_id)["unlocked"] = true
		coins_changed.emit(coins)
		selection_changed.emit()
		save_data()
		return true
	return false


func buy_skip_pack(count: int, cost: int) -> bool:
	if count <= 0 or coins < cost:
		return false
	coins -= cost
	skips += count
	coins_changed.emit(coins)
	selection_changed.emit()
	save_data()
	return true


func use_skip_current_level() -> bool:
	if skips <= 0 or not has_next_level():
		return false
	skips -= 1
	var pack := get_current_pack()
	var lvls: Array = pack.get("levels", [])
	var next_id: String = lvls[current_level_index + 1]["id"]
	get_level_progress(next_id)["unlocked"] = true
	save_data()
	return true


func get_pack_star_stats(pack_idx: int) -> Dictionary:
	if pack_idx < 0 or pack_idx >= packs.size():
		return {"earned": 0, "total": 0, "completed": 0, "levels": 0}
	var lvls: Array = packs[pack_idx].get("levels", [])
	var earned := 0
	var completed := 0
	for l in lvls:
		var p := get_level_progress(l["id"])
		if bool(p.get("completed", false)):
			completed += 1
		var ms: Array = p.get("missions", [false, false, false])
		for m in ms:
			if bool(m):
				earned += 1
	return {"earned": earned, "total": lvls.size() * 3, "completed": completed, "levels": lvls.size()}


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	settings_changed.emit()
	save_data()


func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled
	settings_changed.emit()
	save_data()


func set_unlock_all_levels(enabled: bool) -> void:
	unlock_all_levels = enabled
	settings_changed.emit()
	save_data()


func save_data() -> void:
	var payload := {
		"coins": coins,
		"skips": skips,
		"selected_hero": selected_hero,
		"selected_board": selected_board,
		"selected_trick": selected_trick,
		"unlocked_heroes": unlocked_heroes,
		"unlocked_boards": unlocked_boards,
		"unlocked_tricks": unlocked_tricks,
		"level_progress": level_progress,
		"music_enabled": music_enabled,
		"sfx_enabled": sfx_enabled,
		"unlock_all_levels": unlock_all_levels
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))


func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		return
	coins = int(data.get("coins", 0))
	skips = int(data.get("skips", 1))
	selected_hero = int(data.get("selected_hero", 0))
	selected_board = int(data.get("selected_board", 0))
	selected_trick = int(data.get("selected_trick", 0))
	unlocked_heroes = []
	for h in data.get("unlocked_heroes", [0]):
		unlocked_heroes.append(int(h))
	unlocked_boards = []
	for b in data.get("unlocked_boards", [0]):
		unlocked_boards.append(int(b))
	unlocked_tricks = []
	for t in data.get("unlocked_tricks", []):
		unlocked_tricks.append(int(t))
	var lp: Variant = data.get("level_progress", {})
	if lp is Dictionary:
		level_progress = lp
	music_enabled = bool(data.get("music_enabled", true))
	sfx_enabled = bool(data.get("sfx_enabled", true))
	unlock_all_levels = bool(data.get("unlock_all_levels", false))
