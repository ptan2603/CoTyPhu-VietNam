extends Control

signal resume_requested
signal leave_requested
signal settings_closed
signal network_requested
const OFFLINE_SAVE = preload("res://scripts/core/offline_checkpoint.gd")
const UI = preload("res://scripts/ui/ui_theme.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
var settings: Control
var settings_button: Button
var shade: ColorRect
var leave_dialog: CenterContainer
var leave_cancel: Button
var leave_button: Button
var menu_scroll: ScrollContainer
var leave_warning: Label
var current_match_saved: bool = false
var actions: VBoxContainer
var checkpoint_note: Label
var checkpoint_button: Button
var checkpoint_is_offline: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.night()
	shade = ColorRect.new()
	shade.color = Color(0.025, 0.04, 0.065, 0.76)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	menu_scroll = scroll
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	actions = VBoxContainer.new()
	actions.custom_minimum_size.x = 352
	actions.add_theme_constant_override("separation", 10)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 20, Color.TRANSPARENT, 22))
	center.add_child(panel)
	panel.add_child(actions)
	var title := Label.new()
	title.text = "Menu trận đấu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	actions.add_child(title)
	var note := Label.new()
	note.text = "Online: trận đấu vẫn tiếp tục" if NetworkManager.match_started else "Offline: tạm dừng đồng hồ"
	note.add_theme_color_override("font_color", UI.NIGHT_MUTED)
	note.add_theme_font_size_override("font_size", 17)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(note)
	UI.night_action(button(actions, "TIẾP TỤC", func(): resume_requested.emit()))
	if NetworkManager.match_started: button(actions,"KẾT NỐI   ·   N",func(): network_requested.emit())
	settings_button = button(actions, "CÀI ĐẶT", open_settings)
	leave_button = button(actions, "RỜI TRẬN", open_leave_confirmation)
	_build_leave_confirmation()
	hide()

func button(parent: Container, text_value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size.y = 44
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _build_leave_confirmation() -> void:
	leave_dialog = CenterContainer.new()
	leave_dialog.name = "LeaveConfirmation"
	add_child(leave_dialog)
	leave_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 420
	var style := UI.night_panel(UI.NIGHT_SURFACE, 20, Color.TRANSPARENT, 22)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 12
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	leave_dialog.add_child(card)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)
	var title := Label.new()
	title.text = "Rời trận?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", UI.NIGHT_TEXT)
	box.add_child(title)
	leave_warning = Label.new()
	leave_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	leave_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	leave_warning.add_theme_font_size_override("font_size", 19)
	leave_warning.add_theme_color_override("font_color", UI.NIGHT_MUTED)
	box.add_child(leave_warning)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	leave_cancel = button(buttons, "HỦY", close_leave_confirmation)
	var confirm_button := button(buttons, "XÁC NHẬN RỜI", _confirm_leave)
	for action in [leave_cancel, confirm_button]:
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.custom_minimum_size.y = 46
	UI.night_action(confirm_button, true)
	leave_dialog.hide()

func open_leave_confirmation() -> void:
	if not is_visible_in_tree() or leave_dialog.visible or is_instance_valid(settings):
		return
	if NetworkManager.match_started:
		leave_warning.text = "Bạn sẽ rời trận Online." if not NetworkManager.is_host else "Bạn là chủ phòng. Rời trận có thể kết thúc trận của cả phòng."
	else:
		leave_warning.text = "Tiến trình kể từ lần lưu Offline gần nhất sẽ mất." if current_match_saved else "Trận này chưa được lưu. Tiến trình hiện tại sẽ mất khi bạn rời."
	menu_scroll.hide()
	leave_dialog.show()
	leave_cancel.grab_focus()

func close_leave_confirmation(restore_focus: bool = true) -> void:
	if not leave_dialog.visible:
		return
	leave_dialog.hide()
	menu_scroll.show()
	if restore_focus:
		leave_button.grab_focus()

func _confirm_leave() -> void:
	if leave_dialog.is_visible_in_tree() and not is_instance_valid(settings):
		close_leave_confirmation(false)
		leave_requested.emit()

func add_checkpoint_controls(action: Callable, offline: bool = false) -> void:
	checkpoint_is_offline = offline
	checkpoint_button = Button.new()
	checkpoint_button.custom_minimum_size.y = 44
	checkpoint_button.pressed.connect(_browse.bind(action))
	actions.add_child(checkpoint_button)
	actions.move_child(checkpoint_button, leave_button.get_index())
	update_checkpoint_button()
	checkpoint_note = Label.new()
	checkpoint_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	checkpoint_note.hide()
	actions.add_child(checkpoint_note)
	actions.move_child(checkpoint_note, checkpoint_button.get_index() + 1)


var browser: Control

func _browse(callback: Callable) -> void:
	if is_instance_valid(browser): return
	menu_scroll.hide()
	browser = preload("res://scripts/ui/save_browser.gd").new()
	browser.online = not checkpoint_is_offline
	browser.write_action = callback
	browser.closed.connect(func():
		browser = null
		menu_scroll.show()
		checkpoint_button.grab_focus())
	add_child(browser)

func update_checkpoint_button() -> void:
	checkpoint_button.text = "LƯU TRẬN OFFLINE" if checkpoint_is_offline else "LƯU TRẬN ONLINE"

func show_checkpoint_note(text_value: String) -> void:
	checkpoint_note.text = text_value
	checkpoint_note.show()


func open_settings() -> void:
	if not is_visible_in_tree() or is_instance_valid(settings) or leave_dialog.visible:
		return
	# The pause menu owns these layers; settings never changes sibling visibility.
	menu_scroll.hide()
	shade.hide()
	settings = SettingsPanel.new()
	settings.preview_in_match = true
	settings.tree_exited.connect(_on_settings_closed)
	add_child(settings)

func _on_settings_closed() -> void:
	settings = null
	if not is_inside_tree() or is_queued_for_deletion():
		return
	shade.show()
	menu_scroll.visible = not leave_dialog.visible
	if settings_button.is_visible_in_tree():
		settings_button.grab_focus()
	settings_closed.emit()

func back() -> void:
	if is_instance_valid(browser):
		browser.close()
	elif leave_dialog.visible:
		close_leave_confirmation()
	elif is_instance_valid(settings):
		settings.queue_free()
	else:
		resume_requested.emit()
