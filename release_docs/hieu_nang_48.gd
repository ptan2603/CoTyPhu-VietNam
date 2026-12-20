extends "res://release_docs/hieu_nang_29.gd"
# Editor-only. Reuse the same four workloads to compare changes on the same PC.
const CityEvents48 = preload("res://scripts/core/city_events.gd")
var samples_by_stage: Array[PackedFloat32Array] = []
var results: Panel
var values: Array[Label] = []
var footer: Label
var peak_nodes := 0
var worst_frame := 0.0
var version:=str(ProjectSettings.get_setting("application/config/version"))
var initial_bytes:=0
var peak_bytes:=0
var peak_calls:=0
var stats:Label
var shortcuts:Label
var report_data:Dictionary
var render_available := false

func _ready() -> void:
	super()
	render_available = DisplayServer.get_name()!="headless"
	results=Panel.new()
	report.get_parent().add_child(results)
	results.size=Vector2(880,544)
	results.pivot_offset=results.size*0.5
	results.add_theme_stylebox_override("panel",UI.night_panel(Color("#0d202dfe"),25,UI.GOLD,0))
	_cell("PHỐ HỘI     /     v"+version,36,13,448,25,UI.GOLD)
	_cell("ĐO HIỆU NĂNG     •     60 GIÂY",456,13,389,19,UI.NIGHT_MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var labels:=["Tác vụ","FPS TB","P95 (ms)","Khung > 33 ms"]
	var columns:=[36,335,486,637,844]
	for j in labels.size():
		var align:=HORIZONTAL_ALIGNMENT_LEFT if j==0 else HORIZONTAL_ALIGNMENT_RIGHT
		_cell(labels[j],columns[j],72,columns[j+1]-columns[j],18,UI.NIGHT_MUTED,align)
	for i in 5:
		var y:=119+48*i
		var tint:=UI.GOLD if i==4 else UI.NIGHT_TEXT
		_cell(STAGES[i] if i<4 else "Toàn bài đo",36,y,287,22,tint)
		for j in range(1,4):
			values.append(_cell("—",columns[j],y,columns[j+1]-columns[j],22,tint,HORIZONTAL_ALIGNMENT_RIGHT))
	footer=_cell("",36,373,808,18,UI.NIGHT_MUTED)
	stats=_cell("",36,410,808,18,UI.NIGHT_MUTED)
	shortcuts=_cell("R    Đo lại       •       S    Lưu kết quả       •       F8    Dừng",36,475,808,20,UI.NIGHT_MINT,HORIZONTAL_ALIGNMENT_CENTER)
	results.hide()
	_position_report()

func _cell(value:String,x:int,y:int,w:int,px:int,color:Color,align:=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l:=Label.new()
	results.add_child(l)
	l.position=Vector2(x,y)
	l.size=Vector2(w,45)
	l.text=value
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	return l

func _position_report()->void:
	super()
	if not results: return
	var view:=get_viewport().get_visible_rect().size
	results.scale=Vector2.ONE*minf(view.x/1100.0,view.y/720.0)
	results.position=view*0.5-results.pivot_offset

func _restart()->void:
	super()
	if results: results.hide()
	report.show()
	title.text="PHỐ HỘI     /     v"+version
	if shortcuts: shortcuts.text="R    Đo lại       •       S    Lưu kết quả       •       F8    Dừng"
	peak_nodes=0
	initial_bytes=0
	peak_bytes=0
	peak_calls=0
	report_data.clear()
	worst_frame=0
	samples_by_stage.clear()
	for i in STAGES.size(): samples_by_stage.append(PackedFloat32Array())

func _load_phase(next:int)->void:
	super(next)
	CityEvents48.kind=CityEvents48.GALE if next==2 else -1
	CityEvents48.seen=3 if next==2 else 0
	game.property_effects.sync_visuals()

func _process(_delta:float)->void:
	if done: return
	var now:=Time.get_ticks_usec()
	if now<start_us: return
	if last_us==0:
		start_us=now
		initial_bytes=OS.get_static_memory_usage()
	else:
		var ms:float=(now-last_us)*0.001
		frame_ms.append(ms)
		samples_by_stage[stage].append(ms)
		worst_frame=maxf(worst_frame,ms)
		peak_nodes=maxi(peak_nodes,get_tree().get_node_count())
	last_us=now
	var seconds:float=(now-start_us)*0.000001
	if seconds>=meter.max_value:
		done=true
		_load_phase(-1)
		hud.cancel_dice()
		_finish_report()
		return
	_simulate(seconds)
	if now<refresh_us: return
	refresh_us=now+250000
	peak_bytes=maxi(peak_bytes,OS.get_static_memory_usage())
	peak_calls=maxi(peak_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	meter.value=seconds
	title.text="%d / 4     ·     %s     ·     %02d / 60 s"%[stage+1,STAGES[stage],floori(seconds)]
	numbers.text="%.1f FPS trung bình     ·     %.1f ms chậm nhất"%[frame_ms.size()/maxf(seconds,0.001),worst_frame] if render_available else "Kiểm tra kịch bản không có màn hình"
	note.text="Giữ cửa sổ ở phía trước    •    %d nút trong cảnh"%get_tree().get_node_count()

func _finish_report()->void:
	report.hide()
	results.show()
	var rows:=[]
	for i in 5:
		var series:PackedFloat32Array=frame_ms if i==4 else samples_by_stage[i]
		if series.is_empty() or not render_available:
			for j in 3: values[i*3+j].text="—"
			continue
		var ordered:=series.duplicate()
		ordered.sort()
		var total:=0.0
		var slow:=0
		for ms in series:
			total+=ms
			if ms>33.0: slow+=1
		rows.append({"name":STAGES[i] if i<4 else "Toàn bài đo","frames":series.size(),"over_33ms":slow,
			"fps":1000.0*series.size()/maxf(total,0.001),"p95_ms":ordered[ceili(ordered.size()*0.95)-1]})
		values[i*3].text="%.1f"%(1000.0*series.size()/maxf(total,0.001))
		values[i*3+1].text="%.1f"%ordered[ceili(ordered.size()*0.95)-1]
		values[i*3+2].text="%d / %d"%[slow,series.size()]
	var window:=get_window().size
	footer.text="%d × %d     •     Khung chậm nhất %.1f ms     •     Tối đa %d nút"%[window.x,window.y,worst_frame,peak_nodes] if render_available else "Chạy F6 với cửa sổ game để đo FPS và P95."
	stats.text="Bộ nhớ Godot    %.1f → đỉnh %.1f MiB      •      Lệnh vẽ tối đa    %d"%[initial_bytes/1048576.0,peak_bytes/1048576.0,peak_calls]
	report_data={"game":version,"godot":Engine.get_version_info().string,"width":window.x,"height":window.y,
		"rendered":render_available,"samples":rows,"worst_ms":worst_frame if render_available else null,
		"peak_nodes":peak_nodes,"initial_bytes":initial_bytes,"peak_bytes":peak_bytes,"peak_draw_calls":peak_calls,
		"monitor_interval_ms":250}

func _unhandled_key_input(event:InputEvent)->void:
	if done and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_S:
		var path:="user://hieu_nang_v"+version+".json"
		var file:=FileAccess.open(path,FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(report_data,"  "))
			file.flush()
			if file.get_error()==OK:
				file.close()
				shortcuts.text="Đã lưu "+path+"     •     R    Đo lại     •     F8    Dừng"
				return
		shortcuts.text="Không lưu được báo cáo. Kiểm tra dung lượng ổ đĩa."
		return
	super(event)
