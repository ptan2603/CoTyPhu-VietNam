
extends PanelContainer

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
	hide()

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

	if price > 0:
		tile_price_label.text = "Giá mua từ: $%d" % (price + int(data.get("house_price", 0)) if tile_type == "property" else price)
		tile_price_label.show()

	elif amount != 0:
		tile_price_label.text = "Số tiền: $%d" % amount
		tile_price_label.show()

	else:
		tile_price_label.hide()

	tile_description_label.text = str(
		data.get("description", "")
	)

	if tile_description_label.text.is_empty():
		tile_description_label.text = \
			get_default_description(tile_type)

	show()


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
