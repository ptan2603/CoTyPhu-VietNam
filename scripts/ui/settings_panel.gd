extends Control

const Settings = preload("res://scripts/ui/game_settings.gd")
var values: Dictionary
var fields: Dictionary = {}
var status: Label

func _ready() -> void:
	theme = preload("res://scripts/ui/ui_theme.gd").build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#14252E")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var root := VBoxContainer.new()
	root.custom_minimum_size.x = 300
	root.add_theme_constant_override("separation", 8)
	center.add_child(root)
	label(root, "CÀI ĐẶT")
	slider(root, "master", "Âm lượng tổng (%)", 0, 100, 1)
	slider(root, "music", "Nhạc nền (%)", 0, 100, 1)
	slider(root, "sfx", "Hiệu ứng (%)", 0, 100, 1)
	label(root, "Độ phân giải cửa sổ")
	var resolution := OptionButton.new()
	for size_value in Settings.SIZES:
		resolution.add_item("%d x %d" % [size_value.x, size_value.y])
	root.add_child(resolution)
	fields["resolution"] = resolution
	resolution.disabled = OS.has_feature("web")
	for key in ["fullscreen", "vsync"]:
		var check := CheckButton.new()
		check.text = "Toàn màn hình" if key == "fullscreen" else "VSync"
		check.disabled = OS.has_feature("web")
		root.add_child(check)
		fields[key] = check
	if OS.has_feature("web"):
		label(root, "Hiển thị do trình duyệt quản lý.")
	slider(root, "rotation", "Tốc độ xoay (độ/giây)", 20, 180, 5)
	slider(root, "zoom", "Tốc độ thu phóng", 0.25, 3.0, 0.25)
	button(root, "LƯU VÀ ÁP DỤNG", save)
	button(root, "KHÔI PHỤC MẶC ĐỊNH", func(): populate(Settings.DEFAULTS); status.text = "Bấm Lưu để áp dụng mặc định.")
	button(root, "QUAY LẠI", queue_free)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status)
	populate(Settings.load_values())

func label(parent: VBoxContainer, title: String) -> void:
	var item := Label.new()
	item.text = title
	parent.add_child(item)

func slider(parent: VBoxContainer, key: String, title: String, low: float, high: float, step_value: float) -> void:
	label(parent, title)
	var item := HSlider.new()
	item.min_value = low
	item.max_value = high
	item.step = step_value
	item.custom_minimum_size.y = 24
	parent.add_child(item)
	var readout := Label.new()
	parent.add_child(readout)
	item.value_changed.connect(func(v: float): readout.text = str(v))
	fields[key] = item

func button(parent: VBoxContainer, title: String, action: Callable) -> void:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 40
	parent.add_child(item)
	item.pressed.connect(action)

func populate(source: Dictionary) -> void:
	values = source.duplicate()
	for key in fields:
		var field: Control = fields[key]
		if field is HSlider:
			field.value = float(values[key])
		elif field is OptionButton:
			field.select(int(values[key]))
		elif field is CheckButton:
			field.button_pressed = bool(values[key])

func save() -> void:
	for key in fields:
		var field: Control = fields[key]
		if field is HSlider:
			values[key] = float(field.value) if key == "zoom" else int(field.value)
		elif field is OptionButton:
			values[key] = field.selected
		elif field is CheckButton:
			values[key] = field.button_pressed
	var error := Settings.save_values(values)
	if error != OK:
		status.text = "Không lưu được cài đặt: %s" % error
		return
	Settings.apply(values)
	status.text = "Đã lưu và áp dụng cài đặt."
