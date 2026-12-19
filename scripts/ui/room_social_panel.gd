extends Control

signal closed

const UI = preload("res://scripts/ui/ui_theme.gd")
const TEXT_LIMIT := NetworkManager.SOCIAL_TEXT_MAX
const ROW_LIMIT := NetworkManager.SOCIAL_HISTORY_MAX
const TEXT := 0
const PRESET := 1
const EMOTE := 2

var _card: PanelContainer
var _history: ScrollContainer
var _scroll_queued := false
var _messages: VBoxContainer
var _composer: LineEdit
var _send: Button
var _close: Button
var _status: Label
var _count: Label
var _suggestions: Array[GridContainer] = []
var _shortcuts: Array[Button] = []
var _focus_order: Array[Control] = []

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	theme = UI.night()

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.065, 0.78)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card = PanelContainer.new()
	_card.name = "SocialCard"
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 20, UI.NIGHT_LINE, 14))
	add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	_card.add_child(content)

	var header := HBoxContainer.new()
	content.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", 1)
	header.add_child(heading)
	_label(heading, "Trò chuyện phòng", 24)
	var caption := _label(heading, "Chỉ người trong phòng thấy tin. Trận Online vẫn tiếp tục.", 13, UI.NIGHT_MUTED)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_close = _button(header, "Đóng", _dismiss)
	_close.name = "CloseSocialButton"
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var inset := PanelContainer.new()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 12, UI.NIGHT_LINE, 6))
	content.add_child(inset)

	_history = ScrollContainer.new()
	_history.name = "ChatHistory"
	_history.custom_minimum_size.y = 60
	_history.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(_history)
	_messages = VBoxContainer.new()
	_messages.name = "ChatMessages"
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_messages.add_theme_constant_override("separation", 5)
	_history.add_child(_messages)

	var pick := TabBar.new()
	pick.add_tab("Câu nhanh")
	pick.add_tab("Biểu cảm")
	pick.add_theme_font_size_override("font_size",16)
	content.add_child(pick)
	_build_shortcuts(content, PRESET, NetworkManager.SOCIAL_PRESETS)
	_build_shortcuts(content, EMOTE, NetworkManager.SOCIAL_EMOTES)
	_suggestions[1].hide()
	pick.tab_changed.connect(func(i:int):
		_suggestions[0].visible=i==0
		_suggestions[1].visible=i==1
	)

	var compose_row := HBoxContainer.new()
	compose_row.add_theme_constant_override("separation", 8)
	content.add_child(compose_row)
	_composer = LineEdit.new()
	_composer.name = "ChatInput"
	_composer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_composer.custom_minimum_size.y = 36
	_composer.add_theme_font_size_override("font_size", 16)
	_composer.placeholder_text = "Nhập tin nhắn…"
	_composer.max_length = TEXT_LIMIT
	_composer.text_changed.connect(_on_text_changed)
	_composer.text_submitted.connect(func(_value: String) -> void: _send_text())
	compose_row.add_child(_composer)
	_send = _button(compose_row, "Gửi", _send_text)
	_send.name = "SendChatButton"
	UI.night_action(_send)

	var footer := HBoxContainer.new()
	content.add_child(footer)
	_status = _label(footer, "", 13, UI.NIGHT_MUTED)
	_status.name = "ChatStatus"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_count = _label(footer, "", 13, UI.NIGHT_MUTED)
	_count.name = "ChatCount"

	_focus_order.assign([_close,pick])
	for shortcut in _shortcuts:
		_focus_order.append(shortcut)
	_focus_order.append(_composer)
	_focus_order.append(_send)
	resized.connect(_resize_card)
	visibility_changed.connect(_on_visible)
	NetworkManager.social_changed.connect(_refresh_history)
	NetworkManager.connection_changed.connect(_refresh_availability)
	NetworkManager.players_changed.connect(_refresh_availability)
	_resize_card()
	_refresh_availability()

func _label(parent: Container, text_value: String, font_size: int, color: Color = UI.NIGHT_TEXT) -> Label:
	var result := Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(result)
	return result

func _button(parent: Container, text_value: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.add_theme_font_size_override("font_size", 15)
	button.custom_minimum_size.y = 36
	parent.add_child(button)
	button.pressed.connect(on_press)
	return button

func _build_shortcuts(parent: Container, kind: int, labels: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 5)
	parent.add_child(grid)
	_suggestions.append(grid)
	for index in labels.size():
		var button := _button(grid, str(labels[index]), _send_shortcut.bind(kind, index))
		button.custom_minimum_size = Vector2(70, 35)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = str(labels[index])
		_shortcuts.append(button)

func _resize_card() -> void:
	for grid in _suggestions:
		grid.columns = 2 if size.x < 520.0 else 4
	var target := Vector2(minf(740.0, size.x - 24.0), minf(590.0, size.y - 24.0))
	_card.offset_left = -target.x * 0.5
	_card.offset_right = target.x * 0.5
	_card.offset_top = -target.y * 0.5
	_card.offset_bottom = target.y * 0.5

func _on_visible() -> void:
	if not is_visible_in_tree():
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			focused.release_focus()
		return
	_refresh_availability()
	_refresh_history(true)
	_focus_on_open.call_deferred()

func _focus_on_open() -> void:
	if not is_visible_in_tree():
		return
	# Keep the keyboard closed until the player taps on touch devices.
	if _composer.editable and not DisplayServer.is_touchscreen_available():
		_composer.grab_focus()
	else:
		_close.grab_focus()

func _refresh_availability() -> void:
	var available := NetworkManager.local_registered()
	_composer.editable = available
	for button in _shortcuts:
		button.disabled = not available
	_status.text = "" if available else "Chờ kết nối lại với phòng…"
	_on_text_changed(_composer.text)

func _on_text_changed(value: String) -> void:
	_count.text = "%d/%d" % [value.length(), TEXT_LIMIT]
	_send.disabled = not _composer.editable or value.strip_edges().is_empty()

func _send_text() -> void:
	if _send.disabled:
		return
	if _submit(TEXT, _composer.text.strip_edges()):
		_composer.clear()
		_on_text_changed(_composer.text)
		if not DisplayServer.is_touchscreen_available():
			_composer.grab_focus()

func _send_shortcut(kind: int, index: int) -> void:
	if _submit(kind, str(index)) and NetworkManager.match_started:
		_dismiss()

func _submit(kind: int, payload: String) -> bool:
	if not is_visible_in_tree():
		return false
	if not NetworkManager.local_registered():
		_refresh_availability()
		return false
	if not NetworkManager.submit_social(kind, payload):
		_status.text = "Chưa thể gửi. Hãy thử lại sau giây lát."
		return false
	_status.text = ""
	return true

func _refresh_history(force_scroll: bool = false) -> void:
	if not is_visible_in_tree():
		return
	var bar := _history.get_v_scroll_bar()
	var at_bottom := bar.value + bar.page >= bar.max_value - 8.0
	for child in _messages.get_children():
		_messages.remove_child(child)
		child.queue_free()
	var rows: Array[Dictionary] = NetworkManager.social_messages
	if rows.is_empty():
		_label(_messages, "Chưa có tin nhắn. Gửi lời chào nhé!", 15, UI.NIGHT_MUTED)
	else:
		for index in range(maxi(0, rows.size() - ROW_LIMIT), rows.size()):
			_add_message(rows[index])
	if (force_scroll or at_bottom) and not _scroll_queued:
		_scroll_queued = true
		_scroll_to_latest.call_deferred()

func _add_message(entry: Dictionary) -> void:
	var bubble := PanelContainer.new()
	var kind := int(entry.get("kind", TEXT))
	bubble.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_RAISED, 9, Color.TRANSPARENT, 7))
	_messages.add_child(bubble)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 1)
	bubble.add_child(lines)

	var sender := str(entry.get("name", "Người chơi"))
	if kind == EMOTE:
		sender += "  ·  Biểu cảm"
	var name_label := _label(lines, sender, 13, UI.NIGHT_MINT)
	name_label.clip_text = true
	var body := _label(lines, str(entry.get("text", "")), 16)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _scroll_to_latest() -> void:
	# Container heights and scrollbar bounds update after the new labels are laid out.
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll_queued = false
	if is_visible_in_tree():
		_history.scroll_vertical = ceili(_history.get_v_scroll_bar().max_value)

func _dismiss() -> void:
	if is_visible_in_tree():
		hide()
		closed.emit()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var pressed_escape: bool = event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE)
	if pressed_escape or event.is_action_pressed("ui_cancel"):
		_dismiss()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		var usable: Array[Control] = []
		for control in _focus_order:
			if not control.is_visible_in_tree() or (control is BaseButton and control.disabled):
				continue
			if control == _composer and not _composer.editable:
				continue
			usable.append(control)
		var index := usable.find(get_viewport().gui_get_focus_owner())
		var step := -1 if event.is_action_pressed("ui_focus_prev") else 1
		if index < 0:
			index = 0 if step == 1 else usable.size() - 1
		else:
			index = posmod(index + step, usable.size())
		usable[index].grab_focus()
		get_viewport().set_input_as_handled()
