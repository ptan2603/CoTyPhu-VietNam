
extends Node3D
const Market = preload("res://scripts/cards/market_cards.gd")
const City = preload("res://scripts/core/city_events.gd")
const Rules = preload("res://scripts/core/match_rules.gd")

const FEEDBACK_SCRIPT = preload("res://scripts/ui/gameplay_feedback.gd")
var gameplay_feedback: CanvasLayer
var pending_payment_fx: Array = []
var pending_site_fx: Array = []
var sync_color_groups_on_snapshot := false

const FESTIVAL_FEE: int = 50

@onready var board = $Board

@onready var player_manager = $PlayerManager

@onready var turn_manager: TurnManager = $TurnManager

@onready var property_manager: PropertyManager = \
	$PropertyManager

@onready var property_panel: PropertyPanel = \
	$UI/PropertyPanel

@onready var building_manager: BuildingManager = \
	$BuildingManager

@onready var building_panel: BuildingPanel = \
	$UI/BuildingPanel

@onready var card_manager: CardManager = \
	$CardManager

@onready var special_tile_manager: SpecialTileManager = \
	$SpecialTileManager

@onready var card_panel: CardPanel = \
	$UI/CardPanel
	
@onready var jail_panel: JailPanel = $UI/JailPanel

@onready var upgrade_panel: UpgradePanel = $UI/UpgradePanel

@onready var dice_label: Label = \
	$UI/HUD/VBoxContainer/DiceLabel

@onready var roll_button: Button = \
	$UI/HUD/VBoxContainer/RollButton

@onready var position_label: Label = \
	$UI/HUD/VBoxContainer/PositionLabel

@onready var tile_name_label: Label = \
	$UI/HUD/VBoxContainer/TileNameLabel

@onready var tile_price_label: Label = \
	$UI/HUD/VBoxContainer/TilePriceLabel

var property_effects: PropertyEffectManager
var property_target_panel: PropertyTargetPanel

var is_moving: bool = false

var turn_label: Label
var status_label: Label
var clock_label: Label
var clock_display_second: int = -1
var clock_display_mode: int = -1
var clock_display_phase: int = -1
var assistant=preload("res://scripts/network/seat_assistant.gd").new()
const DICE_ANIMATION_TIME: float = 1.25
const STEP_TRAVEL_TIME: float = 0.12
const STEP_PRESS_TIME: float = 0.10
const TILE_PRESS_DEPTH: float = 0.09
var pressed_tile: int = -1
var pressed_nodes: Dictionary = {}
var player_hud: Control
const Dice = preload("res://scripts/ui/dice_stage.gd")
var online_tween: Tween
var roll_destination_outline: Node3D
var landed_tile_outline: Node3D
var online_start_reward_seat: int = -1
var online_start_visual_amount: int = 0
var snapshot_wait: float = 0.0
var debt_ui_revision: int = -1
var card_ui_revision: int = -1
var target_ui_revision: int = -1
var online_card_depth: int = 0
const GAME_OVER_PANEL = preload("res://scripts/ui/game_over_panel.gd")
var game_over_panel: Node
const Postcard=preload("res://scripts/board/postcard.gd")
var scenery:Postcard
const NightMapArt = preload("res://scripts/board/night_map_art.gd")
const UITheme = preload("res://scripts/ui/ui_theme.gd")
const OpeningDraw = preload("res://scripts/ui/opening_draw.gd")
var opening_panel: Control
var opening_order: Array[int] = []
const RoomSocialPanel = preload("res://scripts/ui/room_social_panel.gd")
var room_social: Control
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
var pause_menu: Control


#var jail_pay_button: Button
#var jail_card_button: Button

const OfflineRecords = preload("res://scripts/core/offline_records.gd")
var offline_match_id: String = ""
const OFFLINE_SAVE = preload("res://scripts/core/offline_checkpoint.gd")
const OFFLINE_BOT = preload("res://scripts/core/offline_bot.gd")
var offline_bot: RefCounted
var bot_input_shield: Control

func is_offline_bot_turn() -> bool:
	return offline_bot != null and not NetworkManager.match_started and offline_bot.is_turn()

func _is_offline_bot(player: PlayerData) -> bool:
	return player != null and is_offline_bot_turn() and player.player_id == player_manager.active_player_index


func _enter_tree() -> void:
	# Set the per-match copy before the board, decks and player nodes initialize.
	var setup: Dictionary = get_tree().get_meta("offline_setup",{})
	Rules.mode = NetworkManager.match_mode if NetworkManager.match_started else int(setup.get("mode",0))
	var params: Dictionary = NetworkManager.match_rules if NetworkManager.match_started else setup.get("rules",Rules.BASE)
	City.restore()
	if get_tree().has_meta("offline_restore") and not setup.has("rules") and not NetworkManager.match_started:
		params=Rules.BASE.merged({"events":false},true)
	Rules.active = Rules.resolve_map(params) if Rules.valid(params) else Rules.BASE.duplicate()
	BoardDataManager.select_city(Rules.active.city)
	if (not NetworkManager.match_started and not get_tree().has_meta("offline_restore")) or (NetworkManager.is_host and not NetworkManager.restoring_board):
		City.begin()
	AUTO_ACTION_MS = Rules.active.action * 1000
	AUTO_END_MS = Rules.active.end * 1000

func _ready() -> void:
	AudioManager.play_music("gameplay")
	dice_label.text = "Xúc xắc: 0"

	if board.tile_positions.size() != 40:
		roll_button.disabled = true
		push_error("Board is not ready")
		return

	if player_manager.get_player_count() < 2:
		roll_button.disabled = true
		push_error("PlayerManager is not ready")
		return

	journal.attach(self)
	create_turn_interface()
	create_jail_interface()

	building_manager.building_changed.connect(
		_on_building_changed
	)


	roll_button.pressed.connect(roll_dice)

	turn_manager.state_changed.connect(
		_on_turn_state_changed
	)

	turn_manager.turn_changed.connect(
		_on_turn_changed
	)

	turn_manager.message_changed.connect(
		_on_message_changed
	)

	property_effects = PropertyEffectManager.new()
	property_effects.name = "PropertyEffectManager"
	add_child(property_effects)
	property_target_panel = PropertyTargetPanel.new()
	property_target_panel.name = "PropertyTargetPanel"
	$UI.add_child(property_target_panel)
	game_over_panel = GAME_OVER_PANEL.new()
	game_over_panel.name = "GameOverPanel"
	$UI.add_child(game_over_panel)
	game_over_panel.replay_requested.connect(_replay_match)
	turn_manager.game_finished.connect(_on_game_finished)
	if NetworkManager.match_started:
		turn_manager.game_mode = Rules.mode as TurnManager.GameMode
		turn_manager.time_limit_minutes = NetworkManager.match_minutes
	elif get_tree().has_meta("offline_setup"):
		var setup: Dictionary = get_tree().get_meta("offline_setup")
		turn_manager.game_mode = Rules.mode as TurnManager.GameMode
		turn_manager.time_limit_minutes = clampi(int(setup.get("minutes", 60)), 1, 180)
		game_over_panel.leave_requested.connect(_return_to_menu)
		game_over_panel.leave_button.text = "VỀ MENU CHÍNH"
	turn_manager.start_game()
	if NetworkManager.match_started:
		sync_color_groups_on_snapshot = NetworkManager.restoring_board
		turn_manager.game_started = false
		turn_manager.set_message("Chờ tất cả người chơi tải bàn cờ…")
		NetworkManager.network_turn_changed.connect(_on_network_test_turn)
		NetworkManager.opening_started.connect(_open_online_draw)
		NetworkManager.opening_revealed.connect(_reveal_opening_draw)
		NetworkManager.host_roll_requested.connect(_host_online_roll)
		NetworkManager.host_round_boundary.connect(_host_round_boundary)
		NetworkManager.movement_started.connect(_on_online_movement)
		NetworkManager.movement_finished.connect(_on_online_movement_end)
		NetworkManager.snapshot_received.connect(_on_match_snapshot)
		NetworkManager.clock_received.connect(_sync_match_clock)
		NetworkManager.recovery_changed.connect(_on_recovery_changed)
		NetworkManager.recovery_snapshot_needed.connect(_send_match_snapshot)
		NetworkManager.checkpoint_restoration_requested.connect(_restore_online_checkpoint)
		_create_recovery_banner()
		NetworkManager.host_purchase_requested.connect(_host_purchase)
		NetworkManager.purchase_retry.connect(_open_online_purchase)
		NetworkManager.purchase_retry.connect(AudioManager.play_sfx.bind("error"))
		property_panel.decision_made.connect(_submit_online_purchase)
		NetworkManager.host_upgrade_requested.connect(_host_upgrade)
		NetworkManager.upgrade_retry.connect(_open_online_upgrade)
		NetworkManager.upgrade_retry.connect(AudioManager.play_sfx.bind("error"))
		upgrade_panel.decision_made.connect(_submit_online_upgrade)
		NetworkManager.host_sale_requested.connect(_host_sale)
		NetworkManager.special_requested.connect(_host_special_choice)
		NetworkManager.target_requested.connect(_host_target_choice)
		property_target_panel.target_selected.connect(NetworkManager.submit_target)
		card_panel.card_confirmed.connect(func(): NetworkManager.submit_special(2+card_panel.choice))
		building_panel.sale_requested.connect(NetworkManager.submit_sale)
		NetworkManager.notify_main_loaded.call_deferred()
		var leave := Button.new()
		leave.text = "Menu (ESC)"
		leave.pressed.connect(_toggle_pause_menu)
		$UI/HUD/VBoxContainer.add_child(leave)

	update_tile_info()
	update_turn_interface()

	if not NetworkManager.match_started:
		var menu_button := Button.new()
		menu_button.text = "Menu (ESC)"
		menu_button.pressed.connect(_toggle_pause_menu)
		$UI/HUD/VBoxContainer.add_child(menu_button)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	$UI.add_child(pause_menu)
	pause_menu.resume_requested.connect(_close_pause_menu)
	pause_menu.network_requested.connect(_open_network_panel)
	pause_menu.leave_requested.connect(_leave_from_pause)
	pause_menu.settings_closed.connect(_reload_camera_settings)
	if NetworkManager.match_started and NetworkManager.is_host:
		pause_menu.add_checkpoint_controls(_save_online_checkpoint)
	elif not NetworkManager.match_started:
		pause_menu.add_checkpoint_controls(_save_offline_checkpoint, true)
	UITheme.apply_to($UI, UITheme.night())
	dice_label.add_theme_font_size_override("font_size", 22)
	dice_label.add_theme_color_override("font_color", Color("#E8D39C"))
	roll_button.custom_minimum_size.y = 48
	$UI/HUD/VBoxContainer.add_theme_constant_override("separation", 8)
	tile_name_label.add_theme_color_override("font_color", Color("#F5E8C6"))
	for item in $UI/HUD/VBoxContainer.get_children():
		if item is Label:
			item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			item.custom_minimum_size.x = 260
	_apply_city_lighting()
	player_hud = preload("res://scripts/ui/player_hud.gd").new()
	$UI.add_child(player_hud)
	$UI.move_child(player_hud, 0)
	player_hud.setup(self)
	preload("res://scripts/board/tile_reader.gd").new().attach(player_hud,self)
	$UI/HUD.hide()
	gameplay_feedback = FEEDBACK_SCRIPT.new()
	add_child(gameplay_feedback)
	gameplay_feedback.setup(self)
	preload("res://scripts/ui/city_ribbon.gd").new().attach(player_hud,self)
	property_effects.site_event.connect(_site_event)
	if not NetworkManager.match_started and not player_manager.offline_bot_seats.is_empty():
		offline_bot = OFFLINE_BOT.new(self, player_manager.offline_bot_seats, player_manager.offline_bot_difficulty)
		bot_input_shield = Control.new()
		bot_input_shield.name = "BotInputShield"
		bot_input_shield.mouse_filter = Control.MOUSE_FILTER_STOP
		$UI.add_child(bot_input_shield)
		bot_input_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bot_input_shield.hide()
	if not NetworkManager.match_started:
		offline_match_id = OfflineRecords.new_match_id()
	if not NetworkManager.match_started and get_tree().has_meta("offline_restore"):
		var saved: Dictionary = get_tree().get_meta("offline_restore")
		get_tree().remove_meta("offline_restore")
		if OFFLINE_SAVE.apply(self, saved):
			gameplay_feedback.sync_color_groups()
			pause_menu.current_match_saved = true
			var saved_id: String = saved.get("match_id", "")
			offline_match_id = saved_id if not saved_id.is_empty() else Marshalls.raw_to_base64(var_to_bytes(saved)).sha256_text()
			journal.resume(self, saved, offline_match_id)
			auto_saved_round = turn_manager.round_number
			turn_manager.set_message("Đã mở bản lưu • Lượt %d | %s" % [turn_manager.turn_number, turn_manager.status_message])
		else:
			turn_manager.game_started = false
			_return_to_menu.call_deferred()
			get_tree().set_meta("offline_restore_error", "Bản lưu không khớp với dữ liệu của phiên bản này.")
	elif not NetworkManager.match_started and get_tree().has_meta("offline_setup"):
		turn_manager.game_started = false
		_open_offline_draw()


func _create_opening_panel() -> void:
	if is_instance_valid(opening_panel):
		return
	opening_panel = OpeningDraw.new()
	opening_panel.name = "OpeningDraw"
	$UI.add_child(opening_panel)
	opening_panel.picked.connect(_pick_opening_card)

func _open_offline_draw() -> void:
	_create_opening_panel()
	opening_order = OpeningDraw.shuffled_seats(player_manager.get_player_count())
	opening_panel.show_choices(opening_order.size(), true, false)
	await get_tree().create_timer(6.0).timeout
	if is_inside_tree() and not opening_order.is_empty():
		_pick_opening_card(0)

func _open_online_draw() -> void:
	_create_opening_panel()
	opening_panel.show_choices(NetworkManager.match_seats.size(), NetworkManager.is_host, true)

func _reveal_opening_draw(index: int, seat: int) -> void:
	var player: PlayerData = player_manager.get_player(seat)
	if is_instance_valid(opening_panel) and player != null:
		opening_panel.reveal(index, player.player_name)

func _pick_opening_card(index: int) -> void:
	if NetworkManager.match_started:
		NetworkManager.choose_opening_card(index)
		return
	if index < 0 or index >= opening_order.size():
		return
	var first := opening_order[index]
	opening_order.clear()
	_reveal_opening_draw(index, first)
	await get_tree().create_timer(1.15).timeout
	if is_inside_tree():
		opening_panel.hide()
		$Camera3D.follow(player_manager.tokens[first], true)
		turn_manager.start_game(first)
		update_turn_interface()

func is_opening_draw() -> bool:
	return is_instance_valid(opening_panel) and opening_panel.visible


# Day 24.4.6: visual-only settings, independent of network state.
func _apply_city_lighting() -> void:
	var sun := get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
		sun.light_color = Color("#FFF2DF")
		sun.light_energy = 0.52
		sun.shadow_enabled = not OS.has_feature("web")
		sun.directional_shadow_max_distance = 45.0
	var world := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world != null and world.environment != null:
		world.environment = world.environment.duplicate() as Environment
		world.environment.ambient_light_color = Color("#DCE7F5")
		world.environment.ambient_light_energy = 0.30
		NightMapArt.install_backdrop(self, world)
		scenery=board.get_node("BoardDecoration/Destination")
		scenery.panorama(get_node("HoiAnBackdrop"))
		scenery.set_round(turn_manager.round_number,true)


func _add_readable_hud_background() -> void:
	var hud := $UI/HUD/VBoxContainer as VBoxContainer
	var panel := Panel.new()
	panel.name = "HUDBackground"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.10, 0.13, 0.97)
	style.border_color = Color("#827B58")
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	hud.get_parent().add_child(panel)
	hud.get_parent().move_child(panel, 0)
	var sync_panel := func() -> void:
		panel.position = hud.position - Vector2(12, 12)
		panel.size = hud.size + Vector2(24, 24)
	hud.resized.connect(sync_panel)
	hud.item_rect_changed.connect(sync_panel)
	sync_panel.call()


func create_turn_interface() -> void:
	var hud = $UI/HUD/VBoxContainer

	turn_label = Label.new()

	turn_label.name = "TurnLabel"

	turn_label.add_theme_font_size_override(
		"font_size", 18
	)

	turn_label.add_theme_color_override(
		"font_color",
		Color("#FFF3A0")
	)

	hud.add_child(turn_label)
	hud.move_child(turn_label, 0)

	status_label = Label.new()

	status_label.name = "StatusLabel"

	status_label.add_theme_font_size_override(
		"font_size", 16
	)

	status_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	hud.add_child(status_label)
	hud.move_child(status_label, 1)
	clock_label = Label.new()
	clock_label.name = "ClockLabel"
	hud.add_child(clock_label)
	hud.move_child(clock_label, 2)


# Day 24.6.2: one authoritative countdown per completed turn.
var AUTO_END_MS: int = 5000
var auto_end_key: String = ""
var auto_end_deadline: int = 0

func _auto_end_turn_key() -> String:
	if not is_instance_valid(player_hud) or is_moving or player_manager.is_moving:
		return ""
	if turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
		return ""
	if NetworkManager.match_started:
		if not NetworkManager.is_connected or not NetworkManager.turn_test_ready or NetworkManager.returning or NetworkManager.move_phase != 2 or NetworkManager.bankrupt_seats.has(NetworkManager.test_active_seat):
			return ""
		return "%d:%d:%d" % [NetworkManager.test_turn, NetworkManager.test_active_seat, NetworkManager.action_revision]
	if not turn_manager.game_started or not turn_manager.can_end_turn():
		return ""
	if property_panel.visible or upgrade_panel.visible or building_panel.visible or card_panel.visible or jail_panel.visible or property_target_panel.visible:
		return ""
	return str(turn_manager.turn_number)

func _refresh_auto_end() -> void:
	var key: String = _auto_end_turn_key()
	if key != auto_end_key:
		auto_end_key = key
		auto_end_deadline = 0
	if key.is_empty():
		return
	if NetworkManager.match_started and not NetworkManager.is_host:
		return
	if auto_end_deadline == 0 and not player_hud.showing_dice:
		auto_end_deadline = Time.get_ticks_msec() + AUTO_END_MS

func auto_end_remaining_ms() -> int:
	if auto_end_deadline == 0 or auto_end_key.is_empty() or auto_end_key != _auto_end_turn_key():
		return -1
	return maxi(0, auto_end_deadline - Time.get_ticks_msec())

func _update_auto_end() -> void:
	_refresh_auto_end()
	if NetworkManager.match_started and not NetworkManager.is_host:
		return
	if auto_end_remaining_ms() != 0:
		return
	# Clear before advancing; existing turn/revision checks reject late requests.
	auto_end_deadline = 0
	auto_end_key = ""
	if NetworkManager.match_started:
		NetworkManager.advance_solvent_turn()
	else:
		turn_manager.end_turn()

var AUTO_ACTION_MS: int = 10000
var auto_action_key: String = ""
var auto_action_deadline: int = 0
var auto_action_display_second: int = -2
var auto_action_suffix: String = ""

func _action_kind() -> String:
	if not is_instance_valid(player_hud) or turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
		return ""
	if NetworkManager.match_started:
		if not NetworkManager.is_connected or not NetworkManager.turn_test_ready or NetworkManager.returning or NetworkManager.bankrupt_seats.has(NetworkManager.test_active_seat):
			return ""
		match NetworkManager.move_phase:
			0:
				if is_moving or player_hud.showing_dice:
					return ""
				return "jail" if player_manager.get_player(NetworkManager.test_active_seat).is_in_jail else "roll"
			3: return "purchase"
			4: return "upgrade"
			7: return "card"
		return ""
	if not turn_manager.game_started:
		return ""
	# Offline resolution awaits panel signals while is_moving remains true.
	if card_panel.visible: return "card"
	if property_panel.visible: return "purchase"
	if upgrade_panel.visible: return "upgrade"
	if building_panel.visible or property_target_panel.visible or is_moving or player_hud.showing_dice or not turn_manager.can_roll():
		return ""
	return "jail" if player_manager.get_active_player().is_in_jail else "roll"

func _action_key(kind: String) -> String:
	if kind.is_empty(): return ""
	if NetworkManager.match_started:
		return "%d:%d:%d:%s" % [NetworkManager.test_turn, NetworkManager.test_active_seat, NetworkManager.action_revision, kind]
	return "%d:%s" % [turn_manager.turn_number, kind]

func _refresh_auto_action(kind: String) -> void:
	var key := _action_key(kind)
	if key != auto_action_key:
		auto_action_key = key
		auto_action_deadline = 0
	if not key.is_empty() and auto_action_deadline == 0 and (not NetworkManager.match_started or NetworkManager.is_host):
		auto_action_deadline = Time.get_ticks_msec() + AUTO_ACTION_MS

func auto_action_remaining_ms() -> int:
	if auto_action_deadline == 0 or auto_action_key != _action_key(_action_kind()): return -1
	return maxi(0, auto_action_deadline - Time.get_ticks_msec())

func _update_auto_action() -> void:
	if not is_instance_valid(player_hud): return
	var kind := _action_kind()
	_refresh_auto_action(kind)
	# Refresh has already checked the action key. Avoid repeating the same
	# state/seat checks for each caption while keeping deadline checks per frame.
	var ms := maxi(0, auto_action_deadline - Time.get_ticks_msec()) if auto_action_deadline > 0 else -1
	var seconds := ceili(ms / 1000.0) if ms >= 0 else -1
	if seconds != auto_action_display_second:
		auto_action_display_second = seconds
		auto_action_suffix = " (%ds)" % seconds if seconds >= 0 else ""
	_set_countdown_caption(card_panel.confirm_button, "XÁC NHẬN", kind == "card")
	if kind=="card" and card_panel.visible and card_panel.options.visible:
		card_panel.deck_label.text=card_panel.deck_title+auto_action_suffix
	_set_countdown_caption(property_panel.skip_button, "Bỏ qua", kind == "purchase")
	_set_countdown_caption(upgrade_panel.skip_button, "Bỏ qua", kind == "upgrade")
	_set_countdown_caption(jail_panel.roll_button, "Tung xúc xắc", kind == "jail")
	if kind == "jail" and jail_panel.visible:
		var player = player_manager.get_active_player()
		if player.jail_free_cards > 0:
			_set_countdown_caption(jail_panel.card_button, "Sử dụng thẻ miễn tù (%d)" % player.jail_free_cards, true)
	if ms != 0 or (NetworkManager.match_started and not NetworkManager.is_host): return
	auto_action_deadline = 0
	auto_action_key = ""
	if NetworkManager.match_started:
		var seat := NetworkManager.test_active_seat
		var sender := NetworkManager.seat_peer_id(seat)
		var revision := NetworkManager.action_revision
		if sender < 0: return
		match kind:
			"roll": NetworkManager._handle_move_action(sender, 0, revision)
			"jail":
				if player_manager.get_player(seat).jail_free_cards > 0:
					NetworkManager._handle_special(sender, 1, revision)
				else: NetworkManager._handle_move_action(sender, 0, revision)
			"card": NetworkManager._handle_special(sender, 2, revision)
			"purchase": NetworkManager._handle_purchase(sender, -1, revision)
			"upgrade": NetworkManager._handle_upgrade(sender, false, revision)
	else:
		match kind:
			"roll": roll_dice()
			"jail":
				if player_manager.get_active_player().jail_free_cards > 0: _on_jail_card_pressed()
				else: roll_dice()
			"card": card_panel._on_confirm_pressed()
			"purchase": property_panel._finish(-1)
			"upgrade": upgrade_panel.finish_decision(0)

func _set_countdown_caption(button: Button, caption: String, show_countdown: bool) -> void:
	var desired := caption + auto_action_suffix if show_countdown else caption
	if button.text != desired:
		button.text = desired


func _process(_delta: float) -> void:
	if scenery and not visual_preview: scenery.set_round(turn_manager.round_number)
	if visual_preview or is_opening_draw():
		return
	if not NetworkManager.match_started and is_instance_valid(pause_menu) and pause_menu.visible:
		if is_instance_valid(bot_input_shield):
			bot_input_shield.hide()
		if offline_bot != null:
			offline_bot.tick(_delta)
		return
	if NetworkManager.recovery_blocks_gameplay(): return
	if NetworkManager.network_save_pending and NetworkManager.is_host and NetworkManager.move_phase in [0,2] and not is_moving and not player_hud.showing_dice:
		var result:=_write_checkpoint(true,"Mất kết nối","",true)
		if result!=ERR_BUSY:
			NetworkManager.finish_safety_save(result==OK)
			if result==OK: auto_saved_round=turn_manager.round_number
	if turn_manager.round_number > auto_saved_round:
		_try_round_save()
	var bot_turn := is_offline_bot_turn()
	if is_instance_valid(bot_input_shield):
		bot_input_shield.visible = bot_turn and not pause_menu.visible and card_panel.visible
		if bot_input_shield.visible:
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null:
				focused.release_focus()
	if bot_turn:
		auto_action_deadline = 0
		auto_action_key = ""
		auto_end_deadline = 0
		auto_end_key = ""
		offline_bot.tick(_delta)
	elif not (NetworkManager.is_host and NetworkManager.match_started and assistant.tick(self)):
		_update_auto_action()
		_update_auto_end()
	if NetworkManager.match_started and NetworkManager.is_host and NetworkManager.turn_test_ready:
		snapshot_wait += _delta
		if snapshot_wait >= 1.0 and NetworkManager.move_phase not in [1, 6]:
			_send_match_snapshot(true)
	if not is_instance_valid(clock_label):
		return
	var seconds: int = int(turn_manager.elapsed_seconds)
	var mode: int = turn_manager.game_mode
	if mode == TurnManager.GameMode.TIMED:
		seconds = maxi(0, ceili(turn_manager.time_limit_minutes * 60 - turn_manager.elapsed_seconds))
	var phase := 2 if turn_manager.current_state == TurnManager.TurnState.GAME_OVER else (1 if turn_manager.time_expired else 0)
	if seconds == clock_display_second and mode == clock_display_mode and phase == clock_display_phase:
		return
	clock_display_second = seconds
	clock_display_mode = mode
	clock_display_phase = phase
	var prefix: String = "Giới hạn | Còn " if mode == TurnManager.GameMode.TIMED else Rules.NAMES[Rules.mode] + " | Đã chơi "
	var suffix := " | Kết thúc" if phase == 2 else (" | Vòng cuối" if phase == 1 else "")
	clock_label.text = prefix + "%02d:%02d:%02d" % [int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60] + suffix


var recovery_banner: CanvasLayer
var connection_view:Control
var recovery_paused_at: int = -1

var journal := preload("res://scripts/core/match_journal.gd").new()
var match_results: Array[Dictionary] = []
var online_results_shown: bool = false

func _create_recovery_banner() -> void:
	recovery_banner = CanvasLayer.new()
	recovery_banner.layer = 60
	add_child(recovery_banner)
	connection_view=preload("res://scripts/ui/network_panel.gd").new()
	recovery_banner.add_child(connection_view)
	NetworkManager.network_notice.connect(_network_notice)
	_on_recovery_changed()

func _network_notice(message:String)->void:
	if is_instance_valid(gameplay_feedback):
		gameplay_feedback.feed.record(message,Color("#ffe2a1"),3.0,1)

func _open_network_panel()->void:
	connection_view.refresh()
	connection_view.show()

func _on_recovery_changed() -> void:
	var blocked: bool = NetworkManager.recovery_blocks_gameplay()
	var now := Time.get_ticks_msec()
	if blocked and recovery_paused_at < 0:
		recovery_paused_at = now
	elif not blocked and recovery_paused_at >= 0:
		if NetworkManager.is_host:
			if auto_end_deadline > 0:
				auto_end_deadline += now - maxi(recovery_paused_at, auto_end_deadline - AUTO_END_MS)
			if auto_action_deadline > 0:
				auto_action_deadline += now - maxi(recovery_paused_at, auto_action_deadline - AUTO_ACTION_MS)
		turn_manager.last_tick_ms = now
		recovery_paused_at = -1
		# An animation may have finished during a pause, or another guest may
		# still have been absent when the local seat was first restored.
		if NetworkManager.turn_test_ready:
			_sync_action_panels()
			if NetworkManager.local_can_move_action(3) and not property_panel.visible: _open_online_purchase()
			if NetworkManager.local_can_move_action(4) and not upgrade_panel.visible: _open_online_upgrade()
			_refresh_online_debt_ui()
			_refresh_online_target_ui()
			if card_panel.visible: card_panel.enable_choice(NetworkManager.local_can_move_action(7))
	if is_instance_valid(connection_view):
		connection_view.visible=blocked
		if blocked: connection_view.refresh()
	update_turn_interface()


func _host_round_boundary() -> void:
	if not NetworkManager.is_host or NetworkManager.move_phase != 2:
		return
	turn_manager.update_clock()
	if turn_manager.remaining_players() <= 1:
		_host_finish_online("survival")
	elif Rules.round_over(turn_manager.round_number):
		_host_finish_online("round_limit")
	elif turn_manager.game_mode == TurnManager.GameMode.TIMED and turn_manager.time_expired:
		_host_finish_online("time_limit")

func _host_finish_online(reason: String) -> void:
	if not NetworkManager.is_host or not NetworkManager.match_started or online_results_shown:
		return
	NetworkManager.move_phase = 6
	NetworkManager.action_revision += 1
	NetworkManager.doubles_count = 0
	NetworkManager.purchase_again = false
	NetworkManager.pending_debt.clear()
	NetworkManager.pending_card.clear()
	NetworkManager.pending_target.clear()
	property_manager.debt_player_id = -1
	property_manager.debt_amount = 0
	turn_manager.finish_game(reason)
	_send_match_snapshot()

func _show_online_results() -> void:
	if online_results_shown or match_results.is_empty():
		return
	online_results_shown = true
	if is_instance_valid(connection_view): connection_view.hide()
	_close_pause_menu()
	property_panel.hide()
	upgrade_panel.hide()
	building_panel.hide()
	card_panel.hide()
	property_target_panel.hide()
	var mode_name: String = Rules.NAMES[turn_manager.game_mode]
	game_over_panel.show_results(match_results, turn_manager.finish_reason, turn_manager.round_number, turn_manager.elapsed_seconds, mode_name)
	if is_instance_valid(gameplay_feedback):
		gameplay_feedback.victory(match_results)
	game_over_panel.configure_online(NetworkManager.is_host)
	NetworkManager.players_changed.connect(_check_result_roster)
	_check_result_roster()
	game_over_panel.show_journal(journal)
	game_over_panel.lobby_requested.connect(NetworkManager.return_to_connected_lobby)
	game_over_panel.leave_requested.connect(NetworkManager.leave_match)
	update_turn_interface()


func _check_result_roster() -> void:
	if online_results_shown and NetworkManager.match_started and NetworkManager.players.size() < NetworkManager.match_seats.size():
		game_over_panel.replay_button.disabled = true
		game_over_panel.replay_button.text = "THIẾU NGƯỜI • VỀ SẢNH" if NetworkManager.is_host else "CHỜ CHỦ PHÒNG VỀ SẢNH"


func _on_game_finished(reason: String) -> void:
	_close_pause_menu()
	var winner := -1
	if reason in ["station_monopoly","team","wealth","districts"]:
		winner = Rules.outcome(player_manager,property_manager).get("seat",-1)
	match_results = RankingManager.build_results(player_manager,property_manager,building_manager,winner)
	if Rules.mode==Rules.Mode.TEAMS and winner>=0:
		for row in match_results:
			row.rank = 1 if row.id%2==winner%2 else 2
			row["team"] = Rules.team(row.id)
		match_results.sort_custom(func(a,b): return a.rank<b.rank)
	journal.finish(self, reason)
	print_verbose("[GameOver] ", reason, " | Round: ", turn_manager.round_number)
	var winners: PackedStringArray = []
	for row in match_results:
		if row["rank"] == 1 and (row.has("team") or not row["bankrupt"]):
			winners.append(str(row["name"]))
	turn_manager.set_message("Chiến thắng: " + ", ".join(winners) if not winners.is_empty() else "Không có người chiến thắng")

	if NetworkManager.match_started:
		_show_online_results()
		return
	var mode_name: String = Rules.NAMES[turn_manager.game_mode]
	game_over_panel.show_results(match_results, reason, turn_manager.round_number, turn_manager.elapsed_seconds, mode_name)
	game_over_panel.show_journal(journal)
	if not visual_preview and get_tree().has_meta("offline_setup"):
		var error := OfflineRecords.record_match(offline_match_id, player_manager.offline_profile_id, match_results,
			player_manager.offline_bot_seats, mode_name, reason, turn_manager.round_number, turn_manager.elapsed_seconds)
		if error != OK:
			turn_manager.set_message("Không lưu được lịch sử trận (%d)." % error)
			push_warning("Offline history save failed: %d" % error)
	if is_instance_valid(gameplay_feedback):
		gameplay_feedback.victory(match_results)
	if get_tree().has_meta("offline_setup"):
		game_over_panel.leave_button.show()


func _replay_match() -> void:
	if turn_manager.current_state != TurnManager.TurnState.GAME_OVER:
		return
	if NetworkManager.match_started:
		NetworkManager.replay_online()
		game_over_panel.replay_button.disabled = not NetworkManager.can_finish_transition()
		return
	var error: Error = get_tree().reload_current_scene()
	if error != OK:
		push_error("Replay failed: " + str(error))
		game_over_panel.replay_button.disabled = false


func roll_dice() -> void:
	if visual_preview or is_opening_draw():
		return
	if NetworkManager.match_started:
		NetworkManager.submit_move_action(0)
		return
	if building_panel.visible:
		return

	if is_moving:
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if player.is_bankrupt:
		return

	if not turn_manager.begin_roll():
		return

	is_moving = true
	player_manager.is_moving = true

	var dice_1: int = randi_range(1, 6)
	City.origin=player.tile_position
	var dice_2: int = 0 if not player.is_in_jail and City.spend(player.player_id,"traffic") else randi_range(1,6)

	player.record_stat("dice_rolls")
	if dice_1 == dice_2:
		player.record_stat("doubles")
		if City.kind==City.LUCK: player.add_money(100)
	var total: int = dice_1 + dice_2

	_play_dice_animation(dice_1, dice_2)
	if player_hud.dice_pending:
		await player_hud.dice_resolved

	var released_from_jail: bool = false

	# ====================================
	# XU LY KHI NGUOI CHOI DANG O TU
	# ====================================

	if player.is_in_jail:

		var jail_result: Dictionary = \
			special_tile_manager.register_jail_roll(
				player.player_id,
				dice_1,
				dice_2
			)

		var jail_type: String = str(
			jail_result.get("type", "")
		)

		match jail_type:

			"stay_in_jail":
				is_moving = false
				player_manager.is_moving = false

				turn_manager.finish_action(true)
				if turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
					return

				turn_manager.set_message(
					("Chưa tung được đôi. Ở tù %d/"+str(Rules.active.jail)+" lượt") % \
					player.jail_turns
				)

				update_tile_info()
				update_turn_interface()

				return

			"released":
				released_from_jail = true


	# ====================================
	# XU LY XUC XAC DOI
	# ====================================

	var must_go_to_jail: bool = false

	if not released_from_jail:
		must_go_to_jail = \
			turn_manager.register_dice(
				dice_1,
				dice_2
			)

	if must_go_to_jail:
		player_manager.send_player_to_jail(
			player.player_id
		)

		update_tile_info()

		is_moving = false
		player_manager.is_moving = false

		turn_manager.finish_action(true)
		if turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
			return

		turn_manager.set_message(
			"Tung đôi 3 lần! Đi vào tù"
		)

		update_turn_interface()

		return

	# ====================================
	# DI CHUYEN QUAN CO
	# ====================================

	turn_manager.begin_movement()
	_show_roll_destination(player.tile_position, total)

	await move_player(
		player.player_id,
		total
	)
	_clear_roll_destination()
	_mark_landed_tile(player.tile_position)

	# ====================================
	# XU LY O DICH
	# ====================================

	turn_manager.begin_tile_resolution()

	var sent_to_jail: bool = \
		await resolve_current_tile(player)

	update_tile_info()

	is_moving = false
	player_manager.is_moving = false

	# ====================================
	# HOAN TAT HANH DONG
	# ====================================

	var force_end: bool = (
		sent_to_jail
		or player.is_bankrupt
		or released_from_jail
	)

	var result_message: String = \
		turn_manager.status_message

	turn_manager.finish_action(force_end)
	if turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
		return

	if player.is_bankrupt:
		turn_manager.set_message(
			"Người chơi đã phá sản"
		)

	elif sent_to_jail:
		turn_manager.set_message(
			"Bạn đã bị đưa vào tù"
		)

	elif result_message != "Đang xử lý ô đất...":
		turn_manager.set_message(
			result_message + " | " +
			turn_manager.status_message
		)

	update_turn_interface()





func move_player(
	player_index: int,
	steps: int,
	collect_go: bool = true
) -> void:

	var player: PlayerData = \
		player_manager.get_player(player_index)

	if player == null:
		return

	var token: PlayerToken = \
		player_manager.tokens[player_index]

	if not is_instance_valid(token):
		return

	if steps != 0: $Camera3D.follow(token)
	var direction: int = 1

	if steps < 0:
		direction = -1

	for i in range(absi(steps)):
		var old_position: int = player.tile_position

		var new_position: int = posmod(
			old_position + direction,
			board.tile_positions.size()
		)

		var target: Vector3 = \
			board.tile_positions[new_position]

		token.start_step(target - board.tile_positions[old_position], absi(steps) >= 6)
		AudioManager.play_sfx("token_move")
		var tween := create_tween()

		tween.tween_property(
			token,
			"global_position",
			board.to_global(target),
			STEP_TRAVEL_TIME
		)

		tween.set_parallel(true)
		tween.tween_method(token.set_hop, 0.0, 1.0, STEP_TRAVEL_TIME)
		if collect_go and direction == 1 and old_position == 39 and new_position == 0:
			tween.chain().tween_callback(_collect_start_reward.bind(player_index))
		tween.chain().tween_callback(_begin_tile_press.bind(new_position, token))
		tween.chain().tween_method(_animate_tile_press, 0.0, 1.0, STEP_PRESS_TIME)
		tween.chain().tween_callback(_reset_tile_press)
		await tween.finished
		token.set_hop(0.0)

		player.set_tile_position(new_position)

		player_manager.refresh_token_positions()

		position_label.text = "Vị trí: %d" % \
			player.tile_position
	token.finish_walk()
	$Camera3D.release_token()





func resolve_current_tile(
	player: PlayerData,
	depth: int = 0
) -> bool:

	if player == null:
		return false

	if player.is_bankrupt:
		return false

	# Gioi han chuoi xu ly the de tranh lap vo han
	if depth >= 16:
		push_warning("Card resolution limit reached")

		turn_manager.set_message(
			"Đã đạt giới hạn xử lý thẻ liên tiếp"
		)

		return false

	var tile_id: int = player.tile_position

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var tile_type: String = \
		str(tile.get("type", ""))

	print_verbose(
		"[Tile] ID: ",
		tile_id,
		" - Type: ",
		tile_type
	)

	match tile_type:

		"property", "station", "utility":
			await resolve_property(player)

		"go_to_jail":
			player_manager.send_player_to_jail(
				player.player_id
			)

			turn_manager.set_message(
				"Bạn đã bị đưa vào tù"
			)

			return true

		"start":
			turn_manager.set_message(
				"Đã đến ô Bắt đầu"
			)

		"tax":
			var tax: Dictionary = special_tile_manager.assess_board_tax(tile_id, player)
			var due: int = int(tax.get("amount", 0))
			var reason: String = special_tile_manager.board_tax_reason(tax)
			if due > 0:
				await pay_bank(player, due, reason, "tax_paid")
			else:
				turn_manager.set_message(reason)

		"chance":
			return await resolve_card_tile(
				player,
				"chance",
				depth
			)

		"fortune":
			return await resolve_card_tile(
				player,
				"fortune",
				depth
			)

		"jail":
			turn_manager.set_message("Thăm tù miễn phí")

		"festival":
			await resolve_festival_square(player)

	return false




func resolve_festival_square(player: PlayerData) -> void:
	if not Rules.active.festival:
		turn_manager.set_message("Lễ hội đã tắt · Nghỉ một lát")
		return
	var ids: Array[int] = property_effects.targets(player.player_id, "festival")
	if ids.is_empty():
		var active_tile: int = property_effects.festival_tile
		if active_tile >= 0 and property_manager.get_owner_id(active_tile) == player.player_id:
			turn_manager.set_message("Giữ nguyên lễ hội hiện tại")
		else:
			turn_manager.set_message("Không có tài sản phù hợp để tổ chức lễ hội")
		return

	if not player.can_afford(FESTIVAL_FEE):
		turn_manager.set_message("Không đủ $%d để tổ chức lễ hội" % FESTIVAL_FEE)
		return

	var chosen: int
	if _is_offline_bot(player):
		chosen = offline_bot.select_target(player, ids, true)
	else:
		property_target_panel.open_targets("Tổ chức lễ hội ($%d)" % FESTIVAL_FEE, ids, property_manager, player_manager, true)
		chosen = await property_target_panel.target_selected
	if chosen == -1:
		turn_manager.set_message("Không tổ chức lễ hội")
		return
	if not property_effects.targets(player.player_id, "festival").has(chosen):
		turn_manager.set_message("Tài sản không hợp lệ")
		return
	if not player.remove_money(FESTIVAL_FEE):
		turn_manager.set_message("Không đủ tiền tổ chức lễ hội")
		return
	turn_manager.set_message("Đã trả $%d. %s" % [FESTIVAL_FEE, property_effects.apply_card(player.player_id, "festival", chosen)])
	update_tile_info()


func update_tile_info() -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	var current_position: int = \
		player.tile_position

	var tile: Dictionary = \
		BoardDataManager.get_tile(
			current_position
		)

	position_label.text = "Vị trí: %d" % \
		current_position

	tile_name_label.text = str(
		tile.get("name", "Unknown")
	)

	var tile_type: String = str(
		tile.get("type", "")
	)

	match tile_type:
		"property", "station", "utility":
			var owner_id: int = \
				property_manager.get_owner_id(
					current_position
				)

			var price: int = \
				property_manager.get_price(
					current_position
				)

			var rent: int = \
				property_manager.get_rent(
					current_position
				)

			if owner_id == -1:
				tile_price_label.text = \
					"Giá mua: $%d\nChưa có chủ" % property_manager.get_price(current_position)

			else:
				var owner: PlayerData = \
					player_manager.get_player(
						owner_id
					)

				
				if owner != null:
					tile_price_label.text = \
						"Chủ sở hữu: %s\nTiền thuê: $%d" % [
							owner.player_name,
							rent
						]
						

					if tile_type == "property":
						tile_price_label.text += \
							"\n%s" % \
							building_manager.get_level_text(
								current_position
							)
						if property_manager.has_color_bonus(
							owner_id,
							current_position
						):
							tile_price_label.text += \
								"\nBonus nhóm màu: ×%s tiền thuê" % str(Rules.active.bonus/10.0)


				else:
					tile_price_label.text = \
						"Không tìm thấy chủ sở hữu"

		"tax":
			var rate: int = int(tile.get("tax_rate", 0)) if Rules.tax_enabled(tile) else 0
			var base_label: String = "thu nhập từ lần tính thuế trước" if tile.get("tax_basis") == "income" else "giá trị tài sản đang sở hữu"
			tile_price_label.text = "%d%% %s" % [rate, base_label]

		"start":
			tile_price_label.text = "Ô xuất phát"

		"chance":
			tile_price_label.text = "Rút thẻ Cơ Hội"

		"fortune":
			tile_price_label.text = "Rút thẻ Khí Vận"

		"jail":
			if player.is_in_jail:
				tile_price_label.text = "Đang ở tù"
			else:
				tile_price_label.text = "Thăm tù miễn phí"

		"festival":
			tile_price_label.text = "Lễ hội $%d · tối đa ×%d" % [FESTIVAL_FEE,Rules.active.cap] if Rules.active.festival else "Lễ hội đã tắt"

		"go_to_jail":
			tile_price_label.text = "Đi đến nhà tù"

		_:
			tile_price_label.text = "Ô đặc biệt"


func update_turn_interface() -> void:
	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	turn_label.text = "Vòng %d | Lượt %d\n%s" % [
		turn_manager.round_number,
		turn_manager.turn_number,
		player.player_name
	]

	status_label.text = \
		turn_manager.status_message

	roll_button.disabled = \
		not turn_manager.can_roll()
	update_jail_interface()


func _on_turn_state_changed(
	_new_state: int
) -> void:
	update_turn_interface()




func _on_turn_changed() -> void:
	if not NetworkManager.match_started or NetworkManager.is_host:
		if City.advance(turn_manager.round_number,self):
			property_effects.sync_visuals()
		if player_manager.get_active_player()!=null: City.repay(player_manager.get_active_player())
	journal.sample(self)
	dice_label.text = "Xúc xắc: 0"

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	print_verbose(
		"[Turn] Player: ", player.player_name,
		" | Jail: ", player.is_in_jail,
		" | Jail turns: ", player.jail_turns,
		" | Free cards: ", player.jail_free_cards
	)

	if player.is_in_jail:
		turn_manager.set_message(
			("Bạn đang ở tù - Đã thử %d/"+str(Rules.active.jail)+" lượt") %
			player.jail_turns
		)

	update_tile_info()
	update_turn_interface()

	update_jail_interface.call_deferred()




func _on_message_changed(
	message: String
) -> void:
	status_label.text = message
	if is_instance_valid(gameplay_feedback):
		gameplay_feedback.turn_notice(message)



func resolve_property(
	player: PlayerData
) -> void:

	var tile_id: int = player.tile_position

	City.collect(player,tile_id)
	if not property_manager.is_purchasable(tile_id):
		return

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var owner_id: int = \
		property_manager.get_owner_id(tile_id)

	if owner_id == -1:
		var level: int
		if _is_offline_bot(player):
			level = 0 if offline_bot.wants_purchase(player) else -1
		else:
			turn_manager.set_message("Chờ quyết định mua bất động sản")
			property_panel.show_property(tile, player, property_manager)
			level = await property_panel.decision_made
		if level >= 0:
			var price: int = property_manager.get_purchase_price(tile_id, level)
			if property_manager.buy_property(player.player_id, tile_id, level):
				turn_manager.set_message("Đã mua tài sản với giá $%d" % price)
			else:
				AudioManager.play_sfx("error")
				turn_manager.set_message("Không thể mua tài sản")
		else:
			turn_manager.set_message("Đã bỏ qua mua tài sản")
		return

	# Truong hop 2: Dat cua chinh minh
	
	if owner_id == player.player_id:

		var tile_type: String = str(
			tile.get("type", "")
		)

		if tile_type == "property":
			await resolve_property_upgrade(player)

		else:
			turn_manager.set_message(
				"Bạn đang đứng trên tài sản của mình"
			)

		return


	if Rules.allies(player.player_id,owner_id):
		turn_manager.set_message("Đất của đồng đội · Miễn tiền thuê")
		return
	# Truong hop 3: Dat cua nguoi khac
	var owner: PlayerData = \
		player_manager.get_player(owner_id)

	if owner == null:
		return
	
	var rent_due: int = property_manager.get_rent(tile_id)
	if rent_due == 0:
		turn_manager.set_message("Ô đang ngừng thu tiền thuê")
		return
	if City.spend(player.player_id,"rent_pass"):
		turn_manager.set_message("Đã dùng vé miễn tiền thuê")
		return
	await settle_debt(player, rent_due, "Tiền thuê", owner, true)



func _on_building_changed(
	_tile_id: int
) -> void:

	update_tile_info()


func pay_bank(player: PlayerData, amount: int, reason: String, stat_key: String = "") -> bool:
	return await settle_debt(player, amount, reason, null, false, stat_key)

func settle_debt(player: PlayerData, amount: int, reason: String, creditor: PlayerData = null, is_rent: bool = false, stat_key: String = "") -> bool:
	if player == null or player.is_bankrupt or property_manager.debt_player_id != -1:
		return false
	if amount <= 0:
		return true
	if property_effects.inflation.has(player.player_id):
		amount = property_effects.consume_inflation(player.player_id, amount)
		reason += " (Lạm phát x2)"
	if is_rent and property_effects.rent_coupons.has(player.player_id):
		amount = property_effects.consume_coupon(player.player_id, amount)
		reason += " (giảm 50%)"
	if is_rent: City.defer_rent(player,amount)
	var recipient: String = "Ngân hàng"
	if creditor != null:
		recipient = creditor.player_name
	property_manager.debt_player_id = player.player_id
	property_manager.debt_amount = amount
	while not player.can_afford(amount):
		if property_manager.get_liquidatable_tiles(player.player_id).is_empty():
			break
		var selected: Array[int]
		var bot_debt := _is_offline_bot(player)
		if bot_debt:
			selected = offline_bot.select_liquidation(player, amount)
		else:
			turn_manager.set_message("Thiếu tiền: cần thanh lý tài sản")
			building_panel.show_debt(player, amount, reason, recipient)
			selected = await building_panel.sale_requested
		var proceeds: int = property_manager.liquidate_properties(player.player_id, selected)
		if bot_debt and proceeds <= 0:
			break
	building_panel.hide()
	property_manager.debt_player_id = -1
	property_manager.debt_amount = 0
	if player.money<amount and City.spend(player.player_id,"rescue"): player.add_money(300)
	var paid: int = mini(maxi(0, player.money), amount)
	if paid > 0:
		player.remove_money(paid)
		if not stat_key.is_empty():
			player.record_stat(stat_key, paid)
		if is_rent:
			player.record_stat("rent_paid", paid)
		if creditor != null:
			creditor.add_money(paid)
			_show_transfer(player.player_id, creditor.player_id, paid)
			if is_rent:
				creditor.record_stat("rent_received", paid)
				if City.has(creditor.player_id,"magnet"): creditor.add_money(30)
				journal.rent(self,player.player_id,creditor.player_id,paid)
	if paid < amount:
		player.is_bankrupt = true
		player.stats["bankruptcy_round"] = turn_manager.round_number
		player.stats["bankruptcy_turn"] = turn_manager.turn_number
		player.jail_free_cards = 0
		property_effects.rent_coupons.erase(player.player_id)
		property_effects.inflation.erase(player.player_id)
		City.forget(player.player_id)
		player.data_changed.emit()
		turn_manager.set_message("%s: Đã trả $%d/%d, hết tài sản và phá sản" % [reason, paid, amount])
		return false
	turn_manager.set_message("%s: Đã trả $%d cho %s" % [reason, paid, recipient])
	return true


func resolve_card_tile(
	player: PlayerData,
	deck_type: String,
	depth: int = 0
) -> bool:

	var card: Dictionary = \
		card_manager.draw_card(deck_type)
		
	if card.is_empty():
		turn_manager.set_message(
			"Không thể rút thẻ"
		)

		return false

	player.record_stat("fortune_cards" if deck_type == "fortune" else "chance_cards")
	var deck_name: String = "Cơ Hội"

	if deck_type == "fortune":
		deck_name = "Khí Vận"

	turn_manager.set_message(
		"Đang rút thẻ %s" % deck_name
	)

	# Hien thi the
	AudioManager.play_sfx("ph_chance" if deck_type=="chance" else "ph_fortune")
	card_panel.show_card(
		deck_type,
		card,
		player.player_name if _is_offline_bot(player) else ""
	)

	# Cho nguoi choi nhan Xac nhan
	await card_panel.card_confirmed

	var action: String = str(card.get("action", ""))
	var index:int=card_panel.choice
	if action in Market.ROUTES:
		var dest:=Market.destination(self,player,action,index)
		if dest<0:
			turn_manager.set_message("Không còn đất trống để bay đến")
			return false
		player.set_tile_position(dest)
		player_manager.refresh_token_positions()
		_mark_landed_tile(dest)
		update_tile_info()
		if action=="rewind":
			turn_manager.set_message("Đã quay về ô trước khi tung")
			return false
		return await resolve_current_tile(player,depth+1)
	if action=="violation":
		await pay_bank(player,Market.fine(self,player),"Sai phạm xây dựng")
		return false
	var note:=Market.resolve(self,player,action,index)
	if note.is_empty(): note=property_effects.instant_card(player.player_id,action)
	if not note.is_empty():
		turn_manager.set_message(note)
		update_tile_info()
		return false
	if action == "inflation":
		turn_manager.set_message(property_effects.grant_inflation(player.player_id))
		return false
	if action == "rent_coupon":
		turn_manager.set_message(property_effects.grant_coupon(player.player_id))
		return false
	if action == "tourism_grant":
		turn_manager.set_message(property_effects.tourism_grant(player.player_id))
		return false
	if action == "visit_festival":
		var destination: int = property_effects.festival_destination(player.player_id)
		if destination == -1:
			turn_manager.set_message("Không có lễ hội phù hợp")
			return false
		turn_manager.set_message("Di chuyển đến lễ hội")
		await move_player(player.player_id, posmod(destination - player.tile_position, 40), false)
		update_tile_info()
		await resolve_property(player)
		return false
	if action in ["teleport","freeze","power_outage", "protect_property", "earthquake", "gift_property", "festival", "emergency_repair", "crew", "building_grant", "storm", "cancel_festival"]:
		var ids: Array[int] = property_effects.targets(player.player_id, action)
		if ids.is_empty():
			turn_manager.set_message("Không có tài sản phù hợp")
			return false
		var chosen: int
		if _is_offline_bot(player):
			chosen = offline_bot.select_target(player, ids, false, action)
		else:
			property_target_panel.open_targets(str(card.get("title", "")), ids, property_manager, player_manager)
			chosen = await property_target_panel.target_selected
		if action=="teleport":
			if not ids.has(chosen): return false
			player.set_tile_position(chosen)
			player_manager.refresh_token_positions()
			_mark_landed_tile(chosen)
			update_tile_info()
			await resolve_property(player)
			return false
		var recipient_id: int = -1
		if action == "gift_property":
			var recipients: Array[int] = property_effects.recipients(player.player_id)
			if recipients.is_empty():
				turn_manager.set_message("Không có người nhận phù hợp")
				return false
			if _is_offline_bot(player):
				recipient_id = recipients[0]
			else:
				property_target_panel.open_recipients(recipients, player_manager)
				recipient_id = await property_target_panel.target_selected
		turn_manager.set_message(property_effects.apply_card(player.player_id, action, chosen, recipient_id))
		update_tile_info()
		return false

	# Xu ly hieu ung cua the
	var result: Dictionary = \
		special_tile_manager.resolve_card(
			player.player_id,
			card
		)

	var result_type: String = str(
		result.get("type", "none")
	)

	match result_type:

		"none":
			turn_manager.set_message(
				str(
					result.get(
						"message",
						"Đã xử lý thẻ"
					)
				)
			)

		"payment":
			var amount: int = int(
				result.get("amount", 0)
			)

			await pay_bank(
				player,
				amount,
				str(card.get("title", deck_name))
			)

		"jail":
			turn_manager.set_message(
				"Rút thẻ đi tù"
			)

			return true

		"move_to":
			var target: int = posmod(
				int(result.get("target", 0)),
				40
			)

			var steps: int = posmod(
				target - player.tile_position,
				40
			)

			var collect_go: bool = bool(
				result.get("collect_go", true)
			)

			turn_manager.set_message(
				"Di chuyển đến ô %d" % target
			)

			await move_player(
				player.player_id,
				steps,
				collect_go
			)

			update_tile_info()

			return await resolve_current_tile(
				player,
				depth + 1
			)

		"move_relative":
			var steps: int = int(
				result.get("steps", 0)
			)

			turn_manager.set_message(
				"Di chuyển %d ô" % steps
			)

			await move_player(
				player.player_id,
				steps,
				steps > 0
			)

			update_tile_info()

			return await resolve_current_tile(
				player,
				depth + 1
			)

	update_tile_info()

	return false



func create_jail_interface() -> void:
	jail_panel.roll_requested.connect(roll_dice)

	jail_panel.pay_requested.connect(
		_on_jail_pay_pressed
	)

	jail_panel.card_requested.connect(
		_on_jail_card_pressed
	)

	jail_panel.hide()



func update_jail_interface() -> void:
	if not is_instance_valid(jail_panel):
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		jail_panel.hide()
		return

	# Kiem tra dieu kien hien thi
	var can_choose: bool = (
		not _is_offline_bot(player)
		and player.is_in_jail
		and not player.is_bankrupt
		and turn_manager.can_roll()
		and not is_moving
		and not building_panel.visible
	)

	if can_choose:
		jail_panel.show_jail(player, special_tile_manager.get_jail_fine(player.player_id))

		roll_button.text = "Tung xúc xắc ra tù"

		# Chi cho phep thao tac qua JailPanel
		roll_button.disabled = true

	else:
		jail_panel.hide()

		roll_button.text = "Tung xúc xắc"

		roll_button.disabled = (
			not turn_manager.can_roll()
			or is_moving
			or building_panel.visible
		)





func _on_jail_pay_pressed() -> void:
	if NetworkManager.match_started:
		NetworkManager.submit_special(0)
		return
	if is_moving or building_panel.visible:
		return

	if not turn_manager.can_roll():
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if not player.is_in_jail:
		return

	var fine: int = special_tile_manager.get_jail_fine(player.player_id)
	if special_tile_manager.pay_jail_fine(
		player.player_id
	):
		turn_manager.set_message(
			"Đã trả $%d để ra tù. Hãy tung xúc xắc." % fine
		)

	else:
		turn_manager.set_message(
			"Không thể thanh toán tiền ra tù"
		)

	update_tile_info()
	update_turn_interface()




func _on_jail_card_pressed() -> void:
	if NetworkManager.match_started:
		NetworkManager.submit_special(1)
		return
	if is_moving or building_panel.visible:
		return

	if not turn_manager.can_roll():
		return

	var player: PlayerData = \
		player_manager.get_active_player()

	if player == null:
		return

	if not player.is_in_jail:
		return

	if special_tile_manager.use_jail_card(
		player.player_id
	):
		turn_manager.set_message(
			"Đã sử dụng thẻ miễn tù. Hãy tung xúc xắc."
		)

	else:
		turn_manager.set_message(
			"Không thể sử dụng thẻ miễn tù"
		)

	update_tile_info()
	update_turn_interface()


func resolve_property_upgrade(
	player: PlayerData
) -> void:

	var tile_id: int = player.tile_position

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return

	if property_manager.get_owner_id(tile_id) != \
		player.player_id:
		return

	var level: int = \
		building_manager.get_level(tile_id)

	# Da co khach san
	if level >= BuildingManager.HOTEL_LEVEL:
		turn_manager.set_message(
			"Bất động sản đã đạt cấp tối đa"
		)

		return

	var count: int
	if _is_offline_bot(player):
		count = offline_bot.build_count(player)
	else:
		var cost: int = building_manager.get_build_cost(tile_id)
		var current_rent: int = property_manager.get_rent(tile_id)
		var next_rent: int = property_manager.get_rent_at_level(tile_id, level + 1)
		var has_color_bonus: bool = property_manager.has_color_bonus(player.player_id, tile_id)
		var build_error: String = building_manager.get_build_error(player.player_id, tile_id)
		turn_manager.set_message("Chờ quyết định nâng cấp bất động sản")
		upgrade_panel.show_upgrade(tile, player, level, cost, current_rent, next_rent, has_color_bonus, build_error, property_manager.get_rent_at_level(tile_id, 2))
		count = await upgrade_panel.decision_made

	if count <= 0:
		turn_manager.set_message(
			"Đã bỏ qua nâng cấp bất động sản"
		)

		return

	var success: bool = building_manager.build(player.player_id, tile_id, count)

	if success:
		turn_manager.set_message(
			"Đã nâng cấp %s thành %s" % [
				str(tile.get("name", "")),
				building_manager.get_level_text(tile_id)
			]
		)

	else:
		AudioManager.play_sfx("error")
		turn_manager.set_message(
			"Không thể nâng cấp bất động sản"
		)

	update_tile_info()


func _on_network_test_turn(active_seat: int, turn: int, round_number: int) -> void:
	if is_opening_draw():
		opening_panel.hide()
		$Camera3D.follow(player_manager.tokens[active_seat], true)
	turn_manager.first_turn_seat = NetworkManager.first_turn_seat
	if NetworkManager.is_host and not turn_manager.game_started:
		turn_manager.last_tick_ms = Time.get_ticks_msec()
		turn_manager.game_started = true
	player_manager.set_active_player(active_seat)
	turn_manager.turn_number = turn
	turn_manager.round_number = round_number
	turn_manager.set_message("Online - Chờ tung xúc xắc")
	turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL)
	turn_manager.turn_changed.emit()
	update_turn_interface()
	_send_match_snapshot.call_deferred()


func _host_online_roll(seat: int) -> void:
	if not NetworkManager.is_host:
		return
	var player: PlayerData = player_manager.get_player(seat)
	var d1: int = randi_range(1, 6)
	City.origin=player.tile_position
	var d2: int = 0 if not player.is_in_jail and City.spend(seat,"traffic") else randi_range(1,6)
	var steps: int = d1 + d2
	online_card_depth = 0
	player.record_stat("dice_rolls")
	if d1 == d2:
		player.record_stat("doubles")
		if City.kind==City.LUCK: player.add_money(100)
	if player.is_in_jail:
		NetworkManager.doubles_count = 0
		NetworkManager.purchase_again = false
		var result: Dictionary = special_tile_manager.register_jail_roll(seat, d1, d2)
		if result["type"] == "stay_in_jail":
			await _online_travel(player, d1, d2, 0, false, false, false)
			return
		await _online_travel(player, d1, d2, steps, false)
		return
	NetworkManager.doubles_count = NetworkManager.doubles_count + 1 if d1 == d2 and Rules.active.extra and Rules.active.triple else 0
	if NetworkManager.doubles_count >= 3:
		player_manager.send_player_to_jail(seat)
		await _online_travel(player, d1, d2, 0, false, false, false)
		return
	await _online_travel(player, d1, d2, steps, d1 == d2 and Rules.active.extra)


func _online_travel(player: PlayerData, d1: int, d2: int, steps: int, again: bool, collect_go: bool = true, resolve_tile: bool = true, hold: bool = false) -> void:
	var seat: int = player.player_id
	var destination: int = posmod(player.tile_position + steps, 40)
	NetworkManager.receive_movement.rpc(seat, d1, d2, steps, collect_go)
	await get_tree().create_timer(maxf(0.1, absi(steps) * (STEP_TRAVEL_TIME + STEP_PRESS_TIME)) + (DICE_ANIMATION_TIME if d1 > 0 else 0.0)).timeout
	if not NetworkManager.match_started or not NetworkManager.is_host or not is_inside_tree():
		return
	# A frame skip may finish the authoritative timer before its tween callback.
	_collect_pending_online_start_reward(seat)
	var special: bool = hold or (resolve_tile and not property_manager.is_purchasable(destination))
	var purchase: bool = resolve_tile and property_manager.is_purchasable(destination) and property_manager.get_owner_id(destination) == -1
	var upgrade: bool = resolve_tile and str(BoardDataManager.get_tile(destination).get("type", "")) == "property" and property_manager.get_owner_id(destination) == seat and building_manager.get_level(destination) < BuildingManager.HOTEL_LEVEL
	var rent_result: Dictionary = {"blocked": false, "message": ""}
	if resolve_tile and property_manager.is_purchasable(destination):
		City.collect(player,destination)
		rent_result = _host_online_rent(player, destination)
	NetworkManager.receive_movement_end.rpc(seat, destination, player.money, player.stats.duplicate(true), again, purchase, upgrade, bool(rent_result["blocked"]), str(rent_result["message"]), special)
	if special and not hold:
		_online_resolve_special(player)


func _on_online_movement(seat: int, d1: int, d2: int, steps: int, collect_go: bool = true) -> void:
	var player: PlayerData = player_manager.get_player(seat)
	var token: PlayerToken = player_manager.tokens[seat]
	var start_position: int = player.tile_position
	_clear_roll_destination()
	online_start_reward_seat = seat if collect_go and steps > 0 and start_position + steps >= 40 else -1
	online_start_visual_amount = 0
	card_panel.hide()
	is_moving = true
	player_manager.is_moving = true
	if d1 > 0:
		_play_dice_animation(d1, d2)
	turn_manager.set_message("Đang di chuyển")
	turn_manager.set_state(TurnManager.TurnState.MOVING)
	if steps != 0:
		online_tween = create_tween()
		if d1 > 0:
			online_tween.tween_interval(DICE_ANIMATION_TIME)
			online_tween.tween_callback(_show_roll_destination.bind(start_position, steps))
		online_tween.tween_callback($Camera3D.follow.bind(token))
		for i in range(1, absi(steps) + 1):
			var tile: int = posmod(start_position + i * (1 if steps > 0 else -1), 40)
			var previous := posmod(tile - (1 if steps > 0 else -1), 40)
			online_tween.tween_callback(token.start_step.bind(board.tile_positions[tile] - board.tile_positions[previous], absi(steps) >= 6))
			online_tween.tween_callback(AudioManager.play_sfx.bind("token_move"))
			online_tween.tween_property(token, "global_position", board.to_global(board.tile_positions[tile]), STEP_TRAVEL_TIME)
			online_tween.parallel().tween_method(token.set_hop, 0.0, 1.0, STEP_TRAVEL_TIME)
			if tile == 0 and online_start_reward_seat == seat:
				online_tween.tween_callback(_collect_pending_online_start_reward.bind(seat))
			online_tween.tween_callback(_begin_tile_press.bind(tile, token))
			online_tween.tween_method(_animate_tile_press, 0.0, 1.0, STEP_PRESS_TIME)
			online_tween.tween_callback(_reset_tile_press)


func _on_online_movement_end(seat: int, position: int, cash: int, stats: Dictionary, again: bool, purchase: bool, upgrade: bool, rent_blocked: bool, rent_message: String) -> void:
	_finish_dice_animation()
	# Reliable authoritative end can overtake a slow local animation. Place
	# fallback feedback at START, then apply the authoritative final balance.
	_collect_pending_online_start_reward(seat)
	_clear_roll_destination()
	if online_tween != null and online_tween.is_valid():
		online_tween.kill()
	_reset_tile_press()
	$Camera3D.release_token()
	player_manager.tokens[seat].finish_walk()
	var player: PlayerData = player_manager.get_player(seat)
	if online_start_visual_amount > 0 and not NetworkManager.is_host and is_instance_valid(gameplay_feedback):
		gameplay_feedback.reconcile_start_reward(seat, player.money + online_start_visual_amount)
	online_start_visual_amount = 0
	player.money = cash
	player.stats = stats.duplicate(true)
	player.set_tile_position(position)
	player_manager.refresh_token_positions()
	_mark_landed_tile(position)
	is_moving = false
	player_manager.is_moving = false
	turn_manager.set_message("Chờ quyết định mua tài sản" if purchase else ("Chờ quyết định nâng cấp" if upgrade else ("Xúc xắc đôi - Tung thêm" if again else "Có thể kết thúc lượt")))
	if not rent_message.is_empty():
		turn_manager.set_message(rent_message + (" | Tung thêm" if again and not rent_blocked else ""))
	turn_manager.set_state(TurnManager.TurnState.RESOLVING_TILE if (purchase or upgrade or rent_blocked or NetworkManager.move_phase == 8) else (TurnManager.TurnState.WAITING_ROLL if again else TurnManager.TurnState.WAITING_END_TURN))
	if purchase:
		_open_online_purchase()
	elif upgrade:
		_open_online_upgrade()
	elif rent_blocked and NetworkManager.is_host:
		_continue_online_debt()
	update_tile_info()
	update_turn_interface()
	print_verbose("[Move] Seat ", seat, " | Position ", position, " | Cash ", cash)
	_send_match_snapshot.call_deferred()


# Attach visual events only to the next live update, never to saved matches.
func _show_transfer(payer: int, recipient: int, amount: int) -> void:
	if NetworkManager.match_started and NetworkManager.is_host:
		pending_payment_fx.append([payer, recipient, amount])
	else:
		gameplay_feedback.payment(payer, recipient, amount)

# Only successful actions emit this cue. Blocked attacks produce a single
# shield cue. Snapshot.capture and checkpoint files contain no transient events.
func _site_event(tile_id: int, action: String) -> void:
	if action=="festival": journal.logbook.festival(self)
	if NetworkManager.match_started and NetworkManager.is_host:
		pending_site_fx.append([tile_id, action])
	else:
		gameplay_feedback.site_event(tile_id, action)

func _send_match_snapshot(periodic: bool = false) -> void:
	if not NetworkManager.is_host or not NetworkManager.match_started or not NetworkManager.turn_test_ready or NetworkManager.move_phase == 1:
		return
	if NetworkManager.move_phase in [0,2] and not online_results_shown and not periodic and Rules.mode>=Rules.Mode.WEALTH:
		var result := Rules.outcome(player_manager,property_manager)
		if not result.is_empty():
			_host_finish_online(result.reason)
			return
	snapshot_wait = 0.0
	turn_manager.update_clock()
	_refresh_auto_end()
	var data: Dictionary = MatchSnapshot.capture(self)
	data["auto_end_ms"] = auto_end_remaining_ms()
	_refresh_auto_action(_action_kind())
	data["auto_action_ms"] = auto_action_remaining_ms()
	if not pending_payment_fx.is_empty():
		data["payment_fx"] = pending_payment_fx.duplicate(true)
		for payment in pending_payment_fx:
			gameplay_feedback.payment(payment[0], payment[1], payment[2])
		pending_payment_fx.clear()
	if not pending_site_fx.is_empty():
		data["site_fx"] = pending_site_fx.duplicate(true)
		for event in pending_site_fx:
			gameplay_feedback.site_event(event[0], event[1])
		pending_site_fx.clear()
	if NetworkManager.move_phase == 6 and not journal.entry.is_empty():
		# The original nine fields remain readable by v3.4/3.5 guests.
		var report := journal.entry.duplicate()
		data["highlights"] = report.get("highlights",{})
		report.erase("highlights")
		data["final_report"] = report
		data["room_table"] = journal.standings
	NetworkManager.publish_snapshot(data, periodic)

var auto_saved_round := 1
var auto_retry_at := 0
var paused_picture := PackedByteArray()

func _board_picture() -> PackedByteArray:
	if DisplayServer.get_name() == "headless" or not get_viewport():
		return PackedByteArray()
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty(): return PackedByteArray()
	var ratio := minf(400.0/image.get_width(),225.0/image.get_height())
	image.resize(maxi(1,roundi(image.get_width()*ratio)),maxi(1,roundi(image.get_height()*ratio)),Image.INTERPOLATE_BILINEAR)
	return image.save_jpg_to_buffer(0.8)

func _try_round_save() -> void:
	if not turn_manager.game_started or Time.get_ticks_msec() < auto_retry_at:
		return
	if NetworkManager.match_started:
		if not NetworkManager.is_host or NetworkManager.move_phase != 0: return
	elif not get_tree().has_meta("offline_setup") or not turn_manager.can_roll():
		return
	if is_moving or player_manager.is_moving or player_hud.showing_dice or is_room_chat_open():
		return
	var n: int = turn_manager.round_number
	var result := _write_checkpoint(NetworkManager.match_started,"","",true)
	if result == OK:
		auto_saved_round = n
	else:
		auto_retry_at = Time.get_ticks_msec()+5000
		if result != ERR_BUSY:
			pause_menu.show_checkpoint_note("Chưa thể tự lưu vòng %d. Hãy thử lưu thủ công." % n)

func _save_offline_checkpoint(title: String = "", id: String = "") -> Error:
	return _write_checkpoint(false,title,id,false)

func _save_online_checkpoint(title: String = "", id: String = "") -> Error:
	return _write_checkpoint(true,title,id,false)

func _write_checkpoint(online: bool, title: String, id: String, auto: bool) -> Error:
	if NetworkManager.match_started != online or visual_preview or is_opening_draw() or not turn_manager.game_started or is_moving or player_manager.is_moving or player_hud.showing_dice or turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
		return ERR_BUSY
	var err: Error
	var picture := PackedByteArray()
	if auto and not pause_menu.visible:
		picture = _board_picture()
	elif not online and pause_menu.visible:
		picture = paused_picture
	if online:
		if not NetworkManager.is_host or NetworkManager.recovery_blocks_gameplay() or NetworkManager.move_phase not in [0,2]:
			return ERR_BUSY
		if not auto: turn_manager.update_clock()
		var state := MatchSnapshot.capture(self)
		state["journal_id"] = journal.id
		state["highlights"] = journal.logbook.capture(Rules.active.city)
		state["asset_curve"] = journal.curve.duplicate(true)
		err = NetworkManager.save_online_checkpoint(state,card_manager.chance_deck,card_manager.fortune_deck,title,id,auto,picture)
	else:
		if not (turn_manager.can_roll() or turn_manager.can_end_turn()) or property_manager.debt_player_id >= 0:
			return ERR_BUSY
		err = OFFLINE_SAVE.save_match(OFFLINE_SAVE.capture(self),title,id,auto,picture)
	if err == OK:
		pause_menu.current_match_saved = true
		if not auto:
			pause_menu.show_checkpoint_note("Đã lưu vòng %d, lượt %d. Bạn có thể rời trận." % [turn_manager.round_number,turn_manager.turn_number])
	return err


func _restore_online_checkpoint(data: Dictionary) -> void:
	if not NetworkManager.is_host or not NetworkManager.match_started:
		return
	var state: Dictionary = data["snapshot"]
	# Old saves have no ID. Fingerprint before the live revision changes.
	var key := str(state.get("journal_id", ""))
	if key.is_empty():
		key = Marshalls.raw_to_base64(var_to_bytes(data)).sha256_text().left(32)
	state["action_revision"] = NetworkManager.action_revision
	MatchSnapshot.apply(self, state)
	journal.resume(self, state, key)
	auto_saved_round = turn_manager.round_number
	gameplay_feedback.sync_color_groups()
	sync_color_groups_on_snapshot = false
	card_manager.chance_deck.assign(data["chance_deck"])
	card_manager.fortune_deck.assign(data["fortune_deck"].filter(func(c): return Rules.card_allowed(str(c.get("action","")))))
	NetworkManager.purchase_again = bool(data.get("purchase_again", false))
	turn_manager.last_tick_ms = Time.get_ticks_msec()
	turn_manager.game_started = true
	auto_action_key = ""
	auto_end_key = ""
	auto_action_deadline = 0
	auto_end_deadline = 0
	_on_recovery_changed()
	_send_match_snapshot()


func _on_match_snapshot(data: Dictionary) -> void:
	if bool(data.get("restored_connection", false)):
		property_panel.hide()
		property_panel.decision_pending=false
		upgrade_panel.hide()
		upgrade_panel.decision_pending=false
		online_start_reward_seat = -1
		online_start_visual_amount = 0
		_clear_roll_destination()
		if online_tween != null and online_tween.is_valid():
			online_tween.kill()
		$Camera3D.reset_view()
		# A recovered snapshot supersedes both presentation tweens. A late
		# callback must not play the old roll or obscure the restored action.
		player_hud.cancel_dice()
		gameplay_feedback.feed.dismiss()
		_reset_tile_press()
		for token in player_manager.tokens:
			token.finish_walk()
		is_moving = false
		player_manager.is_moving = false
		card_ui_revision = -1
		debt_ui_revision = -1
		target_ui_revision = -1
	if is_opening_draw():
		opening_panel.hide()
	MatchSnapshot.apply(self, data)
	if sync_color_groups_on_snapshot or bool(data.get("restored_connection", false)):
		gameplay_feedback.sync_color_groups()
		sync_color_groups_on_snapshot = false
	else:
		for event in data.get("site_fx", []):
			if event is Array and event.size() == 2:
				gameplay_feedback.site_event(int(event[0]), str(event[1]))
		for payment in data.get("payment_fx", []):
			if payment is Array and payment.size() == 3:
				gameplay_feedback.payment(int(payment[0]), int(payment[1]), int(payment[2]))
	_sync_action_panels()
	if NetworkManager.local_can_move_action(3) and not property_panel.visible:
		_open_online_purchase()
	if NetworkManager.local_can_move_action(4) and not upgrade_panel.visible:
		_open_online_upgrade()
	_sync_match_clock(data)
	_refresh_online_debt_ui()
	_refresh_online_card_ui()
	_refresh_online_target_ui()
	if NetworkManager.move_phase == 6:
		journal.receive(data.get("final_report"), data.get("room_table",[]),data.get("highlights"))
		_show_online_results()


func _sync_match_clock(data: Dictionary) -> void:
	turn_manager.elapsed_seconds = float(data["elapsed_seconds"])
	_refresh_auto_action(_action_kind())
	var action_ms: int = int(data.get("auto_action_ms", -1))
	auto_action_deadline = Time.get_ticks_msec() + clampi(action_ms, 0, AUTO_ACTION_MS) if action_ms >= 0 and not auto_action_key.is_empty() else 0
	_refresh_auto_end()
	var remaining: int = int(data.get("auto_end_ms", -1))
	auto_end_deadline = Time.get_ticks_msec() + clampi(remaining, 0, AUTO_END_MS) if remaining >= 0 and not auto_end_key.is_empty() else 0


func _sync_action_panels() -> void:
	if not NetworkManager.local_can_move_action(3):
		property_panel.hide()
		property_panel.decision_pending = false
	if not NetworkManager.local_can_move_action(4):
		upgrade_panel.hide()
		upgrade_panel.decision_pending = false

func _open_online_purchase() -> void:
	if not NetworkManager.local_can_move_action(3):
		return
	var player: PlayerData = player_manager.get_player(NetworkManager.test_active_seat)
	property_panel.show_property(BoardDataManager.get_tile(player.tile_position), player, property_manager)

func _submit_online_purchase(level: int) -> void:
	NetworkManager.submit_purchase(level)

func _host_purchase(seat: int, level: int) -> void:
	if not NetworkManager.is_host or NetworkManager.move_phase != 3:
		return
	var player: PlayerData = player_manager.get_player(seat)
	var tile: int = player.tile_position
	if level == -1:
		turn_manager.set_message("Đã bỏ qua mua tài sản")
	elif level >= 0 and property_manager.can_buy(seat, tile, level) and property_manager.buy_property(seat, tile, level):
		turn_manager.set_message("Đã mua tài sản với giá $%d" % property_manager.get_purchase_price(tile, level))
	else:
		print_verbose("[Purchase] DENY invalid level or funds: ", level)
		NetworkManager.reject_purchase()
		return
	if property_manager.get_station_winner() >= 0:
		_host_finish_online("station_monopoly")
		return
	NetworkManager.finish_purchase()
	_sync_action_panels()
	turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL if NetworkManager.move_phase == 0 else TurnManager.TurnState.WAITING_END_TURN)
	update_tile_info()
	update_turn_interface()
	print_verbose("[Purchase] Seat ", seat, " | Tile ", tile, " | Level ", level, " | Cash ", player.money)
	_send_match_snapshot()


func _open_online_upgrade() -> void:
	if not NetworkManager.local_can_move_action(4):
		return
	var player: PlayerData = player_manager.get_player(NetworkManager.test_active_seat)
	var tile_id: int = player.tile_position
	var level: int = building_manager.get_level(tile_id)
	upgrade_panel.show_upgrade(
		BoardDataManager.get_tile(tile_id), player, level,
		building_manager.get_build_cost(tile_id),
		property_manager.get_rent(tile_id),
		property_manager.get_rent_at_level(tile_id, level + 1),
		property_manager.has_color_bonus(player.player_id, tile_id),
		building_manager.get_build_error(player.player_id, tile_id),
		property_manager.get_rent_at_level(tile_id, 2)
	)

func _submit_online_upgrade(count: int) -> void:
	NetworkManager.submit_upgrade(count)

func _host_upgrade(seat: int, count: int) -> void:
	if not NetworkManager.is_host or NetworkManager.move_phase != 4:
		return
	var player: PlayerData = player_manager.get_player(seat)
	var tile_id: int = player.tile_position
	if count > 0:
		if not building_manager.build(seat, tile_id, count):
			print_verbose("[Upgrade] DENY: ", building_manager.get_build_error(seat, tile_id, count))
			NetworkManager.reject_upgrade()
			return
		turn_manager.set_message("Đã nâng cấp thành %s" % building_manager.get_level_text(tile_id))
	else:
		turn_manager.set_message("Đã bỏ qua nâng cấp")
	NetworkManager.finish_upgrade()
	_sync_action_panels()
	turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL if NetworkManager.move_phase == 0 else TurnManager.TurnState.WAITING_END_TURN)
	update_tile_info()
	update_turn_interface()
	print_verbose("[Upgrade] Seat ", seat, " | Tile ", tile_id, " | Level ", building_manager.get_level(tile_id), " | Cash ", player.money)
	_send_match_snapshot()


# Day 18.3: host-only, synchronous rent settlement. Insufficient funds
# deliberately hold the match until Day 19 implements network liquidation.
func _host_online_rent(player: PlayerData, tile_id: int) -> Dictionary:
	var result: Dictionary = {"blocked": false, "message": ""}
	if not NetworkManager.is_host or NetworkManager.move_phase != 1 or player == null:
		return result
	var owner_id: int = property_manager.get_owner_id(tile_id)
	if Rules.allies(player.player_id,owner_id):
		result.message = "Đất của đồng đội · Miễn tiền thuê"
		return result
	if owner_id < 0 or owner_id == player.player_id:
		return result
	var owner: PlayerData = player_manager.get_player(owner_id)
	if owner == null or owner.is_bankrupt:
		return result
	var base: int = property_manager.get_rent(tile_id)
	if base <= 0:
		result["message"] = "Không phải trả tiền thuê"
		return result
	if City.spend(player.player_id,"rent_pass"):
		result.message="Đã dùng vé miễn tiền thuê"
		return result
	var due: int = property_effects.preview_fee(player.player_id, base)
	if property_effects.rent_coupons.has(player.player_id):
		due = ceili(due * 0.5)
	City.defer_rent(player,due)
	if not player.can_afford(due) or not player.remove_money(due):
		result["blocked"] = true
		NetworkManager.pending_debt = {"debtor": player.player_id, "creditor": owner_id, "amount": due, "base": base, "reason": "Tiền thuê", "stat_key": "rent_paid"}
		result["message"] = "Thiếu tiền thuê: $%d / $%d cho %s" % [player.money, due, owner.player_name]
		print_verbose("[Rent] HOLD | Seat ", player.player_id, " | Tile ", tile_id, " | Due ", due)
		return result
	var inflated: int = property_effects.consume_inflation(player.player_id, base)
	property_effects.consume_coupon(player.player_id, inflated)
	player.record_stat("rent_paid", due)
	owner.add_money(due)
	_show_transfer(player.player_id, owner.player_id, due)
	owner.record_stat("rent_received", due)
	if City.has(owner_id,"magnet"): owner.add_money(30)
	journal.rent(self,player.player_id,owner.player_id,due)
	result["message"] = "%s đã trả $%d tiền thuê cho %s" % [player.player_name, due, owner.player_name]
	print_verbose("[Rent] Seat ", player.player_id, " | Owner ", owner_id, " | Tile ", tile_id, " | Paid ", due, " | Cash ", player.money, " | Owner cash ", owner.money)
	return result


# Host owns the debt amount and recipient; clients only select tile IDs.
func _refresh_online_debt_ui() -> void:
	var debt: Dictionary = NetworkManager.pending_debt
	if not NetworkManager.local_can_move_action(5) or debt.is_empty():
		building_panel.hide()
		debt_ui_revision = -1
		return
	if debt_ui_revision == NetworkManager.action_revision:
		return
	var player: PlayerData = player_manager.get_player(int(debt["debtor"]))
	var owner: PlayerData = player_manager.get_player(int(debt["creditor"]))
	if player == null:
		return
	debt_ui_revision = NetworkManager.action_revision
	building_panel.show_debt(player, int(debt["amount"]), str(debt["reason"]), owner.player_name if owner != null else "Ngân hàng")

func _host_sale(seat: int, ids: Array[int]) -> void:
	var debt: Dictionary = NetworkManager.pending_debt
	if not NetworkManager.is_host or NetworkManager.move_phase != 5 or debt.is_empty() or int(debt["debtor"]) != seat:
		return
	var proceeds: int = property_manager.liquidate_properties(seat, ids)
	print_verbose("[Debt] Sale seat ", seat, " | Proceeds ", proceeds)
	_continue_online_debt()

func _continue_online_debt() -> void:
	if not NetworkManager.is_host or NetworkManager.move_phase != 5:
		return
	var debt: Dictionary = NetworkManager.pending_debt.duplicate(true)
	if debt.is_empty():
		return
	var seat: int = int(debt["debtor"])
	var player: PlayerData = player_manager.get_player(seat)
	var due: int = int(debt["amount"])
	property_manager.debt_player_id = seat
	property_manager.debt_amount = due
	if not player.can_afford(due) and not property_manager.get_liquidatable_tiles(seat).is_empty():
		turn_manager.set_message("Thiếu tiền: cần thanh lý tài sản")
		_refresh_online_debt_ui()
		_send_match_snapshot()
		return
	var owner: PlayerData = player_manager.get_player(int(debt["creditor"]))
	if player.money<due and City.spend(seat,"rescue"): player.add_money(300)
	var paid: int = mini(maxi(0, player.money), due)
	if paid > 0:
		player.remove_money(paid)
		if not str(debt["stat_key"]).is_empty():
			player.record_stat(str(debt["stat_key"]), paid)
		if owner != null:
			owner.add_money(paid)
			_show_transfer(player.player_id, owner.player_id, paid)
			owner.record_stat("rent_received", paid)
			if City.has(owner.player_id,"magnet"): owner.add_money(30)
			journal.rent(self,player.player_id,owner.player_id,paid)
	var inflated: int = property_effects.consume_inflation(seat, int(debt["base"]))
	if str(debt["stat_key"]) == "rent_paid":
		property_effects.consume_coupon(seat, inflated)
	property_manager.debt_player_id = -1
	property_manager.debt_amount = 0
	NetworkManager.pending_debt.clear()
	NetworkManager.action_revision += 1
	if paid < due:
		player.is_bankrupt = true
		player.is_in_jail = false
		player.jail_turns = 0
		player.jail_free_cards = 0
		player.stats["bankruptcy_round"] = turn_manager.round_number
		player.stats["bankruptcy_turn"] = turn_manager.turn_number
		property_effects.rent_coupons.erase(seat)
		property_effects.inflation.erase(seat)
		City.forget(seat)
		property_manager.release_player_properties(seat)
		NetworkManager.bankrupt_seats.append(seat)
		player.data_changed.emit()
		NetworkManager.move_phase = 6 if NetworkManager.bankrupt_seats.size() >= player_manager.get_player_count() - 1 else 2
		turn_manager.set_message("%s phá sản: đã trả $%d/%d" % [player.player_name, paid, due])
	else:
		NetworkManager.move_phase = 0 if NetworkManager.purchase_again else 2
		turn_manager.set_message("%s: Đã thanh toán $%d" % [str(debt["reason"]), paid])
		if debt.has("resume") and not debt["resume"].is_empty():
			NetworkManager.move_phase = 8
			player_manager.release_player_from_jail(seat)
			_refresh_online_debt_ui()
			var resume: Dictionary = debt["resume"]
			_online_travel.call_deferred(player, int(resume["d1"]), int(resume["d2"]), int(resume["steps"]), false)
			return
	print_verbose("[Debt] Paid ", paid, "/", due, " | Bankrupt ", player.is_bankrupt)
	if NetworkManager.move_phase == 6:
		_host_finish_online("team" if Rules.mode==Rules.Mode.TEAMS else "survival")
	else:
		turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL if NetworkManager.move_phase == 0 else TurnManager.TurnState.WAITING_END_TURN)
	_refresh_online_debt_ui()
	update_tile_info()
	update_turn_interface()
	_send_match_snapshot()
	if player.is_bankrupt and NetworkManager.move_phase != 6:
		NetworkManager.advance_solvent_turn.call_deferred()


func _online_finish(message: String, force_end: bool = false) -> void:
	if property_manager.get_station_winner() >= 0:
		_host_finish_online("station_monopoly")
		return
	NetworkManager.pending_target.clear()
	NetworkManager.move_phase = 0 if NetworkManager.purchase_again and not force_end else 2
	NetworkManager.action_revision += 1
	turn_manager.set_message(message)
	turn_manager.set_state(TurnManager.TurnState.WAITING_ROLL if NetworkManager.move_phase == 0 else TurnManager.TurnState.WAITING_END_TURN)
	_refresh_online_card_ui()
	_refresh_online_target_ui()
	update_tile_info()
	update_turn_interface()
	_send_match_snapshot()

func _online_bank_debt(player: PlayerData, base: int, reason: String, stat_key: String = "", resume: Dictionary = {}) -> void:
	if base <= 0:
		_online_finish(reason)
		return
	NetworkManager.pending_debt = {"debtor": player.player_id, "creditor": -1, "amount": property_effects.preview_fee(player.player_id, base), "base": base, "reason": reason, "stat_key": stat_key, "resume": resume}
	NetworkManager.move_phase = 5
	NetworkManager.action_revision += 1
	turn_manager.set_state(TurnManager.TurnState.RESOLVING_TILE)
	_continue_online_debt()

func _online_resolve_special(player: PlayerData) -> void:
	var tile: Dictionary = BoardDataManager.get_tile(player.tile_position)
	var kind: String = str(tile.get("type", ""))
	match kind:
		"tax":
			var tax: Dictionary = special_tile_manager.assess_board_tax(player.tile_position, player)
			_online_bank_debt(player, int(tax.get("amount", 0)), special_tile_manager.board_tax_reason(tax), "tax_paid")
		"jail":
			_online_finish("Thăm tù miễn phí")
		"go_to_jail":
			player_manager.send_player_to_jail(player.player_id)
			NetworkManager.doubles_count = 0
			_online_finish("Đã bị đưa vào tù", true)
		"festival":
			if not Rules.active.festival:
				_online_finish("Lễ hội đã tắt · Nghỉ một lát")
			elif not player.can_afford(FESTIVAL_FEE):
				_online_finish("Không đủ tiền tổ chức lễ hội")
			else:
				_online_begin_target(player, "festival", "Tổ chức lễ hội ($50)", true)
		"chance", "fortune":
			if online_card_depth >= 16:
				_online_finish("Giới hạn chuỗi thẻ")
				return
			online_card_depth += 1
			var card: Dictionary = card_manager.draw_card(kind)
			if card.is_empty():
				_online_finish("Không thể rút thẻ")
				return
			player.record_stat("fortune_cards" if kind == "fortune" else "chance_cards")
			NetworkManager.pending_card = {"deck": kind, "card": card}
			NetworkManager.move_phase = 7
			NetworkManager.action_revision += 1
			turn_manager.set_message("Chờ xác nhận: " + str(card.get("title", "")))
			_refresh_online_card_ui()
			update_turn_interface()
			_send_match_snapshot()
		_:
			_online_finish("Đã đến " + str(tile.get("name", "")))

func _refresh_online_card_ui() -> void:
	if NetworkManager.move_phase != 7 or NetworkManager.pending_card.is_empty():
		card_panel.hide()
		card_ui_revision = -1
		return
	if card_ui_revision == NetworkManager.action_revision:
		return
	card_ui_revision = NetworkManager.action_revision
	AudioManager.play_sfx("ph_chance" if NetworkManager.pending_card["deck"]=="chance" else "ph_fortune")
	card_panel.show_card(str(NetworkManager.pending_card["deck"]), NetworkManager.pending_card["card"])
	card_panel.enable_choice(NetworkManager.local_can_move_action(7))

func _host_special_choice(seat: int, choice: int) -> void:
	var player: PlayerData = player_manager.get_player(seat)
	if choice in [0, 1]:
		if not player.is_in_jail:
			return
		var ok: bool = special_tile_manager.pay_jail_fine(seat) if choice == 0 else special_tile_manager.use_jail_card(seat)
		if ok:
			NetworkManager.action_revision += 1
			turn_manager.set_message("Đã ra tù - Hãy tung xúc xắc")
		update_turn_interface()
		_send_match_snapshot()
		return
	if NetworkManager.pending_card.is_empty():
		return
	var card: Dictionary = NetworkManager.pending_card["card"].duplicate(true)
	NetworkManager.pending_card.clear()
	NetworkManager.move_phase = 8
	NetworkManager.action_revision += 1
	_refresh_online_card_ui()
	var action: String = str(card.get("action", ""))
	var index:=choice-2
	if action in Market.ROUTES:
		var dest:=Market.destination(self,player,action,index)
		if dest<0:
			_online_finish("Không còn đất trống để bay đến")
			return
		player.set_tile_position(dest)
		player_manager.refresh_token_positions()
		if action=="rewind":
			_online_finish("Đã quay về ô trước khi tung")
			return
		await _online_travel(player,0,0,0,NetworkManager.purchase_again,false)
		return
	if action=="violation":
		_online_bank_debt(player,Market.fine(self,player),"Sai phạm xây dựng")
		return
	var note:=Market.resolve(self,player,action,index)
	if note.is_empty(): note=property_effects.instant_card(seat,action)
	if not note.is_empty():
		_online_finish(note)
		return
	if action == "inflation":
		_online_finish(property_effects.grant_inflation(seat))
		return
	if action == "rent_coupon":
		_online_finish(property_effects.grant_coupon(seat))
		return
	if action == "tourism_grant":
		_online_finish(property_effects.tourism_grant(seat))
		return
	if action == "visit_festival":
		var destination: int = property_effects.festival_destination(seat)
		if destination < 0:
			_online_finish("Không có lễ hội phù hợp")
			return
		await _online_travel(player, 0, 0, posmod(destination - player.tile_position, 40), NetworkManager.purchase_again, false)
		return
	if action in ["teleport","freeze","power_outage", "protect_property", "earthquake", "gift_property", "festival", "emergency_repair", "crew", "building_grant", "storm", "cancel_festival"]:
		_online_begin_target(player, action, str(card.get("title", action)))
		return
	if action not in ["receive_money", "pay_money", "move_to", "move_relative", "go_to_jail", "get_out_of_jail", "repair"]:
		_online_finish("Hành động thẻ không được hỗ trợ")
		return
	var result: Dictionary = special_tile_manager.resolve_card(seat, card)
	match str(result.get("type", "none")):
		"payment":
			_online_bank_debt(player, int(result.get("amount", 0)), str(card.get("title", "Phí thẻ")))
		"jail":
			NetworkManager.doubles_count = 0
			_online_finish("Rút thẻ đi tù", true)
		"move_to", "move_relative":
			var steps: int = posmod(int(result.get("target", 0)) - player.tile_position, 40) if result["type"] == "move_to" else int(result.get("steps", 0))
			await _online_travel(player, 0, 0, steps, NetworkManager.purchase_again, bool(result.get("collect_go", steps > 0)))
		_:
			_online_finish(str(result.get("message", "Đã xử lý thẻ")))


func _online_begin_target(player: PlayerData, action: String, title: String, paid_festival: bool = false) -> void:
	var ids: Array[int] = property_effects.targets(player.player_id, action)
	if ids.is_empty():
		_online_finish("Không có tài sản phù hợp")
		return
	NetworkManager.pending_target = {"action": action, "title": title, "ids": ids, "paid": paid_festival, "stage": 0, "tile": -1}
	_online_publish_target()

func _online_publish_target() -> void:
	NetworkManager.move_phase = 9
	NetworkManager.action_revision += 1
	turn_manager.set_state(TurnManager.TurnState.RESOLVING_TILE)
	turn_manager.set_message("Chờ lựa chọn mục tiêu: " + str(NetworkManager.pending_target["title"]))
	_refresh_online_target_ui()
	update_turn_interface()
	_send_match_snapshot()

func _refresh_online_target_ui() -> void:
	if NetworkManager.move_phase != 9 or NetworkManager.pending_target.is_empty() or not NetworkManager.local_can_move_action(9):
		property_target_panel.hide()
		property_target_panel.pending = false
		target_ui_revision = -1
		return
	if target_ui_revision == NetworkManager.action_revision:
		return
	target_ui_revision = NetworkManager.action_revision
	var task: Dictionary = NetworkManager.pending_target
	var ids: Array[int] = []
	ids.assign(task["ids"])
	if int(task["stage"]) == 1:
		property_target_panel.open_recipients(ids, player_manager)
	else:
		property_target_panel.open_targets(str(task["title"]), ids, property_manager, player_manager, bool(task["paid"]))

func _host_target_choice(seat: int, choice: int) -> void:
	if not NetworkManager.is_host or NetworkManager.move_phase != 9 or NetworkManager.pending_target.is_empty():
		return
	var task: Dictionary = NetworkManager.pending_target
	var action: String = str(task["action"])
	var player: PlayerData = player_manager.get_player(seat)
	if player == null or player.is_bankrupt:
		return
	if bool(task["paid"]) and choice == -1 and int(task["stage"]) == 0:
		_online_finish("Không tổ chức lễ hội")
		return
	var valid_tiles: Array[int] = property_effects.targets(seat, action)
	if valid_tiles.is_empty():
		_online_finish("Không có tài sản phù hợp")
		return
	if int(task["stage"]) == 1:
		var recipients: Array[int] = property_effects.recipients(seat)
		if recipients.is_empty():
			_online_finish("Không có người nhận phù hợp")
			return
		if not valid_tiles.has(int(task["tile"])):
			task["stage"] = 0
			task["ids"] = valid_tiles
			_online_publish_target()
			return
		if not recipients.has(choice) or not task["ids"].has(choice):
			print_verbose("[Target] DENY recipient ", choice)
			task["ids"] = recipients
			_online_publish_target()
			return
		_online_finish(property_effects.apply_card(seat, action, int(task["tile"]), choice))
		return
	if not valid_tiles.has(choice) or not task["ids"].has(choice):
		print_verbose("[Target] DENY tile ", choice)
		task["ids"] = valid_tiles
		_online_publish_target()
		return
	if action=="teleport":
		NetworkManager.pending_target.clear()
		_refresh_online_target_ui()
		player.set_tile_position(choice)
		await _online_travel(player,0,0,0,NetworkManager.purchase_again,false)
		return
	if action == "gift_property":
		var recipients: Array[int] = property_effects.recipients(seat)
		if recipients.is_empty():
			_online_finish("Không có người nhận phù hợp")
			return
		task["tile"] = choice
		task["stage"] = 1
		task["ids"] = recipients
		_online_publish_target()
		return
	if bool(task["paid"]) and not player.remove_money(FESTIVAL_FEE):
		_online_finish("Không đủ tiền tổ chức lễ hội")
		return
	var message: String = property_effects.apply_card(seat, action, choice)
	print_verbose("[Target] Seat ", seat, " | ", action, " | Tile ", choice)
	_online_finish(message)


func _return_to_menu() -> void:
	if NetworkManager.match_started or not is_inside_tree():
		return
	var tree := get_tree()
	var error := tree.change_scene_to_file("res://scenes/ui/main_menu.tscn")
	if error == OK:
		if tree.has_meta("offline_setup"):
			tree.remove_meta("offline_setup")
	else:
		push_error("Return to menu failed: " + str(error))


var visual_preview: bool = false
var visual_preview_seeded: bool = false

func _debug_visual_preview(key: int) -> void:
	if not OS.is_debug_build() or NetworkManager.match_started or NetworkManager.is_connected or visual_preview:
		return
	if is_moving or not turn_manager.can_roll() or building_panel.visible or property_target_panel.visible or card_panel.visible or property_panel.visible or upgrade_panel.visible or jail_panel.visible or pause_menu.visible:
		return
	var player: PlayerData = player_manager.get_active_player()
	if not visual_preview_seeded:
		for tile_id in [1, 3, 6, 8]:
			if property_manager.get_owner_id(tile_id) == -1:
				property_manager.property_owners[tile_id] = player.player_id
				player.add_property(tile_id)
				building_manager.building_levels[tile_id] = 1
				building_manager.update_building_model(tile_id)
				property_manager.update_ownership_marker(tile_id)
				property_manager.ownership_changed.emit(tile_id)
		visual_preview_seeded = true
	visual_preview = true
	turn_manager.game_started = false
	if key == KEY_F6:
		var ids: Array[int] = property_manager.get_liquidatable_tiles(player.player_id)
		var total: int = 0
		for tile_id in ids:
			total += property_manager.get_liquidation_value(tile_id)
		if total > 0:
			var debt: int = player.money + maxi(1, floori(total / 2.0))
			var paid: bool = await settle_debt(player, debt, "TEST - Thanh lý tài sản")
			turn_manager.set_message("TEST: Đã trả nợ" if paid else "TEST: Phá sản")
	elif key == KEY_F7:
		while visual_preview:
			await resolve_festival_square(player)
			await get_tree().create_timer(1.5).timeout
			if not player.can_afford(FESTIVAL_FEE) or property_effects.targets(player.player_id, "festival").is_empty():
				break
	else:
		var opponent: PlayerData = player_manager.get_player((player.player_id + 1) % player_manager.get_player_count())
		for tile_id in [11, 13, 14]:
			if property_manager.get_owner_id(tile_id) == -1:
				property_manager.property_owners[tile_id] = opponent.player_id
				opponent.add_property(tile_id)
				building_manager.building_levels[tile_id] = 2
				building_manager.update_building_model(tile_id)
				property_manager.update_ownership_marker(tile_id)
				property_manager.ownership_changed.emit(tile_id)
		var actions: Dictionary = {KEY_F9: "storm", KEY_F10: "earthquake", KEY_F11: "protect_property", KEY_F12: "power_outage"}
		var titles: Dictionary = {KEY_F9: "Mưa bão", KEY_F10: "Động đất", KEY_F11: "Bảo vệ tài sản", KEY_F12: "Mất điện"}
		var action: String = str(actions[key])
		var ids: Array[int] = property_effects.targets(player.player_id, action)
		if not ids.is_empty():
			property_target_panel.open_targets(str(titles[key]), ids, property_manager, player_manager)
			var chosen: int = await property_target_panel.target_selected
			turn_manager.set_message(property_effects.apply_card(player.player_id, action, chosen))
			update_tile_info()
		else:
			turn_manager.set_message("TEST: Không có tài sản phù hợp")
	# Keep the test isolated until ESC reloads the scene.

func is_room_chat_open() -> bool:
	return is_instance_valid(room_social) and room_social.visible

func _toggle_room_chat() -> void:
	if is_room_chat_open():
		_close_room_chat()
		return
	if not NetworkManager.match_started or not NetworkManager.local_registered() or NetworkManager.recovery_blocks_gameplay() or is_opening_draw():
		return
	if not is_instance_valid(room_social):
		room_social = RoomSocialPanel.new()
		room_social.name = "RoomSocialPanel"
		$UI.add_child(room_social)
		room_social.closed.connect(_close_room_chat)
	room_social.show()

func _close_room_chat() -> void:
	if is_instance_valid(room_social):
		room_social.hide()

func _input(event: InputEvent) -> void:
	if is_instance_valid(connection_view) and connection_view.visible:
		if event.is_action_pressed("ui_cancel"):
			connection_view.close()
			get_viewport().set_input_as_handled()
		return
	if NetworkManager.match_started and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_N and not is_room_chat_open() and not pause_menu.visible and not get_viewport().gui_get_focus_owner() is LineEdit:
		_open_network_panel()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(player_hud) and player_hud.reactions.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and KEY_SPACE in [event.keycode,event.physical_keycode]:
		if is_instance_valid(player_hud) and player_hud.dice_pending and player_hud.dice_view.is_visible_in_tree() and not is_room_chat_open() and not get_tree().paused:
			get_viewport().set_input_as_handled()
			player_hud.skip_dice()
			return
	if is_room_chat_open() and event.is_action_pressed("ui_cancel"):
		_close_room_chat()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if is_instance_valid(pause_menu) and (is_instance_valid(pause_menu.settings) or pause_menu.leave_dialog.visible):
			pause_menu.back()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_F6, KEY_F7, KEY_F9, KEY_F10, KEY_F11, KEY_F12]:
		if OS.has_feature("editor") and OS.is_debug_build() and not NetworkManager.match_started and not NetworkManager.is_connected:
			_debug_visual_preview(event.physical_keycode)
			get_viewport().set_input_as_handled()
			return
	if visual_preview:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			get_tree().call_deferred("reload_current_scene")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if is_instance_valid(pause_menu):
			_toggle_pause_menu()
			get_viewport().set_input_as_handled()

func _toggle_pause_menu() -> void:
	if is_opening_draw(): return
	if not is_instance_valid(pause_menu): return
	if pause_menu.visible:
		pause_menu.back()
		return
	if turn_manager.current_state == TurnManager.TurnState.GAME_OVER: return
	$UI.move_child(pause_menu, $UI.get_child_count() - 1)
	if not NetworkManager.match_started:
		turn_manager.update_clock()
		paused_picture = _board_picture()
	pause_menu.show()
	get_tree().set_meta("local_menu_open", true)

func _close_pause_menu() -> void:
	if not is_instance_valid(pause_menu): return
	if is_instance_valid(pause_menu.browser): pause_menu.browser.close()
	if is_instance_valid(pause_menu.settings): pause_menu.settings.queue_free()
	pause_menu.close_leave_confirmation(false)
	var was_visible: bool = pause_menu.visible
	pause_menu.hide()
	get_tree().remove_meta("local_menu_open")
	if was_visible and not NetworkManager.match_started:
		turn_manager.last_tick_ms = Time.get_ticks_msec()
		auto_action_deadline = 0
		auto_end_deadline = 0

func _reload_camera_settings() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(camera) and camera.has_method("reload_settings"):
		camera.call("reload_settings")

func _leave_from_pause() -> void:
	_close_pause_menu()
	if NetworkManager.match_started:
		NetworkManager.leave_match()
	else:
		_return_to_menu()

func _exit_tree() -> void:
	BoardDataManager.select_city(0)
	City.restore()
	Rules.active = Rules.BASE.duplicate()
	Rules.mode = 0
	AudioManager.stop_all_sfx()
	if get_tree() != null and get_tree().has_meta("local_menu_open"):
		get_tree().remove_meta("local_menu_open")


# Only the presentation is local. The network timeline always uses DICE_ANIMATION_TIME.
func _play_dice_animation(d1: int, d2: int) -> void:
	$Camera3D.release_token()
	dice_label.text = "Đang tung xúc xắc…"
	player_hud.animate_dice(d1,d2,Dice.SECONDS[Dice.preference()])

func _finish_dice_animation() -> void:
	player_hud.skip_dice()


func _show_roll_destination(from_tile: int, steps: int) -> void:
	_clear_roll_destination()
	if steps <= 0:
		return
	var tile_id := posmod(from_tile + steps, 40)
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	if tile.is_empty():
		return
	var title := str(tile.get("name", "Ô %d" % tile_id))
	var message := "Đích đến: %s" % title
	roll_destination_outline = board.add_tile_outline(tile_id, "RollDestination", UITheme.NIGHT_MINT, 0.11)
	turn_manager.set_message(message)
	if is_instance_valid(gameplay_feedback):
		gameplay_feedback.notice(message, Color("#8EEED1"))


func _mark_landed_tile(tile_id: int) -> void:
	if tile_id < 0 or tile_id >= board.tile_positions.size():
		return
	if is_instance_valid(landed_tile_outline):
		landed_tile_outline.hide()
		landed_tile_outline.queue_free()
	var marker: Node3D = board.add_tile_outline(tile_id, "LandedTile", UITheme.NIGHT_MINT, 0.07)
	landed_tile_outline = marker
	var lifetime := marker.create_tween()
	lifetime.tween_interval(2.0)
	lifetime.tween_callback(marker.queue_free)


func _clear_roll_destination() -> void:
	if is_instance_valid(roll_destination_outline):
		roll_destination_outline.queue_free()
	roll_destination_outline = null


func _collect_pending_online_start_reward(seat: int) -> void:
	if online_start_reward_seat != seat:
		return
	online_start_reward_seat = -1
	if NetworkManager.is_host:
		_collect_start_reward(seat)
	elif is_instance_valid(gameplay_feedback):
		# Clients present the approved amount at their local tile-zero step,
		# but do not predict or mutate any authoritative money/stat values.
		online_start_visual_amount = City.salary(player_manager.go_salary,seat)
		gameplay_feedback.start_reward_popup(seat, online_start_visual_amount)


func _collect_start_reward(seat: int) -> void:
	var player: PlayerData = player_manager.get_player(seat)
	if player == null:
		return
	var before: int = player.money
	player_manager.reward_pass_go(seat)
	var gain: int = player.money - before
	if gain > 0 and is_instance_valid(gameplay_feedback):
		gameplay_feedback.start_reward_popup(seat, gain, player.money)


# Cosmetic only: logical tile coordinates remain unchanged.
func _begin_tile_press(tile_id: int, moving_token: Node3D) -> void:
	_reset_tile_press()
	pressed_tile = tile_id
	var nodes: Array = [board.get_node_or_null("Tile_%02d" % tile_id), building_manager.building_models.get(tile_id), property_manager.ownership_markers.get(tile_id), property_effects.markers.get(tile_id), moving_token]
	for i in range(player_manager.players.size()):
		if player_manager.players[i].tile_position == tile_id:
			nodes.append(player_manager.tokens[i])
	for node in nodes:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			pressed_nodes[node] = node.position

func _animate_tile_press(progress: float) -> void:
	var depth: float = sin(clampf(progress, 0.0, 1.0) * PI) * TILE_PRESS_DEPTH
	for node in pressed_nodes:
		if is_instance_valid(node):
			node.position = pressed_nodes[node] - Vector3.UP * depth

func _reset_tile_press() -> void:
	for node in pressed_nodes:
		if is_instance_valid(node):
			node.position = pressed_nodes[node]
	pressed_nodes.clear()
	pressed_tile = -1
