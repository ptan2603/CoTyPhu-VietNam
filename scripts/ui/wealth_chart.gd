extends Control
const PALETTE := [Color("#ffb566"),Color("#65ebdb"),Color("#cdacff"),Color("#76beff"),Color("#ff8598"),Color("#e4e876")]
var points: Array = []
var rows: Array = []
var selected := -1
var hover := -1
var ceiling := 1.0

func setup(entry: Dictionary) -> void:
	points = entry.curve
	rows = entry.rows
	for point in points:
		for i in range(1,point.size()):
			ceiling = maxf(ceiling,float(point[i]))
	custom_minimum_size.y = 224
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	mouse_exited.connect(func(): hover = -1; queue_redraw())

func _pos(index: int, seat: int) -> Vector2:
	var point: Array = points[index]
	return Vector2(92 + (size.x - 134) * float(point[0]) / maxf(1, points.back()[0]), size.y - 35 - (size.y-67)*point[seat+1]/ceiling)

func _gui_input(ev: InputEvent) -> void:
	if points.is_empty() or not (ev is InputEventMouseMotion or ev is InputEventMouseButton):
		return
	var nearest := 0
	for i in range(1, points.size()):
		if absf(_pos(i,0).x-ev.position.x) < absf(_pos(nearest,0).x-ev.position.x):
			nearest = i
	hover = nearest
	queue_redraw()

func _draw() -> void:
	if points.is_empty() or size.x < 180:
		return
	var font := get_theme_default_font()
	var end := size.x-42
	var muted := Color("#afc9c5")
	var idx := hover if hover >= 0 else points.size()-1
	for j in 4:
		var y := size.y-35-(size.y-67)*j/3.0
		draw_line(Vector2(92,y),Vector2(end,y),Color("#33504e"),1.0)
		draw_string(font,Vector2(0,y+6),"$%d"%roundi(ceiling*j/3.0),HORIZONTAL_ALIGNMENT_RIGHT,82,15,muted)
	var ordered := rows.duplicate()
	if selected >= 0:
		for i in ordered.size():
			if ordered[i].seat == selected:
				ordered.append(ordered.pop_at(i))
				break
	for row in ordered:
		var seat := int(row.seat)
		var active := selected == -1 or selected == seat
		var tone := Color(PALETTE[seat],1.0 if active else 0.24)
		var path := PackedVector2Array()
		for i in points.size():
			path.append(_pos(i,seat))
		if path.size()>1:
			draw_polyline(path,tone,3.2 if active else 1.65,true)
		draw_circle(path[idx],4.6 if active else 2.6,tone)
	if hover >= 0:
		var x := _pos(idx,0).x
		draw_line(Vector2(x,28),Vector2(x,size.y-33),Color("#94ffffff"),1)
	draw_string(font,Vector2(92,size.y-8),"Đầu trận",HORIZONTAL_ALIGNMENT_LEFT,-1,16,muted)
	draw_string(font,Vector2(end-120,size.y-8),"Vòng %d" % points.back()[0],HORIZONTAL_ALIGNMENT_RIGHT,120,16,muted)
	var chosen := selected if selected >= 0 else int(rows.front().seat)
	var who := ""
	for row in rows:
		if row.seat == chosen:
			who = row.name
	var stamp := "Ban đầu" if points[idx][0]==0 else "Vòng %d" % points[idx][0]
	draw_string(font,Vector2(92,19),"%s    •    %s    $%d" % [stamp,who,points[idx][chosen+1]],HORIZONTAL_ALIGNMENT_LEFT,end-92,17,PALETTE[chosen])

static func add_to(parent: Container, entry: Dictionary) -> Control:
	var box := VBoxContainer.new()
	parent.add_child(box)
	var chart := new()
	chart.setup(entry)
	box.add_child(chart)
	var keys := HFlowContainer.new()
	box.add_child(keys)
	for row in entry.rows:
		var seat := int(row.seat)
		var key := Button.new()
		key.text = "●  " + str(row.name)
		key.tooltip_text = "Chọn để làm nổi bật đường tài sản. Chọn lại để xem tất cả."
		key.add_theme_color_override("font_color",PALETTE[seat])
		key.add_theme_font_size_override("font_size",16)
		keys.add_child(key)
		key.pressed.connect(func():
			chart.selected = -1 if chart.selected == seat else seat
			chart.queue_redraw())
	return chart
