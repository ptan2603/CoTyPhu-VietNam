extends Control

const Branding = preload("res://scripts/ui/branding.gd")

signal replay_requested
signal lobby_requested
signal leave_requested

var content: VBoxContainer
var details: VBoxContainer
var replay_button: Button
var lobby_button: Button
var leave_button: Button
var results: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Branding.build_theme()
	Branding.add_background(self)
	# CanvasLayer parent: keep the panel inside the actual viewport.
	get_viewport().size_changed.connect(_fit_viewport)
	_fit_viewport()
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Branding.panel_style())
	margin.add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = false
	scroll.clip_contents = true
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root.add_child(footer)
	replay_button = Button.new()
	replay_button.text = "CHƠI LẠI"
	replay_button.custom_minimum_size.y = 48
	replay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_button.custom_minimum_size.y = 48
	replay_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(replay_button)
	replay_button.pressed.connect(_replay)
	lobby_button = Button.new()
	lobby_button.text = "VỀ PHÒNG CHỜ (GIỮ KẾT NỐI)"
	lobby_button.custom_minimum_size.y = 44
	lobby_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby_button.custom_minimum_size.y = 48
	lobby_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(lobby_button)
	lobby_button.pressed.connect(func(): lobby_requested.emit())
	lobby_button.hide()
	leave_button = Button.new()
	leave_button.text = "RỜI PHÒNG (NGẮT KẾT NỐI)"
	leave_button.custom_minimum_size.y = 44
	leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_button.custom_minimum_size.y = 48
	leave_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(leave_button)
	leave_button.pressed.connect(func(): leave_requested.emit())
	leave_button.hide()
	hide()

func _fit_viewport() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = get_viewport_rect().size

func configure_online(host: bool) -> void:
	replay_button.text = "CHƠI LẠI ONLINE" if host else "CHỜ HOST CHỌN TRẬN TIẾP THEO"
	replay_button.disabled = not host
	lobby_button.visible = host
	leave_button.show()


func add_line(parent: VBoxContainer, value: String, font_size: int = 16, tint: Color = Color.WHITE) -> void:
	var label := Label.new()
	label.text = value
	if font_size >= 22:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)

func show_results(rows: Array[Dictionary], reason: String, rounds: int, elapsed: float, mode: String) -> void:
	results = rows.duplicate(true)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var winners: PackedStringArray = []
	for row in results:
		if int(row["rank"]) == 1 and not bool(row["bankrupt"]):
			winners.append(str(row["name"]))
	Branding.add_logo(content, 84)
	add_line(content, "TRẬN ĐẤU KẾT THÚC", 26, Color("#FFCA28"))
	add_line(content, "Chiến thắng: " + ", ".join(winners) if not winners.is_empty() else "Không có người chiến thắng", 22, Color("#81C784"))
	var seconds := maxi(0, int(elapsed))
	var duration := "%02d:%02d:%02d" % [int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60]
	add_line(content, "%s | Vòng %d | %s" % [mode, rounds, duration])
	add_line(content, "Lý do: " + ("Độc quyền 4 bến xe" if reason == "station_monopoly" else ("Hết thời gian" if reason == "time_limit" else "Điều kiện sinh tồn")))
	add_line(content, "BẢNG XẾP HẠNG — Chọn người chơi để xem thống kê", 20)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	content.add_child(columns)
	var ranking := VBoxContainer.new()
	ranking.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(ranking)
	for i in range(results.size()):
		var row: Dictionary = results[i]
		var button := Button.new()
		button.text = "#%d  %s | %s" % [row["rank"], row["name"], "Phá sản" if row["bankrupt"] else "$%d" % row["total"]]
		var rank := int(row["rank"])
		var player_id := int(row.get("id", -1))
		if player_id >= 0 and player_id < 6:
			button.icon = load("res://assets/images/avatars/player_%d.png" % (player_id + 1)) as Texture2D
		button.add_theme_constant_override("icon_max_width", 40)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = str(row["name"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_color_override("font_color", Color("#E8D39C") if rank == 1 else Color("#F5E8C6"))
		button.custom_minimum_size.y = 52
		button.pressed.connect(_show_details.bind(i))
		ranking.add_child(button)
	details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(details)
	if not results.is_empty():
		_show_details(0)
	replay_button.disabled = false
	show()
	replay_button.grab_focus()

func _show_details(index: int) -> void:
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	if index < 0 or index >= results.size(): return
	var row: Dictionary = results[index]
	add_line(details, "THỐNG KÊ — " + str(row["name"]), 20, Color("#FFCA28"))
	for pair in [["Tiền mặt", "cash"], ["Giá trị tài sản", "asset_value"], ["Tổng tài sản", "total"], ["Số tài sản", "property_count"], ["Bất động sản", "residential_count"], ["Nhà", "houses"], ["Khách sạn", "hotels"]]:
		add_line(details, "%s: %d" % [pair[0], int(row.get(pair[1], 0))])
	var stats: Dictionary = row.get("stats", {})
	for pair in [["Tổng tiền nhận", "money_earned"], ["Tổng tiền chi", "money_spent"], ["Tiền thuê nhận", "rent_received"], ["Tiền thuê trả", "rent_paid"], ["Thuế", "tax_paid"], ["Phí ra tù", "jail_fees"], ["Phí thăm tù", "visit_fees"], ["Số lần vào tù", "jail_entries"], ["Thẻ Cơ Hội", "chance_cards"], ["Thẻ Khí Vận", "fortune_cards"], ["Lễ hội", "festivals"], ["Thanh lý", "liquidated"], ["Tung xúc xắc", "dice_rolls"], ["Tung đôi", "doubles"], ["Vòng phá sản", "bankruptcy_round"], ["Lượt phá sản", "bankruptcy_turn"]]:
		add_line(details, "%s: %d" % [pair[0], int(stats.get(pair[1], 0))])

func _replay() -> void:
	replay_button.disabled = true
	replay_requested.emit()
