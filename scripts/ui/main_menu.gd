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
	add_label(root, "v1.0.0-rc.1")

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

func open_info(heading: String, content: String) -> void:
	if is_instance_valid(info_panel):
		return
	info_panel = PanelContainer.new()
	add_child(info_panel)
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info_panel.add_theme_stylebox_override("panel", Branding.panel_style())
	var column := VBoxContainer.new()
	info_panel.add_child(column)
	var title := Label.new()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := Label.new()
	body.text = content
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	add_button(column, "QUAY LẠI", close_info)
	column.get_child(column.get_child_count() - 1).grab_focus()

func close_info() -> void:
	if is_instance_valid(info_panel):
		info_panel.queue_free()
		info_panel = null

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(info_panel) and event.is_action_pressed("ui_cancel"):
		close_info()
		get_viewport().set_input_as_handled()
