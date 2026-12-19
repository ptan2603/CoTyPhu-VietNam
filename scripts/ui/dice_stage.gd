extends Control

# The supplied numbers are authoritative. A scripted ballistic path, not RNG
# or the physics tick, drives the two solid meshes even on slow machines.
signal skip_requested
const UI = preload("res://scripts/ui/ui_theme.gd")
const MODELS := [preload("res://assets/pho_hoi/dice43/ivory.glb"),preload("res://assets/pho_hoi/dice43/jade.glb")]
const NORMALS := [Vector3.ZERO,Vector3.BACK,Vector3.RIGHT,Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.FORWARD]
const EXTENT := Vector2(540,320)
const MODES := ["Điện ảnh","Nhanh","Tức thì"]
const SECONDS := [1.25,0.54,0.0]
const CONTACT := 0.36
const HITS := [CONTACT,0.69,0.88,1.0]
const GOLD := Color("#ffd689")
const MINT := Color("#78f7e2")
var values := Vector2i.ONE
var progress := 1.0
var landed := false
var reduced := false
var mode := 0
var audible := true
var skippable := false
var world := SubViewport.new()
var cam := Camera3D.new()
var dice: Array[Node3D] = []
var gloss := UI.night_panel(Color("#0a1f29fa"),25,GOLD,0)
var plate := UI.night_panel(Color("#08232ade"),20,Color("#609b99"),0)
var result_age := 0.0
var light: DirectionalLight3D
var pixels := 94.0

static func preference() -> int:
	return clampi(int(Engine.get_meta("ctp_dice_mode",0)),0,2)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = EXTENT
	world.size = Vector2i(1080,576)
	world.own_world_3d = true
	world.transparent_bg = true
	world.gui_disable_input = true
	world.msaa_3d = Viewport.MSAA_2X
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(world)
	var image := TextureRect.new()
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.texture = world.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size = Vector2(540,288)
	add_child(image)
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.position = Vector3(0,8.86,4)
	cam.look_at(Vector3(0,0.86,0))
	cam.current = true
	var ambient := Environment.new()
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color("#c2e6ef")
	ambient.ambient_light_energy = 0.52
	cam.environment = ambient
	light = _lamp(Vector3(-3,6,2), Color("#ffefd8"),1.13)
	_lamp(Vector3(5,2,-4), Color("#8de2ff"),1.15)
	_lamp(Vector3(3,1,5), Color("#ffe8cd"),0.32)
	for path in MODELS:
		var die := path.instantiate() as Node3D
		world.add_child(die)
		dice.append(die)
	set_process(false)

func _lamp(at: Vector3, tint: Color, energy: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	world.add_child(lamp)
	lamp.position = at
	lamp.look_at(Vector3.ZERO)
	lamp.light_color = tint
	lamp.light_energy = energy
	return lamp

func start(a: int, b: int, speed := -1, sound := true, can_skip := false) -> void:
	values = Vector2i(clampi(a,1,6),clampi(b,0,6))
	mode = preference() if speed<0 else clampi(speed,0,2)
	reduced = mode==2 or not bool(Engine.get_meta("ctp_night_fx",true))
	audible = sound
	skippable = can_skip and not reduced
	mouse_filter = MOUSE_FILTER_STOP if skippable else MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if skippable else CURSOR_ARROW
	progress = -1.0
	landed = false
	result_age = 0.0
	set_process(false)
	if audible and not reduced: AudioManager.play_sfx("d43_cast")
	advance(0.0)

func _gui_input(event: InputEvent) -> void:
	if skippable and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		skip_requested.emit()

func advance(t: float) -> void:
	var next := 1.0 if reduced else clampf(t,0.0,1.0)
	if next==progress: return
	if not reduced and audible and progress>=0.0:
		# A dropped frame can cross several contacts. Play only the latest impact.
		if progress<0.88 and next>=0.88:
			if mode==0: AudioManager.play_sfx("d43_tick")
		elif progress<0.69 and next>=0.69: AudioManager.play_sfx("d43_bounce")
		elif progress<CONTACT and next>=CONTACT: AudioManager.play_sfx("d43_clack")
	progress = next
	pixels = 86.0+14.0*smoothstep(0.30,1.0,progress)
	cam.size = 540.0/pixels
	for i in 2:
		dice[i].visible=values[i]>0
		if not dice[i].visible: continue
		dice[i].transform = sample_pose(values[i], -1.0 if i==0 else 1.0, progress)
		if values.y==0: dice[i].position.x*=1.0-smoothstep(0.0,0.65,progress)
	light.light_energy = 1.13 + (0.0 if reduced else 0.42*maxf(0.0,1.0-absf(progress-CONTACT)*13.0))
	# A settled or hidden roll does not keep a second 3D scene rendering.
	world.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func finish(skipped := false) -> void:
	if landed: return
	if skipped:
		reduced = true
		if audible: AudioManager.stop_cue("d43_cast")
	advance(1.0)
	landed = true
	skippable = false
	mouse_filter = MOUSE_FILTER_IGNORE
	result_age = 0.0
	if audible: AudioManager.play_sfx("ph_double" if values.x==values.y else "dice_land")
	set_process(not reduced and values.x==values.y)
	queue_redraw()

func stop() -> void:
	skippable = false
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _process(delta: float) -> void:
	result_age = minf(0.65,result_age+delta)
	queue_redraw()
	if result_age>=0.65: set_process(false)

static func flight(t: float) -> float:
	# Four parabolic arcs. Shrinking flight times model loss of energy.
	if t<CONTACT: return (CONTACT-t)*(1.1+17.0*t)
	for i in 3:
		if t<=HITS[i+1]: return 17.0*(t-HITS[i])*(HITS[i+1]-t)
	return 0.0

static func pose(value: int, side: float, t: float) -> Basis:
	var flat := Basis(Vector3.RIGHT,PI) if value==4 else Basis(Quaternion(NORMALS[value],Vector3.UP))
	var yaw := side*(0.17+value*0.016)
	var pitch := 0.0
	var roll := 0.0
	if t<CONTACT:
		var u := (CONTACT-t)/CONTACT
		pitch = -side*TAU*1.26*u
		roll = side*PI*0.83*u
		yaw = PI*side*u
	elif t<0.69:
		var u := (t-CONTACT)/0.33
		pitch = side*TAU*u
		roll = -side*0.67*sin(u*PI)
		yaw = yaw*smoothstep(0.0,1.0,u)
	else:
		var u := clampf((t-0.69)/0.31,0.0,1.0)
		roll = side*0.35*sin(TAU*u)*(1.0-u)
		pitch = -0.24*sin(TAU*u)*(1.0-u)
	return Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)*flat

static func radius(axis: Vector3) -> float:
	# Support function of the bevelled unit die (fillet radius 0.105).
	return 0.395*(absf(axis.x)+absf(axis.y)+absf(axis.z))+0.105

static func sample_pose(value: int, side: float, t: float) -> Transform3D:
	var rot := pose(value,side,t)
	var x := 0.506 + (CONTACT-t)*3.79 if t<CONTACT else 0.506+0.405*(1.0-pow((1.0-t)/0.64,3.2))
	# Separate projected half widths. At impact both inner faces meet at x=0.
	x = maxf(x,radius(rot.transposed().x)+0.006)
	var z := side*(0.22*(CONTACT-t)/CONTACT if t<CONTACT else 0.05*smoothstep(CONTACT,1.0,t))
	var y := radius(rot.transposed().y)+flight(t)+0.009
	return Transform3D(rot, Vector3(side*x,y,z))

func _spark(at: Vector2, r: float, color: Color) -> void:
	if r<0.2: return
	var poly := PackedVector2Array()
	for i in 8: poly.append(at+Vector2.UP.rotated(PI*0.25*i)*r*(1.0 if i%2==0 else 0.30))
	draw_colored_polygon(poly,color)

func _draw() -> void:
	if dice.is_empty() or progress<0.0: return
	var mid := Vector2(270,158)
	var twin := values.x==values.y and landed
	var ink := GOLD if twin else MINT
	# A soft pool of felt separates the dice from map labels.
	draw_set_transform(mid,0,Vector2(1.0,0.56))
	for j in 24:
		draw_circle(Vector2.ZERO,263-j*6,Color(0.014,0.059,0.093,0.105),true,-1,true)
	for j in 2:
		var r := 216.0-j*6.0
		draw_arc(Vector2.ZERO,r,0.16,PI-0.16,96,Color(ink,0.5-j*0.22),1.5,true)
		draw_arc(Vector2.ZERO,r,PI+0.16,TAU-0.16,96,Color(ink,0.5-j*0.22),1.5,true)
	draw_set_transform(Vector2.ZERO)
	for sign_x in [-1,1]:
		_spark(mid+Vector2(214*sign_x,0),9,ink)
		_spark(mid+Vector2(232*sign_x,0),3.5,ink)
	var h := flight(progress)
	for i in 2:
		if not dice[i].visible: continue
		var p := dice[i].position
		var spot := Vector2(270+p.x*pixels,144+pixels*(0.86+2.0*p.z)/sqrt(5.0))
		draw_set_transform(spot+Vector2(3+h*9,3),0,Vector2(1.0,0.64))
		for j in 9:
			draw_circle(Vector2.ZERO,pixels*(0.74+h*0.12-j*0.051),Color(0,0,0.025,(0.15-h*0.10)),true,-1,true)
		draw_set_transform(Vector2.ZERO)
		if not reduced and not landed:
			var age := progress-CONTACT
			if age>=0.0 and age<0.28:
				var f := age/0.28
				draw_arc(spot,52+55*f,0,TAU,64,Color(ink,0.70*(1.0-f)),2.6,true)
	if twin and not reduced and result_age<0.65:
		var u := result_age/0.65
		for i in 24:
			var a := TAU*i/24.0
			var ray := Vector2(cos(a),sin(a)*0.57)
			_spark(mid+ray*(150+(1.0-pow(1.0-u,3))*((i%4)*20+44)),(4+i%5)*sin(PI*u),Color(ink,1.0-u*u))
	if landed:
		var caption := "KẸT XE   ·   %d"%values.x if values.y==0 else ("ĐÔI" if twin else "TỔNG")+"   ·   %d + %d = %d"%[values.x,values.y,values.x+values.y]
		gloss.border_color = ink
		draw_style_box(gloss,Rect2(110,253,320,56))
		draw_string(ThemeDB.fallback_font,Vector2(110,291),caption,HORIZONTAL_ALIGNMENT_CENTER,320,26,ink)
	elif skippable:
		draw_style_box(plate,Rect2(133,263,274,42))
		draw_string(ThemeDB.fallback_font,Vector2(133,291),"Nhấn để bỏ qua",HORIZONTAL_ALIGNMENT_CENTER,274,19,Color("#f3eedd"))
