extends Control
# Volatile local history. No effect on save data, room messages or timers.
const UI = preload("res://scripts/ui/ui_theme.gd")
const LIMIT := 20
const PAGE := 4
var entries: Array[Dictionary] = []
var page := 0
var toast: Panel
var message: Label
var history: Panel
var rows: Array[Label] = []
var previous: Button
var next: Button
var index: Label
var time_left := 0.0
var priority := 0
var reader: Control
var hud: Control

func setup(source: Control) -> void:
	hud = source
	reader = hud.get_node_or_null("TileReader")
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UI.night()
	toast = _panel(Vector2(570,88))
	message = _line(toast,Rect2(16,4,538,80),23,UI.NIGHT_TEXT)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	history = _panel(Vector2(616,390))
	history.add_theme_stylebox_override("panel",UI.night_panel(Color("#10222DFD"),22,UI.GOLD,14))
	_line(history,Rect2(25,12,270,40),26,UI.GOLD).text = "Nhật ký trận đấu"
	_line(history,Rect2(300,17,292,32),19,UI.NIGHT_MUTED).text = "Đồng hồ vẫn chạy khi xem"
	for i in PAGE:
		var row := _line(history,Rect2(24,56+64*i,568,62),21,UI.NIGHT_TEXT)
		rows.append(row)
	previous = _button("Mới hơn",24,143,func(): _show_page(page-1))
	index = _line(history,Rect2(171,322,82,48),21,UI.NIGHT_MUTED)
	index.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next = _button("Cũ hơn",257,130,func(): _show_page(page+1))
	_button("Đóng",458,132,history.hide)
	resized.connect(_fit)
	_fit()

func _panel(extent: Vector2) -> Panel:
	var p := Panel.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	p.size = extent
	p.pivot_offset = extent*0.5
	p.hide()
	return p

func _line(parent: Control,r: Rect2,px: int,tint: Color) -> Label:
	var l := Label.new()
	parent.add_child(l)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.position = r.position
	l.size = r.size
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",px)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.max_lines_visible = 2
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	return l

func _button(title: String,x: int,width: int,callback: Callable) -> Button:
	var b := Button.new()
	history.add_child(b)
	b.text = title
	b.position = Vector2(x,321)
	b.size = Vector2(width,49)
	b.pressed.connect(callback)
	return b

func _fit() -> void:
	var scale_factor := minf(size.y/960.0,size.x/1550.0)
	for node in [toast,history]:
		node.scale = Vector2.ONE*scale_factor
		node.position = size*Vector2(0.5,0.595 if node == toast else 0.49)-node.pivot_offset

func _blocked() -> bool:
	return not hud.top_bar.visible or hud.showing_dice or (reader and reader.visible)

func _process(delta: float) -> void:
	if not is_instance_valid(hud): return
	var blocked := _blocked()
	if blocked: history.hide()
	if time_left <= 0:
		toast.hide()
		return
	time_left = maxf(0,time_left-delta)
	toast.visible = not blocked and not history.visible and hud.reactions.opened_by<0 and time_left > 0
	toast.modulate.a = minf(1,time_left/0.22)

func _input(event: InputEvent) -> void:
	if history and history.visible and event.is_action_pressed("ui_cancel"):
		history.hide()
		get_viewport().set_input_as_handled()

func dismiss() -> void:
	time_left = 0.0
	priority = 0
	toast.hide()
	history.hide()

func toggle() -> void:
	if history.visible or _blocked():
		history.hide()
		return
	toast.hide()
	_show_page(0)
	history.show()

func _show_page(target: int) -> void:
	var pages := maxi(1,ceili(float(entries.size())/PAGE))
	page = clampi(target,0,pages-1)
	index.text = "%d / %d" % [page+1,pages]
	previous.disabled = page == 0
	next.disabled = page == pages-1
	for i in PAGE:
		var pos := page*PAGE+i
		var row := rows[i]
		row.text = ""
		if pos < entries.size():
			var item: Dictionary = entries[pos]
			row.text = "Vòng %d   ·   %s" % [item.round_no,item.text]
			row.add_theme_color_override("font_color",item.color)
		elif entries.is_empty() and i == 0:
			row.text = "Chưa có sự kiện trong phiên chơi này."

func record(text: String,tint: Color,show_for: float,rank: int = 0) -> void:
	var clean := text.strip_edges().replace("\n","  ·  ")
	if clean.is_empty(): return
	var turns = hud.game.turn_manager
	if not entries.is_empty() and entries[0].text == clean and entries[0].turn == turns.turn_number:
		return
	entries.push_front({"text":clean,"color":tint,"turn":turns.turn_number,"round_no":turns.round_number})
	if entries.size() > LIMIT: entries.pop_back()
	if history.visible: _show_page(page)
	if show_for <= 0 or (time_left>0 and rank < priority): return
	priority = rank
	time_left = show_for+0.22
	message.text = clean
	message.add_theme_color_override("font_color",tint)
	toast.add_theme_stylebox_override("panel",UI.night_panel(Color("#0D1D29F9"),19,Color(tint,0.78),0))
