extends "res://release_docs/hieu_nang_29.gd"
# Editor-only. Reuse the same four workloads to compare changes on the same PC.
const City37 = preload("res://scripts/core/city_events.gd")
var samples_by_stage: Array[PackedFloat32Array] = []
var results: Panel
var values: Array[Label] = []
var footer: Label
var peak_nodes := 0
var worst_frame := 0.0
var render_available := false

func _ready() -> void:
	super()
	render_available = DisplayServer.get_name()!="headless"
	results=Panel.new()
	report.get_parent().add_child(results)
	results.size=Vector2(880,498)
	results.pivot_offset=results.size*0.5
	results.add_theme_stylebox_override("panel",UI.night_panel(Color("#0d202dfe"),25,UI.GOLD,0))
	_cell("PHỐ HỘI     /     v3.8.0",36,13,448,25,UI.GOLD)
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
	_cell("R    Đo lại       •       F8    Dừng",36,435,808,21,UI.NIGHT_MINT,HORIZONTAL_ALIGNMENT_CENTER)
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
	title.text="PHỐ HỘI     /     v3.8.0"
	peak_nodes=0
	worst_frame=0
	samples_by_stage.clear()
	for i in STAGES.size(): samples_by_stage.append(PackedFloat32Array())

func _load_phase(next:int)->void:
	super(next)
	City37.kind=City37.RAIN if next==2 else -1
	City37.seen=3 if next==2 else 0
	game.property_effects.sync_visuals()

func _process(_delta:float)->void:
	if done: return
	var now:=Time.get_ticks_usec()
	if now<start_us: return
	if last_us==0:
		start_us=now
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
	meter.value=seconds
	title.text="%d / 4     ·     %s     ·     %02d / 60 s"%[stage+1,STAGES[stage],floori(seconds)]
	numbers.text="%.1f FPS trung bình     ·     %.1f ms chậm nhất"%[frame_ms.size()/maxf(seconds,0.001),worst_frame] if render_available else "Kiểm tra kịch bản không có màn hình"
	note.text="Giữ cửa sổ ở phía trước    •    %d nút trong cảnh"%get_tree().get_node_count()

func _finish_report()->void:
	report.hide()
	results.show()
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
		values[i*3].text="%.1f"%(1000.0*series.size()/maxf(total,0.001))
		values[i*3+1].text="%.1f"%ordered[ceili(ordered.size()*0.95)-1]
		values[i*3+2].text="%d / %d"%[slow,series.size()]
	var window:=get_window().size
	footer.text="%d × %d     •     Khung chậm nhất %.1f ms     •     Tối đa %d nút"%[window.x,window.y,worst_frame,peak_nodes] if render_available else "Chạy F6 với cửa sổ game để đo FPS và P95."
