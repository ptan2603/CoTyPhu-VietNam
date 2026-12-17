extends Control
# A single live model shared by the gallery and every seat in the lobby.
const Actor = preload("res://scripts/pho_hoi/actor.gd")
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
const Shapes = preload("res://scripts/board/board_visuals.gd")
const GOLD := Color("#F5C279")
const FRONT := -0.20
var world := SubViewport.new()
var actor: Actor
var character := -1
var team := Color.WHITE
var view := TextureRect.new()
var _dragging := false
var _distance := 0.0
var _yaw := FRONT
var _returning := false
var _rim: StandardMaterial3D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	world.size = Vector2i(576, 576)
	world.own_world_3d = true
	world.transparent_bg = true
	world.gui_disable_input = true
	world.msaa_3d = Viewport.MSAA_2X
	world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(world)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture = world.get_texture()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.42
	cam.position = Vector3(0, 3.2, 9)
	cam.look_at(Vector3(0, 1.29, 0))
	cam.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#E5F2FF")
	env.ambient_light_energy = 0.65
	cam.environment = env
	for pos in [Vector3(-3, 5, 4), Vector3(3, 4, -3), Vector3(4, 2, 3)]:
		var light := DirectionalLight3D.new()
		world.add_child(light)
		light.position = pos
		light.look_at(Vector3.ZERO)
		light.light_energy = 0.45 if pos.y < 3 else 0.96
		light.light_color = Color("#FFE7CB") if pos.y > 3 else Color("#BCDFFF")
	var base := Node3D.new()
	world.add_child(base)
	Shapes.cylinder(base, 1.13, 1.16, 0.13, Vector3(0,-0.08,0), Color("#112532"), 64)
	Shapes.cylinder(base, 1.13, 1.14, 0.022, Vector3(0,-0.045,0), GOLD, 64)
	var ring := Shapes.cylinder(base, 1.09, 1.09, 0.022, Vector3(0,-0.014,0), team, 64)
	_rim = ring.material_override
	Shapes.cylinder(base, 1.04, 1.04, 0.022, Vector3(0,-0.01,0), Color("#275263"), 64)

func display(index: int, color: Color) -> void:
	if index == character and color == team:
		return
	character = index
	team = color
	_rim.albedo_color = team.lightened(0.14)
	if is_instance_valid(actor):
		world.remove_child(actor)
		actor.queue_free()
	actor = Actor.new()
	world.add_child(actor)
	actor.setup(index, team, false)
	_yaw = FRONT
	actor.rotation.y = _yaw
	actor.gesture(false, 1.05)
	_dragging = false
	_returning = false
	queue_redraw()

func pause_preview(paused: bool) -> void:
	world.render_target_update_mode = SubViewport.UPDATE_DISABLED if paused else SubViewport.UPDATE_WHEN_VISIBLE
	world.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if paused:
		_dragging = false

func face_front() -> void:
	_returning = true

func _process(delta: float) -> void:
	if _returning and is_instance_valid(actor) and not _dragging:
		_yaw = rotate_toward(_yaw, FRONT, delta * 6.0)
		actor.rotation.y = _yaw
		_returning = absf(angle_difference(_yaw, FRONT)) > 0.001

func _gui_input(event: InputEvent) -> void:
	if not is_instance_valid(actor):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_distance = 0.0
			_returning = false
		elif _dragging and _distance < 5.0:
			actor.gesture()
		_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_distance += event.relative.length()
		_yaw = wrapf(_yaw + event.relative.x * 0.014, -PI, PI)
		actor.rotation.y = _yaw
		accept_event()

func _draw() -> void:
	# The halo and lanterns are static. Only palette changes redraw them.
	var c := size * Vector2(0.5, 0.49)
	for i in range(32, 0, -1):
		draw_circle(c, 4.95 * i, Color(team.lerp(Color("#FFE5AD"), 0.45), 0.015))
	for r in [136.0, 143.0]:
		draw_arc(c, r, 0.0, TAU, 100, Color(GOLD, 0.36 if r == 136 else 0.16), 1.1, true)
	for i in 12:
		var a := TAU * i / 12.0
		var point := c + Vector2(cos(a),sin(a)) * 143.0
		draw_circle(point, 2.1, Color(GOLD, 0.78))
	for side in [-1, 1]:
		_lantern(Vector2(c.x + side * 143, 45 if side < 0 else 69), 1.0, Color("#F16B47"))
		_lantern(Vector2(c.x + side * 107, 21 if side > 0 else 37), 0.65, GOLD)
		for xy in [Vector2(153,203), Vector2(129,249), Vector2(144,265)]:
			var p := Vector2(c.x + xy.x * side, xy.y)
			draw_line(p - Vector2(4,0), p + Vector2(4,0), GOLD, 1.4, true)
			draw_line(p - Vector2(0,5), p + Vector2(0,5), GOLD, 1.4, true)

func _lantern(p: Vector2, k: float, tint: Color) -> void:
	draw_line(Vector2(p.x,0),p,Color(GOLD,0.5),1.3,true)
	for j in 10:
		draw_circle(p, (37.0 - j * 2.0) * k, Color(tint,0.032))
	draw_set_transform(p, 0.0, Vector2(k,k))
	draw_line(Vector2(0,16),Vector2(0,38),GOLD,2.1,true)
	draw_circle(Vector2(0,27),3.5,tint)
	for j in [-1,0,1]:
		draw_line(Vector2(j*2,33),Vector2(j*2,44),tint,1.8,true)
	for j in 3:
		draw_set_transform(p,0,Vector2(k*(1.0-j*0.32),k*1.22))
		draw_circle(Vector2.ZERO,16,tint.lightened(j*0.14))
		draw_arc(Vector2.ZERO,16,0,TAU,32,Color(GOLD,0.78),1.15,true)
	draw_set_transform(p,0,Vector2(k,k))
	for y in [-21,17]:
		draw_rect(Rect2(-7,y,14,4),GOLD)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
