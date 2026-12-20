extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const Branding = preload("res://scripts/ui/branding.gd")
const Settings = preload("res://scripts/ui/game_settings.gd")
var preview_in_match: bool = false
var values: Dictionary
var fields: Dictionary = {}
var status: Label
var committed_values: Dictionary = {}
var populating: bool = false
var audio_dirty: bool = false
var graphics_dirty: bool = false

func _ready() -> void:
	theme = UI.night() if preview_in_match else Branding.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not preview_in_match:
		Branding.add_background(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 18, Color.TRANSPARENT, 18) if preview_in_match else Branding.panel_style())
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	panel.add_child(root)
	Branding.add_logo(root, 76)
	_section(root, "CÀI ĐẶT")
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	tabs.add_theme_font_size_override("font_size", 24)
	tabs.add_theme_stylebox_override("tab_selected", _tab_style(Color("#386455"), UI.NIGHT_MINT if preview_in_match else Color("#E8D39C")))
	tabs.add_theme_stylebox_override("tab_unselected", _tab_style(Color("#203A40"), Color("#536D64")))
	tabs.add_theme_stylebox_override("tab_hovered", _tab_style(Color("#31564D"), Color("#BBA36D")))
	tabs.add_theme_color_override("font_selected_color", UI.NIGHT_MINT if preview_in_match else Color("#F5E2AE"))
	tabs.add_theme_stylebox_override("panel", _tab_style(Color("#142B30"), Color("#536D64")))
	var audio := _settings_tab(tabs, "Âm thanh")
	var display_page := _settings_tab(tabs, "Màn hình & Map")
	_dice_tab(_settings_tab(tabs, "Xúc xắc"))
	_social_tab(_settings_tab(tabs, "Tương tác"))
	var columns := BoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	display_page.add_child(columns)
	var display := VBoxContainer.new()
	var map := VBoxContainer.new()
	for column in [display, map]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 18)
		columns.add_child(column)
	audio.alignment = BoxContainer.ALIGNMENT_CENTER
	audio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_section(audio, "ÂM LƯỢNG")
	_section(display, "HIỂN THỊ")
	_section(map, "ĐỒ HỌA BÀN CỜ")
	slider(audio, "master", "Âm lượng tổng (%)", 0, 100, 1)
	var mix := HBoxContainer.new()
	mix.add_theme_constant_override("separation",32)
	audio.add_child(mix)
	var background := VBoxContainer.new()
	var effects := VBoxContainer.new()
	for group in [background,effects]:
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation",10)
		mix.add_child(group)
	slider(background, "music", "Nhạc nền (%)", 0, 100, 1)
	slider(background, "ambience", "Âm thanh bản đồ (%)", 0, 100, 1)
	slider(effects, "sfx", "Thao tác và di chuyển (%)", 0, 100, 1)
	slider(effects, "events", "Sự kiện và kết quả (%)", 0, 100, 1)
	var listen := HBoxContainer.new()
	listen.add_theme_constant_override("separation", 12)
	audio.add_child(listen)
	if not preview_in_match:
		var sample := preload("res://scripts/audio/soundscape.gd").new()
		add_child(sample)
		var timer := Timer.new()
		timer.one_shot = true
		add_child(timer)
		timer.timeout.connect(sample.fade_out)
		button(listen,"THỬ BẢN ĐỒ",func():
			sample.select(3)
			timer.start(5.0)
		).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(listen, "THỬ THAO TÁC", func(): AudioManager.play_sfx("dice_land")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(listen, "THỬ SỰ KIỆN", func(): AudioManager.play_sfx("ph_tet")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(display, "Độ phân giải cửa sổ")
	var resolution := OptionButton.new()
	for size_value in Settings.SIZES:
		resolution.add_item("%d x %d" % [size_value.x, size_value.y])
	display.add_child(resolution)
	fields["resolution"] = resolution
	resolution.disabled = OS.has_feature("web")
	for key in ["fullscreen", "vsync"]:
		var check := CheckButton.new()
		check.text = "Toàn màn hình" if key == "fullscreen" else "VSync"
		check.disabled = OS.has_feature("web")
		display.add_child(check)
		fields[key] = check
	if OS.has_feature("web"):
		label(display, "Hiển thị do trình duyệt quản lý.")
	label(display, "Giới hạn FPS")
	var fps_limit := OptionButton.new()
	for limit in Settings.FPS_LIMITS:
		fps_limit.add_item("Không giới hạn" if limit == 0 else "%d FPS" % limit)
	display.add_child(fps_limit)
	fields["fps_limit"] = fps_limit
	var show_fps := CheckButton.new()
	show_fps.text = "Hiển thị FPS trong trận"
	display.add_child(show_fps)
	fields["show_fps"] = show_fps
	var sharp_render := CheckButton.new()
	sharp_render.text = "Tăng độ nét 3D khi cửa sổ nhỏ"
	sharp_render.disabled = OS.has_feature("web")
	map.add_child(sharp_render)
	fields["sharp_render"] = sharp_render
	slider(map, "map_brightness", "Độ sáng map (%)", 50, 150, 5)
	slider(map, "render_quality", "Chất lượng render 3D (%)", 75, 200, 5)
	label(map, "Khử răng cưa 3D (MSAA)")
	var msaa := OptionButton.new()
	for option in ["Tắt", "2x", "4x", "8x"]:
		msaa.add_item(option)
	map.add_child(msaa)
	fields["msaa"] = msaa
	msaa.item_selected.connect(func(_index: int): preview_graphics())
	sharp_render.toggled.connect(func(_enabled: bool): preview_graphics())
	var night_fx := CheckButton.new()
	night_fx.text = "Hiệu ứng động bàn cờ"
	night_fx.tooltip_text = "Tắt chuyển động xe, thuyền, cây, hoa đăng và hoạt ảnh sự kiện. Vẫn hiện biểu tượng, viền và tiền thuê."
	map.add_child(night_fx)
	fields["night_fx"] = night_fx
	night_fx.toggled.connect(func(_enabled: bool): preview_graphics())
	var follow := CheckButton.new()
	follow.text = "Camera theo nhân vật"
	follow.tooltip_text = "Zoom khi mở trận và đi qua các ô. Tắt để giữ toàn cảnh."
	map.add_child(follow)
	fields["follow_camera"] = follow
	var footer := BoxContainer.new()
	root.add_child(footer)
	footer.add_theme_constant_override("separation", 12)
	var save_button := button(footer, "LƯU VÀ ÁP DỤNG", save)
	if preview_in_match:
		UI.night_action(save_button)
	else:
		UI.emphasize(save_button)
	button(footer, "KHÔI PHỤC MẶC ĐỊNH", reset_defaults)
	button(footer, "QUAY LẠI", queue_free)
	status = Label.new()
	status.custom_minimum_size.y = 28
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status)
	var fit_panel := func():
		var compact := size.y < 800
		root.get_child(0).visible = not compact
		root.add_theme_constant_override("separation",7 if compact else 14)
		audio.add_theme_constant_override("separation",6 if compact else 14)
		for i in 2: audio.get_child(i).visible = not compact
		panel.custom_minimum_size = Vector2(clampf(size.x - 32.0, 280.0, 1160.0), clampf(size.y - 28.0, 360.0, 920.0))
		columns.vertical = size.x < 820.0
		footer.vertical = size.x < 760.0
	resized.connect(fit_panel)
	fit_panel.call()
	committed_values = Settings.load_values()
	populate(committed_values)

func _settings_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	return content

func _tab_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _section(parent: VBoxContainer, title: String) -> void:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", UI.NIGHT_MINT if preview_in_match else Color("#E8D39C"))
	parent.add_child(heading)
	parent.add_child(HSeparator.new())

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
	item.custom_minimum_size.y = 34
	parent.add_child(item)
	var readout := Label.new()
	header.add_child(readout)
	readout.text = str(item.value)
	item.value_changed.connect(func(v: float):
		readout.text = str(int(v))
		if not populating and key in ["master", "music", "sfx", "events", "ambience"]:
			preview_audio()
		elif not populating and key in ["map_brightness", "render_quality"]:
			preview_graphics()
	)
	fields[key] = item

func button(parent: Container, title: String, action: Callable) -> Button:
	var item := Button.new()
	item.text = title
	item.custom_minimum_size.y = 48
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(item)
	item.pressed.connect(action)
	return item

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
	for key in ["master", "music", "sfx", "events", "ambience"]:
		var field: HSlider = fields[key]
		values[key] = int(field.value)
	Settings.apply_audio(values)
	audio_dirty = true
	status.text = "Đang nghe thử. Bấm Lưu để giữ cài đặt."

func reset_defaults() -> void:
	populate(Settings.DEFAULTS)
	preview_audio()
	preview_graphics()
	status.text = "Đang nghe thử mặc định. Bấm Lưu để giữ cài đặt."

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()

func preview_graphics() -> void:
	if populating or status == null:
		return
	for key in ["map_brightness", "render_quality"]:
		values[key] = int(fields[key].value)
	values["night_fx"] = fields["night_fx"].button_pressed
	values["msaa"] = fields["msaa"].selected
	values["sharp_render"] = fields["sharp_render"].button_pressed
	Settings.apply_graphics(values)
	graphics_dirty = true
	status.text = "Đang xem thử. Bấm Lưu để giữ cài đặt."

func _exit_tree() -> void:
	if graphics_dirty and not committed_values.is_empty():
		Settings.apply_graphics(committed_values)
	if audio_dirty and not committed_values.is_empty():
		Settings.apply_audio(committed_values)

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
	var display_changed := false
	for key in ["resolution", "fullscreen", "vsync"]:
		display_changed = display_changed or values[key] != committed_values[key]
	Settings.apply(values, display_changed)
	committed_values = values.duplicate()
	audio_dirty = false
	graphics_dirty = false
	status.text = "Đã lưu và áp dụng cài đặt."

func _dice_tab(page: VBoxContainer) -> void:
	var row := BoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",18)
	page.add_child(row)
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = SIZE_EXPAND_FILL
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation",14)
	row.add_child(controls)
	_section(controls,"TỐC ĐỘ TUNG XÚC XẮC")
	var choice := OptionButton.new()
	for option in ["Điện ảnh   •   1,25 giây","Nhanh   •   0,54 giây","Tức thì"]:
		choice.add_item(option)
	controls.add_child(choice)
	fields["dice_mode"] = choice
	var sample := preload("res://scripts/ui/dice_showcase.gd").new()
	sample.size_flags_horizontal = SIZE_EXPAND_FILL
	sample.custom_minimum_size.y = 230
	row.add_child(sample)
	var fit := func(): row.vertical = size.x<820
	resized.connect(fit)
	fit.call()
	page.visibility_changed.connect(func():
		if page.is_visible_in_tree(): sample.roll(3,5,2,false)
	)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Trong trận, nhấn Space hoặc bấm vào xúc xắc để bỏ qua. Khi chơi Online, cả phòng vẫn di chuyển cùng lúc."
	controls.add_child(hint)
	var test := button(controls,"Tung thử",func():
		sample.roll(5,5,choice.selected)
	)
	UI.night_action(test)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Khi tắt hiệu ứng động bàn cờ, game luôn hiện ngay kết quả."
	page.add_child(note)

func _social_tab(page:VBoxContainer) -> void:
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	_section(page,"TƯƠNG TÁC TRÊN BÀN CỜ")
	var mode := OptionButton.new()
	for title in ["Bong bóng và động tác 3D","Chỉ bong bóng tĩnh","Tắt hiển thị trên bàn cờ"]:
		mode.add_item(title)
	page.add_child(mode)
	fields["social_mode"] = mode
	var text := CheckButton.new()
	text.text = "Hiện tin nhắn tự nhập trong bong bóng"
	page.add_child(text)
	fields["social_text"] = text
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation",12)
	page.add_child(strip)
	for i in 8:
		var icon := preload("res://scripts/ui/reaction_icon.gd").new(i)
		icon.custom_minimum_size = Vector2(54,54)
		strip.add_child(icon)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Bấm Biểu cảm hoặc phím E trong trận. Chọn 1–8 để gửi biểu cảm, Shift + 1–8 để gửi câu nhanh. Mỗi lần gửi cách nhau 1,6 giây.\n\nCài đặt chỉ áp dụng trên máy này. Bạn vẫn đọc được tin trong Chat phòng. Tắt hiệu ứng động bàn cờ sẽ giữ bong bóng tĩnh."
	page.add_child(note)
