extends Control

const Settings = preload("res://scripts/ui/game_settings.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")

@export_file("*.tscn") var game_scene: String = ""
@export_file("*.tscn") var lobby_scene: String = ""
var setup: VBoxContainer
var count: SpinBox
var mode: OptionButton
var minutes: SpinBox
var status: Label

func _ready() -> void:
	AudioManager.play_music("menu")
	theme = preload("res://scripts/ui/ui_theme.gd").build()
	Settings.apply(Settings.load_values())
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
	root.add_theme_constant_override("separation", 12)
	center.add_child(root)
	var title := Label.new()
	title.text = "CỜ TỶ PHÚ VIỆT NAM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color("#E8D39C"))
	root.add_child(title)
	add_button(root, "CHƠI OFFLINE", func(): setup.show())
	add_button(root, "MULTIPLAYER ONLINE", open_lobby)
	add_button(root, "CÀI ĐẶT", open_settings)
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
	add_button(setup, "QUAY LẠI", func(): setup.hide())
	setup.hide()
	if not OS.has_feature("web"):
		add_button(root, "THOÁT GAME", func(): get_tree().quit())
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(status)
	add_label(root, "v0.0.23.1")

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
