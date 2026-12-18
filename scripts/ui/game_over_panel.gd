extends Control
const Rules = preload("res://scripts/core/match_rules.gd")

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
var ranking_box: VBoxContainer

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

# Share one small viewport across all tied winners, inside the scrolling area.
func _podium(champions: Array[Dictionary]) -> void:
	if champions.is_empty():
		Branding.add_logo(content, 84)
		return
	var view := TextureRect.new()
	view.name = "Winners"
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.custom_minimum_size.y = 116
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(view)
	var world := SubViewport.new()
	world.size = Vector2i(204 * champions.size(), 232)
	world.own_world_3d = true
	world.transparent_bg = true
	world.gui_disable_input = true
	world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(world)
	view.texture = world.get_texture()
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.45
	cam.position = Vector3(0, 3.2, 9)
	cam.look_at(Vector3(0, 1.46, 0))
	cam.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E5F2FF")
	env.ambient_light_energy = 0.72
	cam.environment = env
	for pos in [Vector3(-3, 5, 4), Vector3(3, 4, -3)]:
		var light := DirectionalLight3D.new()
		world.add_child(light)
		light.position = pos
		light.look_at(Vector3.ZERO)
		light.light_energy = 0.94
		light.light_color = Color("#FFE7CB")
	var players := get_node_or_null("../../PlayerManager")
	for i in champions.size():
		var row := champions[i]
		var seat := int(row.get("id", 0))
		var player: PlayerData = players.get_player(seat) if players != null else null
		var tint: Color = player.player_color if player != null else NetworkManager.TOKEN_COLORS[clampi(seat, 0, 5)]
		var actor := preload("res://scripts/pho_hoi/actor.gd").new()
		actor.name = "Winner%d" % i
		world.add_child(actor)
		actor.position.x = (i - (champions.size() - 1) * 0.5) * 2.72
		actor.setup(clampi(int(row.get("character_id", seat)), 0, preload("res://scripts/pho_hoi/identity.gd").NAMES.size()-1), tint, false)
		actor.victory()

func show_results(rows: Array[Dictionary], reason: String, rounds: int, elapsed: float, mode: String) -> void:
	results = rows.duplicate(true)
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var winners: PackedStringArray = []
	var champions: Array[Dictionary] = []
	for row in results:
		if int(row["rank"]) == 1 and (row.has("team") or not bool(row["bankrupt"])):
			winners.append(str(row["name"]))
			champions.append(row)
	_podium(champions)
	add_line(content, "TRẬN ĐẤU KẾT THÚC", 26, Color("#FFCA28"))
	add_line(content, "Chiến thắng: " + ", ".join(winners) if not winners.is_empty() else "Không có người chiến thắng", 22, Color("#81C784"))
	var seconds := maxi(0, int(elapsed))
	var duration := "%02d:%02d:%02d" % [int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60]
	add_line(content, "%s | Vòng %d | %s" % [mode, rounds, duration])
	add_line(content, "Lý do: " + str(Rules.REASONS.get(reason,"Kết thúc")))
	ranking_box = VBoxContainer.new()
	content.add_child(ranking_box)
	add_line(ranking_box, "BẢNG XẾP HẠNG — Chọn người chơi để xem thống kê", 20)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	ranking_box.add_child(columns)
	var ranking := VBoxContainer.new()
	ranking.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(ranking)
	for i in range(results.size()):
		var row: Dictionary = results[i]
		var button := Button.new()
		button.text = "#%d  %s | %s" % [row["rank"], ("[%s] "%row.team if row.has("team") else "") + row["name"], "Phá sản" if row["bankrupt"] else "$%d" % row["total"]]
		var rank := int(row["rank"])
		var player_id := int(row.get("id", -1))
		if player_id >= 0 and player_id < 6:
			button.icon = preload("res://scripts/pho_hoi/catalog.gd").FACES[clampi(int(row.get("character_id", player_id)), 0, preload("res://scripts/pho_hoi/identity.gd").NAMES.size()-1)]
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
	for pair in [["Tổng tiền nhận", "money_earned"], ["Tổng tiền chi", "money_spent"], ["Tiền thuê nhận", "rent_received"], ["Tiền thuê trả", "rent_paid"], ["Thuế", "tax_paid"], ["Phí ra tù", "jail_fees"], ["Phí thăm tù", "visit_fees"], ["Số lần vào tù", "jail_entries"], ["Thẻ Cơ Hội", "chance_cards"], ["Thẻ Khí Vận", "fortune_cards"], ["Lễ hội", "festivals"], ["Thanh lý", "liquidated"], ["Tung xúc xắc", "dice_rolls"], ["Tung đôi", "doubles"], ["Cấp đã xây", "built"], ["Khách sạn đã xây", "hotels_built"], ["Vòng phá sản", "bankruptcy_round"], ["Lượt phá sản", "bankruptcy_turn"]]:
		add_line(details, "%s: %d" % [pair[0], int(stats.get(pair[1], 0))])

func _replay() -> void:
	replay_button.disabled = true
	replay_requested.emit()

func show_journal(journal: RefCounted) -> void:
	if journal.result < 0:
		add_line(content, "Chưa ghi được thống kê. Hãy kiểm tra dung lượng và tệp lịch sử.", 18, Color("#ff9687"))
	if journal.entry.is_empty():
		return
	var nav := HFlowContainer.new()
	nav.alignment = FlowContainer.ALIGNMENT_CENTER
	content.add_child(nav)
	content.move_child(nav,ranking_box.get_index())
	var plot := VBoxContainer.new()
	content.add_child(plot)
	add_line(plot,"TỔNG TÀI SẢN QUA TỪNG VÒNG",20,Color("#FFD383"))
	preload("res://scripts/ui/wealth_chart.gd").add_to(plot,journal.entry)
	var pages: Array[Control] = [ranking_box,plot]
	var names := ["Kết quả trận","Biểu đồ tài sản"]
	var recap := VBoxContainer.new()
	content.add_child(recap)
	pages.append(recap)
	names.append("Dấu ấn" if journal.earned.is_empty() else "Dấu ấn  +%d"%journal.earned.size())
	if not journal.earned.is_empty():
		add_line(recap,"HUY HIỆU MỚI CỦA BẠN",20,Color("ffd383"))
		add_line(recap,"   •   ".join(journal.earned),19,Color("8be3cb"))
	var events := preload("res://scripts/core/match_highlights.gd")
	var top: Array = journal.entry.get("highlights",{}).get("deals",[])
	add_line(recap,"GIAO DỊCH LỚN NHẤT",20,Color("ffd383"))
	if top.is_empty(): add_line(recap,"Trận này chưa có giao dịch được ghi lại.",18)
	for d in top.slice(0,5):
		add_line(recap,"$%d   •   %s   •   %s"%[d[5],events.TYPES[int(d[0])],events.describe(journal.entry,d)],18)
	if not journal.standings.is_empty():
		var room := VBoxContainer.new()
		content.add_child(room)
		names.append("Xếp hạng nhóm")
		pages.append(room)
		add_line(room,"NHÓM VỪA CHƠI   •   THEO LỊCH SỬ ONLINE CỦA HOST",20, Color("#FFD383"))
		for item in journal.standings:
			add_line(room,"#%d   %s     •     Thắng %d/%d     •     %.1f%%" % [item.place,item.name,item.wins,item.played,item.rate],20)
	for i in pages.size():
		var tab := Button.new()
		tab.text = names[i]
		nav.add_child(tab)
		tab.pressed.connect(_journal_tab.bind(i,pages,nav))
	_journal_tab(0,pages,nav)

func _journal_tab(index: int, pages: Array[Control], nav: HFlowContainer) -> void:
	for i in pages.size():
		pages[i].visible = index == i
		var tab := nav.get_child(i) as Button
		for state in ["normal","hover","pressed"]:
			tab.remove_theme_stylebox_override(state)
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			tab.remove_theme_color_override(key)
		if index == i:
			preload("res://scripts/ui/ui_theme.gd").night_action(tab)
