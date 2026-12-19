extends MeshInstance3D
# Each site uses one unlit transparent mesh, independent of gameplay RNG and physics.
const GOLD := Color("#ffc64b")
const HOT := Color("#fff1b3")
const AQUA := Color("#69ffdf")
const SKY := Color("#b8ebff")
const CORAL := Color("#ff7152")
const VIEW := Vector3(0, 0.52, 0.85)
var ink := ImmediateMesh.new()
var time := 0.0
var last_draw := -1.0
var weather_slot := -1
var flags: Array[String] = []
var action := ""
var site := -1
var flowers: Array[Node3D] = []
var anchors: Array[Vector3] = []
var enabled := true
var lot: Node3D
var saved_angle := 0.0

func _ready() -> void:
	mesh = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = paint
	add_to_group("ctp_ambient")
	apply_detail()

func decorate(parent: Node3D) -> void:
	name = "RiverLights"
	for i in range(6):
		var flower := parent.get_node("LotusLantern%d" % (i + 1)) as Node3D
		flowers.append(flower)
		anchors.append(flower.position)
	parent.add_child(self)

func at_tile(tile: Node3D, id: int, states: Array[String], event: String = "") -> void:
	site = id
	lot = tile
	flags = states.duplicate()
	action = event
	name = "SiteAtmosphere" if event.is_empty() else "EventBurst"
	position = Vector3(0, 0.15, 0.64 if id > 10 and id < 30 else -0.64)
	rotation.y = -PI / 4.0 - tile.rotation.y
	saved_angle = tile.rotation.z
	tile.add_child(self, true)

func apply_detail() -> void:
	enabled = bool(Engine.get_meta("ctp_night_fx", true))
	visible = enabled
	set_process(enabled)
	if not enabled:
		for i in flowers.size():
			flowers[i].position = anchors[i]
		if not action.is_empty():
			_reset_shake()
			queue_free()

func _reset_shake() -> void:
	if action == "earthquake" and is_instance_valid(lot):
		lot.rotation.z = saved_angle

func _exit_tree() -> void:
	_reset_shake()

func _process(delta: float) -> void:
	time += delta
	if not action.is_empty() and time >= 1.46:
		_reset_shake()
		queue_free()
		return
	# Spread persistent weather over different frames. One draw at most per
	# frame, even after a stall. Short events keep their own animation cadence.
	if site >= 0 and action.is_empty():
		var slot := floori(time * 20.0 + fposmod(site * 0.618034, 1.0))
		if slot == weather_slot:
			return
		weather_slot = slot
	elif time - last_draw < (0.038 if action.is_empty() else 0.022):
		return
	last_draw = time
	ink.clear_surfaces()
	ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if site < 0:
		_river()
	elif not action.is_empty():
		_burst()
	else:
		_weather()
	ink.surface_end()

func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	ink.surface_set_color(tint)
	ink.surface_add_vertex(a)
	ink.surface_add_vertex(b)
	ink.surface_add_vertex(c)

func _line(a: Vector3, b: Vector3, size: float, tint: Color) -> void:
	var axis := (b - a).cross(VIEW).normalized() * (size * 0.5)
	_tri(a - axis, a + axis, b + axis, tint)
	_tri(b + axis, b - axis, a - axis, tint)

func _star(p: Vector3, r: float, tint: Color) -> void:
	var x := Vector3.RIGHT * r
	var y := Vector3(0, 1.28, -0.65) * r
	for sign_y in [-1, 1]:
		_tri(p - x * 0.24, p + y * sign_y, p + x * 0.24, tint)
		_tri(p - y * 0.17, p + x * sign_y, p + y * 0.17, tint)

func _arc(p: Vector3, r: float, start: float, span: float, width: float, tint: Color, count: int = 16) -> void:
	var prev := p + Vector3(cos(start), 0, sin(start)) * r
	for i in range(1, count + 1):
		var a := start + span * float(i) / count
		var q := p + Vector3(cos(a), 0, sin(a)) * r
		_line(prev, q, width, tint)
		prev = q

func _river() -> void:
	var light := clampf(float(Engine.get_meta("ctp_map_brightness", 100)) / 100.0, 0.5, 1.2)
	for i in flowers.size():
		var phase := time * 0.75 + i * 2.43
		var p := anchors[i] + Vector3(0.077 * sin(phase), 0.004 * sin(phase * 2.0), 0.035 * cos(phase))
		flowers[i].position = p
		for j in 2:
			var t := fposmod(phase * 0.4 + j * 0.5, 1.0)
			var tint := Color(Color("#ffce83") if j == 0 else Color("#80d3d3"), 0.42 * sin(t * PI) * light)
			_arc(p, 0.15 + 0.42 * t, j * PI + 0.49, 2.05, 0.019, tint, 10)
		for j in 3:
			var a := phase + j * 2.11
			var glint := pow(0.5 + 0.5 * sin(a * 2.4), 3)
			var at := p + Vector3(0.38 * sin(a), 0.18 + 0.16 * sin(1.9 * a), 0.23 * cos(a))
			_star(at, 0.025 + 0.018 * glint, Color(HOT, 0.8 * glint * light))

# Faceted cloth lantern, dark finials and silk tassel.
func _lantern(p: Vector3, tone: Color) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var u := Vector3(cos(a), 0, sin(a)) * 0.093
		var v := u.rotated(Vector3.UP, -PI / 4.0)
		var tint := tone.lerp(HOT, 0.28 if i % 2 == 0 else 0.07)
		for side in [-1,1]:
			var end: Vector3 = p + Vector3.UP * 0.11 * side
			_tri(p + u, p + v, end + u * 0.53, tint)
			_tri(end + u * 0.53, end + v * 0.53, p + v, tint.darkened(0.13))
			_tri(end, end + u * 0.53, end + v * 0.53, GOLD)
	_line(p - Vector3.UP * 0.11, p - Vector3.UP * 0.205, 0.025, GOLD)
	_line(p + Vector3.UP * 0.11, p + Vector3.UP * 0.19, 0.012, HOT)

func _weather() -> void:
	var phase := time + site * 1.17
	var roof := float(lot.get_meta("roof_height",0.0))
	var high := maxf(0.93,roof+0.22) + 0.035 * sin(phase * 2.4)
	if "fair" in flags or "gift" in flags or "coin" in flags:
		var tint:=CORAL if "fair" in flags else (AQUA if "gift" in flags else GOLD)
		for k in 4:
			var t:=fposmod(phase*0.4+0.25*k,1.0)
			_star(Vector3(0.36*cos(phase+k*1.57),high*0.6+0.5*t,0.12),0.018+0.047*sin(PI*t),tint)
		if "fair" in flags and not "festival" in flags:
			_lantern(Vector3(0,high,0),CORAL)
	if "festival" in flags:
		var dim := "outage" in flags
		for i in 3:
			var p := Vector3((i - 1) * 0.33 + 0.023 * sin(phase + i), high + absf(i - 1) * 0.108, 0.06)
			_lantern(p, Color("#775250") if dim else (GOLD if i == 1 else CORAL))
			if i != 1:
				_line(p + Vector3.UP * 0.19, Vector3(0, high + 0.19, 0.06), 0.012, GOLD)
		if not dim:
			for i in 6:
				var t := fposmod(phase * 0.48 + i * 0.37, 1.0)
				_star(Vector3(0.48 * sin(i * 1.9 + t), 0.25 + t * 0.91, 0.22), 0.051 * sin(t * PI), HOT)
	if "storm" in flags:
		var y := high + (0.49 if "festival" in flags else 0.16)
		var cloud := Vector3(sin(phase * 1.7) * 0.064, y, 0)
		for j in 3:
			var p := cloud + Vector3((j - 1) * 0.188, 0.075 if j == 1 else 0.0, 0.04 if j == 1 else 0.0)
			var rad := 0.174 if j == 1 else 0.136
			for k in 10:
				var angle := k * TAU / 10.0
				var u := Vector3(cos(angle), sin(angle) * 0.82, 0) * rad
				var v := Vector3(cos(angle + TAU / 10.0), sin(angle + TAU / 10.0) * 0.82, 0) * rad
				_tri(p + Vector3.BACK * 0.11, p + u, p + v, Color("#42587b").lerp(Color("#b1d4ee"), 0.43 + 0.4 * sin(angle)))
		for i in 14:
			var t := fposmod(phase * 1.48 + i * 0.337, 1.0)
			var p := cloud + Vector3(0.29 * sin(i * 2.4) - t * 0.13, -0.12 - (y - 0.23) * t, 0.22 * cos(i * 1.7))
			_line(p, p + Vector3(-0.018, -0.11, 0), 0.021, Color(SKY, 0.84 * sin(PI * t)))
		if fposmod(phase, 3.6) < 0.19:
			_bolt(cloud + Vector3(0.13, -0.05, 0.2), HOT)
	if "shield" in flags:
		var center := Vector3(0, 0.025, 0)
		var sweep := phase * 1.65
		_arc(center, 0.536, sweep, TAU, 0.033, Color(AQUA, 0.82), 24)
		for j in 3:
			_arc(center + Vector3.UP * 0.07, 0.536, sweep + j * TAU / 3.0, 1.19, 0.026, AQUA)
		for j in 16:
			var a := TAU * j / 16.0
			var u := Vector3(cos(a), 0, sin(a)) * 0.536
			var v := u.rotated(Vector3.UP, -TAU / 16.0)
			var top := Vector3.UP * (maxf(0.58,roof*0.84) + 0.035 * sin(phase * 2))
			var tint := Color(AQUA, 0.063 + 0.033 * sin(a * 3.0 - sweep))
			_tri(center + u, center + v, top + u, tint)
			_tri(top + u, top + v, center + v, tint)
			_tri(top + u, top + v, Vector3.UP * maxf(0.86,roof+0.04), tint)
			_line(top + u, top + v, 0.017, Color(AQUA, 0.65))
	if "outage" in flags:
		var alpha := 0.71 + 0.25 * sin(phase * 2.5)
		_bolt(Vector3(-0.24, maxf(0.86,roof+0.05), 0.32), Color(GOLD, alpha))

func _bolt(p: Vector3, tint: Color) -> void:
	var v := p + Vector3(-0.15, -0.20, 0)
	var w := p + Vector3(0.035, -0.159, 0)
	_tri(p, v, w, tint)
	_tri(v, w, p + Vector3(-0.132, -0.398, 0), tint)

func _burst() -> void:
	var t := time / 1.46
	# A soft ring remains underneath the burst. Nothing modifies the physics position.
	var tone := GOLD if action in ["festival", "cancel_festival"] else AQUA
	if action in ["earthquake", "power_outage"]:
		tone = CORAL
	_arc(Vector3.UP * 0.015, 0.19 + t * 0.43, 0, TAU, 0.048, Color(tone, (1.0 - t) * 0.8))
	if action == "earthquake":
		lot.rotation.z = saved_angle + 0.058 * sin(time * 47.0) * pow(maxf(0, 1.0 - time / 0.72), 2.0)
		for i in 14:
			var u := clampf((time - 0.021 * i) / 0.89, 0.0, 1.0)
			var p := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (0.12 + u * 0.37)
			p.y = 0.078 + u * (0.31 + 0.17 * sin(i))
			var r := 0.06 + u * 0.139
			for j in 6:
				var axis := Vector3.RIGHT.rotated(Vector3.FORWARD, j * PI / 3.0)
				_tri(p, p + axis * r, p + axis.rotated(Vector3.FORWARD, PI / 3.0) * r, Color(Color("#d7bb98"), 0.42 * sin(u * PI)))
		return
	if action in ["storm", "power_outage"]:
		if t < 0.36:
			_bolt(Vector3(0.13, 1.19, 0.13), HOT)
		return
	for j in (3 if action == "festival" else 1):
		var u := clampf((time - 0.22 * j) / 0.96, 0.0, 1.0)
		if u <= 0 or u >= 1:
			continue
		var origin := Vector3([0.0,-0.34,0.34][j], [1.32,1.09,1.18][j] if action == "festival" else 0.58, 0.07)
		for i in 14:
			var a := i * TAU / 14.0 + j * 0.3
			var dir := Vector3(cos(a), sin(a), 0.32 * sin(i * 4.1))
			var p := origin + dir * (1.0 - pow(1.0 - u, 3)) * (0.37 if j else 0.51) - Vector3.UP * 0.46 * u * u
			var tint := Color(tone if i % 2 == 0 else HOT, 1.0 - u * u)
			_line(p, p - dir * (0.10 - u * 0.08), 0.023, tint)
			_star(p, 0.045 * (1.0 - u), tint)
