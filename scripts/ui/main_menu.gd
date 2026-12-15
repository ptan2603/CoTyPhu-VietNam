extends Control

const ReleaseInfo = preload("res://scripts/ui/release_info.gd")
const Branding = preload("res://scripts/ui/branding.gd")
const Settings = preload("res://scripts/ui/game_settings.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")

@export_file("*.tscn") var game_scene: String = ""
@export_file("*.tscn") var lobby_scene: String = ""
var setup: VBoxContainer
var count: SpinBox
var mode: OptionButton
var minutes: SpinBox
var status: Label
var info_panel: Control

func _ready() -> void:
	AudioManager.play_music("menu")
	theme = Branding.build_theme()
	Settings.apply(Settings.load_values())
	Branding.add_background(self)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Branding.panel_style())
	center.add_child(panel)
	var root := VBoxContainer.new()
	root.custom_minimum_size.x = 340
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)
	Branding.add_logo(root, 170)
	var actions := VBoxContainer.new()
	root.add_child(actions)
	add_button(actions, "CHƠI OFFLINE", func():
		actions.hide()
		setup.show())
	add_button(actions, "MULTIPLAYER ONLINE", open_lobby)
	add_button(actions, "CÀI ĐẶT", open_settings)
	add_button(actions, "HƯỚNG DẪN CHƠI", open_guide)
	add_button(actions, "CREDITS", open_credits)
	setup = VBoxContainer.new()
	root.add_child(setup)
	add_label(setup, "Số người chơi")
	count = SpinBox.new()
	count.min_value = 2
	count.max_value = 6
	count.value = 4
	setup.add_child(count)
	add_label(setup, "Chế độ chơi")
	mode = OptionButton.new()
	mode.add_item("Sinh tồn", 0)
	mode.add_item("Giới hạn thời gian", 1)
	setup.add_child(mode)
	add_label(setup, "Thời gian (phút, chỉ áp dụng chế độ giới hạn)")
	minutes = SpinBox.new()
	minutes.min_value = 1
	minutes.max_value = 180
	minutes.value = 60
	minutes.editable = false
	setup.add_child(minutes)
	mode.item_selected.connect(func(index: int): minutes.editable = index == 1)
	add_button(setup, "BẮT ĐẦU", open_game)
	add_button(setup, "QUAY LẠI", func():
		setup.hide()
		actions.show())
	setup.hide()
	if not OS.has_feature("web"):
		add_button(actions, "THOÁT GAME", func(): get_tree().quit())
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status)
	add_label(root, "v1.0.0")

func add_label(parent: VBoxContainer, value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func add_button(parent: VBoxContainer, value: String, action: Callable) -> void:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 46
	parent.add_child(button)
	button.pressed.connect(action)

func open_game() -> void:
	if not valid_scene(game_scene):
		return
	if NetworkManager.is_connected or NetworkManager.is_connecting:
		NetworkManager.disconnect_game()
	get_tree().set_meta("offline_setup", {"count": int(count.value), "mode": mode.selected, "minutes": int(minutes.value)})
	var error := get_tree().change_scene_to_file(game_scene)
	if error != OK:
		get_tree().remove_meta("offline_setup")
		status.text = "Không tải được game: %s" % error

func open_lobby() -> void:
	if not valid_scene(lobby_scene) or not valid_scene(game_scene):
		return
	if get_tree().has_meta("offline_setup"):
		get_tree().remove_meta("offline_setup")
	NetworkManager.main_scene_path = game_scene
	var error := get_tree().change_scene_to_file(lobby_scene)
	if error != OK:
		status.text = "Không tải được Lobby: %s" % error

func valid_scene(path: String) -> bool:
	if path.is_empty() or path == scene_file_path or not ResourceLoader.exists(path, "PackedScene"):
		status.text = "Hãy cấu hình Game Scene và Lobby Scene trong Inspector."
		return false
	return true

func open_settings() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)

func open_guide() -> void:
	open_info("HƯỚNG DẪN CHƠI", ReleaseInfo.GUIDE)

func open_credits() -> void:
	open_info("CREDITS", ReleaseInfo.CREDITS)

func open_info(heading: String, _content: String) -> void:
	if is_instance_valid(info_panel):
		return
	info_panel = PanelContainer.new()
	add_child(info_panel)
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info_panel.add_theme_stylebox_override("panel", Branding.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	info_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "CẨM NANG TỶ PHÚ" if heading != "CREDITS" else "CREDITS  /  v1.0.0"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	header.add_child(title)
	var exit := Button.new()
	exit.text = "X  THOÁT"
	exit.pressed.connect(close_info)
	header.add_child(exit)
	var layout := HBoxContainer.new()
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 16)
	column.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	if heading == "CREDITS":
		layout.add_child(scroll)
		scroll.add_child(body)
		Branding.add_logo(body, 110)
		_info_card(body, "NSCT", "GAME DESIGN & DEVELOPMENT", "Thiết kế và phát triển Cờ Tỷ Phú Việt Nam")
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		body.add_child(grid)
		for item in ReleaseInfo.CREDIT_CARDS:
			_info_card(grid, item[0], item[1], item[2])
		_info_card(body, "CẢM ƠN BẠN ĐÃ CHƠI!", "", "Nguồn âm thanh chi tiết cần được xác minh trước khi phân phối công khai. Xem thông báo giấy phép đi kèm game.")
	else:
		var nav_scroll := ScrollContainer.new()
		nav_scroll.custom_minimum_size.x = 220
		nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		layout.add_child(nav_scroll)
		var nav := VBoxContainer.new()
		nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_scroll.add_child(nav)
		layout.add_child(scroll)
		scroll.add_child(body)
		var group := ButtonGroup.new()
		for i in range(ReleaseInfo.SECTIONS.size()):
			var button := Button.new()
			button.text = "%02d  %s" % [i + 1, ReleaseInfo.SECTIONS[i][0]]
			button.custom_minimum_size.y = 38
			button.toggle_mode = true
			button.button_group = group
			nav.add_child(button)
			button.pressed.connect(_show_guide_section.bind(i, body, scroll))
			if i == 0: button.button_pressed = true
		_show_guide_section(0, body, scroll)
	add_button(column, "←  QUAY VỀ MENU CHÍNH", close_info)
	exit.grab_focus()

func _info_card(parent: Container, heading: String, subtitle: String, detail: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Branding.panel_style()
	style.bg_color = Color("#203C30")
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = heading
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	box.add_child(title)
	if not subtitle.is_empty(): add_label(box, subtitle)
	add_label(box, detail)

func _show_guide_section(index: int, body: VBoxContainer, scroll: ScrollContainer) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var section: Array = ReleaseInfo.SECTIONS[index]
	_info_card(body, section[0], section[1], section[2])
	for item in section[3]:
		_info_card(body, item[0], "", item[1])
	scroll.set_deferred("scroll_vertical", 0)

func close_info() -> void:
	if is_instance_valid(info_panel):
		info_panel.queue_free()
		info_panel = null

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(info_panel) and event.is_action_pressed("ui_cancel"):
		close_info()
		get_viewport().set_input_as_handled()
