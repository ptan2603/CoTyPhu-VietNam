
extends PanelContainer

const UI = preload("res://scripts/ui/ui_theme.gd")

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
	players_list.resized.connect(_layout_cards)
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
	_layout_cards()

func _layout_cards() -> void:
	var view := get_viewport_rect().size
	var width := clampf(view.x * 0.225, 216.0, 276.0)
	var margin := 14.0
	for panel in players_list.get_children():
		var id := int(panel.get_meta("seat"))
		var side := float(id % 2)
		var row := floori(id / 2.0)
		var offset_y := maxf(123.0, view.y * 0.235) * row + margin
		panel.anchor_left = side
		panel.anchor_right = side
		panel.offset_left = margin if side == 0.0 else -width - margin
		panel.offset_right = panel.offset_left + width
		panel.offset_top = offset_y
		panel.offset_bottom = offset_y + 108.0

func _text(parent: Container, text: String, font_size: int, tint: Color = UI.NIGHT_TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func create_player_card(data: PlayerData) -> void:
	var is_active: bool = data.player_id == player_manager.active_player_index and not data.is_bankrupt
	var panel := PanelContainer.new()
	panel.name = "Seat%d" % data.player_id
	panel.set_meta("seat", data.player_id)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UI.night_panel(UI.NIGHT_SURFACE, 14, UI.NIGHT_MINT if is_active else Color.TRANSPARENT, 10)
	panel.add_theme_stylebox_override("panel", style)
	players_list.add_child(panel)

	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 3)
	panel.add_child(content)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(header)
	var token := Panel.new()
	token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.custom_minimum_size = Vector2(11, 11)
	token.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	token.add_theme_stylebox_override("panel", UI.night_panel(data.player_color, 6, Color.TRANSPARENT, 0))
	header.add_child(token)
	header.add_child(preload("res://scripts/pho_hoi/catalog.gd").portrait(data.character_id, 28))
	var player_name := _text(header, data.player_name, 21)
	player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var assets := HBoxContainer.new()
	assets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(assets)
	var cash := _text(assets, "$%d" % data.money, 25)
	cash.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cash.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text(assets, "%d tài sản" % data.get_property_count(), 16, UI.NIGHT_MUTED)

	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(footer)
	var caption := "Phá sản" if data.is_bankrupt else ("Đang lượt" if is_active else ("Trong tù" if data.is_in_jail else ""))
	if is_active and data.is_in_jail:
		caption = "Đang lượt · Trong tù"
	var tint := UI.NIGHT_DANGER if data.is_bankrupt or data.is_in_jail else UI.NIGHT_MINT
	var badge := _text(footer, caption, 15, tint)
	badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if NetworkManager.match_started and NetworkManager.is_connected:
		var ping := _text(footer, "", 15, UI.NIGHT_MUTED)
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
