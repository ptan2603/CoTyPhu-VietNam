
extends PanelContainer
const Styles = preload("res://scripts/core/bot_styles.gd")

const Seat = preload("res://scripts/ui/seat_card.gd")

@onready var player_manager = \
	$"../../PlayerManager"
	

@onready var turn_manager: TurnManager = \
	$"../../TurnManager"

var players_list: Control


var end_turn_button: Button
var latency_labels: Dictionary = {}
var displayed_state: Array = []
var refresh_pending: bool = false


func _ready() -> void:
	setup_layout()
	create_interface()
	NetworkManager.latency_changed.connect(_refresh_latency)
	NetworkManager.players_changed.connect(_schedule_refresh)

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
		state.append([data.player_id, data.character_id, data.player_name, data.money, data.get_property_count(), data.is_bankrupt, data.is_in_jail, data.player_color, NetworkManager.seat_peer_id(i) if NetworkManager.match_started else -1])
	if state == displayed_state:
		return
	var previous := displayed_state
	var resized_list := previous.size() != state.size()
	displayed_state = state
	latency_labels.clear()
	while players_list.get_child_count() > player_manager.get_player_count():
		var old := players_list.get_child(-1)
		players_list.remove_child(old)
		old.queue_free()
	var online := NetworkManager.match_started and NetworkManager.is_connected
	for i in range(player_manager.get_player_count()):
		var card: Seat
		if i == players_list.get_child_count():
			card = Seat.new()
			card.name = "Seat%d" % i
			card.set_meta("seat",i)
			players_list.add_child(card)
		else:
			card = players_list.get_child(i)
		var active: bool = i == player_manager.active_player_index
		var changed: bool = resized_list or previous[1] != state[1] or previous[2] != state[2] or previous[i+3] != state[i+3] or (previous[0] == i) != active
		if changed:
			card.present(player_manager.get_player(i),active,online)
			var style:int=player_manager.bot_style(i)
			if not online and style>=0:
				card.name_tag.text+="  ·  "+Styles.title(style)
				var font:=card.name_tag.get_theme_font("font")
				var px:=21
				while px>14 and font.get_string_size(card.name_tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>card.name_tag.size.x: px-=1
				card.name_tag.add_theme_font_size_override("font_size",px)
		if online:
			var peer := NetworkManager.seat_peer_id(i)
			latency_labels[peer] = card.ping
			if changed:
				NetworkManager.update_latency_label(card.ping,peer)
	if resized_list: _layout_cards()

func flash_cash(id: int, amount: int) -> void:
	if id >= 0 and id < players_list.get_child_count() and amount != 0:
		players_list.get_child(id).flash(amount)

func _layout_cards() -> void:
	var view := get_viewport_rect().size
	var k := minf(view.x/1710.0,view.y/930.0)
	if players_list.get_child_count() > 4:
		k = minf(k,view.y/975.0)
	var margin := 14.0*k
	for panel in players_list.get_children():
		var id := int(panel.get_meta("seat"))
		var extent := Seat.EXTENT*k
		var x := margin if id%2 == 0 else view.x-margin-extent.x
		var y := margin
		if id in [2,3]: y = view.y-margin-extent.y
		if id >= 4: y += extent.y+8*k
		panel.position = Vector2(x,y).round()
		panel.scale = Vector2.ONE*k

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
