
extends Control

@export_file("*.tscn") var game_scene: String = ""
var ready_button: Button
var mode_select: OptionButton
var minutes_input: SpinBox

var name_input: LineEdit
var address_input: LineEdit

var host_button: Button
var join_button: Button
var leave_button: Button
var start_button: Button
var authority_button: Button

var status_label: Label
var player_count_label: Label

var players_list: VBoxContainer


func _ready() -> void:
	AudioManager.play_music("menu")
	theme = preload("res://scripts/ui/ui_theme.gd").build()
	NetworkManager.lobby_scene_path = scene_file_path
	NetworkManager.main_scene_path = game_scene if not game_scene.is_empty() else NetworkManager.main_scene_path
	create_interface()
	if NetworkManager.is_connected:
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


func create_interface() -> void:
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	# Background
	var background := ColorRect.new()

	background.color = Color("#233541")

	background.mouse_filter = \
		Control.MOUSE_FILTER_IGNORE

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	# Scroll de ho tro man hinh nho
	var scroll := ScrollContainer.new()

	add_child(scroll)

	scroll.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	scroll.horizontal_scroll_mode = \
		ScrollContainer.SCROLL_MODE_DISABLED

	# Can giua giao dien
	var center := CenterContainer.new()

	center.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	center.size_flags_vertical = \
		Control.SIZE_EXPAND_FILL

	scroll.add_child(center)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 320

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#192831")
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color("#405360")

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	center.add_child(panel)

	var margin := MarginContainer.new()

	for side in [
		"margin_left",
		"margin_right",
		"margin_top",
		"margin_bottom"
	]:
		margin.add_theme_constant_override(
			side, 16
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation", 10
	)

	margin.add_child(content)

	# Tieu de
	var title := Label.new()

	title.text = "CỜ TỶ PHÚ\nVIỆT NAM"

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size", 30
	)

	title.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(title)

	var subtitle := Label.new()

	subtitle.text = "MULTIPLAYER ONLINE"

	subtitle.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	content.add_child(subtitle)

	content.add_child(HSeparator.new())

	# Ten nguoi choi
	var name_label := Label.new()

	name_label.text = "Tên người chơi"

	content.add_child(name_label)

	name_input = LineEdit.new()

	name_input.text = "Người chơi"

	name_input.max_length = 24

	name_input.custom_minimum_size.y = 40

	content.add_child(name_input)

	# Dia chi may chu
	var address_label := Label.new()

	address_label.text = "Địa chỉ máy chủ"

	content.add_child(address_label)

	address_input = LineEdit.new()

	address_input.text = \
		"ws://127.0.0.1:8081"

	address_input.custom_minimum_size.y = 40

	content.add_child(address_input)

	# Nut Host
	host_button = Button.new()

	host_button.text = "Tạo phòng (Host)"

	host_button.custom_minimum_size.y = 42

	host_button.pressed.connect(
		_on_host_pressed
	)

	content.add_child(host_button)

	# Nut Join
	join_button = Button.new()

	join_button.text = "Tham gia phòng (Join)"

	join_button.custom_minimum_size.y = 42

	join_button.pressed.connect(
		_on_join_pressed
	)

	content.add_child(join_button)

	content.add_child(HSeparator.new())

	# Danh sach nguoi choi
	player_count_label = Label.new()

	player_count_label.add_theme_font_size_override(
		"font_size", 18
	)

	content.add_child(player_count_label)

	players_list = VBoxContainer.new()

	players_list.add_theme_constant_override(
		"separation", 6
	)

	content.add_child(players_list)

	# Nut roi phong
	leave_button = Button.new()

	leave_button.text = "Rời phòng"

	leave_button.custom_minimum_size.y = 38

	leave_button.pressed.connect(
		_on_leave_pressed
	)

	content.add_child(leave_button)

	mode_select = OptionButton.new()
	mode_select.add_item("Sinh tồn", 0)
	mode_select.add_item("Giới hạn thời gian", 1)
	mode_select.item_selected.connect(func(_index: int): _config_changed())
	content.add_child(mode_select)
	minutes_input = SpinBox.new()
	minutes_input.min_value = 1
	minutes_input.max_value = 180
	minutes_input.value = 60
	minutes_input.suffix = " phút"
	minutes_input.value_changed.connect(func(_value: float): _config_changed())
	content.add_child(minutes_input)
	ready_button = Button.new()
	ready_button.text = "Sẵn sàng"
	ready_button.pressed.connect(NetworkManager.toggle_ready)
	content.add_child(ready_button)

	# Start game
	start_button = Button.new()

	start_button.text = "Bắt đầu game"
	start_button.pressed.connect(NetworkManager.request_start_match)

	start_button.custom_minimum_size.y = 42

	start_button.disabled = true

	content.add_child(start_button)

	authority_button = Button.new()
	authority_button.text = "Kiểm tra quyền - Day 15"
	authority_button.pressed.connect(NetworkManager.request_authority_test)
	content.add_child(authority_button)

	# Trang thai ket noi
	status_label = Label.new()

	status_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	status_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(status_label)
	var menu_button := Button.new()
	menu_button.text = "Về menu chính (ngắt kết nối)"
	menu_button.custom_minimum_size.y = 42
	menu_button.pressed.connect(_return_to_menu)
	content.add_child(menu_button)


func _on_host_pressed() -> void:
	NetworkManager.host_game(
		name_input.text
	)


func _on_join_pressed() -> void:
	var server_url: String = \
		address_input.text.strip_edges()

	if server_url.is_empty():
		status_label.text = "Hãy nhập địa chỉ máy chủ"
		return

	NetworkManager.join_game(
		name_input.text,
		server_url
	)


func _on_leave_pressed() -> void:
	NetworkManager.disconnect_game()


func _on_status_changed(message: String) -> void:
	status_label.text = message


func update_buttons() -> void:
	var busy: bool = (
		NetworkManager.is_connected
		or NetworkManager.is_connecting
	)

	host_button.disabled = (
		busy or OS.has_feature("web")
	)

	join_button.disabled = busy

	leave_button.disabled = not busy

	name_input.editable = not busy
	address_input.editable = not busy

	start_button.disabled = not NetworkManager.can_start_match()
	authority_button.disabled = not NetworkManager.local_registered()
	ready_button.disabled = not NetworkManager.local_registered() or NetworkManager.is_host
	mode_select.disabled = not NetworkManager.is_host
	minutes_input.editable = NetworkManager.is_host and NetworkManager.match_mode == 1
	var local: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {}) if NetworkManager.is_connected else {}
	ready_button.text = "Hủy sẵn sàng" if bool(local.get("ready", false)) else "Sẵn sàng"


func refresh_players() -> void:
	for child in players_list.get_children():
		players_list.remove_child(child)
		child.queue_free()

	var count: int = \
		NetworkManager.get_player_count()

	player_count_label.text = \
		"PHÒNG CHỜ (%d/6)" % count

	var player_ids: Array = \
		NetworkManager.players.keys()

	player_ids.sort()

	for peer_id in player_ids:
		var data: Dictionary = \
			NetworkManager.players[peer_id]

		create_player_row(
			str(data.get("name", "Người chơi")),
			bool(data.get("is_host", false)),
			bool(data.get("ready", false))
		)

	for i in range(6 - count):
		create_empty_row()
	update_buttons()


func create_player_row(
	player_name: String,
	player_is_host: bool,
	player_ready: bool
) -> void:

	var panel := PanelContainer.new()

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#263946")
	style.set_corner_radius_all(6)

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	players_list.add_child(panel)

	var row := HBoxContainer.new()

	panel.add_child(row)

	var name_label := Label.new()

	name_label.text = player_name

	name_label.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	row.add_child(name_label)

	var role_label := Label.new()

	if player_is_host:
		role_label.text = "HOST"
	else:
		role_label.text = "READY" if player_ready else "NOT READY"

	role_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	row.add_child(role_label)


func create_empty_row() -> void:
	var label := Label.new()

	label.text = "Đang chờ người chơi..."

	label.custom_minimum_size.y = 34

	label.add_theme_color_override(
		"font_color",
		Color("#71818B")
	)

	players_list.add_child(label)


func _config_changed() -> void:
	NetworkManager.set_match_config(mode_select.get_selected_id(), int(minutes_input.value))

func refresh_config() -> void:
	mode_select.select(NetworkManager.match_mode)
	minutes_input.set_value_no_signal(NetworkManager.match_minutes)
	update_buttons()


func _return_to_menu() -> void:
	if NetworkManager.match_started:
		return
	NetworkManager.disconnect_game()
	var error := get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	if error != OK:
		push_error("Cannot load Main Menu: " + str(error))
