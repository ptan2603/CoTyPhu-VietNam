
extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const RoomSocialPanel = preload("res://scripts/ui/room_social_panel.gd")
const Branding = preload("res://scripts/ui/branding.gd")

@export_file("*.tscn") var game_scene: String = ""
var ready_button: Button
var mode_select: OptionButton
var minutes_input: SpinBox
var money_input: SpinBox
var color_select: OptionButton

var name_input: LineEdit
var address_input: LineEdit

var online_button: Button
var restore_button: Button
var copy_button: Button
var tunnel_label: Label
var notice_label: Label
var invite_panel: PanelContainer
var setup_panel: VBoxContainer
var room_controls: VBoxContainer
var lobby_shell: MarginContainer
var join_button: Button
var leave_button: Button
var room_chat_button: Button
var room_social: Control
var retry_clock: Timer
var back_button: Button
var start_button: Button
var authority_button: Button

var status_label: Label
var player_count_label: Label

var players_list: VBoxContainer
var latency_labels: Dictionary = {}


func _ready() -> void:
	AudioManager.play_music("menu")
	AudioManager.play_sfx("turn_change")
	theme = UI.night()
	NetworkManager.lobby_scene_path = scene_file_path
	NetworkManager.main_scene_path = game_scene if not game_scene.is_empty() else NetworkManager.main_scene_path
	create_interface()
	NetworkManager.tunnel.changed.connect(_refresh_tunnel)
	_refresh_tunnel()
	NetworkManager.latency_changed.connect(_refresh_latency)
	if not NetworkManager.local_player_name.is_empty():
		name_input.text = NetworkManager.local_player_name
		address_input.text = NetworkManager.server_address
	NetworkManager.match_config_changed.connect(refresh_config)

	NetworkManager.players_changed.connect(
		refresh_players
	)

	NetworkManager.status_changed.connect(
		_on_status_changed
	)

	NetworkManager.connection_changed.connect(
		update_buttons
	)

	refresh_players()
	refresh_config()
	update_buttons()

	_on_status_changed(
		NetworkManager.status_message
	)


func _skin(fill: Color, border: Color, padding: int, radius: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


func _caption(parent: Control, value: String, font_size: int = 14, color: Color = UI.MUTED) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, value: String, action: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 38
	button.pressed.connect(action)
	if primary:
		UI.night_action(button)
	parent.add_child(button)
	return button


func _card(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", _skin(UI.NIGHT_SURFACE, Color("#536875"), 13))
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	panel.add_child(content)
	return content


func create_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Branding.add_background(self)

	var shell := MarginContainer.new()
	lobby_shell = shell
	add_child(shell)
	resized.connect(_fit_lobby_shell)
	get_window().size_changed.connect(_fit_lobby_shell)
	_fit_lobby_shell()
	for edge in ["left", "top", "right", "bottom"]:
		shell.add_theme_constant_override("margin_" + edge, 12)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 8)
	shell.add_child(frame)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	frame.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	center.add_child(content)
	var header := _card(content)
	Branding.add_logo(header, 58)
	var title := _caption(header, "PHÒNG CHƠI CÙNG BẠN BÈ", 22, UI.NIGHT_TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var columns := BoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	content.add_child(columns)
	var adapt := func() -> void:
		columns.vertical = scroll.size.x < 760
		content.custom_minimum_size.x = minf(950.0, maxf(300.0, scroll.size.x - 20.0))
	scroll.resized.connect(adapt)
	adapt.call()

	var left := _card(columns)
	var right := _card(columns)
	left.custom_minimum_size.x = 300
	right.custom_minimum_size.x = 280

	_caption(left, "KẾT NỐI", 16, UI.NIGHT_TEXT)
	setup_panel = VBoxContainer.new()
	setup_panel.add_theme_constant_override("separation", 7)
	left.add_child(setup_panel)
	_caption(setup_panel, "Tên người chơi")
	name_input = LineEdit.new()
	name_input.text = "Người chơi"
	name_input.max_length = 24
	name_input.custom_minimum_size.y = 34
	setup_panel.add_child(name_input)
	online_button = _button(setup_panel, "Tạo phòng Online", _on_online_pressed, true)
	if NetworkManager.has_saved_online():
		restore_button = _button(setup_panel, "Mở trận đã lưu", _on_restore_pressed)
	retry_clock = Timer.new()
	retry_clock.wait_time = 0.25
	retry_clock.timeout.connect(_refresh_online_button)
	add_child(retry_clock)
	setup_panel.add_child(HSeparator.new())
	_caption(setup_panel, "Địa chỉ phòng bạn bè")
	address_input = LineEdit.new()
	address_input.placeholder_text = "Dán địa chỉ wss:// của chủ phòng"
	address_input.custom_minimum_size.y = 34
	setup_panel.add_child(address_input)
	address_input.text_submitted.connect(func(_value: String) -> void:
		if not join_button.disabled:
			_on_join_pressed()
	)
	join_button = _button(setup_panel, "Tham gia phòng", _on_join_pressed)
	back_button = _button(setup_panel, "Quay lại", _return_to_menu)

	var invite := _card(left)
	invite_panel = invite.get_parent() as PanelContainer
	_caption(invite, "MỜI BẠN VÀO PHÒNG", 15, UI.NIGHT_TEXT)
	tunnel_label = _caption(invite, "")
	copy_button = _button(invite, "Sao chép địa chỉ mời", _copy_invite, true)
	notice_label = _caption(left, "")

	room_controls = VBoxContainer.new()
	room_controls.add_theme_constant_override("separation", 6)
	left.add_child(room_controls)
	_caption(room_controls, "Chế độ chơi", 14)
	mode_select = OptionButton.new()
	mode_select.add_item("Sinh tồn", 0)
	mode_select.add_item("Giới hạn thời gian", 1)
	mode_select.item_selected.connect(func(_index: int): _config_changed())
	room_controls.add_child(mode_select)
	minutes_input = SpinBox.new()
	minutes_input.min_value = 1
	minutes_input.max_value = 180
	minutes_input.value = 60
	minutes_input.suffix = " phút"
	minutes_input.value_changed.connect(func(_value: float): _config_changed())
	room_controls.add_child(minutes_input)
	var money_row := HBoxContainer.new()
	room_controls.add_child(money_row)
	var money_label := _caption(money_row, "Tiền khởi đầu", 14)
	money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_input = SpinBox.new()
	money_input.min_value = NetworkManager.MIN_STARTING_MONEY
	money_input.max_value = NetworkManager.MAX_STARTING_MONEY
	money_input.step = 1
	money_input.value = NetworkManager.DEFAULT_STARTING_MONEY
	money_input.suffix = " $"
	money_input.value_changed.connect(func(_value: float): _config_changed())
	money_row.add_child(money_input)
	room_chat_button = _button(room_controls, "Chat phòng", _open_room_chat)
	ready_button = _button(room_controls, "Sẵn sàng", NetworkManager.toggle_ready, true)
	start_button = _button(room_controls, "Bắt đầu trận", NetworkManager.request_start_match, true)
	leave_button = _button(room_controls, "Rời phòng", _on_leave_pressed)
	status_label = _caption(left, "", 14, UI.NIGHT_TEXT)
	status_label.hide()
	authority_button = _button(room_controls, "Kiểm tra quyền", NetworkManager.request_authority_test)
	authority_button.hide()

	player_count_label = _caption(right, "", 16, UI.NIGHT_TEXT)
	color_select = OptionButton.new()
	color_select.custom_minimum_size.y = 34
	for index in range(NetworkManager.TOKEN_COLOR_NAMES.size()):
		color_select.add_item(NetworkManager.TOKEN_COLOR_NAMES[index], index)
	color_select.item_selected.connect(_on_color_selected)
	right.add_child(_caption_color_row(color_select))
	players_list = VBoxContainer.new()
	players_list.add_theme_constant_override("separation", 5)
	right.add_child(players_list)


func _fit_lobby_shell() -> void:
	# Offset the project-wide 1920×1080 stretch for this UI only.
	var physical := Vector2(get_window().size).max(Vector2.ONE)
	var ratio := clampf(minf(size.x / physical.x, size.y / physical.y), 1.0, 1.75)
	lobby_shell.scale = Vector2.ONE * ratio
	lobby_shell.size = size / ratio


func _copy_invite() -> void:
	var url: String = NetworkManager.tunnel.address
	if url.is_empty():
		return
	DisplayServer.clipboard_set(url)
	notice_label.text = "Đã sao chép địa chỉ mời."


func _on_join_pressed() -> void:
	var server_url: String = \
		address_input.text.strip_edges()

	if server_url.is_empty():
		_on_status_changed("Hãy dán địa chỉ mời của chủ phòng.")
		return

	NetworkManager.join_game(
		name_input.text,
		server_url
	)


func _on_leave_pressed() -> void:
	NetworkManager.cancel_online_pending()


func _on_status_changed(message: String) -> void:
	status_label.text = message
	status_label.visible = not message.is_empty() and message != "Chưa kết nối"


func update_buttons() -> void:
	var busy: bool = (
		NetworkManager.is_connected
		or NetworkManager.is_connecting
	)

	_refresh_online_button()
	join_button.disabled = busy

	leave_button.disabled = not busy
	setup_panel.visible = not NetworkManager.is_connected
	room_controls.visible = NetworkManager.is_connected
	room_chat_button.visible = NetworkManager.local_registered()
	if not room_chat_button.visible and is_instance_valid(room_social):
		room_social.hide()
	start_button.visible = NetworkManager.is_host
	ready_button.visible = not NetworkManager.is_host
	minutes_input.visible = NetworkManager.match_mode == 1

	name_input.editable = not busy
	address_input.editable = not busy

	start_button.disabled = not NetworkManager.can_start_match() or NetworkManager.tunnel.address.is_empty()
	authority_button.disabled = not NetworkManager.local_registered()
	ready_button.disabled = not NetworkManager.local_registered() or NetworkManager.is_host
	var restoring: bool = not NetworkManager.saved_match.is_empty()
	start_button.text = "Tiếp tục trận đã lưu" if restoring else "Bắt đầu trận"
	mode_select.disabled = not NetworkManager.is_host or restoring
	minutes_input.editable = NetworkManager.is_host and not restoring and NetworkManager.match_mode == 1
	money_input.editable = NetworkManager.is_host and not restoring
	_refresh_color_select()
	var local: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {}) if NetworkManager.is_connected else {}
	ready_button.text = "Hủy sẵn sàng" if bool(local.get("ready", false)) else "Sẵn sàng"


func refresh_players() -> void:
	latency_labels.clear()
	for child in players_list.get_children():
		players_list.remove_child(child)
		child.queue_free()

	var count: int = \
		NetworkManager.get_player_count()

	player_count_label.text = \
		"PHÒNG CHỜ (%d/6)" % count
	if not NetworkManager.saved_match.is_empty():
		player_count_label.text = "NHÓM CŨ (%d/%d)" % [count, NetworkManager.saved_match["roster"].size()]

	var player_ids: Array = \
		NetworkManager.players.keys()

	player_ids.sort()

	for peer_id in player_ids:
		var data: Dictionary = \
			NetworkManager.players[peer_id]

		create_player_row(
			int(peer_id),
			str(data.get("name", "Người chơi")),
			bool(data.get("is_host", false)),
			bool(data.get("ready", false)),
			int(data.get("color_index", -1))
		)

	for i in range(6 - count):
		create_empty_row()
	update_buttons()


func create_player_row(
	peer_id: int,
	player_name: String,
	player_is_host: bool,
	player_ready: bool,
	color_index: int = -1
) -> void:

	var panel := PanelContainer.new()

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#1C3C31")
	style.set_corner_radius_all(6)

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	players_list.add_child(panel)

	var row := HBoxContainer.new()

	panel.add_child(row)
	if color_index >= 0 and color_index < NetworkManager.TOKEN_COLORS.size():
		var chip := ColorRect.new()
		chip.color = NetworkManager.TOKEN_COLORS[color_index]
		chip.custom_minimum_size = Vector2(14, 14)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.tooltip_text = NetworkManager.TOKEN_COLOR_NAMES[color_index]
		row.add_child(chip)

	var name_label := Label.new()

	name_label.text = player_name
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size.x = 46
	name_label.tooltip_text = player_name

	name_label.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	row.add_child(name_label)

	var role_label := Label.new()

	if player_is_host:
		role_label.text = "Chủ phòng"
	else:
		role_label.text = "Sẵn sàng" if player_ready else "Đang chờ"

	role_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	row.add_child(role_label)
	var ping := Label.new()
	ping.custom_minimum_size.x = 65
	ping.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(ping)
	latency_labels[peer_id] = ping
	NetworkManager.update_latency_label(ping, peer_id)


func create_empty_row() -> void:
	var label := Label.new()

	label.text = "•  Ghế trống"

	label.custom_minimum_size.y = 34

	label.add_theme_color_override(
		"font_color",
		Color("#9AB2A2")
	)

	players_list.add_child(label)


func _caption_color_row(option: OptionButton) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := _caption(row, "Màu quân cờ", 14)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)
	return row


func _refresh_color_select() -> void:
	var registered: bool = NetworkManager.local_registered()
	var peer_id: int = multiplayer.get_unique_id() if registered else -1
	var data: Dictionary = NetworkManager.players.get(peer_id, {})
	color_select.selected = int(data.get("color_index", -1))
	color_select.disabled = not registered or NetworkManager.lobby_config_locked
	for index in range(color_select.item_count):
		color_select.set_item_disabled(index, NetworkManager.color_is_taken(index, peer_id))


func _on_color_selected(index: int) -> void:
	NetworkManager.select_token_color(index)
	# Keep the current color visible until the server confirms the request.
	_refresh_color_select()


func _config_changed() -> void:
	NetworkManager.set_match_config(mode_select.get_selected_id(), int(minutes_input.value), int(money_input.value))

func refresh_config() -> void:
	mode_select.select(NetworkManager.match_mode)
	minutes_input.set_value_no_signal(NetworkManager.match_minutes)
	money_input.set_value_no_signal(NetworkManager.match_starting_money)
	update_buttons()


func _open_room_chat() -> void:
	if not NetworkManager.local_registered():
		return
	if not is_instance_valid(room_social):
		room_social = RoomSocialPanel.new()
		room_social.name = "RoomSocialPanel"
		add_child(room_social)
		room_social.closed.connect(_close_room_chat)
	room_social.show()

func _close_room_chat() -> void:
	if is_instance_valid(room_social):
		room_social.hide()
	if room_chat_button.is_visible_in_tree():
		room_chat_button.grab_focus()

func _input(event: InputEvent) -> void:
	if is_instance_valid(room_social) and room_social.visible and event.is_action_pressed("ui_cancel"):
		_close_room_chat()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _return_to_menu() -> void:
	if NetworkManager.match_started:
		return
	NetworkManager.disconnect_game()
	var error := get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	if error != OK:
		push_error("Cannot load Main Menu: " + str(error))


func _refresh_latency() -> void:
	for id in latency_labels:
		var label: Label = latency_labels[id]
		if is_instance_valid(label):
			NetworkManager.update_latency_label(label, int(id))

func _refresh_online_button() -> void:
	var remaining: int = NetworkManager.online_retry_seconds()
	var busy: bool = NetworkManager.is_connected or NetworkManager.is_connecting
	online_button.disabled = busy or OS.get_name() != "Windows" or remaining > 0
	if is_instance_valid(restore_button):
		restore_button.disabled = online_button.disabled
	if remaining > 0:
		online_button.text = "Tạo lại (%d giây)" % remaining
		if retry_clock.is_stopped():
			retry_clock.start()
	else:
		online_button.text = "Tạo lại phòng Online" if NetworkManager.online_retry_available else "Tạo phòng Online"
		retry_clock.stop()


func _on_online_pressed() -> void:
	notice_label.text = ""
	NetworkManager.host_online(name_input.text)


func _on_restore_pressed() -> void:
	notice_label.text = ""
	NetworkManager.host_saved_online(name_input.text)


func _refresh_tunnel() -> void:
	var url: String = NetworkManager.tunnel.address
	var message: String = NetworkManager.tunnel.status
	invite_panel.visible = not message.is_empty() or not url.is_empty()
	copy_button.visible = not url.is_empty()
	copy_button.disabled = url.is_empty()
	tunnel_label.text = (message if url.is_empty() else url)
	if NetworkManager.is_host and url.is_empty():
		leave_button.tooltip_text = "Hủy tạo phòng và tắt Cloudflare do game mở."
	else:
		leave_button.tooltip_text = ""
	tunnel_label.tooltip_text = url
	notice_label.text = "" if url.is_empty() else "Chỉ gửi địa chỉ mời cho người bạn muốn chơi cùng."
	update_buttons()
