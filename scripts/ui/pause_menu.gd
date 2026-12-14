extends Control

signal resume_requested
signal leave_requested
signal settings_closed
const Branding = preload("res://scripts/ui/branding.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")
var settings: Control
var confirm: VBoxContainer
var actions: VBoxContainer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Branding.build_theme()
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.06, 0.08, 0.82)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	actions = VBoxContainer.new()
	actions.custom_minimum_size.x = 300
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Branding.panel_style())
	center.add_child(panel)
	panel.add_child(actions)
	Branding.add_logo(actions, 90)
	var title := Label.new()
	title.text = "MENU TRẬN ĐẤU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	actions.add_child(title)
	var note := Label.new()
	note.text = "Online: trận đấu vẫn tiếp tục" if NetworkManager.match_started else "Offline: trận đấu vẫn tiếp tục"
	actions.add_child(note)
	button(actions, "TIẾP TỤC", func(): resume_requested.emit())
	button(actions, "CÀI ĐẶT", open_settings)
	button(actions, "RỜI TRẬN", func(): confirm.show())
	confirm = VBoxContainer.new()
	actions.add_child(confirm)
	var warning := Label.new()
	warning.text = "Rời trận sẽ mất tiến trình.\nOnline: có thể kết thúc trận của cả phòng."
	confirm.add_child(warning)
	button(confirm, "XÁC NHẬN RỜI TRẬN", func(): leave_requested.emit())
	button(confirm, "HỦY", func(): confirm.hide())
	confirm.hide()
	hide()

func button(parent: VBoxContainer, text_value: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text_value
	b.custom_minimum_size.y = 44
	parent.add_child(b)
	b.pressed.connect(action)

func open_settings() -> void:
	if is_instance_valid(settings): return
	settings = SettingsPanel.new()
	add_child(settings)
	settings.tree_exited.connect(func(): settings = null; settings_closed.emit())

func back() -> void:
	if is_instance_valid(settings):
		settings.queue_free()
	else:
		resume_requested.emit()
