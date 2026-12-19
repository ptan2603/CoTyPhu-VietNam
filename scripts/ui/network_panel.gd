extends "res://scripts/ui/foyer_layout.gd"
# Shared by the lobby, game menu and the offline demonstration.
var rows:=[]
var headline:Label
var note:Label
var badge:Label
var channel:Label
var channel_hint:Label
var detail:Label
var topic:Label
var button:Button
var cancel:Button
var back:Button
var sample:Dictionary={}
var next_tick:=0
var leave_until:=0
const CORAL:=Color("#ff9980")

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	var shade:=ColorRect.new()
	shade.color=Color("#031021cb")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visibility_changed.connect(func(): leave_until=0)
	mount()
	panel(frame,0,0,1160,660,Color("#0d1e2b"),EDGE,23)
	var flower:=TextureRect.new()
	flower.texture=preload("res://assets/images/ui/start_lotus_mark.svg")
	flower.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	place(panel(frame,23,20,48,48,GOLD,Color.TRANSPARENT,14),flower,0,0,48,48)
	caption(frame,"PHỐ HỘI",87,18,141,50,25,GOLD)
	headline=caption(frame,"Kết nối",241,18,504,50,27)
	badge=caption(frame,"",738,18,222,50,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	back=action(frame,"Đóng",982,20,154,46,close,19)
	var table:=panel(frame,24,89,716,468,Color("#132a39"))
	caption(table,"Người chơi",21,8,295,46,20)
	caption(table,"Độ trễ",318,8,118,46,16,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	caption(table,"Dao động",442,8,112,46,16,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	caption(table,"Trạng thái",565,8,135,46,16,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 6:
		var row:=panel(table,12,56+67*i,692,60,Color("#1d3646"),Color.TRANSPARENT,12)
		var mark:=panel(row,2,8,5,44,Color.WHITE,Color.TRANSPARENT,3)
		var icon:=TextureRect.new()
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		place(row,icon,17,4,52,52)
		var bars:=[]
		for j in 4:
			var bar:=ColorRect.new()
			place(row,bar,307+j*7,37-j*5,5,6+j*5)
			bars.append(bar)
		rows.append({"row":row,"mark":mark,"icon":icon,"bars":bars,"name":caption(row,"",81,3,218,31,19),
			"info":caption(row,"",81,32,220,24,15,DIM),"ping":caption(row,"",338,0,92,60,17,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_CENTER),
			"jitter":caption(row,"",432,0,107,60,17,DIM,HORIZONTAL_ALIGNMENT_CENTER),
			"state":caption(row,"",543,0,153,60,17,MINT,HORIZONTAL_ALIGNMENT_CENTER)})
	var bridge:=panel(frame,757,89,379,177,Color("#10333b"),Color("#26535a"))
	caption(bridge,"ĐƯỜNG TRUYỀN",20,12,330,32,15,MINT)
	channel=caption(bridge,"",20,44,344,46,24)
	channel_hint=_paragraph(bridge,20,94,339,72,16,DIM)
	var help:=panel(frame,757,281,379,276,Color("#182e3b"))
	topic=caption(help,"",20,12,342,45,21,GOLD)
	detail=_paragraph(help,20,62,342,124,17,UI.NIGHT_TEXT)
	button=action(help,"",20,198,339,55,_act,19,"primary")
	var footer:=panel(frame,24,573,1112,65,Color("#1b3443"),Color.TRANSPARENT,15)
	note=_paragraph(footer,18,2,1076,61,17,DIM)
	cancel=action(footer,"Rời trận",941,9,157,46,_leave,17)
	refresh()

func _paragraph(box:Node,x:int,y:int,w:int,h:int,px:int,tint:Color)->Label:
	var label:=caption(box,"",x,y,w,h,px,tint)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func _process(_delta:float)->void:
	if visible and Time.get_ticks_msec()>=next_tick:
		next_tick=Time.get_ticks_msec()+250
		refresh()

func close()->void:
	if not sample.is_empty() or NetworkManager.recovery_blocks_gameplay(): return
	hide()

func _leave()->void:
	if not sample.is_empty() or not NetworkManager.recovery_blocks_gameplay(): return
	if Time.get_ticks_msec()<leave_until:
		leave_until=0
		NetworkManager.leave_match()
	else:
		leave_until=Time.get_ticks_msec()+4500
		refresh()

func _act()->void:
	if not sample.is_empty(): return
	if NetworkManager.recovering_client: NetworkManager.retry_now()
	elif NetworkManager.recovery_waiting and NetworkManager.is_host: NetworkManager.assist_now()
	else: close()

func _data()->Dictionary:
	if not sample.is_empty(): return sample
	var n=NetworkManager
	var actors:=[]
	var names:Array=n.players.get(1,{}).get("restore_names",[]) if n.lobby_config_locked and not n.match_started else []
	var order:Dictionary=n.match_seats if n.match_started else n.build_seat_map()
	if not names.is_empty():
		order={}
		for id in n.players: order[id]=n.players[id].get("saved_seat",-1)
	for seat in maxi(order.size(),names.size()):
		var id=order.find_key(seat)
		var info:Dictionary=n.players.get(id,{})
		var waiting:bool=n.waiting_seats.has(seat)
		var state:=""
		if info.is_empty(): state="Chờ vào lại"
		elif n.assistants.has(seat): state="AI tạm"
		elif n.recovering_client: state="Đang nối lại" if id==1 else "Chờ máy chủ"
		elif waiting: state="Đang nối lại"
		elif id==1: state="Chủ phòng"
		var title:String=names[seat] if seat<names.size() else info.get("name","Ghế trống")
		var desc:="Ghế %d"%(seat+1)
		if not n.match_started and id!=1 and not info.is_empty(): desc+="   •   "+("Sẵn sàng" if info.get("ready",false) else "Chưa sẵn sàng")
		elif n.match_started and seat==n.test_active_seat: desc+="   •   Đang lượt"
		actors.append([title,desc,info.get("character_id",-1),state,n.latency_samples.get(id,[]) if state=="" else []])
	var mode:="live" if n.match_started else ("restore" if not names.is_empty() else "lobby")
	if n.restoring_board: mode="loading"
	if n.recovery_waiting: mode="wait"
	if n.recovering_client: mode="retry"
	var left:=maxi(0,ceili(((n.recovery_deadline if n.recovering_client else n.pause_until)-Time.get_ticks_msec())/1000.0))
	var link:String=n.tunnel.health() if n.is_host else ("Mất kết nối" if n.recovering_client else ("Đã kết nối" if n.is_connected else "Chưa kết nối"))
	return {"mode":mode,"actors":actors,"host":n.is_host,"left":left,"link":link,"attempt":n.retry_count,"stopped":n.retry_paused,"busy":n.peer!=null,"save":n.network_save_note}

func refresh()->void:
	var data:=_data()
	var mode:String=data.mode
	var host:bool=data.host
	var blocked:=mode in ["wait","retry","loading"]
	var demo:=not sample.is_empty()
	badge.text=("MÔ PHỎNG   •   " if demo else "")+"v"+NetworkManager.version
	back.visible=not blocked and not demo
	if demo: badge.position.x=895
	headline.text={"wait":"Chờ kết nối lại","retry":"Kết nối lại với chủ phòng","loading":"Đang tải bản lưu","restore":"Khôi phục phòng"}.get(mode,"Chất lượng kết nối")
	for i in 6:
		var row:Dictionary=rows[i]
		if i<data.actors.size(): _show_row(row,data.actors[i])
		else: _show_row(row,["Ghế %d"%(i+1),"", -1,"—",[]])
	channel.text=("Cloudflare" if host else "Máy chủ")+"   •   "+data.link
	channel_hint.text="Theo dõi tiến trình và nhật ký trên máy chủ phòng." if host else "Độ trễ do chủ phòng đo. Dao động là chênh lệch trung bình giữa các lần đo."
	if host and data.link in ["Đã dừng","Đang nối lại"]:
		channel_hint.text="Kiểm tra mạng của chủ phòng. Nếu tiến trình đã dừng, lưu trận và tạo lại phòng."
	topic.text="Khi có người mất mạng"
	detail.text="Trận tạm dừng 20 giây. Sau đó AI chơi thay đến khi người đó kết nối lại từ cửa sổ game cũ."
	button.text="Đã hiểu"
	button.disabled=false
	button.visible=not demo
	cancel.visible=blocked and not demo
	cancel.text="Đóng phòng" if host else "Rời trận"
	note.size.x=907 if cancel.visible else 1076
	note.text="Độ trễ từ 150 ms trở xuống là tốt, trên 300 ms là yếu. Đo mỗi 3 giây, tối đa 6 mẫu gần nhất."
	if mode=="restore":
		topic.text="Giữ nguyên ghế đã lưu"
		detail.text="Dùng đúng máy và hồ sơ của trận cũ. Khi đủ người và mọi khách sẵn sàng, chủ phòng có thể tiếp tục."
	elif mode=="live":
		note.text=data.get("save","") if not data.get("save","").is_empty() else "Trận vẫn tiếp tục khi mở bảng này. AI sẽ nhường ghế ngay khi đồng bộ xong."
	elif mode=="wait":
		topic.text="AI vào thay sau %d giây"%data.left
		detail.text="Đồng hồ đang dừng. Khi người chơi trở lại, họ sẽ nhận đúng ghế và trạng thái mới nhất của bàn."
		button.visible=host
		button.text="Cho AI chơi thay ngay"
		note.text="Chỉ áp dụng cho ghế mất kết nối. Những người khác vẫn giữ quyền điều khiển."
	elif mode=="retry":
		topic.text="Đã tạm ngừng thử lại" if data.stopped else "Đang thử lại   •   %d giây"%data.left
		detail.text="Đã thử %d lần. Kiểm tra mạng và giữ cửa sổ này mở. Nếu phòng còn hoạt động, bạn có thể nhận lại ghế."%data.attempt
		button.visible=true
		button.disabled=data.busy
		button.text="Đang đồng bộ…" if data.busy else "Thử lại ngay"
		note.text="AI có thể đang chơi thay bạn. Các hành động đã hoàn tất sẽ được giữ nguyên."
	elif mode=="loading":
		topic.text="Đang đồng bộ"
		detail.text="Chờ các máy tải bàn cờ và nhận dữ liệu của chủ phòng."
		note.text="Giữ cửa sổ này mở cho đến khi bàn cờ sẵn sàng."
		button.visible=false
	if cancel.visible and leave_until>Time.get_ticks_msec():
		cancel.text="Xác nhận rời"
		note.text="Rời lúc này sẽ ngừng kết nối lại. Bấm xác nhận để rời." if mode=="retry" else "Rời lúc này có thể kết thúc trận cho cả phòng. Bấm xác nhận để rời."
	if demo:
		button.disabled=true
		note.text="Bàn thử    •    1  Kết nối     2  Chờ     3  AI chơi thay     4  Vào lại     5  Bản lưu     6  Đã nối lại     F8  Thoát"

func _show_row(row:Dictionary,entry:Array)->void:
	var samples:Array=entry[4]
	var ping:=int(samples.back()) if not samples.is_empty() else -1
	var state:String=entry[3]
	var level:=0 if ping<0 else (4 if ping<=80 else (3 if ping<=150 else (2 if ping<=300 else 1)))
	if state=="": state=["Đang đo","Yếu","Vừa","Tốt","Tốt"][level]
	var tint:Color=DIM if level==0 else (MINT if level>=3 else (GOLD if level==2 else CORAL))
	if state=="Chủ phòng": tint=GOLD
	if state=="AI tạm": tint=Color("#bfa7ff")
	if state in ["Đang nối lại","Chờ vào lại"]: tint=CORAL
	row.row.modulate.a=0.32 if state=="—" else 1.0
	row.mark.self_modulate=tint
	row.name.text=entry[0]
	row.info.text=entry[1]
	row.icon.visible=entry[2]>=0
	if entry[2]>=0 and row.icon.get_meta("avatar",-1)!=entry[2]:
		row.icon.texture=Cast.FACES[entry[2]]
		row.icon.set_meta("avatar",entry[2])
	for i in 4: row.bars[i].color=tint if i<level else Color("#395568")
	row.ping.text="—" if ping<0 else "%d ms"%ping
	var total:=0
	for i in range(1,samples.size()): total+=absi(samples[i]-samples[i-1])
	row.jitter.text="—" if samples.size()<2 else "%d ms"%roundi(float(total)/(samples.size()-1))
	row.state.text=state
	row.state.add_theme_color_override("font_color",tint)
