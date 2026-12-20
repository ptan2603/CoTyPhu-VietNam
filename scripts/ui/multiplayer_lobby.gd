
extends Control
const Rules = preload("res://scripts/core/match_rules.gd")

const UI = preload("res://scripts/ui/ui_theme.gd")
const RoomSocialPanel = preload("res://scripts/ui/room_social_panel.gd")
const Branding = preload("res://scripts/ui/branding.gd")

@export_file("*.tscn") var game_scene: String = ""
var ready_button: Button
var mode_select: OptionButton
var rule_button: Button
var rule_panel: Control
var previous_fast := {}
var minutes_input: SpinBox
var money_input: SpinBox
var color_select: OptionButton
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
var character_button: Button
var picker: CanvasLayer

var name_input: LineEdit
var address_input: LineEdit

var online_button: Button
var restore_button: Button
var copy_button: Button
var tunnel_label: Label
var notice_label: Label
var invite_panel: Panel
var setup_panel: Panel
var room_controls: Panel
var lobby_shell: Control
var join_button: Button
var leave_button: Button
var room_chat_button: Button
var room_social: Control
var retry_clock: Timer
var back_button: Button
var start_button: Button


var status_label: Label
var player_count_label: Label

var players_list: VBoxContainer
var latency_labels: Dictionary = {}


func _ready() -> void:
	AudioManager.play_music("menu")
	AudioManager.play_sfx("turn_change")
	theme = UI.night()
	NetworkManager.lobby_scene_path = scene_file_path
	NetworkManager.main_scene_path = game_scene if not game_scene.is_empty() else NetworkManager.main_scene_path
	create_interface()
	NetworkManager.tunnel.changed.connect(_refresh_tunnel)
	_refresh_tunnel()
	NetworkManager.latency_changed.connect(_refresh_latency)
	if not NetworkManager.local_player_name.is_empty():
		name_input.text = NetworkManager.local_player_name
		address_input.text = NetworkManager.server_address
	if OS.has_feature("web"):
		name_input.text = preload("res://scripts/ui/portal_profile.gd").display_name("Người chơi")
	NetworkManager.match_config_changed.connect(refresh_config)

	NetworkManager.players_changed.connect(
		refresh_players
	)

	NetworkManager.status_changed.connect(
		_on_status_changed
	)

	NetworkManager.connection_changed.connect(
		update_buttons
	)

	refresh_players()
	refresh_config()
	update_buttons()

	_on_status_changed(
		NetworkManager.status_message
	)


	if get_tree().has_meta("open_online_slot"):
		var id := str(get_tree().get_meta("open_online_slot"))
		get_tree().remove_meta("open_online_slot")
		_host_slot.call_deferred(id)

const Architecture = preload("res://scripts/pho_hoi/architecture.gd")
const Stage = preload("res://scripts/pho_hoi/lobby_stage.gd")
const CANVAS := Vector2(1200,674)
const MINT := UI.NIGHT_MINT
const GOLD := UI.GOLD
const MUTED := UI.NIGHT_MUTED
const LINE := Color("#375361")
var stage: Stage
var stage_title: Label
var stage_tag: Label
var heading: Label
var spectator: Label
var seat_column: Panel
var return_self: Button
var portrait_buttons: Array[Button] = []
var seat_buttons := {}
var viewed_id := -1
var preferred := -1
var preview_index := 0
var ready_summary: Label
var connection_badge: Label
var network_button:Button
var network_view:Control
var room_note: Label
var pick_hint: Label
var _notice_time := 0
var _joined_once := false

func _place(parent: Control, item: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(item)
	item.position = Vector2(x,y)
	item.size = Vector2(w,h)

func _panel(parent: Control, x: float, y: float, w: float, h: float, fill := Color("#142532f7"), edge := LINE) -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", UI.night_panel(fill,18,edge,0))
	_place(parent,panel,x,y,w,h)
	return panel

func _label(parent: Control, value: String, x: int, y: int, w: int, h: int, font := 18, tint := UI.NIGHT_TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size",font)
	label.add_theme_color_override("font_color",tint)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = value
	_place(parent,label,x,y,w,h)
	return label

func _action(parent: Control, title: String, x: int, y: int, w: int, h: int, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size",18)
	button.pressed.connect(callback)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		UI.night_action(button)
	_place(parent,button,x,y,w,h)
	return button

func _field(parent: Control, x: int, y: int, w: int) -> LineEdit:
	var field := LineEdit.new()
	field.add_theme_font_size_override("font_size",19)
	field.clear_button_enabled = true
	_place(parent,field,x,y,w,48)
	return field

func create_interface() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Branding.add_background(self)
	lobby_shell = Control.new()
	lobby_shell.name = "Lobby"
	add_child(lobby_shell)
	lobby_shell.size = CANVAS
	resized.connect(_fit_lobby_shell)
	_fit_lobby_shell()
	var header := _panel(lobby_shell,0,0,1200,66,Color("#0e1c29ee"))
	var emblem := _panel(header,14,9,48,48,GOLD,Color.TRANSPARENT)
	var lotus := TextureRect.new()
	lotus.texture = preload("res://assets/images/ui/start_lotus_mark.svg")
	lotus.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_place(emblem,lotus,1,1,46,46)
	_label(header,"PHỐ HỘI",78,0,137,66,25,GOLD)
	heading = _label(header,"Chơi cùng bạn bè",224,0,422,66,25)
	connection_badge = _label(header,"",560,0,266,66,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	network_view=preload("res://scripts/ui/network_panel.gd").new()
	var layer:=CanvasLayer.new()
	layer.layer=40
	add_child(layer)
	layer.add_child(network_view)
	network_view.hide()
	network_button=_action(header,"Kết nối",843,10,155,46,func():
		network_view.refresh()
		network_view.show())
	back_button = _action(header,"Quay lại",1018,10,166,46,_return_to_menu)
	leave_button = _action(header,"Rời phòng",1018,10,166,46,_on_leave_pressed)
	_build_stage()
	_build_setup()
	_build_room()
	var bottom := _panel(lobby_shell,0,610,1200,64,Color("#0e1c29fa"))
	status_label = _label(bottom,"",21,3,720,58,17)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.max_lines_visible = 2
	status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	room_chat_button = _action(bottom,"Chat phòng",756,8,154,48,_open_room_chat)
	ready_button = _action(bottom,"Sẵn sàng",922,8,262,48,NetworkManager.toggle_ready,true)
	start_button = _action(bottom,"Bắt đầu trận",922,8,262,48,NetworkManager.request_start_match,true)
	retry_clock = Timer.new()
	retry_clock.wait_time = 0.25
	retry_clock.timeout.connect(_refresh_online_button)
	add_child(retry_clock)

func _fit_lobby_shell() -> void:
	var zoom := minf(size.x/(CANVAS.x + 34.0), size.y/(CANVAS.y + 28.0))
	lobby_shell.scale = Vector2.ONE * clampf(zoom,0.1,1.48)
	lobby_shell.position = (size - CANVAS * lobby_shell.scale) * 0.5

func _build_stage() -> void:
	var panel := _panel(lobby_shell,0,82,374,512,Color("#10303afb"),Color("#8d7654"))
	stage_tag = _label(panel,"",15,10,344,26,16,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	stage_title = _label(panel,"",10,37,354,41,29,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	stage = Stage.new()
	stage.name = "CharacterPreview"
	_place(panel,stage,10,78,354,310)
	stage.install_tabs(stage_title, _style_selected)

func _build_setup() -> void:
	setup_panel = _panel(lobby_shell,390,82,810,512)
	_label(setup_panel,"Tên của bạn",26,22,158,48,21)
	name_input = _field(setup_panel,192,22,592)
	name_input.text = "Người chơi"
	name_input.max_length = 24
	name_input.select_all_on_focus = true
	var host := _panel(setup_panel,26,93,370,198,Color("#203845"))
	_label(host,"Tạo phòng",18,9,330,42,23,GOLD)
	_label(host,"Nhờ bạn dùng Windows tạo phòng" if OS.has_feature("web") else "Mời tối đa 5 người bạn",18,48,330,28,17,MUTED)
	online_button = _action(host,"Tạo phòng Online",18,84,334,47,_on_online_pressed,true)
	if NetworkManager.has_saved_online():
		restore_button = _action(host,"Mở trận đã lưu",18,140,334,45,_on_restore_pressed)
	else:
		_label(host,"Dán liên kết mời vào ô bên phải." if OS.has_feature("web") else "Chia sẻ liên kết sau khi tạo phòng.",18,139,334,43,17,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var guest := _panel(setup_panel,410,93,374,198,Color("#193340"))
	_label(guest,"Vào phòng",18,9,335,42,23,MINT)
	address_input = _field(guest,18,65,338)
	address_input.placeholder_text = "Dán địa chỉ wss:// của chủ phòng"
	address_input.add_theme_font_size_override("font_size",17)
	address_input.text_submitted.connect(func(_text: String):
		if not join_button.disabled:
			_on_join_pressed())
	join_button = _action(guest,"Tham gia phòng",18,132,338,50,_on_join_pressed)
	_label(setup_panel,"Chọn trước nhân vật",26,307,242,40,22,GOLD)
	pick_hint = _label(setup_panel,"",450,307,334,40,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Catalog.NAMES.size():
		var face := _action(setup_panel,"",26+i*96,356,86,89,_browse.bind(i))
		face.tooltip_text = Catalog.NAMES[i]
		var icon := Catalog.portrait(i,76)
		_place(face,icon,5,6,76,76)
		portrait_buttons.append(face)
	_label(setup_panel,"Nếu nhân vật đã có người chọn, bạn có thể chọn lại trong phòng.",26,456,756,38,17,MUTED)

func _build_room() -> void:
	seat_column = _panel(lobby_shell,390,82,446,512)
	player_count_label = _label(seat_column,"",18,12,193,38,21)
	ready_summary = _label(seat_column,"",219,12,208,38,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	players_list = VBoxContainer.new()
	players_list.add_theme_constant_override("separation",7)
	_place(seat_column,players_list,16,60,414,406)
	spectator = _label(seat_column,"Chọn một người để xem nhân vật",14,470,418,29,16,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	return_self = _action(seat_column,"Về nhân vật của tôi",40,463,366,43,_show_self)
	room_controls = _panel(lobby_shell,852,82,348,512)
	_label(room_controls,"Nhân vật của bạn",18,10,312,36,21,GOLD)
	character_button = _action(room_controls,"",18,53,312,52,_choose_character)
	character_button.add_theme_constant_override("icon_max_width",37)
	_label(room_controls,"Màu",18,114,64,45,18,MUTED)
	color_select = OptionButton.new()
	color_select.add_theme_font_size_override("font_size",18)
	for index in NetworkManager.TOKEN_COLOR_NAMES.size():
		color_select.add_item(NetworkManager.TOKEN_COLOR_NAMES[index],index)
	color_select.item_selected.connect(_on_color_selected)
	_place(room_controls,color_select,92,114,238,45)
	_label(room_controls,"Thiết lập",18,174,120,40,20,GOLD)
	rule_button=_action(room_controls,"Xem luật",143,170,187,43,_open_rules)
	rule_button.add_theme_font_size_override("font_size",16)
	mode_select = OptionButton.new()
	for i in Rules.NAMES.size():
		mode_select.add_item("Tính giờ" if i==1 else Rules.NAMES[i],i)
	mode_select.fit_to_longest_item=false
	mode_select.add_theme_font_size_override("font_size",17)
	mode_select.item_selected.connect(func(_index: int): _config_changed())
	_place(room_controls,mode_select,18,222,312,46)
	minutes_input = SpinBox.new()
	minutes_input.get_line_edit().focus_exited.connect(minutes_input.apply)
	minutes_input.min_value = 1
	minutes_input.max_value = 180
	minutes_input.value = 60
	minutes_input.suffix = " phút"
	minutes_input.value_changed.connect(func(_value: float): _config_changed())
	minutes_input.get_line_edit().add_theme_font_size_override("font_size",16)
	_place(room_controls,minutes_input,216,222,114,46)
	_label(room_controls,"Vốn ban đầu",18,278,148,46,18,MUTED)
	money_input = SpinBox.new()
	money_input.get_line_edit().focus_exited.connect(money_input.apply)
	money_input.min_value = NetworkManager.MIN_STARTING_MONEY
	money_input.max_value = NetworkManager.MAX_STARTING_MONEY
	money_input.value = NetworkManager.DEFAULT_STARTING_MONEY
	money_input.suffix = " $"
	money_input.value_changed.connect(func(_value: float): _config_changed())
	_place(room_controls,money_input,166,278,164,46)
	invite_panel = _panel(room_controls,16,344,316,151,Color("#0c202b"))
	_label(invite_panel,"Mời bạn bè",14,7,282,32,18,MINT)
	tunnel_label = _label(invite_panel,"",14,37,288,30,16)
	tunnel_label.mouse_filter = Control.MOUSE_FILTER_PASS
	copy_button = _action(invite_panel,"Sao chép địa chỉ mời",14,73,288,45,_copy_invite)
	notice_label = _label(invite_panel,"",14,119,288,26,15,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	room_note = _label(room_controls,"",19,345,310,140,18,MUTED)
	room_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _copy_invite() -> void:
	var url: String = NetworkManager.tunnel.address
	if url.is_empty():
		return
	DisplayServer.clipboard_set(url)
	notice_label.text = "Đã sao chép địa chỉ mời."


func _on_join_pressed() -> void:
	var server_url: String = \
		address_input.text.strip_edges()

	if server_url.is_empty():
		_flash("Hãy dán địa chỉ mời của chủ phòng.")
		return

	NetworkManager.join_game(
		name_input.text,
		server_url
	)


func _on_leave_pressed() -> void:
	NetworkManager.cancel_online_pending()


func _browse(index: int) -> void:
	if NetworkManager.is_connected or NetworkManager.is_connecting:
		return
	preferred = index
	preview_index = index
	_refresh_preview()

func _apply_preference() -> void:
	if not NetworkManager.local_registered() or _joined_once:
		return
	_joined_once = true
	if preferred < 0 or NetworkManager.lobby_config_locked or NetworkManager.match_started:
		return
	var id := multiplayer.get_unique_id()
	if NetworkManager.character_taken(preferred,id):
		_flash("Nhân vật bạn chọn trước đã có người dùng. Bạn có thể đổi trong phòng.")
	elif int(NetworkManager.players[id].get("character_id",0)) != preferred:
		NetworkManager.select_character(preferred)

func _inspect(id: int) -> void:
	if not NetworkManager.players.has(id):
		return
	viewed_id = id
	_refresh_preview()

func _show_self() -> void:
	viewed_id = -1
	_refresh_preview()

func _refresh_preview() -> void:
	var registered := NetworkManager.local_registered()
	var self_id := multiplayer.get_unique_id() if registered else -1
	if not registered or not NetworkManager.players.has(viewed_id):
		viewed_id = self_id
	var data: Dictionary = NetworkManager.players.get(viewed_id,{})
	var index := clampi(int(data.get("character_id",preview_index)),0,Catalog.NAMES.size()-1)
	var color_id := clampi(int(data.get("color_index",0)),0,NetworkManager.TOKEN_COLORS.size()-1)
	var color := NetworkManager.TOKEN_COLORS[color_id]
	var other := registered and viewed_id != self_id
	stage.display(index,color)
	var editable := not other and not NetworkManager.lobby_config_locked and not NetworkManager.is_connecting and not NetworkManager.match_started
	stage.refresh_tabs(bool(data.get("classic",false)) if registered else Architecture.online(),editable)
	stage_tag.text = "XEM TRƯỚC  •  3D"
	stage_tag.add_theme_color_override("font_color",MINT)
	if registered:
		var who := str(data.get("name","")) if other else "Bạn"
		stage_tag.text = who + "  •  " + NetworkManager.TOKEN_COLOR_NAMES[color_id]
		stage_tag.add_theme_color_override("font_color",color.lightened(0.4))
	return_self.visible = other
	spectator.visible = not other
	for id in seat_buttons:
		var selected: bool = id == viewed_id
		seat_buttons[id].add_theme_stylebox_override("normal",UI.night_panel(Color("#254551") if selected else Color("#1b313f"),12,GOLD if selected else LINE,0))
	if not registered:
		pick_hint.text = "Tự động khi vào phòng" if preferred < 0 else Catalog.NAMES[preferred]
		for i in portrait_buttons.size():
			portrait_buttons[i].add_theme_stylebox_override("normal",UI.night_panel(Color("#30505a") if i == preferred else Color("#1c3342"),12,GOLD if i == preferred else LINE,0))

func _flash(message: String) -> void:
	_notice_time = Time.get_ticks_msec()+3500
	_status(message)
	get_tree().create_timer(3.6).timeout.connect(_refresh_status)

func _status(message: String) -> void:
	status_label.text = message
	status_label.tooltip_text = message

func _on_status_changed(message: String) -> void:
	_notice_time = 0
	if not NetworkManager.is_connected and not NetworkManager.is_connecting and message not in ["","Chưa kết nối"]:
		_status(message)
	else:
		_refresh_status()

func _refresh_status() -> void:
	if Time.get_ticks_msec() < _notice_time:
		return
	var msg := NetworkManager.status_message
	if NetworkManager.is_connecting:
		msg = "Đang kết nối đến phòng…"
	elif not NetworkManager.is_connected:
		if msg in ["","Chưa kết nối"]:
			msg = "Tạo phòng trên Windows hoặc dán địa chỉ mời để chơi cùng bạn bè."
	elif NetworkManager.lobby_config_locked:
		msg = "Đang khôi phục trận. Nhân vật, màu và thiết lập được giữ theo bản lưu."
	elif NetworkManager.is_host:
		if NetworkManager.tunnel.address.is_empty():
			msg = "Đang tạo liên kết mời…"
		elif NetworkManager.players.size() < 2:
			msg = "Sao chép địa chỉ mời và gửi riêng cho bạn bè."
		elif NetworkManager.can_start_match():
			msg = "Mọi người đã sẵn sàng. Bạn có thể bắt đầu trận."
		else:
			msg = "Đang chờ người chơi xác nhận sẵn sàng."
	elif NetworkManager.local_registered():
		msg = "Đã sẵn sàng. Đang chờ chủ phòng bắt đầu." if NetworkManager.players[multiplayer.get_unique_id()].get("ready",false) else "Chọn nhân vật và màu rồi bấm Sẵn sàng."
	if NetworkManager.local_registered() and not NetworkManager.lobby_config_locked:
		var error:=Rules.error(NetworkManager.match_mode,NetworkManager.match_starting_money,NetworkManager.players.size(),NetworkManager.match_rules)
		if not error.is_empty(): msg=error
		elif NetworkManager.match_mode>=2:
			msg=Rules.describe(NetworkManager.match_mode,NetworkManager.match_rules,NetworkManager.match_minutes)+"  •  "+msg
	if NetworkManager.local_registered(): msg=preload("res://scripts/board/destinations.gd").CHOICES[NetworkManager.match_rules.get("city",0)]+"   •   "+msg
	_status(msg)

func update_buttons() -> void:
	var joined := NetworkManager.is_connected
	var busy := joined or NetworkManager.is_connecting
	var host := NetworkManager.is_host
	var registered := NetworkManager.local_registered()
	var locked := NetworkManager.lobby_config_locked
	var local: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(),{}) if registered else {}
	if not joined:
		_joined_once = false
		viewed_id = -1
	_refresh_online_button()
	name_input.editable = not busy
	address_input.editable = not busy
	join_button.disabled = busy
	for button in portrait_buttons:
		button.disabled = busy
	setup_panel.visible = not joined
	room_controls.visible = joined
	seat_column.visible = joined
	back_button.visible = not busy
	leave_button.visible = busy
	leave_button.text = "Hủy kết nối" if not joined else ("Hủy tạo phòng" if host and NetworkManager.tunnel.address.is_empty() else "Rời phòng")
	heading.text = ("Phòng khôi phục" if locked else "Phòng chờ") if joined else "Chơi cùng bạn bè"
	network_button.visible=joined
	if not joined: network_view.hide()
	connection_badge.position.x=560 if joined else 631
	connection_badge.size.x=266 if joined else 361
	connection_badge.text = (("Chủ phòng" if host else "Đã kết nối") if joined else ("Đang kết nối…" if busy else "Online   •   2–6 người"))+"   •   v"+NetworkManager.version
	room_chat_button.visible = registered
	if not registered and is_instance_valid(room_social) and room_social.visible:
		_close_room_chat()
	status_label.size.x = 718 if joined else 1156
	start_button.visible = joined and host
	ready_button.visible = joined and not host
	start_button.disabled = not NetworkManager.can_start_match() or NetworkManager.tunnel.address.is_empty() or NetworkManager.tunnel.degraded
	start_button.text = "Tiếp tục trận đã lưu" if locked else "Bắt đầu trận"
	ready_button.disabled = not registered or host
	ready_button.text = "Hủy sẵn sàng" if bool(local.get("ready",false)) else "Sẵn sàng"
	rule_button.text="Luật & bản đồ" if host and not locked else "Xem luật & bản đồ"
	rule_button.tooltip_text="Bản đồ  ·  "+preload("res://scripts/board/destinations.gd").CHOICES[NetworkManager.match_rules.get("city",0)]
	rule_button.disabled=not registered
	if is_instance_valid(rule_panel) and not registered: rule_panel.close()
	mode_select.disabled = not host or locked
	var timed := NetworkManager.match_mode == 1
	minutes_input.visible = timed
	mode_select.size.x = 190 if timed else 312
	minutes_input.editable = host and not locked and timed
	money_input.editable = host and not locked
	invite_panel.visible = host
	room_note.visible = not host
	room_note.text = "Phòng mở lại trận đã lưu. Màu và nhân vật của bạn được giữ nguyên." if locked else "Chủ phòng đặt luật và vốn. Khi đổi màu, nhà hoặc nhân vật, hãy bấm Sẵn sàng lại."
	_refresh_color_select()
	character_button.disabled = not registered or locked
	if registered:
		var chosen := int(local.get("character_id",0))
		character_button.text = ("Đã khóa  ·  " if locked else "Đổi  ·  ") + Catalog.NAMES[chosen]
		character_button.icon = Catalog.FACES[chosen]
		color_select.add_theme_color_override("font_color",NetworkManager.TOKEN_COLORS[int(local.get("color_index",0))].lightened(0.4))
	_refresh_preview()
	_refresh_status()

func _choose_character() -> void:
	if is_instance_valid(picker) or not NetworkManager.local_registered() or NetworkManager.lobby_config_locked:
		return
	_show_self()
	picker = preload("res://scripts/pho_hoi/picker.gd").new()
	stage.pause_preview(true)
	picker.open_online(self)
	picker.tree_exited.connect(_resume_preview, CONNECT_ONE_SHOT)

func _resume_preview() -> void:
	if is_inside_tree() and is_instance_valid(stage):
		stage.pause_preview(false)

func refresh_players() -> void:
	if is_instance_valid(rule_panel):
		rule_panel.total=NetworkManager.players.size()
		rule_panel._update()
	latency_labels.clear()
	seat_buttons.clear()
	for child in players_list.get_children():
		players_list.remove_child(child)
		child.queue_free()
	var ids := NetworkManager.players.keys()
	ids.sort()
	var ready := 0
	var names:Array=NetworkManager.players.get(1,{}).get("restore_names",[])
	if not names.is_empty() and NetworkManager.lobby_config_locked:
		for seat in names.size():
			var peer_id:=-1
			for id in ids:
				if NetworkManager.players[id].get("saved_seat",-1)==seat: peer_id=id
			if peer_id>=0:
				var row:Dictionary=NetworkManager.players[peer_id]
				_player_row(peer_id,row)
				if peer_id==1 or row.ready: ready+=1
			else:
				var missing:=Panel.new()
				missing.custom_minimum_size.y=61
				missing.add_theme_stylebox_override("panel",UI.night_panel(Color("#102631"),12,Color("#635744"),0))
				players_list.add_child(missing)
				_label(missing,"Ghế %d   •   %s"%[seat+1,names[seat]],15,0,241,61,17,GOLD)
				_label(missing,"Chờ vào lại",258,0,137,61,16,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		player_count_label.text="Đã vào  %d/%d"%[ids.size(),names.size()]
		ready_summary.text="%d/%d sẵn sàng"%[ready,names.size()]
		update_buttons()
		return
	for id in ids:
		var data: Dictionary = NetworkManager.players[id]
		if data.get("ready",false) or data.get("is_host",false):
			ready += 1
		_player_row(id,data)
	var total := ids.size()
	var limit := NetworkManager.MAX_PLAYERS
	if not NetworkManager.saved_match.is_empty():
		limit = NetworkManager.saved_match["roster"].size()
	player_count_label.text = "Người chơi  %d/%d" % [total,limit] if not NetworkManager.lobby_config_locked or NetworkManager.is_host else "Đã vào  •  %d" % total
	ready_summary.text = "%d/%d sẵn sàng" % [ready,total]
	for n in range(total,NetworkManager.MAX_PLAYERS):
		var empty := Panel.new()
		empty.custom_minimum_size.y = 61
		empty.add_theme_stylebox_override("panel",UI.night_panel(Color("#0f202b"),12,Color("#263e49"),0))
		players_list.add_child(empty)
		_label(empty,"—    " + ("Chờ thành viên cũ" if NetworkManager.lobby_config_locked else "Ghế trống"),22,0,363,61,17,MUTED)
		empty.visible = n < limit and (not NetworkManager.lobby_config_locked or NetworkManager.is_host)
	update_buttons()

func _player_row(id: int, data: Dictionary) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = 61
	button.pressed.connect(_inspect.bind(id))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("hover",UI.night_panel(Color("#2b4756"),12,MINT,0))
	players_list.add_child(button)
	seat_buttons[id] = button
	var ci := clampi(int(data.get("color_index",0)),0,5)
	var tint := NetworkManager.TOKEN_COLORS[ci]
	var chosen := int(data.get("character_id",0))
	var me := NetworkManager.local_registered() and id == multiplayer.get_unique_id()
	var player_name := str(data.get("name",""))
	if NetworkManager.match_mode==Rules.Mode.TEAMS:
		var seat:int=data.get("team_seat",NetworkManager.build_seat_map().get(id,0))
		player_name="[%s] "%Rules.team(seat)+player_name
	button.tooltip_text = player_name + "  •  " + Catalog.NAMES[chosen] + "  •  " + NetworkManager.TOKEN_COLOR_NAMES[ci]
	var marker := _panel(button,7,10,5,41,tint,Color.TRANSPARENT)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(button,Catalog.portrait(chosen,51),18,5,51,51)
	_label(button,player_name,79,5,188,26,18)
	_label(button,("Bạn  ·  " if me else "")+Catalog.NAMES[chosen],79,31,207,24,15,tint.lightened(0.42))
	var host := bool(data.get("is_host",false))
	var ready := bool(data.get("ready",false))
	var role := "Chủ phòng" if host else ("Sẵn sàng" if ready else "Chưa sẵn sàng")
	_label(button,role,273,5,128,26,16,GOLD if host else (MINT if ready else MUTED),HORIZONTAL_ALIGNMENT_RIGHT)
	var ping := _label(button,"",296,31,105,24,15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	latency_labels[id] = ping
	NetworkManager.update_latency_label(ping,id)


func _refresh_color_select() -> void:
	var registered: bool = NetworkManager.local_registered()
	var peer_id: int = multiplayer.get_unique_id() if registered else -1
	var data: Dictionary = NetworkManager.players.get(peer_id, {})
	color_select.selected = int(data.get("color_index", -1))
	color_select.disabled = not registered or NetworkManager.lobby_config_locked
	for index in range(color_select.item_count):
		color_select.set_item_disabled(index, NetworkManager.color_is_taken(index, peer_id))


func _on_color_selected(index: int) -> void:
	_show_self()
	NetworkManager.select_token_color(index)
	# Keep the current color visible until the server confirms the request.
	_refresh_color_select()


func _open_rules() -> void:
	if is_instance_valid(rule_panel) or not NetworkManager.local_registered(): return
	rule_panel=preload("res://scripts/ui/rules_panel.gd").new()
	rule_panel.applied.connect(_apply_rules)
	rule_panel.dismissed.connect(_return_from_rules)
	stage.pause_preview(true)
	lobby_shell.hide()
	rule_panel.open(self,NetworkManager.match_mode,NetworkManager.match_minutes,NetworkManager.match_starting_money,NetworkManager.match_rules,NetworkManager.players.size(),true,not NetworkManager.is_host or NetworkManager.lobby_config_locked)

func _apply_rules(m:int,minutes:int,cash:int,r:Dictionary) -> void:
	previous_fast.clear()
	NetworkManager.set_match_config(m,minutes,cash,r)

func _return_from_rules() -> void:
	rule_panel=null
	lobby_shell.show()
	stage.pause_preview(false)
	if rule_button.is_visible_in_tree(): rule_button.grab_focus()

func _config_changed() -> void:
	var m:=mode_select.get_selected_id()
	var cash:=int(money_input.value)
	var r:=NetworkManager.match_rules.duplicate()
	if m!=NetworkManager.match_mode:
		if m==Rules.Mode.FAST:
			previous_fast={"cash":cash,"action":r.action,"end":r.end,"rounds":r.rounds}
			cash=3000
			r=Rules.preset(m,r)
		elif NetworkManager.match_mode==Rules.Mode.FAST:
			for key in ["action","end","rounds"]: r[key]=previous_fast.get(key,Rules.BASE[key])
			cash=previous_fast.get("cash",1500)
	NetworkManager.set_match_config(m,int(minutes_input.value),cash,r)

func refresh_config() -> void:
	if is_instance_valid(rule_panel) and rule_panel.readonly:
		rule_panel.load_state(NetworkManager.match_mode,NetworkManager.match_minutes,NetworkManager.match_starting_money,NetworkManager.match_rules)
	mode_select.select(NetworkManager.match_mode)
	minutes_input.set_value_no_signal(NetworkManager.match_minutes)
	money_input.set_value_no_signal(NetworkManager.match_starting_money)
	_apply_preference.call_deferred()
	update_buttons()


func _open_room_chat() -> void:
	if not NetworkManager.local_registered():
		return
	if not is_instance_valid(room_social):
		room_social = RoomSocialPanel.new()
		room_social.name = "RoomSocialPanel"
		add_child(room_social)
		room_social.closed.connect(_close_room_chat)
	stage.pause_preview(true)
	room_social.show()

func _close_room_chat() -> void:
	if is_instance_valid(room_social):
		room_social.hide()
		_resume_preview()
	if room_chat_button.is_visible_in_tree():
		room_chat_button.grab_focus()

func _input(event: InputEvent) -> void:
	if is_instance_valid(network_view) and network_view.visible:
		if event.is_action_pressed("ui_cancel"):
			network_view.close()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(room_social) and room_social.visible and event.is_action_pressed("ui_cancel"):
		_close_room_chat()
		get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if viewed_id != -1 and NetworkManager.local_registered() and viewed_id != multiplayer.get_unique_id():
			_show_self()
		elif NetworkManager.is_connecting:
			_on_leave_pressed()
		else:
			_return_to_menu()


func _return_to_menu() -> void:
	if NetworkManager.match_started:
		return
	NetworkManager.disconnect_game()
	var error := get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	if error != OK:
		push_error("Cannot load Main Menu: " + str(error))


func _refresh_latency() -> void:
	for id in latency_labels:
		var label: Label = latency_labels[id]
		if is_instance_valid(label):
			NetworkManager.update_latency_label(label, int(id))

func _refresh_online_button() -> void:
	var remaining: int = NetworkManager.online_retry_seconds()
	var busy: bool = NetworkManager.is_connected or NetworkManager.is_connecting
	if OS.has_feature("web"):
		online_button.text = "Chỉ trên Windows"
	online_button.disabled = busy or OS.get_name() != "Windows" or remaining > 0
	if is_instance_valid(restore_button):
		restore_button.disabled = online_button.disabled
	if remaining > 0:
		online_button.text = "Tạo lại (%d giây)" % remaining
		if retry_clock.is_stopped():
			retry_clock.start()
	else:
		if not OS.has_feature("web"): online_button.text = "Tạo lại phòng Online" if NetworkManager.online_retry_available else "Tạo phòng Online"
		retry_clock.stop()


func _on_online_pressed() -> void:
	notice_label.text = ""
	NetworkManager.host_online(name_input.text)


var save_browser: Control

func _on_restore_pressed() -> void:
	if is_instance_valid(save_browser): return
	save_browser = preload("res://scripts/ui/save_browser.gd").new()
	save_browser.lobby_only = true
	save_browser.online = true
	stage.pause_preview(true)
	save_browser.closed.connect(func():
		save_browser = null
		stage.pause_preview(false)
		if is_instance_valid(restore_button):
			restore_button.visible = NetworkManager.has_saved_online())
	save_browser.chosen.connect(func(_online: bool, id: String):
		save_browser.close()
		_host_slot(id))
	add_child(save_browser)

func _host_slot(id: String) -> void:
	var row := preload("res://scripts/core/save_slots.gd").fetch(true,id)
	if row.is_empty():
		notice_label.text = "Không tìm thấy bản lưu Online trên máy này."
		return
	notice_label.text = ""
	name_input.text = row.data.roster[0].name
	NetworkManager.host_online(name_input.text,row.data)


func _refresh_tunnel() -> void:
	var url: String = NetworkManager.tunnel.address
	var message: String = NetworkManager.tunnel.status
	invite_panel.visible = not message.is_empty() or not url.is_empty()
	copy_button.visible = not url.is_empty()
	copy_button.disabled = url.is_empty()
	tunnel_label.text = (message if url.is_empty() else url)
	if NetworkManager.is_host and url.is_empty():
		leave_button.tooltip_text = "Hủy tạo phòng và tắt Cloudflare do game mở."
	else:
		leave_button.tooltip_text = ""
	tunnel_label.tooltip_text = url
	notice_label.text = "" if url.is_empty() else "Cloudflare   •   "+NetworkManager.tunnel.health()
	update_buttons()

func _style_selected(classic: bool) -> void:
	if NetworkManager.lobby_config_locked or NetworkManager.is_connecting or NetworkManager.match_started: return
	if NetworkManager.local_registered():
		if viewed_id != multiplayer.get_unique_id(): return
		NetworkManager.select_estate(classic)
	Architecture.remember("online",classic)
	_refresh_preview()
