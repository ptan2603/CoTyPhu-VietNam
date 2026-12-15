extends Control

const Branding = preload("res://scripts/ui/branding.gd")
const Settings = preload("res://scripts/ui/game_settings.gd")
var values: Dictionary
var fields: Dictionary = {}
var status: Label
var saved_audio: Dictionary = {}
var populating: bool = false
var audio_dirty: bool = false

func _ready() -> void:
	theme = Branding.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Branding.add_background(self)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Branding.panel_style())
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.custom_minimum_size.x = 700
	root.add_theme_constant_override("separation", 5)
	panel.add_child(root)
	Branding.add_logo(root, 80)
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
	label(root, "Giới hạn FPS")
	var fps_limit := OptionButton.new()
	for limit in Settings.FPS_LIMITS:
		fps_limit.add_item("Không giới hạn" if limit == 0 else "%d FPS" % limit)
	root.add_child(fps_limit)
	fields["fps_limit"] = fps_limit
	var show_fps := CheckButton.new()
	show_fps.text = "Hiển thị FPS trong trận"
	root.add_child(show_fps)
	fields["show_fps"] = show_fps
	label(root, "Camera bàn cờ: cố định")
	button(root, "NGHE THỬ HIỆU ỨNG", func(): AudioManager.play_sfx("money_gain"))
	button(root, "LƯU VÀ ÁP DỤNG", save)
	button(root, "KHÔI PHỤC MẶC ĐỊNH", reset_defaults)
	button(root, "QUAY LẠI", queue_free)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status)
	saved_audio = Settings.load_values()
	populate(saved_audio)

func label(parent: VBoxContainer, title: String) -> void:
	var item := Label.new()
	item.text = title
	parent.add_child(item)

func slider(parent: VBoxContainer, key: String, title: String, low: float, high: float, step_value: float) -> void:
	var header := HBoxContainer.new()
	parent.add_child(header)
	var heading := Label.new()
	heading.text = title
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var item := HSlider.new()
	item.min_value = low
	item.max_value = high
	item.step = step_value
	item.custom_minimum_size.y = 24
	parent.add_child(item)
	var readout := Label.new()
	header.add_child(readout)
	readout.text = str(item.value)
	item.value_changed.connect(func(v: float):
		readout.text = str(v)
		if not populating and key in ["master", "music", "sfx"]:
			preview_audio()
	)
	fields[key] = item

func button(parent: VBoxContainer, title: String, action: Callable) -> void:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 34
	parent.add_child(item)
	item.pressed.connect(action)

func populate(source: Dictionary) -> void:
	populating = true
	values = source.duplicate()
	for key in fields:
		var field: Control = fields[key]
		if field is HSlider:
			field.value = float(values[key])
		elif field is OptionButton:
			field.select(int(values[key]))
		elif field is CheckButton:
			field.button_pressed = bool(values[key])

	populating = false

func preview_audio() -> void:
	for key in ["master", "music", "sfx"]:
		var field: HSlider = fields[key]
		values[key] = int(field.value)
	Settings.apply_audio(values)
	audio_dirty = true
	status.text = "Đang nghe thử. Bấm Lưu để giữ cài đặt."

func reset_defaults() -> void:
	populate(Settings.DEFAULTS)
	preview_audio()
	status.text = "Đang nghe thử mặc định. Bấm Lưu để giữ cài đặt."

func _exit_tree() -> void:
	if audio_dirty and not saved_audio.is_empty():
		Settings.apply_audio(saved_audio)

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
	saved_audio = values.duplicate()
	audio_dirty = false
	status.text = "Đã lưu và áp dụng cài đặt."
