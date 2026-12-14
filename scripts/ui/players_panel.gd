
extends PanelContainer

@onready var player_manager = \
	$"../../PlayerManager"
	

@onready var turn_manager: TurnManager = \
	$"../../TurnManager"

var players_list: VBoxContainer
var title_label: Label

var end_turn_button: Button


func _ready() -> void:
	setup_layout()
	create_interface()

	player_manager.players_updated.connect(
		refresh_players
	)

	turn_manager.state_changed.connect(
		_on_turn_state_changed
	)

	refresh_players()

	update_end_turn_button()



func setup_layout() -> void:
	# Neo bang theo chieu cao canh trai man hinh
	set_anchors_preset(
		Control.PRESET_RIGHT_WIDE
	)

	# Vi tri va kich thuoc bang nguoi choi
	offset_left = -300.0
	offset_right = -12.0
	offset_top = 12.0
	offset_bottom = -20.0

	mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()

	style.bg_color = Color(0.055, 0.10, 0.13, 0.97)
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color("#A18D59")

	add_theme_stylebox_override(
		"panel",
		style
	)






func create_interface() -> void:
	var margin := MarginContainer.new()

	margin.add_theme_constant_override(
		"margin_left", 12
	)

	margin.add_theme_constant_override(
		"margin_right", 12
	)

	margin.add_theme_constant_override(
		"margin_top", 12
	)

	margin.add_theme_constant_override(
		"margin_bottom", 12
	)

	add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation", 8
	)

	margin.add_child(content)

	# Tieu de
	title_label = Label.new()

	title_label.add_theme_font_size_override(
		"font_size", 18
	)

	content.add_child(title_label)

	# Nut ket thuc luot
	end_turn_button = Button.new()

	end_turn_button.name = "EndTurnButton"

	end_turn_button.text = "Kết thúc lượt"

	end_turn_button.custom_minimum_size = \
		Vector2(0, 40)

	end_turn_button.add_theme_font_size_override(
		"font_size", 16
	)

	end_turn_button.disabled = true

	end_turn_button.pressed.connect(
		turn_manager.end_turn
	)

	content.add_child(end_turn_button)

	# Duong phan cach
	var separator := HSeparator.new()
	content.add_child(separator)

	# Danh sach nguoi choi
	var scroll := ScrollContainer.new()

	scroll.custom_minimum_size.y = 100

	scroll.size_flags_vertical = \
		Control.SIZE_EXPAND_FILL

	scroll.horizontal_scroll_mode = \
		ScrollContainer.SCROLL_MODE_DISABLED

	content.add_child(scroll)

	players_list = VBoxContainer.new()

	players_list.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	players_list.add_theme_constant_override(
		"separation", 6
	)

	scroll.add_child(players_list)

	scroll.set_deferred("scroll_vertical", 0)




func refresh_players() -> void:
	for child in players_list.get_children():
		players_list.remove_child(child)
		child.queue_free()

	title_label.text = "NGƯỜI CHƠI (%d)" % \
		player_manager.get_player_count()

	for i in range(
		player_manager.get_player_count()
	):
		var data: PlayerData = \
			player_manager.get_player(i)

		create_player_card(data)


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

	if is_active:
		style.bg_color = Color("#31584B")

		style.set_border_width_all(2)

		style.border_color = data.player_color

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	players_list.add_child(panel)

	var content := VBoxContainer.new()
	panel.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var avatar := TextureRect.new()
	avatar.texture = load("res://assets/images/avatars/player_%d.png" % (data.player_id + 1)) as Texture2D
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size = Vector2(40, 40)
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
		"font_size", 16
	)

	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(name_label)

	var money_label := Label.new()

	money_label.text = "$%d" % data.money

	money_label.add_theme_font_size_override(
		"font_size", 22
	)

	money_label.add_theme_color_override(
		"font_color",
		Color("#E8D39C")
	)

	content.add_child(money_label)

	var property_label := Label.new()

	property_label.text = "Tài sản: %d | Ô: %d" % [
		data.get_property_count(),
		data.tile_position
	]

	property_label.add_theme_font_size_override(
		"font_size", 13
	)

	content.add_child(property_label)
	
func update_end_turn_button() -> void:
	if not is_instance_valid(end_turn_button):
		return

	end_turn_button.disabled = \
		not turn_manager.can_end_turn()


func _on_turn_state_changed(_new_state: int) -> void:
	update_end_turn_button()
