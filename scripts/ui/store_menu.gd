extends Control

enum Category { TRICKS, RIDERS, BOARDS, SKIPS, COINS }

# Original sprite naming: shop_categoryButton.png is DARK (active/recessed), _click.png is BRIGHT PEACH (inactive)
const TEX_CAT_ACTIVE := preload("res://assets/sprites/storemenu/shop_categoryButton.png")
const TEX_CAT_INACTIVE := preload("res://assets/sprites/storemenu/shop_categoryButton_click.png")
const TEX_TXT_UNLOCK := preload("res://assets/sprites/storemenu/shop_unlockButtonText.png")
const TEX_TXT_SELECT := preload("res://assets/sprites/storemenu/shop_selectButtonText.png")
const TEX_TXT_TRAIN := preload("res://assets/sprites/storemenu/shop_trainButtonText.png")
const TEX_SKIP_ICON := preload("res://assets/sprites/storemenu/shop_skipIcon.png")

const SKIP_PACKS := [
	{"name": "1 Level Skip", "count": 1, "cost": 100, "badge": "res://assets/sprites/storemenu/shop_p1Skips.png", "desc": "Skip past one tricky level immediately."},
	{"name": "3 Level Skips", "count": 3, "cost": 250, "badge": "res://assets/sprites/storemenu/shop_p2Skips.png", "desc": "Three level skips at a discount price!"},
	{"name": "5 Level Skips", "count": 5, "cost": 400, "badge": "res://assets/sprites/storemenu/shop_p3Skips.png", "desc": "Five skips to breeze through tough stages."},
	{"name": "10 Level Skips", "count": 10, "cost": 700, "badge": "res://assets/sprites/storemenu/shop_p4Skips.png", "desc": "Ultimate skip bundle for fearless explorers."}
]

const COIN_PACKS := [
	{"name": "Pocket Coins (+250)", "amount": 250, "art": "res://assets/sprites/storemenu/shop_coins1.png", "badge": "res://assets/sprites/storemenu/shop_cointext1.png", "desc": "Claim 250 free coins for your skate gear!"},
	{"name": "Stash of Coins (+500)", "amount": 500, "art": "res://assets/sprites/storemenu/shop_coins2.png", "badge": "res://assets/sprites/storemenu/shop_cointext2.png", "desc": "Claim 500 free coins to unlock riders & boards."},
	{"name": "Pile of Coins (+1000)", "amount": 1000, "art": "res://assets/sprites/storemenu/shop_coins3.png", "badge": "res://assets/sprites/storemenu/shop_cointext3.png", "desc": "Claim 1,000 free coins for extreme upgrades!"},
	{"name": "Mega Vault (+2500)", "amount": 2500, "art": "res://assets/sprites/storemenu/shop_coins4.png", "badge": "res://assets/sprites/storemenu/shop_cointext4.png", "desc": "Claim 2,500 free coins — try every rider & board!"}
]

@onready var close_btn: TextureButton = $CloseButton
@onready var coins_label: Label = $TotalMoneyFrame/CoinsLabel
@onready var tab_tricks: Control = $LeftTabs/TabTricks
@onready var tab_riders: Control = $LeftTabs/TabRider
@onready var tab_boards: Control = $LeftTabs/TabBoard
@onready var tab_skips: Control = $LeftTabs/TabSkips
@onready var tab_coins: Control = $LeftTabs/TabCoins
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var preview_art: TextureRect = $ItemViewFrame/PreviewArt
@onready var rider_composite: Control = $ItemViewFrame/RiderComposite
@onready var rider_sprite: TextureRect = $ItemViewFrame/RiderComposite/RiderSprite
@onready var board_deck: TextureRect = $ItemViewFrame/RiderComposite/BoardDeck
@onready var wheel_left: TextureRect = $ItemViewFrame/RiderComposite/WheelLeft
@onready var wheel_right: TextureRect = $ItemViewFrame/RiderComposite/WheelRight
@onready var board_composite: Control = $ItemViewFrame/BoardComposite
@onready var profile_deck: TextureRect = $ItemViewFrame/BoardComposite/ProfileDeck
@onready var profile_wheel_l: TextureRect = $ItemViewFrame/BoardComposite/ProfileWheelL
@onready var profile_wheel_r: TextureRect = $ItemViewFrame/BoardComposite/ProfileWheelR
@onready var bottom_deck_art: TextureRect = $ItemViewFrame/BoardComposite/BottomDeckArt
@onready var sub_badge: TextureRect = $ItemViewFrame/SubBadge
@onready var price_row: HBoxContainer = $ItemViewFrame/PriceRow
@onready var price_label: Label = $ItemViewFrame/PriceRow/PriceLabel
@onready var lock_icon: TextureRect = $ItemViewFrame/LockIcon
@onready var index_label: Label = $ItemViewFrame/IndexLabel
@onready var action_btn: TextureButton = $ActionButton
@onready var action_text: TextureRect = $ActionButton/ActionText
@onready var action_fallback: Label = $ActionButton/ActionFallbackLabel
@onready var selected_badge: TextureRect = $SelectedBadge
@onready var info_label: Label = $InfoFrame/InfoLabel

var _category: int = Category.TRICKS
var _selected_index: int = 0
var _tab_map: Dictionary = {}


func _ready() -> void:
	SoundManager.play_music("MenusMusic")
	_tab_map = {
		Category.TRICKS: tab_tricks,
		Category.RIDERS: tab_riders,
		Category.BOARDS: tab_boards,
		Category.SKIPS: tab_skips,
		Category.COINS: tab_coins,
	}

	close_btn.pressed.connect(_on_close)
	for cat in _tab_map.keys():
		var c_id: int = cat
		var btn: Button = _tab_map[cat].get_node("Btn")
		btn.pressed.connect(func(): switch_category(c_id))

	prev_arrow.pressed.connect(func(): _step_item(-1))
	next_arrow.pressed.connect(func(): _step_item(1))
	action_btn.pressed.connect(_on_action_pressed)

	GameState.coins_changed.connect(func(c: int): coins_label.text = str(c))
	coins_label.text = str(GameState.coins)

	for btn in [close_btn, prev_arrow, next_arrow, action_btn]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.05, 1.05))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)

	switch_category(Category.TRICKS, false)


func switch_category(cat: int, play_sfx: bool = true) -> void:
	if play_sfx:
		SoundManager.play_click()
	_category = cat
	for k in _tab_map.keys():
		var tab_ctrl: Control = _tab_map[k]
		var tex: Texture2D = TEX_CAT_ACTIVE if k == cat else TEX_CAT_INACTIVE
		tab_ctrl.get_node("BgLeft").texture = tex
		tab_ctrl.get_node("BgRight").texture = tex

	match cat:
		Category.RIDERS:
			_selected_index = clampi(GameState.selected_hero, 0, maxi(0, GameState.heroes.size() - 1))
		Category.BOARDS:
			_selected_index = clampi(GameState.selected_board, 0, maxi(0, GameState.boards.size() - 1))
		_:
			_selected_index = 0
	_refresh_preview()


func _current_items() -> Array:
	match _category:
		Category.TRICKS:
			return GameState.tricks
		Category.RIDERS:
			return GameState.heroes
		Category.BOARDS:
			return GameState.boards
		Category.SKIPS:
			return SKIP_PACKS
		_:
			return COIN_PACKS


func _step_item(delta: int) -> void:
	var arr := _current_items()
	if arr.is_empty():
		return
	SoundManager.play_click()
	_selected_index = (_selected_index + delta + arr.size()) % arr.size()
	_refresh_preview()


func _refresh_preview() -> void:
	var arr := _current_items()
	if arr.is_empty():
		return
	_selected_index = clampi(_selected_index, 0, arr.size() - 1)
	var item: Dictionary = arr[_selected_index]

	index_label.text = "%d / %d" % [_selected_index + 1, arr.size()]
	rider_composite.visible = false
	board_composite.visible = false
	preview_art.visible = true
	sub_badge.visible = false
	action_btn.visible = true
	action_btn.disabled = false
	action_btn.modulate = Color.WHITE
	action_text.visible = true
	action_fallback.visible = false
	selected_badge.visible = false
	price_row.visible = false
	lock_icon.visible = false

	match _category:
		Category.TRICKS:
			var nm := str(item.get("Name", "Trick"))
			var desc := str(item.get("Description", ""))
			var cost := int(str(item.get("Coins", "0")))
			var unlocked := GameState.is_trick_unlocked(_selected_index)
			var img_name := str(item.get("Store Image", "Store_180"))
			var tex_path := "res://assets/sprites/TricksSheet/%s.png" % img_name
			preview_art.texture = load(tex_path) if ResourceLoader.exists(tex_path) else null
			info_label.text = "Name: %s\n%s" % [nm, desc]
			if unlocked:
				action_text.texture = TEX_TXT_TRAIN
			else:
				price_row.visible = true
				price_label.text = str(cost)
				lock_icon.visible = true
				action_text.texture = TEX_TXT_UNLOCK
				if GameState.coins < cost:
					action_btn.modulate = Color(0.95, 0.92, 0.88, 1.0)

		Category.RIDERS:
			preview_art.visible = false
			rider_composite.visible = true
			var nm := str(item.get("Name", "Rider"))
			var desc := str(item.get("Description", ""))
			var cost := int(item.get("Coins", 0))
			var unlocked := GameState.is_hero_unlocked(_selected_index)
			var hero_folder := GameState.get_hero_folder(_selected_index)
			var board_folder := GameState.get_board_folder(GameState.selected_board)

			var r_path := "res://assets/sprites/%s/180Front_Frame1.png" % hero_folder
			var b_path := "res://assets/sprites/%s/Board.png" % board_folder
			var w_path := "res://assets/sprites/%s/wheel.png" % board_folder
			rider_sprite.texture = load(r_path) if ResourceLoader.exists(r_path) else null
			if ResourceLoader.exists(b_path):
				board_deck.texture = load(b_path)
			if ResourceLoader.exists(w_path):
				var wt: Texture2D = load(w_path)
				wheel_left.texture = wt
				wheel_right.texture = wt

			info_label.text = "Name: %s\n%s" % [nm, desc]
			if _selected_index == GameState.selected_hero:
				action_btn.visible = false
				selected_badge.visible = true
			elif unlocked:
				action_text.texture = TEX_TXT_SELECT
			else:
				price_row.visible = true
				price_label.text = str(cost)
				lock_icon.visible = true
				action_text.texture = TEX_TXT_UNLOCK
				if GameState.coins < cost:
					action_btn.modulate = Color(0.95, 0.92, 0.88, 1.0)

		Category.BOARDS:
			preview_art.visible = false
			board_composite.visible = true
			var nm := str(item.get("Name", "Board"))
			var desc := str(item.get("Description", ""))
			var cost := int(str(item.get("Coins", "0")))
			var unlocked := GameState.is_board_unlocked(_selected_index)
			var folder := GameState.get_board_folder(_selected_index)
			var b_path := "res://assets/sprites/%s/Board.png" % folder
			var w_path := "res://assets/sprites/%s/wheel.png" % folder
			var s_path := "res://assets/sprites/%s/BoardStore.png" % folder
			if ResourceLoader.exists(b_path):
				profile_deck.texture = load(b_path)
			if ResourceLoader.exists(w_path):
				var wt: Texture2D = load(w_path)
				profile_wheel_l.texture = wt
				profile_wheel_r.texture = wt
			bottom_deck_art.texture = load(s_path) if ResourceLoader.exists(s_path) else null

			info_label.text = "Name: %s\n%s" % [nm, desc]
			if _selected_index == GameState.selected_board:
				action_btn.visible = false
				selected_badge.visible = true
			elif unlocked:
				action_text.texture = TEX_TXT_SELECT
			else:
				price_row.visible = true
				price_label.text = str(cost)
				lock_icon.visible = true
				action_text.texture = TEX_TXT_UNLOCK
				if GameState.coins < cost:
					action_btn.modulate = Color(0.95, 0.92, 0.88, 1.0)

		Category.SKIPS:
			var nm := str(item["name"])
			var cost := int(item["cost"])
			preview_art.texture = TEX_SKIP_ICON
			var badge_path := str(item["badge"])
			if ResourceLoader.exists(badge_path):
				sub_badge.texture = load(badge_path)
				sub_badge.visible = true
			price_row.visible = true
			price_label.text = str(cost)
			action_text.visible = false
			action_fallback.visible = true
			action_fallback.text = "BUY SKIPS"
			if GameState.coins < cost:
				action_btn.modulate = Color(0.85, 0.78, 0.72, 1.0)
			info_label.text = "Name: %s  (Owned: %d)\n%s" % [nm, GameState.skips, str(item["desc"])]

		Category.COINS:
			var nm := str(item["name"])
			var art_path := str(item["art"])
			var badge_path := str(item["badge"])
			preview_art.texture = load(art_path) if ResourceLoader.exists(art_path) else null
			if ResourceLoader.exists(badge_path):
				sub_badge.texture = load(badge_path)
				sub_badge.visible = true
			action_text.visible = false
			action_fallback.visible = true
			action_fallback.text = "CLAIM FREE"
			info_label.text = "Name: %s\n%s" % [nm, str(item["desc"])]


func _on_action_pressed() -> void:
	match _category:
		Category.TRICKS:
			if GameState.is_trick_unlocked(_selected_index):
				SoundManager.play_click()
				var item: Dictionary = GameState.tricks[_selected_index]
				var lvl_idx := clampi(int(str(item.get("TrainLevelNumber", "1"))) - 1, 0, 7)
				GameState.current_pack_index = 0
				GameState.current_level_index = lvl_idx
				get_tree().change_scene_to_file("res://scenes/main/GameRoot.tscn")
			else:
				if GameState.buy_trick(_selected_index):
					SoundManager.play_sfx("coin_gold", -3.0)
					_refresh_preview()
				else:
					SoundManager.play_click()
					_pulse_insufficient()

		Category.RIDERS:
			if GameState.buy_or_select_hero(_selected_index):
				SoundManager.play_sfx("coin_gold", -3.0)
				_refresh_preview()
			else:
				SoundManager.play_click()
				_pulse_insufficient()

		Category.BOARDS:
			if GameState.buy_or_select_board(_selected_index):
				SoundManager.play_sfx("coin_gold", -3.0)
				_refresh_preview()
			else:
				SoundManager.play_click()
				_pulse_insufficient()

		Category.SKIPS:
			var pack: Dictionary = SKIP_PACKS[_selected_index]
			if GameState.buy_skip_pack(int(pack["count"]), int(pack["cost"])):
				SoundManager.play_sfx("coin_gold", -3.0)
				_refresh_preview()
			else:
				SoundManager.play_click()
				_pulse_insufficient()

		Category.COINS:
			var cpack: Dictionary = COIN_PACKS[_selected_index]
			SoundManager.play_sfx("coin_gold", -3.0)
			GameState.add_coins(int(cpack["amount"]))
			_refresh_preview()


func _pulse_insufficient() -> void:
	var tw := create_tween()
	tw.tween_property(price_label, "modulate", Color(1.0, 0.3, 0.25), 0.1)
	tw.tween_property(price_label, "modulate", Color.WHITE, 0.2)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_step_item(-1)
	elif event.is_action_pressed("ui_right"):
		_step_item(1)
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_close()


func _on_close() -> void:
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
