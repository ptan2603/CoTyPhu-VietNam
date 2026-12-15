
extends PanelContainer

@onready var player_manager = \
	$"../../PlayerManager"
	

@onready var turn_manager: TurnManager = \
	$"../../TurnManager"

var players_list: Control
var title_label: Label

var end_turn_button: Button
var latency_labels: Dictionary = {}
var displayed_state: Array = []
var refresh_pending: bool = false


func _ready() -> void:
	setup_layout()
	create_interface()
	NetworkManager.latency_changed.connect(_refresh_latency)

	player_manager.players_updated.connect(
		_schedule_refresh
	)

	turn_manager.state_changed.connect(
		_on_turn_state_changed
	)

	refresh_players()

	update_end_turn_button()



func setup_layout() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())

func create_interface() -> void:
	players_list = Control.new()
	players_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(players_list)
	players_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_turn_button = Button.new()
	end_turn_button.hide()
	add_child(end_turn_button)

func _schedule_refresh() -> void:
	if refresh_pending:
		return
	refresh_pending = true
	refresh_players.call_deferred()

func refresh_players() -> void:
	refresh_pending = false
	if not is_inside_tree():
		return
	var state: Array = [player_manager.active_player_index, NetworkManager.match_started, NetworkManager.is_connected]
	for i in range(player_manager.get_player_count()):
		var data: PlayerData = player_manager.get_player(i)
		state.append([data.player_id, data.player_name, data.money, data.get_property_count(), data.is_bankrupt, data.is_in_jail, data.player_color, NetworkManager.seat_peer_id(i) if NetworkManager.match_started else -1])
	if state == displayed_state:
		return
	displayed_state = state
	latency_labels.clear()
	for child in players_list.get_children():
		players_list.remove_child(child)
		child.queue_free()
	for i in range(player_manager.get_player_count()):
		create_player_card(player_manager.get_player(i))

func create_player_card(
	data: PlayerData
) -> void:

	var is_active: bool = (
		data.player_id ==
		player_manager.active_player_index
	)

	var panel := PanelContainer.new()

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#203731")

	style.set_corner_radius_all(9)
	style.set_border_width_all(1)
	style.border_color = Color("#A18D59")

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	if data.is_bankrupt:
		style.bg_color = Color("#454B50")
	elif is_active:
		style.bg_color = Color("#31584B")

		style.set_border_width_all(2)

		style.border_color = data.player_color

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	players_list.add_child(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var anchors := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0.5), Vector2(1, 0.5)]
	var anchor: Vector2 = anchors[data.player_id % 6]
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = 18.0 if anchor.x == 0 else -338.0
	panel.offset_right = panel.offset_left + 320.0
	panel.offset_top = 18.0 if anchor.y == 0 else (-245.0 if anchor.y == 1 else -80.0)
	panel.offset_bottom = panel.offset_top + 160.0

	var content := VBoxContainer.new()
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var avatar := TextureRect.new()
	avatar.texture = load("res://assets/images/avatars/player_%d.png" % (data.player_id + 1)) as Texture2D
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size = Vector2(62, 62)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(avatar)

	var color_rect := ColorRect.new()

	color_rect.color = data.player_color

	color_rect.custom_minimum_size = \
		Vector2(12, 12)

	color_rect.size_flags_vertical = \
		Control.SIZE_SHRINK_CENTER

	header.add_child(color_rect)

	var name_label := Label.new()

	name_label.text = data.player_name

	if data.is_bankrupt:
		name_label.text += " (Phá sản)"
	elif data.is_in_jail:
		name_label.text += " (Trong tù)"
	if is_active:
		name_label.text += " *"

	name_label.add_theme_font_size_override(
		"font_size", 23
	)

	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(name_label)

	var money_label := Label.new()

	money_label.text = "$%d" % data.money

	money_label.add_theme_font_size_override(
		"font_size", 34
	)

	money_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(money_label)

	var property_label := Label.new()

	property_label.text = "Tài sản: %d" % data.get_property_count()

	property_label.add_theme_font_size_override(
		"font_size", 19
	)

	var footer := HBoxContainer.new()
	content.add_child(footer)
	property_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(property_label)
	if NetworkManager.match_started and NetworkManager.is_connected:
		var ping := Label.new()
		ping.add_theme_font_size_override("font_size", 19)
		footer.add_child(ping)
		var id := NetworkManager.seat_peer_id(data.player_id)
		latency_labels[id] = ping
		NetworkManager.update_latency_label(ping, id)
	
func update_end_turn_button() -> void:
	if not is_instance_valid(end_turn_button):
		return

	end_turn_button.disabled = \
		not turn_manager.can_end_turn()


func _on_turn_state_changed(_new_state: int) -> void:
	update_end_turn_button()


func _refresh_latency() -> void:
	for id in latency_labels:
		var label: Label = latency_labels[id]
		if is_instance_valid(label):
			NetworkManager.update_latency_label(label, int(id))
