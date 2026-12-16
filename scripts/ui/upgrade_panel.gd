
class_name UpgradePanel
extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const PropertyUI = preload("res://scripts/ui/property_panel.gd")
const STAGE_ART_PATHS := [
	"res://assets/images/board/buildings/hoi_an_house_1.png",
	"res://assets/images/board/buildings/hoi_an_house_2.png",
	"res://assets/images/board/buildings/hoi_an_house_3.png",
	"res://assets/images/board/buildings/hoi_an_hotel.png",
]

var track: GridContainer

signal decision_made(count: int)

var property_name_label: Label
var current_level_label: Label
var next_level_label: Label

var current_rent_label: Label
var next_rent_label: Label

var cost_label: Label
var money_label: Label
var remaining_label: Label

var bonus_label: Label
var message_label: Label

var upgrade_button: Button
var double_button: Button
var skip_button: Button

var decision_pending: bool = false


func _ready() -> void:
	create_interface()
	hide()


func create_interface() -> void:
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	mouse_filter = Control.MOUSE_FILTER_STOP

	var background := ColorRect.new()

	background.color = Color(0.02, 0.05, 0.07, 0.76)

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var outer_scroll := ScrollContainer.new()
	add_child(outer_scroll)
	outer_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_scroll.follow_focus = true
	outer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_scroll.add_child(center)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 565

	center.add_child(panel)

	var style := StyleBoxFlat.new()

	style.bg_color = UI.NIGHT_SURFACE
	style.border_color = Color("#927244")

	style.set_corner_radius_all(12)
	style.set_border_width_all(1)

	panel.add_theme_stylebox_override(
		"panel",
		style
	)

	var margin := MarginContainer.new()

	for side in [
		"margin_left",
		"margin_right",
		"margin_top",
		"margin_bottom"
	]:
		margin.add_theme_constant_override(
			side,
			18
		)

	panel.add_child(margin)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation",
		6
	)

	margin.add_child(content)

	var title := Label.new()

	title.text = "NÂNG CẤP BẤT ĐỘNG SẢN"

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size",
		16
	)

	title.add_theme_color_override(
		"font_color",
		Color("#D8B477")
	)

	content.add_child(title)

	property_name_label = Label.new()

	property_name_label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	property_name_label.add_theme_font_size_override(
		"font_size",
		24
	)

	content.add_child(property_name_label)
	track = PropertyUI.construction_track(content)
	var metrics := GridContainer.new()
	metrics.columns = 2
	metrics.add_theme_constant_override("h_separation", 12)
	content.add_child(metrics)

	current_level_label = Label.new()
	metrics.add_child(current_level_label)
	current_level_label.add_theme_font_size_override("font_size", 16)

	next_level_label = Label.new()
	metrics.add_child(next_level_label)
	next_level_label.add_theme_font_size_override("font_size", 16)


	current_rent_label = Label.new()
	metrics.add_child(current_rent_label)
	current_rent_label.add_theme_font_size_override("font_size", 16)

	next_rent_label = Label.new()

	next_rent_label.add_theme_color_override(
		"font_color",
		UI.NIGHT_MINT
	)

	metrics.add_child(next_rent_label)
	next_rent_label.add_theme_font_size_override("font_size", 16)

	bonus_label = Label.new()

	bonus_label.add_theme_color_override(
		"font_color",
		UI.NIGHT_MINT
	)

	content.add_child(bonus_label)


	cost_label = Label.new()
	metrics.add_child(cost_label)
	cost_label.add_theme_font_size_override("font_size", 16)

	money_label = Label.new()
	metrics.add_child(money_label)
	money_label.add_theme_font_size_override("font_size", 16)

	remaining_label = Label.new()
	metrics.add_child(remaining_label)
	remaining_label.add_theme_font_size_override("font_size", 16)

	message_label = Label.new()

	message_label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	content.add_child(message_label)

	var buttons := HBoxContainer.new()

	buttons.add_theme_constant_override(
		"separation",
		10
	)

	content.add_child(buttons)

	upgrade_button = Button.new()

	upgrade_button.custom_minimum_size.y = 46

	upgrade_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	upgrade_button.pressed.connect(
		_on_upgrade_pressed
	)

	buttons.add_child(upgrade_button)
	UI.night_action(upgrade_button)

	double_button = Button.new()
	double_button.custom_minimum_size.y = 46
	double_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	double_button.pressed.connect(_on_double_pressed)
	buttons.add_child(double_button)

	skip_button = Button.new()

	skip_button.text = "Bỏ qua"

	skip_button.custom_minimum_size.y = 46

	skip_button.size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL

	skip_button.pressed.connect(
		_on_skip_pressed
	)

	buttons.add_child(skip_button)


func show_upgrade(
	tile: Dictionary,
	player: PlayerData,
	current_level: int,
	cost: int,
	current_rent: int,
	next_rent: int,
	has_color_bonus: bool,
	build_error: String,
	double_rent: int = 0
) -> void:

	property_name_label.text = str(
		tile.get("name", "Bất động sản")
	)

	property_name_label.add_theme_color_override(
		"font_color",
		UI.NIGHT_TEXT
	)

	current_level_label.text = \
		"Hiện tại: %s" % \
		get_level_name(current_level)

	next_level_label.text = \
		"Sau nâng cấp: %s" % \
		get_level_name(current_level + 1)

	current_rent_label.text = \
		"Tiền thuê hiện tại: $%d" % current_rent

	next_rent_label.text = \
		"Tiền thuê sau nâng cấp: $%d" % next_rent

	bonus_label.visible = has_color_bonus

	bonus_label.text = \
		"Bonus đủ nhóm màu: x2 tiền thuê"

	cost_label.text = \
		"Chi phí nâng cấp: $%d" % cost

	money_label.text = \
		"Tiền hiện tại: $%d" % player.money

	remaining_label.text = \
		"Tiền sau nâng cấp: $%d" % \
		(player.money - cost)

	var maxed := current_level >= BuildingManager.HOTEL_LEVEL
	upgrade_button.visible = not maxed
	if current_level == BuildingManager.MAX_HOUSES:
		upgrade_button.text = "Xây khách sạn"
	else:
		upgrade_button.text = "Xây 1 nhà"

	upgrade_button.disabled = maxed or not build_error.is_empty()
	double_button.visible = current_level == 0
	double_button.text = "Xây 2 nhà ($%d)" % (cost * 2)
	double_button.disabled = not build_error.is_empty() or cost <= 0 or not player.can_afford(cost * 2)
	if current_level == 0:
		next_level_label.text += " hoặc 2 nhà"
		next_rent_label.text = "Thuê 1 nhà: $%d | 2 nhà: $%d" % [next_rent, double_rent]
	PropertyUI.show_stages(track, current_level, cost, current_level + 1 if not upgrade_button.disabled else -1,
		2 if double_button.visible and not double_button.disabled else -1)

	_apply_stage_art(current_level)
	cost_label.visible = not maxed
	remaining_label.visible = not maxed
	if maxed:
		next_level_label.text = "Cấp tối đa"
		next_rent_label.text = ""
		message_label.text = "Đã đạt cấp tối đa"
		message_label.add_theme_color_override("font_color", UI.NIGHT_MINT)
	elif build_error.is_empty():
		message_label.text = \
			"Bạn có muốn nâng cấp bất động sản?"

		message_label.add_theme_color_override(
			"font_color",
			Color("#E8D39C")
		)

	else:
		message_label.text = build_error

		message_label.add_theme_color_override(
			"font_color",
			Color("#FFB8B2")
		)

	decision_pending = true

	show()


static func stage_art(level: int) -> Texture2D:
	if level < 1 or level > STAGE_ART_PATHS.size():
		return null
	var path: String = STAGE_ART_PATHS[level - 1]
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


func _apply_stage_art(current_level: int) -> void:
	for level in range(1, track.get_child_count()):
		var texture := stage_art(level)
		if texture == null:
			continue
		var column: VBoxContainer = track.get_child(level).get_child(0)
		var old := column.get_child(1)
		column.remove_child(old)
		old.queue_free()
		var preview := TextureRect.new()
		preview.name = "StageImage"
		preview.texture = texture
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.custom_minimum_size = Vector2(68, 72)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if level > current_level + 1 and not (current_level == 0 and level == 2):
			preview.modulate.a = 0.66
		column.add_child(preview)
		column.move_child(preview, 1)


func get_level_name(level: int) -> String:
	if level <= 0:
		return "Đất trống"

	if level >= BuildingManager.HOTEL_LEVEL:
		return "1 khách sạn"

	return "%d nhà" % level


func _on_upgrade_pressed() -> void:
	if upgrade_button.disabled:
		return

	finish_decision(1)


func _on_double_pressed() -> void:
	if double_button.visible and not double_button.disabled:
		finish_decision(2)


func _on_skip_pressed() -> void:
	finish_decision(0)


func finish_decision(count: int) -> void:
	if not decision_pending:
		return

	decision_pending = false

	hide()

	decision_made.emit(count)
