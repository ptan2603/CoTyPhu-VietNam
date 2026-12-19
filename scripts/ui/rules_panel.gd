extends "res://scripts/ui/foyer_layout.gd"
const Rules = preload("res://scripts/core/match_rules.gd")
signal applied(mode:int, minutes:int, money:int, rules:Dictionary)
signal dismissed
const Atlas=preload("res://scripts/board/destinations.gd")
const Postcard=preload("res://scripts/board/postcard.gd")
const PAGES := ["Kinh tế","Lượt chơi","Tài sản","Chiến thắng","Bản đồ 3D"]
var locations:Array[Button]=[]
var hours:Array[Button]=[]
var landmark:Label
var travel:Label
var example:Label
var photo:Panel
var display:SubViewport
var model:Node3D
var rendered:=-1
const FIELDS := [
	[["salary","Thưởng qua Xuất phát","Cộng tiền khi đi qua ô đầu","$"],["sale","Thanh lý tài sản","Tỷ lệ giá trị được nhận","%"],["fine","Phí ra tù","Mức cơ bản trước lạm phát","$"],["income","Thuế thu nhập","Tính trên phần thu nhập"],["property","Thuế đặc biệt","Tính trên giá trị tài sản"]],
	[["action","Thời gian hành động","Tung, mua, xây, nhận thẻ","giây"],["end","Tự chuyển lượt","Sau khi xử lý xong","giây"],["jail","Số lượt ở tù tối đa","Mỗi lượt thử một lần","lượt"],["extra","Tung thêm khi đổ đôi","Trừ lần tung để ra tù"],["triple","Ba lần đôi liên tiếp","Vào tù khi được tung thêm"]],
	[["bonus","Trọn nhóm màu","Hệ số tiền thuê khi đủ bộ","×"],["cap","Trần lễ hội","Hệ số tối đa trên một ô","×"],["festival","Tổ chức lễ hội","Áp dụng cho thẻ và ô lễ hội"],["disasters","Thiên tai và sự cố","Mưa bão, động đất, mất điện"],["events","Sự kiện toàn bàn","Có Hội chợ từ đầu ở Phố Hội"]],
	[["rounds","Số vòng","Giới hạn vòng và Siêu tốc","vòng"],["wealth","Tổng tài sản mục tiêu","Chế độ Đại gia","$"],["districts","Số nhóm màu cần đủ","Chế độ Độc quyền","nhóm"],["stations","Thắng ngay với 4 bến","Một người sở hữu cả 4 bến"]]]
const GUIDES := ["Người cuối cùng chưa phá sản thắng.","Chơi hết vòng khi đồng hồ về 0, sau đó so tổng tài sản.","Mặc định 15 vòng, vốn $3.000, hành động 5 giây, chuyển lượt 2 giây.","Tính tiền mặt và giá trị đất, công trình sau mỗi hành động.","Chỉ tính nhóm đất đã sở hữu đủ màu. Bến xe và công ty tính riêng.","Hết vòng cuối, xếp hạng theo tổng tài sản như chế độ tính giờ.","Ghế lẻ thuộc đội A, ghế chẵn thuộc đội B. Miễn thuê nội bộ. Đội trụ lại thắng."]
var readonly := false
var online := false
var total := 4
var draft := {}
var money: SpinBox
var minutes: SpinBox
var mode: OptionButton
var notice: Label
var description: Label
var fields := {}
var tabs:Array[Button]=[]
var pages:Array[Control]=[]
var apply_button: Button
var page := 0
var current_mode := 0
var previous_fast := {}
var idle_time:Label

func open(parent:Control,m:int,t:int,cash:int,settings:Dictionary,seats:int,net:bool,locked:bool) -> void:
	total=seats
	online=net
	readonly=locked
	name="MatchRules"
	parent.add_child(self)
	load_state(m,t,cash,settings)
	select_page(3 if m>=2 else 0)
	tabs[page].grab_focus()

const TIPS := [
	["Khi thiếu tiền","Giá trị thanh lý gồm cả đất","và công trình trên ô đó."],
	["Khi hết giờ","Tự tung hoặc xác nhận thẻ.","Bỏ qua đề nghị mua và xây."],
	["Sự kiện toàn bàn","Hai vòng có sự kiện,","sau đó nghỉ một vòng."],
	["Chế độ Đồng đội","Chọn 4 hoặc 6 ghế. Mỗi người giữ tiền và tài sản riêng.","Một thành viên đủ 4 bến sẽ giúp đội thắng nếu bật luật này."]]

func _ready() -> void:
	mount()
	var dim:=ColorRect.new()
	dim.color=Color("#05101bce")
	add_child(dim)
	move_child(dim,0)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg:=panel(frame,0,0,1160,660,Color("#112331"),Color("#486274"),24)
	caption(bg,"PHỐ HỘI",29,15,154,46,23,GOLD)
	caption(bg,"Luật của phòng" if readonly else "Tùy chỉnh luật chơi",188,13,460,48,29)
	caption(bg,"Chỉ xem" if readonly else ("Chủ phòng" if online else "Offline"),727,14,218,46,18,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	action(bg,"Quay lại",966,14,166,45,close,18)
	var row:=panel(bg,26,76,1108,78,Color("#1B3644"),EDGE,15)
	caption(row,"Chế độ",18,0,86,78,18)
	mode=OptionButton.new()
	for title in Rules.NAMES: mode.add_item(title)
	mode.add_theme_font_size_override("font_size",18)
	mode.disabled=readonly
	place(row,mode,107,15,272,48)
	mode.item_selected.connect(_select_mode)
	caption(row,"Vốn mỗi ghế",410,0,137,78,18)
	money=spin(row,549,15,192,100,50000,1,"$")
	caption(row,"Thời gian",774,0,111,78,18)
	minutes=spin(row,891,15,196,1,180,1,"phút")
	idle_time=caption(row,"Không giới hạn",891,15,196,48,17,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	idle_time.add_theme_stylebox_override("normal",UI.night_panel(Color("#122734"),12,EDGE,0))
	description=caption(bg,"",32,159,1096,40,18,MINT)
	for i in PAGES.size():
		tabs.append(action(bg,PAGES[i],26+i*224,208,212,47,select_page.bind(i),19))
		var pane:=Control.new()
		place(bg,pane,26,269,1108,238)
		pages.append(pane)
		if i==4:
			_atlas(pane)
			continue
		for j in FIELDS[i].size():
			_field(pane,FIELDS[i][j],j)
		var x:=748 if FIELDS[i].size()==5 else 374
		var info:=panel(pane,x,124,1108-x,114,Color("#132b36"),EDGE,16)
		caption(info,TIPS[i][0],18,8,1070-x,31,18,GOLD)
		for line in 2:
			caption(info,TIPS[i][line+1],18,41+line*29,1070-x,29,16,DIM)
	notice=caption(bg,"",32,513,1096,42,18,GOLD)
	var bottom:=panel(bg,26,565,1108,73,Color("#0D1C28"),EDGE,16)
	if not readonly:
		action(bottom,"Mặc định",14,12,169,49,_reset,18)
		action(bottom,"Lưu yêu thích",197,12,208,49,_save,18)
		action(bottom,"Mở yêu thích",419,12,209,49,_load_favorite,18)
	else:
		caption(bottom,"Luật đã khóa. Bạn có thể xem cả năm mục.",20,0,715,73,18,DIM)
	apply_button=action(bottom,"Đóng" if readonly else "Áp dụng",835,12,258,49,_apply,20,"primary")

func spin(parent:Control,x:int,y:int,w:int,lo:float,hi:float,step:float,unit:String) -> SpinBox:
	var b:=SpinBox.new()
	b.min_value=lo
	b.max_value=hi
	b.step=step
	b.editable=not readonly
	if unit in ["$","×"]: b.prefix=unit
	else: b.suffix=unit
	b.get_line_edit().focus_exited.connect(b.apply)
	b.get_line_edit().select_all_on_focus=true
	b.get_line_edit().add_theme_font_size_override("font_size",18)
	place(parent,b,x,y,w,48)
	b.value_changed.connect(func(_v): _update())
	return b

func _field(parent:Control,item:Array,i:int) -> void:
	var card:=panel(parent,(i%3)*374,floori(i/3.0)*124,360,114,Color("#1a3341"),Color("#34515e"),16)
	var k:String=item[0]
	caption(card,item[1],15,6,329,30,19)
	caption(card,item[2],15,35,330,24,15,DIM)
	if Rules.BOUNDS.has(k):
		var limits:Array=Rules.BOUNDS[k]
		var scale:=10.0 if k=="bonus" else 1.0
		var field:=spin(card,14,62,197,limits[0]/scale,limits[1]/scale,1.0/scale,item[3])
		field.size.y=44
		fields[k]=field
		caption(card,"%s – %s"%[str(limits[0]/scale).trim_suffix(".0"),str(limits[1]/scale).trim_suffix(".0")],214,62,131,44,15,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var b:=action(card,"",14,63,331,42,_toggle.bind(k),18)
		fields[k]=b

func _toggle(k:String) -> void:
	if readonly: return
	draft[k]=not draft[k]
	_update()

func load_state(m:int,t:int,cash:int,r:Dictionary) -> void:
	draft=Rules.upgrade(r)
	current_mode=m
	mode.select(m)
	money.set_value_no_signal(cash)
	minutes.set_value_no_signal(t)
	for k in Rules.BOUNDS:
		fields[k].set_value_no_signal(float(r[k])/(10.0 if k=="bonus" else 1.0))
	_update()

func _read() -> Dictionary:
	var result:=draft.duplicate()
	for k in Rules.BOUNDS:
		result[k]=roundi(fields[k].value*(10.0 if k=="bonus" else 1.0))
	return result

func _select_mode(m:int) -> void:
	var r:=_read()
	var cash:=int(money.value)
	if m==Rules.Mode.FAST:
		previous_fast={"cash":cash,"action":r.action,"end":r.end,"rounds":r.rounds}
		cash=3000
		r=Rules.preset(m,r)
	elif current_mode==Rules.Mode.FAST:
		cash=previous_fast.get("cash",1500)
		for key in ["action","end","rounds"]: r[key]=previous_fast.get(key,Rules.BASE[key])
	load_state(m,int(minutes.value),cash,r)
	if m>=2: select_page(3)

func _update() -> void:
	if draft.is_empty(): return
	minutes.visible=current_mode==1
	idle_time.visible=not minutes.visible
	description.text=GUIDES[current_mode]
	if page==4: _show_map()
	for k in fields:
		var enabled:=not readonly
		if k=="cap": enabled=enabled and draft.festival
		if k=="triple": enabled=enabled and draft.extra
		var c:Control=fields[k]
		if c is Button:
			var on:bool=draft[k] and (k!="triple" or draft.extra)
			c.text="Bật" if on else "Tắt"
			c.disabled=not enabled
			for state in ["normal","disabled"]:
				c.add_theme_stylebox_override(state,UI.night_panel(Color("#184944") if on else Color("#152634"),12,MINT if on else EDGE,2))
			for state in ["font_color","font_disabled_color"]:
				c.add_theme_color_override(state,MINT if on else DIM)
		else:
			c.editable=enabled
	var r:=_read()
	var msg:=Rules.error(current_mode,int(money.value),total,r)
	apply_button.disabled=not readonly and not msg.is_empty() and current_mode!=Rules.Mode.TEAMS
	notice.text=msg if not msg.is_empty() else "%s    •    %s    •    %d giây hành động    •    %d giây chuyển lượt"%[Atlas.CHOICES[r.city],Rules.describe(current_mode,r,int(minutes.value)),r.action,r.end]

func select_page(i:int) -> void:
	page=i
	if i==4: _show_map()
	for n in tabs.size():
		pages[n].visible=n==page
		tabs[n].add_theme_color_override("font_color",GOLD if n==page else DIM)
		tabs[n].add_theme_stylebox_override("normal",UI.night_panel(Color("#344852") if n==page else Color("#193141"),13,GOLD if n==page else EDGE,2))

func _reset() -> void:
	previous_fast.clear()
	load_state(0,60,1500,Rules.BASE)
	select_page(0)

func _save() -> void:
	if readonly: return
	var f:=FileAccess.open(Rules.FAVORITE,FileAccess.WRITE)
	if f==null:
		notice.text="Không ghi được bộ luật trên máy này."
		return
	f.store_var([current_mode,int(minutes.value),int(money.value),_read()])
	f.flush()
	notice.text="Đã lưu bộ luật yêu thích trên máy này. Bấm Áp dụng để dùng cho trận."

func _load_favorite() -> void:
	if readonly: return
	notice.text="Chưa có bộ luật yêu thích hợp lệ trên máy này."
	var f:=FileAccess.open(Rules.FAVORITE,FileAccess.READ)
	if f==null or f.get_length()>8192: return
	var row:Variant=f.get_var(false)
	if not row is Array or row.size()!=4 or not Rules.valid(row[3]): return
	if not row[0] is int or row[0]<0 or row[0]>=Rules.NAMES.size() or not row[1] is int or not row[2] is int: return
	previous_fast.clear()
	load_state(row[0],row[1],row[2],row[3])

func _apply() -> void:
	if not readonly and not apply_button.disabled:
		applied.emit(current_mode,int(minutes.value),int(money.value),_read())
	close()

func _input(event:InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if is_queued_for_deletion(): return
	hide()
	queue_free()
	dismissed.emit()

func _atlas(pane:Control)->void:
	photo=panel(pane,0,0,406,238,PAPER,EDGE)
	for i in 6:
		var b:=action(pane,Atlas.CHOICES[i],424+115*i,0,110,46,_pick.bind("city",i),15)
		b.disabled=readonly
		locations.append(b)
	landmark=caption(pane,"",426,50,674,40,23,GOLD)
	travel=caption(pane,"",426,91,674,30,17,DIM)
	for i in 3:
		var b:=action(pane,Atlas.HOURS[i],424+230*i,131,221,46,_pick.bind("hour",i),17)
		b.disabled=readonly
		hours.append(b)
	example=caption(pane,"",426,184,681,45,17,MINT)

func _pick(field:String,i:int)->void:
	if readonly: return
	draft[field]=i
	_update()

func _show_map()->void:
	var city:int=draft.city
	var hour:int=draft.hour
	for group in [locations,hours]:
		for i in group.size():
			var b:Button=group[i]
			var on:bool=i==(city if group==locations else hour)
			for state in ["normal","disabled","hover"]:
				var tint:=Color("#245852") if on else (Color("#284654") if state=="hover" else Color("#1A3141"))
				var box:=UI.night_panel(tint,12,GOLD if on else EDGE,3)
				box.set_border_width_all(2 if on else 1)
				b.add_theme_stylebox_override(state,box)
				b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",GOLD if on else UI.NIGHT_TEXT)
	if city==5:
		landmark.text="Ngẫu nhiên   •   1 trong 5 bản đồ"
		travel.text="Bốc một lần lúc bắt đầu trận. Mọi người cùng chơi trên một bản đồ."
		example.text="Bản lưu giữ nguyên địa điểm đã bốc."
		photo.add_theme_stylebox_override("panel",UI.night_panel(Color("#112b3b"),18,EDGE,0))
		if display: display.render_target_update_mode=SubViewport.UPDATE_DISABLED
		for item in photo.get_children():
			if item is Control: item.hide()
		if not photo.has_node("Mystery"):
			var mystery:=Control.new()
			place(photo,mystery,0,0,406,238)
			mystery.name="Mystery"
			for i in 3:
				var card:=panel(mystery,67+90*i,48 if i!=1 else 29,92,124,[Color("#133755"),Color("#703544"),Color("#154247")][i],GOLD,13)
				card.pivot_offset=Vector2(46,106)
				card.rotation=0.26*(i-1)
				caption(card,"?",0,0,92,118,52,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
				caption(card,"✦",6,1,22,26,15,MINT,HORIZONTAL_ALIGNMENT_CENTER)
			caption(mystery,"1 TRONG 5 ĐIỂM ĐẾN",0,187,406,32,17,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		photo.get_node("Mystery").show()
		rendered=-2
		return
	for item in photo.get_children():
		if item is Control: item.visible=item.name!="Mystery"
	landmark.text=Atlas.TAGS[city]+"   ·   "+Atlas.NAMES[city]
	travel.text="Ghé %s, %s và %s."%[Atlas.location(city,11,"Hoàng Văn Thụ"),Atlas.location(city,15,"Bến xe Miền Đông"),Atlas.location(city,39,"Nguyễn Huệ")]
	var dark:=Atlas.night(city,hour,1)
	example.text=("Bắt đầu vào ban đêm." if dark else "Bắt đầu vào ban ngày.")+" Đổi buổi sau mỗi 3 vòng." if hour==0 else "Ánh sáng cố định suốt trận. Giá đất và luật chơi giữ nguyên."
	if rendered==city*3+hour: return
	rendered=city*3+hour
	photo.add_theme_stylebox_override("panel",UI.night_panel(Color(Atlas.WATER[city]).darkened(0.42) if dark else Color(Atlas.WATER[city]),18,EDGE,0))
	if not display:
		display=SubViewport.new()
		display.size=Vector2i(800,438)
		display.own_world_3d=true
		display.transparent_bg=true
		display.msaa_3d=Viewport.MSAA_2X
		photo.add_child(display)
		var camera:=Camera3D.new()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=3.42
		display.add_child(camera)
		camera.position=Vector3(0,6,7)
		camera.look_at(Vector3(0,0.61,-1.61),Vector3.UP)
		camera.current=true
		var picture:=TextureRect.new()
		picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter=MOUSE_FILTER_IGNORE
		picture.texture=display.get_texture()
		place(photo,picture,5,9,396,217)
	if model: model.free()
	model=Node3D.new()
	display.add_child(model)
	Postcard.new().install(model,city,hour,true)
	display.render_target_update_mode=SubViewport.UPDATE_ONCE
