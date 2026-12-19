
extends PanelContainer

const UI = preload("res://scripts/ui/ui_theme.gd")
const UpgradeArt = preload("res://scripts/ui/upgrade_panel.gd")

@onready var properties: PropertyManager = $"../../PropertyManager"
@onready var buildings: BuildingManager = $"../../BuildingManager"
@onready var tile_content: VBoxContainer = $MarginContainer/VBoxContainer

var progression: VBoxContainer
var level_headline: Label
var preview_row: HBoxContainer
var inspect_cost: Label
var inspected_id: int = -1
var progression_signature: String = ""
var refresh_elapsed: float = 0.0

@onready var color_rect: ColorRect = \
	$MarginContainer/VBoxContainer/ColorRect

@onready var tile_name_label: Label = \
	$MarginContainer/VBoxContainer/TileNameLabel

@onready var tile_type_label: Label = \
	$MarginContainer/VBoxContainer/TileTypeLabel

@onready var tile_price_label: Label = \
	$MarginContainer/VBoxContainer/TilePriceLabel

@onready var tile_description_label: Label = \
	$MarginContainer/VBoxContainer/TileDescriptionLabel

@onready var close_button: Button = \
	$MarginContainer/VBoxContainer/CloseButton


func _ready() -> void:
	tile_content.add_theme_constant_override("separation", 7)
	$MarginContainer.add_theme_constant_override("margin_top", 12)
	$MarginContainer.add_theme_constant_override("margin_bottom", 12)
	_create_progression()
	hide()
	visibility_changed.connect(func():
		set_process(is_visible_in_tree())
		if not visible:
			inspected_id = -1
		else:
			_refresh_progression())
	set_process(false)

	close_button.pressed.connect(
		_on_close_button_pressed
	)


func show_tile(tile_id: int) -> void:
	var data: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if data.is_empty():
		hide()
		return

	var tile_type: String = str(
		data.get("type", "")
	)

	var price: int = int(
		data.get("price", 0)
	)

	var amount: int = int(
		data.get("amount", 0)
	)

	tile_name_label.text = str(
		data.get("name", "Unknown")
	)

	tile_type_label.text = get_type_name(tile_type)

	color_rect.color = Color(
		data.get("color", "#FFFFFF")
	)

	if tile_type == "property":
		# The compact progression block already shows the applicable price.
		tile_price_label.hide()
	elif price > 0:
		tile_price_label.text = "Giá mua: $%d" % price
		tile_price_label.show()

	elif amount != 0:
		tile_price_label.text = "Số tiền: $%d" % amount
		tile_price_label.show()

	else:
		tile_price_label.hide()

	tile_description_label.text = str(
		data.get("description", "")
	)

	tile_description_label.visible = tile_type != "property" or not tile_description_label.text.is_empty()
	if tile_description_label.visible and tile_description_label.text.is_empty():
		tile_description_label.text = get_default_description(tile_type)

	inspected_id = tile_id if tile_type == "property" else -1
	progression_signature = ""
	_refresh_progression()
	show()


func _process(delta: float) -> void:
	# MatchSnapshot applies ownership/build levels directly. Only visible
	# inspectors check for updates, and only rebuild when the state changes.
	refresh_elapsed += delta
	if refresh_elapsed >= 0.2:
		refresh_elapsed = 0.0
		_refresh_progression()


func _create_progression() -> void:
	progression = VBoxContainer.new()
	progression.name = "LevelProgression"
	progression.add_theme_constant_override("separation", 6)
	progression.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_content.add_child(progression)
	tile_content.move_child(progression, tile_description_label.get_index())
	level_headline = _label("", 17, UI.NIGHT_MINT)
	progression.add_child(level_headline)
	preview_row = HBoxContainer.new()
	preview_row.name = "PreviewRow"
	preview_row.add_theme_constant_override("separation", 8)
	preview_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progression.add_child(preview_row)
	inspect_cost = _label("", 16, UI.NIGHT_TEXT)
	progression.add_child(inspect_cost)
	progression.hide()


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _stage_name(level: int) -> String:
	if level < 0:
		return "Chưa mua"
	return UpgradeArt.Catalog.STAGES[clampi(level, 0, BuildingManager.HOTEL_LEVEL)]


func _refresh_progression() -> void:
	progression.visible = inspected_id >= 0
	if not progression.visible:
		return
	var owner := properties.get_owner_id(inspected_id)
	var level := buildings.get_level(inspected_id) if owner >= 0 else -1
	var maxed := level >= BuildingManager.HOTEL_LEVEL
	var price := properties.get_price(inspected_id) if owner < 0 else buildings.get_build_cost(inspected_id)
	var double_cost := buildings.get_build_cost(inspected_id, 2) if level == 0 else 0
	var signature := "%d:%d:%d:%d:%d" % [inspected_id, owner, level, price, double_cost]
	if signature == progression_signature:
		return
	progression_signature = signature
	for child in preview_row.get_children():
		preview_row.remove_child(child)
		child.queue_free()
	if maxed:
		level_headline.text = "Khách sạn · Cấp tối đa"
		inspect_cost.text = ""
		inspect_cost.hide()
		_add_stage(level, "Hiện tại")
	else:
		level_headline.text = "%s → %s" % [_stage_name(level), _stage_name(level + 1)]
		inspect_cost.text = ("Giá mua đất: $%d" if level < 0 else "Giá nâng cấp: $%d") % price
		if double_cost > 0:
			inspect_cost.text += "   •   Lên nhà phố: $%d" % double_cost
		inspect_cost.show()
		_add_stage(level, "Hiện tại")
		_add_stage(level + 1, "Kế tiếp")


func _add_stage(level: int, caption: String) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 8, Color.TRANSPARENT, 4))
	preview_row.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(column)
	var caption_label := _label(caption, 14, UI.NIGHT_MUTED)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(caption_label)
	var seat := properties.get_owner_id(inspected_id)
	if seat < 0: seat = properties.player_manager.active_player_index
	var person: PlayerData = properties.player_manager.get_player(seat)
	var asset := UpgradeArt.stage_art(level,person.estate_id if person != null else -1)
	if asset != null:
		var image := TextureRect.new()
		image.name = "StageImage"
		image.texture = asset
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(0, 89)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(image)
	else:
		var symbol := _label("◇" if level >= 0 else "—", 28, UI.NIGHT_MUTED)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		symbol.custom_minimum_size.y = 89
		column.add_child(symbol)


func get_type_name(tile_type: String) -> String:
	match tile_type:
		"property":
			return "Bất động sản"

		"station":
			return "Bến xe"

		"utility":
			return "Công ty dịch vụ"

		"chance":
			return "Cơ Hội"

		"fortune":
			return "Khí Vận"

		"tax":
			return "Thuế"

		"start":
			return "Ô xuất phát"

		"jail":
			return "Nhà tù"

		"festival":
			return "Quảng trường Lễ hội"

		"go_to_jail":
			return "Đi tù"

		_:
			return "Ô đặc biệt"


func get_default_description(
	tile_type: String
) -> String:

	match tile_type:
		"property":
			return "Ô bất động sản trên bàn cờ."

		"station":
			return "Ô bến xe."

		"utility":
			return "Ô công ty dịch vụ."

		"chance":
			return "Ô rút thẻ Cơ Hội."

		"fortune":
			return "Ô rút thẻ Khí Vận."

		"tax":
			return "Ô đóng thuế."

		"start":
			return "Vị trí xuất phát của người chơi."

		"jail":
			return "Khu vực nhà tù."

		"festival":
			return "Tùy chọn tổ chức lễ hội với phí $50 trên tài sản của bạn. Tiền thuê x3."

		"go_to_jail":
			return "Ô đưa người chơi vào tù."

		_:
			return "Ô chức năng đặc biệt."


func _on_close_button_pressed() -> void:
	hide()
