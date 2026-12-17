extends RefCounted
## Visual-only centerpiece. Card draws and piles are still owned by CardManager.

const NightMapArt = preload("res://scripts/board/night_map_art.gd")
const FELT := Color("#17333A")
const WARM_METAL := Color("#B99162")
const PAPER := Color("#F3DFBD")
const PLINTH := Color("#1A403B")
const IVORY := Color("#F5F1E8")

static func build(board: Node3D, inner_size: float) -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2.ONE * (inner_size - 0.04)
	var center := _mesh(board, "CenterArea", floor_mesh, Vector3(0, 0.041, 0), FELT)
	center.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Narrow, inset trim; existing tile and brick perimeters stay untouched.
	var edge := inner_size * 0.5 - 0.21
	var full := edge * 2.0 + 0.021
	var trim := Node3D.new()
	trim.name = "CenterInlay"
	board.add_child(trim)
	for side in [-1.0, 1.0]:
		_box(trim, "HorizontalTrim", Vector3(full, 0.008, 0.025), Vector3(0, 0.051, side*edge), WARM_METAL)
		_box(trim, "VerticalTrim", Vector3(0.025, 0.008, full), Vector3(side*edge, 0.050, 0), WARM_METAL)

	var root := Node3D.new()
	root.name = "BoardDecoration"
	root.rotation_degrees.y = -45.0
	board.add_child(root)
	NightMapArt.add_temple(root)
	NightMapArt.add_lotus_lanterns(root)
	preload("res://scripts/pho_hoi/night_fx.gd").new().decorate(root)
	_label(root, "Title", "CỜ TỶ PHÚ", Vector3(0, 0.059, 0.22), 0.0063, IVORY, 94)
	_chance(root)
	_fortune(root)

static func _mesh(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, color: Color, vertex_tint: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	m.mesh = mesh
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = vertex_tint
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED if vertex_tint else BaseMaterial3D.CULL_BACK
	m.material_override = mat
	parent.add_child(m)
	return m

static func _box(parent: Node3D, node_name: String, dimensions: Vector3, pos: Vector3, tint: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = dimensions
	_mesh(parent, node_name, shape, pos, tint)

static func _ring(w: float, d: float, r: float, y: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var x := w * 0.5 - r
	var z := d * 0.5 - r
	var centers := [Vector2(x, -z), Vector2(x, z), Vector2(-x, z), Vector2(-x, -z)]
	for i in range(4):
		for j in range(4):
			var angle := float(i) * PI * 0.5 - PI * 0.5 + float(j) * PI / 6.0
			var v: Vector2 = centers[i] + Vector2(cos(angle), sin(angle)) * r
			ring.append(Vector3(v.x, y, v.y))
	return ring

# One closed low-poly plate with rounded corners, visible edges and a softly
# shaded bevel. The deck has no rectangular photo or transparent black border.
static func _plate(parent: Node3D, node_name: String, w: float, d: float, h: float, r: float, pos: Vector3, tint: Color) -> void:
	var bevel := minf(0.045, h * 0.36)
	var base := _ring(w, d, r, 0)
	var shoulder := _ring(w, d, r, h - bevel)
	var top := _ring(w - bevel * 2, d - bevel * 2, maxf(0.01, r - bevel), h)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(top.size()):
		var j := (i + 1) % top.size()
		for v in [Vector3(0, h, 0), top[i], top[j]]:
			s.set_color(Color.WHITE)
			s.add_vertex(v)
		for v in [top[i], shoulder[i], shoulder[j], top[i], shoulder[j], top[j]]:
			s.set_color(Color("#E6DED1"))
			s.add_vertex(v)
		var face := (top[i] + top[j]) * 0.5
		var shade := clampf(0.82 - (face.x + face.z) * 0.09, 0.65, 0.95)
		for v in [shoulder[i], base[i], base[j], shoulder[i], base[j], shoulder[j]]:
			s.set_color(Color(shade, shade * 0.98, shade * 0.94))
			s.add_vertex(v)
	_mesh(parent, node_name, s.commit(), pos, tint, true)

static func _label(parent: Node3D, node_name: String, text: String, pos: Vector3, pixel: float, tint: Color, size_value: int = 88) -> void:
	var l := Label3D.new()
	l.name = node_name
	l.text = text
	l.font_size = size_value
	l.pixel_size = pixel
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.outline_size = 0
	l.modulate = tint
	l.rotation_degrees.x = -90.0
	l.position = pos
	parent.add_child(l)

static func _dock(root: Node3D, node_name: String, pos: Vector3, plaque: Color) -> Node3D:
	var dock := Node3D.new()
	dock.name = node_name
	dock.position = pos
	root.add_child(dock)
	_plate(dock, "Foot", 2.38, 1.74, 0.043, 0.19, Vector3(0, 0.042, 0), PLINTH)
	_plate(dock, "DockRim", 2.26, 1.64, 0.059, 0.16, Vector3(0, 0.081, 0), WARM_METAL)
	_plate(dock, "Inlay", 2.10, 1.48, 0.024, 0.126, Vector3(0, 0.132, 0), plaque)
	return dock

static func _chance(root: Node3D) -> void:
	var dock := _dock(root, "ChanceDeck", Vector3(-1.30, 0, 1.91), Color("#693F48"))
	var stack := Node3D.new()
	stack.name = "PaperStack"
	stack.position.z = -0.04
	stack.rotation_degrees.y = -4
	dock.add_child(stack)
	for i in range(4):
		var y := 0.158 + 0.035 * i
		var dx := 0.013 * (i-1)
		_plate(stack, "Sheet%d" % i, 1.78, 1.15, 0.034, 0.125, Vector3(dx, y, 0.009*i),
			PAPER if i%2 == 0 else Color("#D4B895"))
	_plate(stack, "IvoryFrame", 1.78, 1.15, 0.039, 0.12, Vector3(0.02, 0.297, 0.02), IVORY)
	_plate(stack, "AmberCover", 1.67, 1.04, 0.026, 0.10, Vector3(0.02, 0.33, 0.02), Color("#814A59"))
	_label(stack, "Mark", "?", Vector3(0.02, 0.367, -0.14), 0.005, IVORY, 110)
	_label(stack, "Name", "CƠ HỘI", Vector3(0.02, 0.365, 0.31), 0.0029, IVORY, 82)

static func _fortune(root: Node3D) -> void:
	var dock := _dock(root, "FortuneDeck", Vector3(1.30, 0, 1.91), Color("#27514E"))
	var chest := Node3D.new()
	chest.name = "JadeChest"
	chest.position.z = -0.08
	chest.rotation_degrees.y = 6
	dock.add_child(chest)
	_plate(chest, "ChestFoot", 1.60, 1.01, 0.066, 0.14, Vector3(0, 0.150, 0), Color("#40565D"))
	_plate(chest, "Casing", 1.63, 1.02, 0.31, 0.122, Vector3(0, 0.207, 0), Color("#35798A"))
	_plate(chest, "Rim", 1.68, 1.08, 0.067, 0.14, Vector3(0, 0.488, 0), Color("#A7C0BE"))
	_plate(chest, "Lid", 1.49, 0.90, 0.075, 0.14, Vector3(0, 0.544, 0), Color("#356B65"))
	for x in [-0.58, 0.58]:
		_box(chest, "BlueSilverStrap", Vector3(0.12, 0.028, 0.86), Vector3(x, 0.616, 0), Color("#C4D5C9"))
		_box(chest, "FrontStrap", Vector3(0.12, 0.29, 0.055), Vector3(x, 0.365, 0.513), Color("#BCCEC2"))
	_box(chest, "Latch", Vector3(0.20, 0.175, 0.047), Vector3(0, 0.428, 0.538), Color("#DEBD80"))
	_box(chest, "Keyhole", Vector3(0.029, 0.050, 0.009), Vector3(0, 0.427, 0.565), Color("#70513A"))
	_label(chest, "Name", "KHÍ VẬN", Vector3(0, 0.627, 0), 0.0033, IVORY, 88)
