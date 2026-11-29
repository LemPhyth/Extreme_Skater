extends Control

const ConfirmPopupScript := preload("res://scripts/ui/confirm_popup.gd")
const LoadingOverlayScript := preload("res://scripts/ui/loading_overlay.gd")

enum Category { TRICKS, RIDERS, BOARDS, SKIPS, COINS }

# Original sprite naming: shop_categoryButton.png is DARK (active/recessed), _click.png is BRIGHT PEACH (inactive)
const TEX_CAT_ACTIVE := preload("res://assets/sprites/storemenu/shop_categoryButton.png")
const TEX_CAT_INACTIVE := preload("res://assets/sprites/storemenu/shop_categoryButton_click.png")
const TEX_TXT_UNLOCK := preload("res://assets/sprites/storemenu/shop_unlockButtonText.png")
const TEX_TXT_SELECT := preload("res://assets/sprites/storemenu/shop_selectButtonText.png")
const TEX_TXT_TRAIN := preload("res://assets/sprites/storemenu/shop_trainButtonText.png")
const TEX_SKIP_ICON := preload("res://assets/sprites/storemenu/shop_skipIcon.png")
const TEX_SKIPS_COINS_BTN := preload("res://assets/sprites/storemenu/shop_skipsCoinsButton.png")
const TEX_SKIPS_COINS_BTN_CLICK := preload("res://assets/sprites/storemenu/shop_skipsCoinsButton_click.png")
const TEX_BUY_BTN := preload("res://assets/sprites/storemenu/shop_buyButton.png")
const TEX_BUY_BTN_CLICK := preload("res://assets/sprites/storemenu/shop_buyButton_click.png")

const SKIP_PACKS := [
	{"name": "1 Level Skip", "count": 1, "cost": 100, "badge": "res://assets/sprites/storemenu/shop_p1Skips.png", "desc": "Skip past one tricky level immediately."},
	{"name": "3 Level Skips", "count": 3, "cost": 250, "badge": "res://assets/sprites/storemenu/shop_p2Skips.png", "desc": "Three level skips at a discount price!"},
	{"name": "5 Level Skips", "count": 5, "cost": 400, "badge": "res://assets/sprites/storemenu/shop_p3Skips.png", "desc": "Five skips to breeze through tough stages."},
	{"name": "10 Level Skips", "count": 10, "cost": 700, "badge": "res://assets/sprites/storemenu/shop_p4Skips.png", "desc": "Ultimate skip bundle for fearless explorers."}
]

const COIN_PACKS := [
	{"name": "1,500 Coins Pack", "amount": 1500, "art": "res://assets/sprites/storemenu/shop_coins1.png", "badge": "res://assets/sprites/storemenu/shop_cointext1.png", "desc": "Claim 1,500 free coins for your skate gear!"},
	{"name": "5,000 Coins Pack", "amount": 5000, "art": "res://assets/sprites/storemenu/shop_coins2.png", "badge": "res://assets/sprites/storemenu/shop_cointext2.png", "desc": "Claim 5,000 free coins to unlock riders & boards."},
	{"name": "10,000 Coins Pack", "amount": 10000, "art": "res://assets/sprites/storemenu/shop_coins3.png", "badge": "res://assets/sprites/storemenu/shop_cointext3.png", "desc": "Claim 10,000 free coins for extreme upgrades!"},
	{"name": "50,000 Coins Vault", "amount": 50000, "art": "res://assets/sprites/storemenu/shop_coins4.png", "badge": "res://assets/sprites/storemenu/shop_cointext4.png", "desc": "Claim 50,000 free coins — try every rider & board!"}
]

@onready var close_btn: TextureButton = $CloseButton
@onready var money_frame: TextureRect = $TotalMoneyFrame
@onready var coins_label: Label = $TotalMoneyFrame/CoinsLabel
@onready var tab_tricks: Control = $LeftTabs/TabTricks
@onready var tab_riders: Control = $LeftTabs/TabRider
@onready var tab_boards: Control = $LeftTabs/TabBoard
@onready var tab_skips: Control = $LeftTabs/TabSkips
@onready var tab_coins: Control = $LeftTabs/TabCoins
@onready var prev_arrow: TextureButton = $PrevArrow
@onready var next_arrow: TextureButton = $NextArrow
@onready var item_view_frame: Control = $ItemViewFrame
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
@onready var selected_badge: TextureRect = $SelectedBadge
@onready var skips_coins_grid: GridContainer = $SkipsCoinsGrid
@onready var pack_cards: Array[Control] = [
	$SkipsCoinsGrid/PackCard0,
	$SkipsCoinsGrid/PackCard1,
	$SkipsCoinsGrid/PackCard2,
	$SkipsCoinsGrid/PackCard3,
]
@onready var info_label: Label = $InfoFrame/InfoLabel
@onready var confirm_popup: ConfirmPopupScript = $ConfirmPopup
@onready var loading_overlay: LoadingOverlayScript = $LoadingOverlay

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

	for i in range(pack_cards.size()):
		var card_idx := i
		var card := pack_cards[i]
		var select_btn: Button = card.get_node("CardSelectBtn")
		var buy_btn: TextureButton = card.get_node("BuyBtn")
		buy_btn.texture_normal = TEX_BUY_BTN
		buy_btn.texture_pressed = TEX_BUY_BTN_CLICK
		buy_btn.texture_hover = TEX_BUY_BTN_CLICK

		select_btn.pressed.connect(func():
			SoundManager.play_click()
			_selected_index = card_idx
			_refresh_skips_coins_grid()
		)
		select_btn.mouse_entered.connect(func():
			_set_pack_card_highlight(card_idx, true)
		)
		select_btn.mouse_exited.connect(func():
			_set_pack_card_highlight(card_idx, card_idx == _selected_index)
		)
		buy_btn.pressed.connect(func():
			_selected_index = card_idx
			_refresh_skips_coins_grid()
			_on_pack_buy_pressed(card_idx)
		)
		buy_btn.mouse_entered.connect(func():
			_set_pack_card_highlight(card_idx, true)
			buy_btn.scale = Vector2(1.05, 1.05)
		)
		buy_btn.mouse_exited.connect(func():
			_set_pack_card_highlight(card_idx, card_idx == _selected_index)
			buy_btn.scale = Vector2.ONE
		)
		buy_btn.button_down.connect(func(): buy_btn.scale = Vector2(0.95, 0.95))
		buy_btn.button_up.connect(func(): buy_btn.scale = Vector2.ONE)

	GameState.coins_changed.connect(func(c: int):
		coins_label.text = str(c)
		if _category == Category.SKIPS or _category == Category.COINS:
			_refresh_skips_coins_grid()
	)
	coins_label.text = str(GameState.coins)

	for btn: TextureButton in [close_btn, prev_arrow, next_arrow, action_btn]:
		btn.mouse_entered.connect(func(): btn.scale = Vector2(1.05, 1.05))
		btn.mouse_exited.connect(func(): btn.scale = Vector2.ONE)
		btn.button_down.connect(func(): btn.scale = Vector2(0.95, 0.95))
		btn.button_up.connect(func(): btn.scale = Vector2.ONE)

	var start_tab := Category.TRICKS
	if get_tree().root.has_meta("store_initial_tab"):
		var req := int(get_tree().root.get_meta("store_initial_tab"))
		get_tree().root.remove_meta("store_initial_tab")
		if req >= Category.TRICKS and req <= Category.COINS:
			start_tab = req

	switch_category(start_tab, false)


func _clean_text(key: String, fallback: String) -> String:
	return str(GameState.texts.get(key, fallback)).replace("\\n", "\n").strip_edges()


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


func _set_pack_card_highlight(idx: int, active: bool) -> void:
	if idx < 0 or idx >= pack_cards.size():
		return
	var card := pack_cards[idx]
	var bg_tex: Texture2D = TEX_SKIPS_COINS_BTN_CLICK if active else TEX_SKIPS_COINS_BTN
	card.get_node("BgLeft").texture = bg_tex
	card.get_node("BgRight").texture = bg_tex
	card.modulate = Color(1.06, 1.03, 0.96, 1.0) if active else Color.WHITE


func _refresh_skips_coins_grid() -> void:
	var is_skips := _category == Category.SKIPS
	var arr: Array = SKIP_PACKS if is_skips else COIN_PACKS
	_selected_index = clampi(_selected_index, 0, maxi(0, arr.size() - 1))
	var buy_txt := _clean_text("buy", "BUY") if is_skips else "CLAIM"

	for i in range(pack_cards.size()):
		var card := pack_cards[i]
		if i >= arr.size():
			card.visible = false
			continue
		card.visible = true
		var item: Dictionary = arr[i]
		var art_node: TextureRect = card.get_node("PackArt")
		var badge_node: TextureRect = card.get_node("PackBadge")
		var coin_icon: TextureRect = card.get_node("PriceRow/CoinIcon")
		var p_label: Label = card.get_node("PriceRow/PriceLabel")
		var buy_btn: TextureButton = card.get_node("BuyBtn")
		var buy_lbl: Label = buy_btn.get_node("BuyLabel")

		if is_skips:
			art_node.texture = TEX_SKIP_ICON
			var cost := int(item["cost"])
			coin_icon.visible = true
			p_label.text = str(cost)
			p_label.modulate = Color(1.0, 0.98, 0.9) if GameState.coins >= cost else Color(1.0, 0.56, 0.48)
			buy_btn.modulate = Color.WHITE if GameState.coins >= cost else Color(0.86, 0.82, 0.78, 1.0)
		else:
			var art_path := str(item["art"])
			art_node.texture = load(art_path) if ResourceLoader.exists(art_path) else null
			coin_icon.visible = false
			p_label.text = "FREE"
			p_label.modulate = Color(0.76, 1.0, 0.52)
			buy_btn.modulate = Color.WHITE

		var badge_path := str(item["badge"])
		badge_node.texture = load(badge_path) if ResourceLoader.exists(badge_path) else null
		buy_lbl.text = buy_txt
		_set_pack_card_highlight(i, i == _selected_index)

	var sel_item: Dictionary = arr[_selected_index]
	if is_skips:
		var skips_desc := _clean_text("skips_description", str(sel_item["desc"]))
		var cur_skips := _clean_text("current_skips_", "Current Skips:")
		info_label.text = "%s  (%s %d)\n%s" % [str(sel_item["name"]), cur_skips, GameState.skips, skips_desc]
	else:
		var coins_desc := _clean_text("coins_description", str(sel_item["desc"]))
		info_label.text = "%s\n%s" % [str(sel_item["name"]), coins_desc]


func _refresh_preview() -> void:
	var arr := _current_items()
	if arr.is_empty():
		return
	_selected_index = clampi(_selected_index, 0, arr.size() - 1)

	var is_grid_tab := _category == Category.SKIPS or _category == Category.COINS
	skips_coins_grid.visible = is_grid_tab
	prev_arrow.visible = not is_grid_tab
	next_arrow.visible = not is_grid_tab
	item_view_frame.visible = not is_grid_tab
	action_btn.visible = not is_grid_tab
	selected_badge.visible = false

	if is_grid_tab:
		_refresh_skips_coins_grid()
		return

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
			info_label.text = "%s %s\n%s" % [_clean_text("name_", "Name:"), nm, desc]
			if unlocked:
				action_text.texture = TEX_TXT_TRAIN
			else:
				price_row.visible = true
				price_label.text = str(cost)
				lock_icon.visible = true
				action_text.texture = TEX_TXT_UNLOCK
				if GameState.coins < cost:
					action_btn.modulate = Color(0.92, 0.88, 0.84, 1.0)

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

			info_label.text = "%s %s\n%s" % [_clean_text("name_", "Name:"), nm, desc]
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
					action_btn.modulate = Color(0.92, 0.88, 0.84, 1.0)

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

			info_label.text = "%s %s\n%s" % [_clean_text("name_", "Name:"), nm, desc]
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
					action_btn.modulate = Color(0.92, 0.88, 0.84, 1.0)


func _launch_trick_practice(trick_idx: int) -> void:
	if trick_idx < 0 or trick_idx >= GameState.tricks.size():
		return
	var item: Dictionary = GameState.tricks[trick_idx]
	var nm := str(item.get("Name", "Trick"))
	var lvl_idx := clampi(int(str(item.get("TrainLevelNumber", "1"))) - 1, 0, 7)
	GameState.current_pack_index = 0
	GameState.current_level_index = lvl_idx
	loading_overlay.transition_to_scene("res://scenes/main/GameRoot.tscn", "PARKS · %02d" % (lvl_idx + 1), nm.to_upper())


func _on_action_pressed() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	var confirm_title := _clean_text("confirm", "Confirm")
	var want_use := _clean_text("want_to_use", "Do you want to use")
	var coins_word := _clean_text("coins", "coins")
	var to_unlock := _clean_text("to_unlock", "to unlock")

	match _category:
		Category.TRICKS:
			var idx := _selected_index
			var item: Dictionary = GameState.tricks[idx]
			var nm := str(item.get("Name", "Trick"))
			var cost := int(str(item.get("Coins", "0")))
			if GameState.is_trick_unlocked(idx):
				SoundManager.play_click()
				_launch_trick_practice(idx)
			elif GameState.coins < cost:
				SoundManager.play_click()
				_pulse_insufficient()
				confirm_popup.open_not_enough_coins(cost, nm, func(): switch_category(Category.COINS))
			else:
				SoundManager.play_click()
				var body := "%s %d %s %s %s?" % [want_use, cost, coins_word, to_unlock, nm]
				confirm_popup.open_confirm(confirm_title, body, func():
					if GameState.buy_trick(idx):
						SoundManager.play_sfx("coin_gold", -3.0)
						_refresh_preview()
						# Original TrainStuntPopup: ask whether to jump straight into Park practice level
						confirm_popup.open_train_stunt(nm, func():
							_launch_trick_practice(idx)
						)
				)

		Category.RIDERS:
			var idx := _selected_index
			var item: Dictionary = GameState.heroes[idx]
			var nm := str(item.get("Name", "Rider"))
			var cost := int(item.get("Coins", 0))
			if GameState.is_hero_unlocked(idx):
				if GameState.buy_or_select_hero(idx):
					SoundManager.play_click()
					_refresh_preview()
			elif GameState.coins < cost:
				SoundManager.play_click()
				_pulse_insufficient()
				confirm_popup.open_not_enough_coins(cost, nm, func(): switch_category(Category.COINS))
			else:
				SoundManager.play_click()
				var body := "%s %d %s %s %s?" % [want_use, cost, coins_word, to_unlock, nm]
				confirm_popup.open_confirm(confirm_title, body, func():
					if GameState.buy_or_select_hero(idx):
						SoundManager.play_sfx("coin_gold", -3.0)
						_refresh_preview()
				)

		Category.BOARDS:
			var idx := _selected_index
			var item: Dictionary = GameState.boards[idx]
			var nm := str(item.get("Name", "Board"))
			var cost := int(str(item.get("Coins", "0")))
			if GameState.is_board_unlocked(idx):
				if GameState.buy_or_select_board(idx):
					SoundManager.play_click()
					_refresh_preview()
			elif GameState.coins < cost:
				SoundManager.play_click()
				_pulse_insufficient()
				confirm_popup.open_not_enough_coins(cost, nm, func(): switch_category(Category.COINS))
			else:
				SoundManager.play_click()
				var body := "%s %d %s %s %s?" % [want_use, cost, coins_word, to_unlock, nm]
				confirm_popup.open_confirm(confirm_title, body, func():
					if GameState.buy_or_select_board(idx):
						SoundManager.play_sfx("coin_gold", -3.0)
						_refresh_preview()
				)


func _on_pack_buy_pressed(idx: int) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	if _category == Category.SKIPS:
		if idx < 0 or idx >= SKIP_PACKS.size():
			return
		var pack: Dictionary = SKIP_PACKS[idx]
		var nm := str(pack["name"])
		var cnt := int(pack["count"])
		var cost := int(pack["cost"])
		if GameState.coins < cost:
			SoundManager.play_click()
			confirm_popup.open_not_enough_coins(cost, nm, func(): switch_category(Category.COINS))
			return
		SoundManager.play_click()
		var confirm_title := _clean_text("confirm", "Confirm")
		var body := "%s %d %s %s %d %s" % [
			_clean_text("want_to_use", "Do you want to use"),
			cost,
			_clean_text("coins", "coins"),
			_clean_text("to_buy", "to buy"),
			cnt,
			_clean_text("skips_", "skips?")
		]
		confirm_popup.open_confirm(confirm_title, body, func():
			if GameState.buy_skip_pack(cnt, cost):
				SoundManager.play_sfx("coin_gold", -3.0)
				_pulse_money_frame()
				_refresh_skips_coins_grid()
		)
	elif _category == Category.COINS:
		if idx < 0 or idx >= COIN_PACKS.size():
			return
		var cpack: Dictionary = COIN_PACKS[idx]
		var amount := int(cpack["amount"])
		SoundManager.play_sfx("coin_gold", -3.0)
		GameState.add_coins(amount)
		_pulse_money_frame()
		info_label.text = "CLAIMED +%d COINS!\n%s" % [amount, _clean_text("buy_things_on_store", "Buy characters, boards, stunts and skips in the Store.")]


func _pulse_insufficient() -> void:
	var tw := create_tween()
	tw.tween_property(price_label, "modulate", Color(1.0, 0.3, 0.25), 0.1)
	tw.tween_property(price_label, "modulate", Color.WHITE, 0.2)


func _pulse_money_frame() -> void:
	money_frame.pivot_offset = money_frame.size * 0.5
	var tw := create_tween()
	tw.tween_property(money_frame, "scale", Vector2(1.12, 1.12), 0.1)
	tw.tween_property(money_frame, "scale", Vector2.ONE, 0.16)


func _unhandled_input(event: InputEvent) -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	if event.is_action_pressed("ui_left"):
		_step_item(-1)
	elif event.is_action_pressed("ui_right"):
		_step_item(1)
	elif event.is_action_pressed("ui_accept"):
		if _category == Category.SKIPS or _category == Category.COINS:
			_on_pack_buy_pressed(_selected_index)
		else:
			_on_action_pressed()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game"):
		_on_close()


func _on_close() -> void:
	if confirm_popup.is_open() or loading_overlay.is_loading():
		return
	SoundManager.play_click()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
