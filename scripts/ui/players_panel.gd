
extends PanelContainer

@onready var player_manager = \
	$"../../PlayerManager"

var players_list: VBoxContainer
var title_label: Label


func _ready() -> void:
	setup_layout()
	create_interface()

	player_manager.players_updated.connect(
		refresh_players
	)

	refresh_players()




func setup_layout() -> void:
	# Neo bang theo chieu cao canh trai man hinh
	set_anchors_preset(
		Control.PRESET_LEFT_WIDE
	)

	# Vi tri va kich thuoc bang nguoi choi
	offset_left = 20.0
	offset_right = 320.0
	offset_top = 300.0
	offset_bottom = -20.0

	mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()

	style.bg_color = Color("#192831")
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color("#405360")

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

	# Tieu de danh sach nguoi choi
	title_label = Label.new()

	title_label.add_theme_font_size_override(
		"font_size", 18
	)

	content.add_child(title_label)

	# Nut doi nguoi choi
	var next_button := Button.new()

	next_button.name = "NextPlayerButton"

	next_button.text = "Đổi người chơi"

	next_button.custom_minimum_size = \
		Vector2(0, 40)

	next_button.add_theme_font_size_override(
		"font_size", 16
	)

	next_button.pressed.connect(
		player_manager.select_next_player
	)

	content.add_child(next_button)

	# Duong phan cach
	var separator := HSeparator.new()
	content.add_child(separator)

	# Danh sach nguoi choi co thanh cuon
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

	style.bg_color = Color("#263946")

	style.set_corner_radius_all(6)
	style.set_border_width_all(1)
	style.border_color = Color("#405360")

	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	if is_active:
		style.bg_color = Color("#344B58")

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

	var color_rect := ColorRect.new()

	color_rect.color = data.player_color

	color_rect.custom_minimum_size = \
		Vector2(12, 12)

	color_rect.size_flags_vertical = \
		Control.SIZE_SHRINK_CENTER

	header.add_child(color_rect)

	var name_label := Label.new()

	name_label.text = data.player_name

	if is_active:
		name_label.text += " *"

	name_label.add_theme_font_size_override(
		"font_size", 16
	)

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
