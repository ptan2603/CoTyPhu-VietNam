extends Control
# Orthographic projection of two independent dice. All poses are derived from
# the supplied result and tween time. No RNG calls or physics simulation.
const NORMALS := [Vector3.ZERO,Vector3.BACK,Vector3.RIGHT,Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.FORWARD]
const PIPS := [[],[4],[0,8],[0,4,8],[0,2,6,8],[0,2,4,6,8],[0,2,3,5,6,8]]
const UI = preload("res://scripts/ui/ui_theme.gd")
var values := Vector2i.ONE
var progress := 1.0
var landed := false
var reduced := false
var plaque := UI.night_panel(Color("#0A202CF8"),20,UI.GOLD,0)
var corners := PackedVector2Array()
var circle := PackedVector2Array()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 16: circle.append(Vector2.from_angle(i*TAU/16.0))
	for i in 4:
		var c := Vector2.from_angle(PI*0.5*i+PI*0.25)*sqrt(2)*0.77
		for j in 6:
			corners.append(c+Vector2.from_angle(PI*0.5*(i+j/5.0))*0.20)

func start(a: int,b: int) -> void:
	for child in get_children():
		if child.name=="Ornaments": child.queue_free()
	values = Vector2i(a,b)
	landed = false
	reduced = not bool(Engine.get_meta("ctp_night_fx",true))
	advance(0.0)
	queue_redraw()

func advance(t: float) -> void:
	var next := 1.0 if reduced else t
	if next == progress: return
	progress = next
	queue_redraw()

func finish() -> void:
	if not landed and not reduced and values.x==values.y:
		preload("res://scripts/ui/celebration.gd").new().burst(self,6)
	landed = true
	advance(1.0)
	queue_redraw()

func pose(value: int,side: float,t: float) -> Basis:
	var flat := Basis(Vector3.UP,PI) if value == 6 else Basis(Quaternion(NORMALS[value],Vector3.BACK))
	var rest := Basis(Vector3.UP,0.31*side)*Basis(Vector3.RIGHT,-0.34)*flat
	var spin := pow(1.0-t,1.52)
	return Basis(Vector3.BACK,side*spin*3.2)*Basis(Vector3.UP,spin*side*TAU)*Basis(Vector3.RIGHT,spin*TAU*2.0)*rest

func project(v: Vector3) -> Vector2:
	return Vector2(v.x,-v.y)

func _draw() -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var t := progress if i == 0 else pow(progress,1.15)
		var lift := absf(sin(t*PI*3.0))*74*(1.0-t)
		var floor_pos := Vector2(216+side*(80+54*(1.0-t)),134)
		draw_set_transform(floor_pos+Vector2(0,50),0,Vector2(1.0,0.28))
		for j in 4:
			draw_circle(Vector2.ZERO,65-j*8-lift*0.25,Color(0.01,0.04,0.07,0.16-lift*0.001),true,-1,true)
		draw_set_transform(floor_pos-Vector2(0,lift))
		_cube(pose(values[i],side,t),i)
	draw_set_transform(Vector2.ZERO)
	if landed:
		var caption := ("Đôi  ·  " if values.x == values.y else "Tổng  ·  ")+str(values.x+values.y)
		draw_style_box(plaque,Rect2(128,203,176,46))
		draw_string(ThemeDB.fallback_font,Vector2(128,235),caption,HORIZONTAL_ALIGNMENT_CENTER,176,26,UI.GOLD)

func _cube(rotation_3d: Basis,index: int) -> void:
	var base := Color("#FFF1CD") if index == 0 else Color("#207C81")
	var ink := Color("#462929") if index == 0 else Color("#FFF1CA")
	var edges := PackedVector2Array()
	var faces := []
	for n in range(1,7):
		var normal: Vector3 = NORMALS[n]
		var u := Vector3.RIGHT if normal.x == 0 else Vector3.BACK
		var v := normal.cross(u)
		var axis := rotation_3d*normal
		var origin := project(axis)*46
		var right := project(rotation_3d*u)*46
		var up := project(rotation_3d*v)*46
		var outline := PackedVector2Array()
		for p in corners:
			outline.append(origin+right*p.x+up*p.y)
		edges.append_array(outline)
		if axis.z > 0.035:
			faces.append([n,axis,origin,right,up,outline])
	var hull := Geometry2D.convex_hull(edges)
	draw_polyline(hull,Color("#0C1D28"),5.0,true)
	hull.resize(hull.size()-1)
	draw_colored_polygon(hull,base.darkened(0.32))
	for f in faces:
		var axis: Vector3 = f[1]
		var origin: Vector2 = f[2]
		var right: Vector2 = f[3]
		var up: Vector2 = f[4]
		var shade := clampf(0.49+axis.dot(Vector3(-0.22,0.42,0.53)),0.38,1.0)
		draw_colored_polygon(f[5],base.darkened(1.0-shade))
		draw_polyline(f[5],Color(1,0.95,0.79,0.38),1.6,true)
		for spot: int in PIPS[f[0]]:
			var center := origin+right*((spot%3)-1)*0.545+up*(1-floori(spot/3.0))*0.545
			var pip := PackedVector2Array()
			var radius := 0.235 if f[0]==1 else 0.155
			for point in circle:
				var p := point*radius
				pip.append(center+right*p.x+up*p.y)
			draw_polyline(pip,Color(0.05,0.04,0.03,0.5),2.1,true)
			draw_colored_polygon(pip,ink.darkened((1.0-shade)*0.6))
