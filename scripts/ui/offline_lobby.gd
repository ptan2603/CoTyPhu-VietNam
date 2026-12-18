extends "res://scripts/ui/foyer_layout.gd"
const Styles = preload("res://scripts/core/bot_styles.gd")
const Rules = preload("res://scripts/core/match_rules.gd")
# Offline configuration only. The main menu owns the lineup and starts the match.
const Stage = preload("res://scripts/pho_hoi/lobby_stage.gd")
const CANVAS := Vector2(1200,674)
const LINE := Color("#375361")
const SHELL := Color("#142532F7")
const ACCENT := UI.GOLD
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

class Counter extends Range:
	var minus: Button
	var plus: Button
	var number: Label

	func refresh(_value := 0.0) -> void:
		number.text = str(int(value))
		minus.disabled = value <= min_value
		plus.disabled = value >= max_value

	func change(amount: int) -> void:
		value += amount

var host: Control
var preview: Panel
var stage: Stage
var tag: Label
var actor_name: Label
var count: Counter
var personas: Array = [-1,-1,-1,-1,-1]
var bot_button: Button
var bot_picker: Control
var bots: Counter
var difficulty: OptionButton
var mode: OptionButton
var minutes: SpinBox
var funds: SpinBox
var time_hint: Label
var time_name: Label
var bot_note: Label
var destination_tag:Label
var summary: Label
var hint: Label
var group_button: Button
var back: Button
var start: Button
var saves: Button
var seats: Array[Button] = []
var faces: Array[Button] = []
var viewed := 0
var suspended := false
var rules := Rules.BASE.duplicate()
var rule_panel: Control
var rule_button: Button
var last_mode := 0
var before_fast := {}


func _ready() -> void:
	host = get_parent().get_parent()
	mount()
	frame.size = CANVAS
	fit()
	var header := panel(frame,0,0,1200,66,Color("#0e1c29ee"),LINE,18)
	var emblem := panel(header,14,9,48,48,ACCENT,Color.TRANSPARENT,18)
	var lotus := TextureRect.new()
	lotus.texture = preload("res://assets/images/ui/start_lotus_mark.svg")
	lotus.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(emblem,lotus,1,1,46,46)
	caption(header,"PHỐ HỘI",78,0,137,66,25,ACCENT)
	caption(header,"Chơi trên một máy",224,0,422,66,25)
	destination_tag=caption(header,"Offline   •   2–6 ghế",664,0,328,66,18,MINT,RIGHT)
	back = action(header,"Quay lại",1018,10,166,46,host.close_setup,18)
	_build_preview()
	var body := panel(frame,390,82,810,512,SHELL,LINE,18)
	_build_settings(body)
	_build_cast(body)
	var bottom := panel(frame,0,610,1200,64,Color("#0e1c29fa"),LINE,18)
	summary = caption(bottom,"",21,3,664,58,18)
	saves = action(bottom,"Mở trận đã lưu",696,8,218,48,host.open_saves,18)
	start = action(bottom,"Bắt đầu trận",928,8,256,48,host.open_game,20,"primary")
	mode.item_selected.connect(_mode_changed)
	minutes.value_changed.connect(_summary)
	funds.value_changed.connect(_summary)
	visibility_changed.connect(_visibility)
	_mode_changed(mode.selected)

func fit() -> void:
	var zoom := minf(size.x/(CANVAS.x+34.0),size.y/(CANVAS.y+28.0))
	frame.scale = Vector2.ONE*clampf(zoom,0.1,1.48)
	frame.position = (size-CANVAS*frame.scale)*0.5

func _build_preview() -> void:
	preview = panel(frame,0,82,374,512,Color("#10303afb"),Color("#8d7654"),18)
	tag = caption(preview,"XEM TRƯỚC  •  3D",15,10,344,26,16,MINT,CENTER)
	actor_name = caption(preview,"",10,37,354,41,29,ACCENT,CENTER)
	caption(preview,"Kéo để xoay  •  Nhấn để vẫy tay",6,405,362,30,17,DIM,CENTER)
	action(preview,"Vẫy tay",16,449,102,46,func(): stage.actor.gesture(),18)
	action(preview,"Ăn mừng",126,449,116,46,func(): stage.actor.gesture(true),18)
	action(preview,"Đặt lại",250,449,108,46,func(): stage.face_front(),18).tooltip_text = "Đưa nhân vật về góc nhìn ban đầu"

func _visibility() -> void:
	if not is_inside_tree(): return
	if is_visible_in_tree() and not suspended:
		if not is_instance_valid(stage):
			stage = Stage.new()
			stage.name = "CharacterPreview"
			place(preview,stage,10,80,354,322)
		stage.pause_preview(false)
		refresh()
	elif is_instance_valid(stage):
		stage.pause_preview(true)

func pause_for_picker(value: bool) -> void:
	suspended = value
	_visibility()

func _counter(parent: Control,y: int,lo: int,hi: int,initial: int,what: String) -> Counter:
	var c := Counter.new()
	c.min_value = lo
	c.max_value = hi
	c.step = 1
	c.value = initial
	place(parent,c,157,y,195,44)
	var inset := panel(c,0,0,195,44,UI.NIGHT_BG,LINE,12)
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	c.minus = action(c,"−",0,0,48,44,c.change.bind(-1),21)
	c.plus = action(c,"+",147,0,48,44,c.change.bind(1),21)
	c.minus.tooltip_text = "Giảm "+what
	c.plus.tooltip_text = "Tăng "+what
	c.number = caption(c,"",52,0,91,44,22,UI.NIGHT_TEXT,CENTER)
	c.value_changed.connect(c.refresh)
	c.changed.connect(c.refresh)
	c.refresh()
	return c

func _option(parent: Control,y: int,items: Array,initial: int) -> OptionButton:
	var field := OptionButton.new()
	field.fit_to_longest_item = false
	field.add_theme_font_size_override("font_size",17)
	field.get_popup().add_theme_font_size_override("font_size",18)
	for i in items.size(): field.add_item(items[i],i)
	field.select(initial)
	place(parent,field,141,y,215,46)
	return field

func _spin(parent: Control,y: int,lo: int,hi: int,initial: int) -> SpinBox:
	var c := SpinBox.new()
	c.min_value = lo
	c.max_value = hi
	c.step = 1
	c.value = initial
	c.get_line_edit().add_theme_font_size_override("font_size",19)
	c.get_line_edit().focus_exited.connect(c.apply)
	c.get_line_edit().select_all_on_focus = true
	place(parent,c,141,y,215,46)
	return c

func _build_settings(body: Panel) -> void:
	var team := panel(body,26,18,370,231,Color("#203845"),LINE,18)
	caption(team,"Người chơi",18,9,161,40,22,ACCENT)
	bot_note = caption(team,"",179,10,173,40,16,MINT,RIGHT)
	caption(team,"Tổng số ghế",18,60,135,44,18)
	count = _counter(team,60,2,6,4,"số ghế")
	caption(team,"Số máy",18,116,135,44,18)
	bots = _counter(team,116,0,3,0,"số máy")
	caption(team,"Độ khó AI",18,171,135,46,18)
	difficulty = _option(team,171,["Dễ","Vừa","Khó"],1)
	difficulty.item_selected.connect(_level_note)
	_level_note(1)
	difficulty.position.x = 157
	difficulty.size.x = 195
	var settings_box := panel(body,410,18,374,231,Color("#193340"),LINE,18)
	caption(settings_box,"Thiết lập trận",18,8,163,40,21,MINT)
	rule_button=action(settings_box,"Luật & bản đồ",187,8,169,42,_open_rules,17)
	caption(settings_box,"Chế độ",18,59,119,46,18)
	mode = _option(settings_box,59,Rules.NAMES,0)
	time_name = caption(settings_box,"Thời gian",18,115,119,46,18)
	minutes = _spin(settings_box,115,1,180,60)
	minutes.suffix = "phút"
	time_hint = caption(settings_box,"Không giới hạn",143,115,211,46,17,DIM,CENTER)
	time_hint.add_theme_stylebox_override("normal",UI.night_panel(Color("#152B36"),12,LINE,0))
	caption(settings_box,"Vốn mỗi ghế",18,171,122,46,18)
	funds = _spin(settings_box,171,NetworkManager.MIN_STARTING_MONEY,NetworkManager.MAX_STARTING_MONEY,NetworkManager.DEFAULT_STARTING_MONEY)
	funds.prefix = "$"
	funds.tooltip_text = "Từ $%d đến $%d mỗi người" % [int(funds.min_value),int(funds.max_value)]

func _open_rules() -> void:
	if is_instance_valid(rule_panel): return
	rule_panel=preload("res://scripts/ui/rules_panel.gd").new()
	rule_panel.applied.connect(_accept_rules)
	rule_panel.dismissed.connect(_return_to_setup)
	frame.hide()
	stage.pause_preview(true)
	rule_panel.open(self,mode.selected,int(minutes.value),int(funds.value),rules,int(count.value),false,false)

func _accept_rules(m:int,t:int,cash:int,r:Dictionary) -> void:
	rules=r.duplicate()
	last_mode=m
	before_fast.clear()
	mode.select(m)
	minutes.set_value_no_signal(t)
	funds.set_value_no_signal(cash)
	_mode_changed(m)

func _return_to_setup() -> void:
	rule_panel=null
	frame.show()
	stage.pause_preview(false)
	rule_button.grab_focus()
	refresh()

func _mode_changed(index: int) -> void:
	if index!=last_mode:
		if index==Rules.Mode.FAST:
			before_fast={"cash":int(funds.value),"action":rules.action,"end":rules.end,"rounds":rules.rounds}
			rules=Rules.preset(index,rules)
			funds.set_value_no_signal(3000)
		elif last_mode==Rules.Mode.FAST:
			for key in ["action","end","rounds"]: rules[key]=before_fast.get(key,Rules.BASE[key])
			funds.set_value_no_signal(before_fast.get("cash",1500))
		last_mode=index
	minutes.editable = index == 1
	minutes.visible = minutes.editable
	time_hint.visible = not minutes.editable
	time_name.text="Thời gian" if index<2 else "Mục tiêu"
	time_hint.text=["Không giới hạn","","%d vòng"%rules.rounds,"$%d"%rules.wealth,"%d nhóm màu"%rules.districts,"%d vòng"%rules.rounds,"Đội A và B"][index]
	time_name.add_theme_color_override("font_color",UI.NIGHT_TEXT if minutes.editable else DIM)
	_summary()
	refresh()

func _summary(_value := 0.0) -> void:
	destination_tag.text="Offline   •   "+preload("res://scripts/board/destinations.gd").NAMES[rules.get("city",0)]
	rule_button.tooltip_text="Bản đồ  ·  "+preload("res://scripts/board/destinations.gd").NAMES[rules.get("city",0)]
	var duration := Rules.describe(mode.selected,rules,int(minutes.value))
	summary.text = "%d người  •  %d máy      |      %s      |      $%d mỗi ghế" % [int(count.value-bots.value),int(bots.value),duration,int(funds.value)]
	var issue:=Rules.error(mode.selected,int(funds.value),int(count.value),rules)
	start.disabled=not issue.is_empty()
	if start.disabled: summary.text=issue+"  ·  Chỉnh lại thiết lập"
	summary.add_theme_color_override("font_color",GOLD if start.disabled else UI.NIGHT_TEXT)

func _build_cast(body: Panel) -> void:
	caption(body,"Chọn nhân vật",26,258,195,44,22,ACCENT)
	bot_button=action(body,"Phong cách AI",391,261,190,40,_open_bots,17)
	bot_button.hide()
	group_button = action(body,"Chọn lần lượt",597,261,187,40,host._choose_character,17)
	group_button.tooltip_text = "Mở bảng chọn nhân vật cho cả nhóm"
	for i in 6:
		var b := action(body,"",0,311,118,52,_inspect.bind(i),17)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("icon_max_width",38)
		b.add_theme_constant_override("h_separation",5)
		seats.append(b)
	for i in Cast.NAMES.size():
		var face := action(body,"",26+i*96,374,86,88,_choose.bind(i),18)
		place(face,Cast.portrait(i,76),5,6,76,76)
		faces.append(face)
	hint = caption(body,"",26,466,758,36,17,DIM)

func _level_note(level:int) -> void:
	difficulty.tooltip_text=Styles.LEVEL_NOTES[level]
	for i in 3: difficulty.get_popup().set_item_tooltip(i,Styles.LEVEL_NOTES[i])

func _open_bots() -> void:
	if bots.value<1 or is_instance_valid(bot_picker): return
	bot_picker=preload("res://scripts/ui/bot_picker.gd").new()
	bot_picker.done.connect(_return_bots)
	frame.hide()
	stage.pause_preview(true)
	bot_picker.open(self,difficulty.selected)

func _return_bots(changes:Array) -> void:
	if not changes.is_empty(): personas=changes.duplicate()
	bot_picker=null
	frame.show()
	stage.pause_preview(false)
	bot_button.grab_focus()
	refresh()

func _inspect(seat: int) -> void:
	if seat < 0 or seat >= int(count.value): return
	viewed = seat
	refresh()

func _choose(index: int) -> void:
	var humans := int(count.value-bots.value)
	if viewed >= humans or suspended: return
	var used: int = host.selections.find(index)
	if used >= 0 and used < humans and used != viewed: return
	host.selections[viewed] = index
	host._refresh_bot_settings()

func refresh() -> void:
	if not is_visible_in_tree() or suspended or not is_instance_valid(stage): return
	var total := int(count.value)
	var humans := total-int(bots.value)
	var picks: Array[int] = host.selections
	if picks.size() != total: return
	if viewed >= total: viewed = 0
	bot_button.visible=bots.value>0
	var machine := viewed >= humans
	var slot := "Máy %d" % (viewed-humans+1) if machine else "Ghế %d" % (viewed+1)
	var color: Color = NetworkManager.TOKEN_COLORS[viewed]
	var selected := picks[viewed]
	stage.display(selected,color)
	actor_name.text = Cast.NAMES[selected]
	tag.text = "XEM TRƯỚC  •  3D     /     "+slot.to_upper()
	tag.add_theme_color_override("font_color",color.lightened(0.55))
	var gap := 10.0
	var width := (758.0-gap*(total-1))/total
	for i in seats.size():
		var button := seats[i]
		button.visible = i<total
		if i>=total: continue
		button.text = "Ghế %d" % (i+1) if i<humans else "Máy %d" % (i-humans+1)
		if mode.selected==Rules.Mode.TEAMS:
			button.text=Rules.team(i)+" · "+("M" if i>=humans else "")+str(i+1)
		button.icon = Cast.FACES[picks[i]]
		button.tooltip_text = button.text+"  ·  "+Cast.NAMES[picks[i]]+"  ·  "+NetworkManager.TOKEN_COLOR_NAMES[i]
		if i>=humans: button.tooltip_text+="  ·  "+Styles.title(personas[i-humans])
		var team: Color = NetworkManager.TOKEN_COLORS[i]
		var active := i==viewed
		var box := UI.night_panel(Color("#2B4B55") if active else Color("#182E3B"),12,team if active else LINE,4)
		box.set_border_width_all(3 if active else 1)
		button.add_theme_stylebox_override("normal",box)
		button.add_theme_color_override("font_color",team.lightened(0.58))
		button.size = Vector2(width,52)
		button.position.x = 26+i*(width+gap)
	for i in faces.size():
		var face := faces[i]
		var owner := picks.find(i)
		var held := owner>=0 and owner<humans and owner!=viewed
		var on := selected==i
		var box := UI.night_panel(Color("#33505B") if on else Color("#1C3342"),13,ACCENT if on else LINE,0)
		box.set_border_width_all(3 if on else 1)
		face.add_theme_stylebox_override("normal",box)
		face.add_theme_stylebox_override("disabled",box)
		face.disabled = held or machine
		face.get_child(0).modulate.a = 0.42 if face.disabled and not on else 1.0
		face.tooltip_text = Cast.NAMES[i]+("  ·  Ghế %d đã chọn" % (owner+1) if held else "")
	hint.text = "Chọn ghế rồi nhấn vào chân dung. Máy tự nhận nhân vật còn trống." if bots.value>0 else "Chọn ghế rồi nhấn vào chân dung. Mỗi người dùng một nhân vật riêng."
	if machine: hint.text=slot+"  ·  "+Styles.title(personas[viewed-humans])+"     /     Bấm Phong cách AI để thay đổi."
	elif mode.selected==Rules.Mode.TEAMS: hint.text="Đội A ghế lẻ  •  Đội B ghế chẵn  •  M là máy  •  Đồng đội được miễn tiền thuê."
	_summary()

func release_stage() -> void:
	if is_instance_valid(stage):
		stage.queue_free()
		stage = null
