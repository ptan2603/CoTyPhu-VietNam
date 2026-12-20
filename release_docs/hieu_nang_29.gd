extends "res://release_docs/hud_28.gd"
# Editor-only, repeatable local workload. F6 never writes a game or contacts a host.
const STAGES := ["6 nhân vật","Chọn tài sản","Hiệu ứng ô đất","Tung xúc xắc"]
const STAGE_SECONDS := 15.0
var report: Panel
var title: Label
var numbers: Label
var note: Label
var meter: ProgressBar
var candidates: Array[int] = []
var picks: Array[int] = []
var frame_ms := PackedFloat32Array()
var stage := -1
var step := -1
var start_us := 0
var last_us := 0
var refresh_us := 0
var done := false
var draw_count := 0

func _ready() -> void:
	super()
	hud.menu.hide()
	hud.history.hide()
	hud.roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.end.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.roll.focus_mode = Control.FOCUS_NONE
	hud.end.focus_mode = Control.FOCUS_NONE
	hud.roll.pressed.disconnect(roll_example)
	hud.end.pressed.disconnect(next_example)
	game.roll_button.disabled = true
	game.gameplay_feedback.feed.dismiss()
	for id in BoardDataManager.get_tile_count():
		if not game.property_manager.is_purchasable(id): continue
		candidates.append(id)
		if game.property_manager.get_owner_id(id) >= 0: continue
		var seat := id%seats
		game.property_manager.property_owners[id] = seat
		game.player_manager.players[seat].add_property(id)
		if BoardDataManager.get_tile(id).type == "property":
			game.building_manager.building_levels[id] = id%4+1
		game.building_manager.update_building_model(id,false)
	game.property_effects.sync_visuals()
	game.gameplay_feedback.sync_color_groups()
	game.player_manager.players_updated.emit()
	var layer := CanvasLayer.new()
	layer.layer = 32
	add_child(layer)
	report = Panel.new()
	layer.add_child(report)
	report.size = Vector2(654,174)
	report.pivot_offset = report.size*0.5
	report.add_theme_stylebox_override("panel",UI.night_panel(Color("#0D202DFB"),23,UI.GOLD,0))
	title = _line(12,36,22,UI.GOLD)
	numbers = _line(49,46,28,UI.NIGHT_TEXT)
	note = _line(99,34,19,UI.NIGHT_MUTED)
	meter = ProgressBar.new()
	report.add_child(meter)
	meter.position = Vector2(32,142)
	meter.size = Vector2(590,9)
	meter.max_value = STAGE_SECONDS*STAGES.size()
	meter.show_percentage = false
	meter.add_theme_stylebox_override("fill",UI.night_panel(UI.NIGHT_MINT,4,Color.TRANSPARENT,0))
	meter.add_theme_stylebox_override("background",UI.night_panel(UI.NIGHT_RAISED,4,Color.TRANSPARENT,0))
	get_viewport().size_changed.connect(_position_report)
	_restart()

func _line(y: float,h: float,px: int,tint: Color) -> Label:
	var l := Label.new()
	report.add_child(l)
	l.position = Vector2(10,y)
	l.size = Vector2(634,h)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	return l

func _position_report() -> void:
	var view := get_viewport().get_visible_rect().size
	report.scale = Vector2.ONE*minf(view.x/1550.0,view.y/990.0)
	report.position = view*Vector2(0.5,0.252 if stage==3 and not done else 0.49)-report.pivot_offset

func _restart() -> void:
	stage = -1
	step = -1
	done = false
	last_us = 0
	refresh_us = 0
	draw_count = 0
	frame_ms.clear()
	picks.clear()
	start_us = Time.get_ticks_usec()+2000000
	title.text = "PHỐ HỘI     /     ĐO HIỆU NĂNG"
	numbers.text = "Đang chuẩn bị bàn cờ…"
	note.text = "Giữ cửa sổ game ở phía trước trong 60 giây"
	meter.value = 0
	_position_report()

func _unhandled_key_input(event: InputEvent) -> void:
	if done and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_R:
		_restart()

func _load_phase(next: int) -> void:
	stage = next
	step = -1
	game.board.clear_selection_visuals()
	var effects = game.property_effects
	effects.festival_tile = 3 if next==2 else -1
	effects.festival_multiplier = 4.5 if next==2 else 3.0
	effects.shields = {1:true,11:true,23:true} if next==2 else {}
	effects.storms = {8:7,14:7,16:7,21:7} if next==2 else {}
	effects.outages = {6:4,19:4,27:4} if next==2 else {}
	effects.sync_visuals()
	_position_report()

func _simulate(seconds: float) -> void:
	var next := floori(seconds/STAGE_SECONDS)
	if stage != next: _load_phase(next)
	var interval: float = [3.0,0.2,1.5,3.0][stage]
	var tick := floori((seconds-stage*STAGE_SECONDS)/interval)
	if tick==step: return
	step = tick
	match stage:
		0: game.player_manager.set_active_player(tick%seats)
		1:
			var id := candidates[tick%candidates.size()]
			if picks.has(id): picks.erase(id)
			else: picks.append(id)
			game.board.show_selection_visuals(candidates,picks)
		2: game.property_effects.play_site_event(3 if tick%2==0 else 8,"festival" if tick%2==0 else "storm")
		3: hud.animate_dice(1+tick%6,6-tick%6,game.DICE_ANIMATION_TIME)

func _process(_delta: float) -> void:
	if done: return
	var now := Time.get_ticks_usec()
	if now < start_us: return
	if last_us == 0: start_us = now
	else: frame_ms.append((now-last_us)/1000.0)
	last_us = now
	var seconds := (now-start_us)/1000000.0
	meter.value = seconds
	done = seconds >= meter.max_value
	if done:
		_load_phase(-1)
		hud.cancel_dice()
		title.text = "HOÀN TẤT     /     R  Đo lại       F8  Thoát"
	else:
		_simulate(seconds)
		if now < refresh_us: return
		refresh_us = now+500000
		title.text = "%d / 4     ·     %s     ·     %02d / 60 s" % [stage+1,STAGES[stage],floori(seconds)]
	var ordered := frame_ms.duplicate()
	ordered.sort()
	var p95 := 0.0 if ordered.is_empty() else ordered[ceili(ordered.size()*0.95)-1]
	var fps := frame_ms.size()/maxf(seconds,0.001)
	numbers.text = "%.1f FPS trung bình     ·     P95  %.1f ms" % [fps,p95]
	var memory := OS.get_static_memory_usage()/1048576.0
	draw_count = maxi(draw_count,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var ram := "%.1f MiB bộ nhớ tĩnh" % memory if memory>0 else "Bộ nhớ tĩnh   —"
	note.text = "%s     ·     %d node     ·     Lệnh vẽ tối đa  %d" % [ram,get_tree().get_node_count(),draw_count]
	if done: print("Phố Hội v2.9.0   ",numbers.text,"   ",note.text)
