extends PanelContainer

signal closed
const UI = preload("res://scripts/ui/ui_theme.gd")
const Records = preload("res://scripts/core/offline_records.gd")
const Branding = preload("res://scripts/ui/branding.gd")
var profile_name: LineEdit
var status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Branding.build_theme()
	add_theme_stylebox_override("panel", Branding.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var heading := HBoxContainer.new()
	column.add_child(heading)
	var title := _label(heading, "HỒ SƠ & LỊCH SỬ OFFLINE", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	_button(heading, "QUAY LẠI", func(): closed.emit())
	_label(column, "Tên của người chơi ở ghế 1 trong trận Offline mới. Không ảnh hưởng tên Online.", 17)
	var data := Records.load_records()
	var edit := HBoxContainer.new()
	column.add_child(edit)
	profile_name = LineEdit.new()
	profile_name.placeholder_text = "Người chơi 1 (mặc định)"
	profile_name.text = data["profile_name"]
	profile_name.max_length = 24
	profile_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_child(profile_name)
	UI.emphasize(_button(edit, "LƯU TÊN", _save_profile))
	profile_name.text_submitted.connect(func(_value: String): _save_profile())
	status = _label(column, "Hồ sơ và lịch sử chỉ lưu trên máy này.", 16)
	_add_stats(column, Records.stats_summary(data))
	column.add_child(HSeparator.new())
	_label(column, "30 TRẬN HOÀN TẤT GẦN ĐÂY", 20)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var matches := VBoxContainer.new()
	matches.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	matches.add_theme_constant_override("separation", 8)
	scroll.add_child(matches)
	if data["history"].is_empty():
		_label(matches, "Chưa có trận Offline hoàn tất. Rời giữa trận không tính vào lịch sử.", 17)
	for entry in data["history"]:
		_match_card(matches, entry)

func _add_stats(parent: VBoxContainer, stats: Dictionary) -> void:
	_label(parent, "THỐNG KÊ CÁ NHÂN", 20)
	var grid := GridContainer.new()
	grid.name = "PersonalStats"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	parent.add_child(grid)
	var rate := ("%.1f%%" % stats["win_rate"]).replace(".", ",") if stats["played"] > 0 else "—"
	for entry in [["Đã chơi", str(stats["played"])], ["Thắng", str(stats["wins"])],
		["Hòa hạng 1", str(stats["ties"])], ["Thua", str(stats["losses"])], ["Tỉ lệ thắng", rate]]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := Branding.panel_style()
		style.bg_color = Color("#203C30")
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 7
		style.content_margin_bottom = 7
		tile.add_theme_stylebox_override("panel", style)
		grid.add_child(tile)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		tile.add_child(column)
		var value := _label(column, entry[1], 24)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_color_override("font_color", Color("#E5C77F"))
		_label(column, entry[0], 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(parent, "Chỉ tính trận Offline đã hoàn tất của bạn. Hòa hạng 1 không tính là thắng.", 16)

func _match_card(parent: Container, entry: Dictionary) -> void:
	var card := PanelContainer.new()
	var style := Branding.panel_style()
	style.bg_color = Color("#203C30")
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	var stamp := Time.get_datetime_dict_from_unix_time(int(entry.get("ended_at", 0)) + int(Time.get_time_zone_from_system()["bias"]) * 60)
	var seconds := maxi(0, int(entry.get("duration", 0)))
	var title := _label(column, "%02d/%02d/%04d  %02d:%02d   •   %s   •   Vòng %d   •   %02d:%02d:%02d" % [
		stamp["day"], stamp["month"], stamp["year"], stamp["hour"], stamp["minute"], str(entry.get("mode", "")), int(entry.get("rounds", 0)), int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60], 18)
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	for row in entry["players"]:
		var tag := " (Bạn)" if row.get("profile") == Records.PROFILE_ID else (" (Máy)" if row.get("bot", false) else "")
		var value := "Phá sản" if row.get("bankrupt", false) else "Tổng tài sản: $%d" % int(row.get("total", 0))
		_label(column, "#%d   %s%s   •   %s" % [int(row.get("rank", 0)), str(row.get("name", "")), tag, value], 17)

func _save_profile() -> void:
	var cleaned := Records.clean_name(profile_name.text)
	var error := Records.save_profile(cleaned)
	if error == OK:
		profile_name.text = cleaned
		status.text = "Đã lưu tên. Tên mới áp dụng từ trận Offline tiếp theo."
	elif error == ERR_INVALID_PARAMETER:
		status.text = "Bạn cần nhập tên trước khi lưu."
	else:
		status.text = "Không lưu được hồ sơ (%d)." % error

func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _button(parent: Container, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(125, 44)
	parent.add_child(button)
	button.pressed.connect(action)
	return button
