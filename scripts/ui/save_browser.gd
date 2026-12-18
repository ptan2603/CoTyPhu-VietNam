extends "res://scripts/ui/foyer_layout.gd"
const Rules = preload("res://scripts/core/match_rules.gd")

signal closed
signal chosen(online: bool,id: String)
const MiniBoard = preload("res://scripts/ui/saved_board.gd")
var online := false
var write_action: Callable
var lobby_only := false
var writing := false
var card: Panel
var details: Control
var list: VBoxContainer
var scroll: ScrollContainer
var offline_tab: Button
var online_tab: Button
var current := {}
var buttons: Array[Button] = []
const PAGE_SIZE := 4
var catalog: Array[Dictionary] = []
var page := 0
var page_counter: Label
var previous_page: Button
var next_page: Button
var normal_row := UI.night_panel(Color("#1A3041"),13,EDGE,0)
var chosen_row := UI.night_panel(Color("#234449"),13,MINT,0)
var notice: Label
var dialog: ColorRect
var editor: LineEdit
var confirm: Button
var cancel: Button
var problem: Label
var modal_kind := ""
var selected_button: Button
var previous_focus: Control

func _ready() -> void:
	writing = write_action.is_valid()
	var shade := ColorRect.new()
	shade.color = Color("#05101CB8")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	card = panel(frame,4,4,1152,652,Color("#101F2D"),EDGE,26)
	caption(card,"Lưu trận" if writing else "Trận đã lưu",28,12,346,62,35,GOLD)
	if writing:
		UI.night_action(action(card,"+   Lưu bản mới",414,22,295,49,_prompt.bind("new"),21))
	elif not lobby_only:
		offline_tab = action(card,"Offline",400,22,160,49,_reload.bind(false))
		online_tab = action(card,"Online",572,22,160,49,_reload.bind(true))
	else:
		caption(card,"ONLINE   /   CHỦ PHÒNG",396,21,330,48,20,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	action(card,"‹   Quay lại",954,22,170,49,close)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	place(card,scroll,26,94,382,444)
	previous_page = action(card,"‹  Trước",26,544,111,40,_turn_page.bind(-1),17)
	page_counter = caption(card,"",137,544,160,40,17,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	next_page = action(card,"Sau  ›",297,544,111,40,_turn_page.bind(1),17)
	list = VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	details = panel(card,426,94,700,490,PAPER,EDGE)
	notice = caption(card,"",26,596,1100,42,18,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	_reload(online)

func _rows() -> Array[Dictionary]:
	return Slots.summaries(online)

func _reload(is_online: bool, prefer: String = "") -> void:
	online = is_online
	if is_instance_valid(offline_tab):
		offline_tab.disabled = not online
		online_tab.disabled = online
		for tab in [offline_tab,online_tab]:
			tab.add_theme_stylebox_override("disabled",UI.night_panel(Color("#224848"),12,MINT,4))
			tab.add_theme_color_override("font_disabled_color",MINT)
	catalog = _rows()
	var target := 0
	for i in catalog.size():
		if catalog[i].id==prefer:
			target = i
			break
	_show_page(floori(target/float(PAGE_SIZE)),target%PAGE_SIZE)

func _turn_page(direction: int) -> void:
	_show_page(page+direction,0)

func _show_page(index_page: int, pick: int) -> void:
	var pages := maxi(1,ceili(catalog.size()/float(PAGE_SIZE)))
	page = clampi(index_page,0,pages-1)
	previous_page.disabled = page==0
	next_page.disabled = page==pages-1
	previous_page.visible = pages>1
	next_page.visible = pages>1
	page_counter.text = "Trang %d / %d"%[page+1,pages] if pages>1 else ("%d bản lưu"%catalog.size() if not catalog.is_empty() else "")
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	selected_button = null
	buttons.clear()
	current = {}
	_clear_details()
	scroll.scroll_vertical = 0
	var rows := catalog.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE)
	for row in rows:
		var index := buttons.size()
		var b := action(list,"",0,0,342,105,_select_id.bind(row.id,index))
		b.custom_minimum_size.y = 105
		b.add_theme_stylebox_override("normal",normal_row)
		buttons.append(b)
		caption(b,row.title,16,7,318,36,21,UI.NIGHT_TEXT)
		caption(b,"Vòng %d   ·   Lượt %d   ·   %d người" % [row.round,row.turn,row.seats],16,43,318,26,17,DIM)
		var kind := "Dự phòng" if row.backup else ("Tự động" if row.auto else "Thủ công")
		caption(b,Slots.date_text(row),16,71,215,25,16,DIM)
		caption(b,kind,222,71,112,25,16,MINT if row.auto else GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	notice.text = "Chỉ chủ phòng lưu trên máy này. Mời lại bạn bè dùng đúng hồ sơ đã tham gia." if online else "Các trận được lưu trên máy này. Bản tự lưu và bản bạn đặt tên được giữ riêng."
	if writing and online: notice.text = "Trận Online vẫn chạy. Game kiểm tra lại lượt khi bạn xác nhận lưu."
	if rows.is_empty():
		caption(details,"Chưa có trận " + ("Online" if online else "Offline"),35,157,630,56,30,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		var hint := "Chọn “Lưu bản mới” để đặt tên cho trận." if writing else "Mở Menu trong trận rồi chọn Lưu trận."
		if online and not writing: hint = "Bản lưu Online chỉ có trên máy của chủ phòng."
		caption(details,hint,15,222,670,46,20,DIM,HORIZONTAL_ALIGNMENT_CENTER)
		caption(details,"Tự lưu từ vòng 2 khi lượt đã ổn định.",15,271,670,35,18,MINT,HORIZONTAL_ALIGNMENT_CENTER)
		caption(list,"Danh sách trống",0,0,320,62,20,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_select_id(rows[pick].id,pick)
		_reveal_selection.call_deferred()

func _reveal_selection() -> void:
	if is_instance_valid(selected_button) and scroll.is_ancestor_of(selected_button):
		scroll.ensure_control_visible(selected_button)

func _clear_details() -> void:
	for node in details.get_children():
		details.remove_child(node)
		node.queue_free()

# Avoid pinning every checkpoint and its screenshot in button callbacks.
func _select_id(id: String,idx: int) -> void:
	var row := Slots.fetch(online,id)
	var offset := page*PAGE_SIZE+idx
	if offset>=catalog.size() or idx>=buttons.size() or catalog[offset].id!=id: return
	var meta := catalog[offset]
	if row.is_empty() or row.stamp!=meta.stamp or row.title!=meta.title or row.backup!=meta.backup:
		_reload(online,id)
		notice.text = "Danh sách vừa thay đổi. Hãy chọn lại bản lưu."
		return
	_select(row,idx)

func _select(row: Dictionary, idx: int) -> void:
	current = row
	if is_instance_valid(selected_button):
		selected_button.add_theme_stylebox_override("normal",normal_row)
	selected_button = buttons[idx]
	selected_button.add_theme_stylebox_override("normal",chosen_row)
	_clear_details()
	var data: Dictionary = row.data
	var state: Dictionary = data.get("snapshot",data)
	var config: Dictionary = data.get("setup",state)
	var minutes: int = config.get("minutes",config.get("time_limit_minutes",60))
	var elapsed := int(state.get("elapsed",state.get("elapsed_seconds",0.0)))
	var mode := Rules.describe(config.mode,config.get("rules",Rules.BASE),minutes)
	var active_seat: int = state.get("active",state.get("active_player_id",0))
	var preview := MiniBoard.new()
	place(details,preview,18,16,280,158)
	preview.setup(row)
	caption(details,row.title,318,11,364,44,24,GOLD)
	caption(details,mode+"   ·   %02d:%02d" % [floori(elapsed/60.0),elapsed%60],318,56,364,34,19,DIM)
	var city:int=config.get("rules",{}).get("city",0)
	var place_name:String=preload("res://scripts/board/destinations.gd").NAMES[city]
	caption(details,"%s   ·   Vòng %d   ·   Lượt %d" % [place_name,state.round,state.turn],318,93,366,34,17)
	caption(details,"Đến lượt " + state.players[active_seat].player_name,318,130,360,37,19,MINT)
	caption(details,"NGƯỜI CHƠI",20,184,206,31,16,DIM)
	caption(details,"NHÂN VẬT",236,184,175,31,16,DIM)
	caption(details,"TIỀN MẶT",398,184,118,31,16,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	caption(details,"TỔNG TÀI SẢN",519,184,156,31,16,DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	var ids: Variant = config.get("characters",[])
	var cast := Cast.assign_seats(ids if ids is Array else [],state.players.size())
	for i in state.players.size():
		var player: Dictionary = state.players[i]
		var actor: int = data.roster[i].get("character_id",i) if online else cast[i]
		var y: int = 218+33*i
		var face := Cast.portrait(actor,31)
		place(details,face,19,y,31,31)
		var tint := MINT if i == active_seat else UI.NIGHT_TEXT
		caption(details,player.player_name,59,y,166,31,18,tint)
		caption(details,Cast.NAMES[actor],236,y,167,31,17,DIM)
		caption(details,"$%d" % player.money,401,y,115,31,18,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
		var wealth := "Phá sản" if player.is_bankrupt else "$%d" % _wealth(state,i)
		caption(details,wealth,519,y,156,31,18,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	if writing:
		var replace := action(details,"Ghi đè bản này",359,425,320,48,_prompt.bind("overwrite"),20,"primary")
		replace.disabled = row.auto
		if row.auto: replace.text = "Bản tự lưu được bảo vệ"
		caption(details,"Chọn bản thủ công để ghi đè.",18,425,330,48,18,DIM)
	else:
		action(details,"Đổi tên",19,425,142,48,_prompt.bind("rename"))
		action(details,"Xóa",173,425,112,48,_prompt.bind("delete"),20,"danger")
		action(details,"Mở lại phòng" if online else "Tiếp tục chơi",343,425,336,48,_resume,20,"primary")

func _wealth(state: Dictionary, seat: int) -> int:
	var total: int = state.players[seat].money
	for tile in state.owners:
		if state.owners[tile] != seat: continue
		var info: Dictionary = BoardDataManager.get_tile(tile)
		var level: int = state.buildings.get(tile,0)
		if state.get("building_rules",2) == 1 and level > 3: level -= 1
		total += int(info.get("price",0))+mini(3,level)*int(info.get("house_price",0))
		if level == 4: total += int(info.get("hotel_price",0))
	return total

func _resume() -> void:
	if not _same_slot():
		_reload(online)
		notice.text = "Bản lưu đã thay đổi. Hãy kiểm tra lại trước khi mở."
		return
	if online:
		_prompt("host")
	else:
		chosen.emit(false,current.id)

func _prompt(kind: String) -> void:
	if is_instance_valid(dialog): return
	modal_kind = kind
	previous_focus = get_viewport().gui_get_focus_owner()
	card.hide()
	dialog = ColorRect.new()
	dialog.color = Color("#09121AC8")
	place(frame,dialog,0,0,1160,660)
	var box := panel(dialog,260,184,640,292,PAPER,GOLD)
	var headings := {"new":"Lưu bản mới","rename":"Đổi tên trận","delete":"Xóa bản lưu?","overwrite":"Ghi đè bản lưu?","host":"Mở lại phòng Online?"}
	caption(box,headings[kind],28,16,580,52,30,GOLD)
	if kind in ["new","rename"]:
		editor = LineEdit.new()
		editor.max_length = 40
		editor.placeholder_text = "Nhập tên trận (tối đa 40 ký tự)"
		editor.text = current.title if kind == "rename" else ""
		place(box,editor,28,87,584,58)
		editor.text_submitted.connect(func(_text): _apply())
		editor.grab_focus()
		editor.select_all()
	else:
		caption(box,current.title,28,73,584,42,23)
		var warning := "Bạn sẽ mất tiến trình trong bản này."
		if kind == "host": warning = "Bạn sẽ tạo phòng và mời lại các máy đã tham gia."
		if kind == "delete" and current.id == Slots.LEGACY: warning = "Ẩn bản này trong danh sách. Tệp gốc v2.5 vẫn còn."
		caption(box,warning,28,117,585,34,19,DIM)
	problem = caption(box,"",28,157,580,36,17,UI.NIGHT_DANGER)
	cancel = action(box,"Hủy",28,211,216,53,_dismiss)
	var labels := {"new":"Lưu trận","rename":"Đổi tên","delete":"Xóa bản lưu","overwrite":"Ghi đè","host":"Tạo phòng"}
	confirm = action(box,labels[kind],263,211,349,53,_apply,20,"danger" if kind in ["delete","overwrite"] else "primary")
	if kind not in ["new","rename"]: cancel.grab_focus()

# Another game window or an autosave can change the row while a dialog is open.
func _same_slot() -> bool:
	if current.is_empty(): return false
	var row := Slots.fetch(online,current.id)
	return not row.is_empty() and row.stamp==current.stamp and row.backup==current.backup and row.title==current.title and row.data==current.data

func _apply() -> void:
	if not is_instance_valid(dialog): return
	var title := ""
	if modal_kind in ["new","rename"]:
		title = Slots.clean(editor.text)
		if title.is_empty():
			problem.text = "Hãy nhập tên trận."
			return
	var err := OK
	var slot_id := str(current.get("id",""))
	if modal_kind!="new" and not _same_slot():
		_dismiss()
		_reload(online,slot_id)
		notice.text = "Bản lưu đã thay đổi. Thao tác đã hủy để giữ dữ liệu mới."
		return
	match modal_kind:
		"new","overwrite":
			err = write_action.call(title,slot_id if modal_kind == "overwrite" else "")
			if err == OK:
				close()
				return
		"rename": err = Slots.rename_slot(online,slot_id,title)
		"delete": err = Slots.remove(online,slot_id)
		"host":
			_dismiss()
			chosen.emit(true,slot_id)
			return
	if err != OK:
		problem.text = "Không ghi được dữ liệu (%d). Kiểm tra quyền ghi và dung lượng." % err
		if err == ERR_BUSY: problem.text = "Hãy đợi quân cờ dừng và hoàn tất các lựa chọn trước khi lưu."
		if err == ERR_INVALID_DATA: problem.text = "Kiểm tra dữ liệu trận và hồ sơ riêng trên từng máy."
		return
	_dismiss()
	_reload(online,slot_id)

func _dismiss() -> void:
	dialog.hide()
	dialog.queue_free()
	dialog = null
	card.show()
	if is_instance_valid(previous_focus): previous_focus.grab_focus()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if is_instance_valid(dialog): _dismiss()
		else: close()

func close() -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	closed.emit()
