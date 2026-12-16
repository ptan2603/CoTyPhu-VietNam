extends Node3D

# Decorative only: no collision, gameplay state, or network messages.
const ROOT = "res://assets/images/board/environment/"
const GROUND_Y = -0.34
var batches: Dictionary = {}
var materials: Dictionary = {}

func _ready() -> void:
	_surface(Vector3(64, 0.10, 64), Vector3(0, -0.43, 0), "grass", 24.0)
	# Four non-overlapping road strips and a pedestrian ring.
	_ring(7.20, 8.05, -0.30, "sidewalk")
	_ring(8.05, 10.35, -0.32, "asphalt")
	_ring(10.35, 11.15, -0.30, "sidewalk")
	for side in range(4):
		var angle := float(side) * PI / 2.0
		for i in range(-5, 6):
			_box(Vector3(0.64, 0.012, 0.055), _rot(Vector3(i * 1.65, -0.25, 9.2), angle), "#E8D9A9", angle)
		for i in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			_tree(_rot(Vector3(i, GROUND_Y, 10.75), angle))
		for i in [-4.5, 4.5]:
			_lamp(_rot(Vector3(i, GROUND_Y, 7.65), angle))
		_car(_rot(Vector3(-3.0, GROUND_Y, 8.65), angle), angle, ["#E8B84D", "#58A8C4", "#D66D59", "#E5E4D8"][side])
		_car(_rot(Vector3(4.0, GROUND_Y, 9.75), angle), angle + PI, "#D7DDE0")
	# Keep tall buildings well away from the board to reduce occlusion.
	for side in range(4):
		var angle := float(side) * PI / 2.0
		for i in [-5.0, 0.0, 5.0]:
			if side == 2 and i == 0.0:
				_market(_rot(Vector3(i, GROUND_Y, 12.8), angle), angle)
			elif side == 1 and i == 0.0:
				_park(_rot(Vector3(i, GROUND_Y, 12.8), angle), angle)
			else:
				_building(_rot(Vector3(i, GROUND_Y, 12.8), angle), angle, 1.25 + float(side % 2) * 0.45, ["#E6C69B", "#A7C6CE", "#E8D9B8", "#B7C9A8"][side])
	_flush()

func _rot(p: Vector3, angle: float) -> Vector3:
	return p.rotated(Vector3.UP, angle)

func _surface(dim: Vector3, pos: Vector3, key: String, repeat: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dim
	var mat := StandardMaterial3D.new()
	mat.roughness = 1.0
	mat.albedo_color = Color("#89947F") if key == "grass" else Color("#A9A9A9")
	mat.albedo_texture = load(ROOT + key + ".png") as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.uv1_scale = Vector3(repeat, repeat, 1)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = pos

func _ring(inner: float, outer: float, y: float, key: String) -> void:
	var width := outer - inner
	var mid := (outer + inner) / 2.0
	for sign_value in [-1.0, 1.0]:
		_surface(Vector3(outer * 2.0, 0.06, width), Vector3(0, y, mid * sign_value), key, 10.0)
		_surface(Vector3(width, 0.06, inner * 2.0), Vector3(mid * sign_value, y, 0), key, 10.0)

func _part(kind: String, dim: Vector3, pos: Vector3, color: String, angle: float = 0.0) -> void:
	var key := kind + color
	if not batches.has(key):
		batches[key] = []
	var basis := Basis(Vector3.UP, angle).scaled_local(dim)
	batches[key].append(Transform3D(basis, pos))

func _box(dim: Vector3, pos: Vector3, color: String, angle: float = 0.0) -> void:
	_part("box", dim, pos, color, angle)

func _local(origin: Vector3, angle: float, dim: Vector3, offset: Vector3, color: String) -> void:
	_box(dim, origin + _rot(offset, angle), color, angle)

func _tree(p: Vector3) -> void:
	_part("cylinder", Vector3(0.13, 0.62, 0.13), p + Vector3(0, 0.35, 0), "#896344")
	_part("sphere", Vector3(0.65, 0.78, 0.65), p + Vector3(0, 0.91, 0), "#568638")
	_part("sphere", Vector3(0.43, 0.48, 0.43), p + Vector3(0.20, 1.08, 0.05), "#8DB34B")

func _lamp(p: Vector3) -> void:
	_part("cylinder", Vector3(0.055, 0.85, 0.055), p + Vector3(0, 0.46, 0), "#47575A")
	_part("sphere", Vector3(0.18, 0.20, 0.18), p + Vector3(0, 0.95, 0), "#FFF0B5")

func _car(p: Vector3, a: float, color: String) -> void:
	_local(p, a, Vector3(0.65, 0.19, 0.34), Vector3(0, 0.16, 0), color)
	_local(p, a, Vector3(0.32, 0.16, 0.29), Vector3(-0.04, 0.32, 0), "#526F80")
	_local(p, a, Vector3(0.30, 0.035, 0.30), Vector3(-0.04, 0.41, 0), color)
	for x in [-0.21, 0.21]:
		for z in [-0.17, 0.17]:
			_local(p, a, Vector3(0.14, 0.14, 0.065), Vector3(x, 0.10, z), "#34434A")

func _building(p: Vector3, a: float, h: float, color: String) -> void:
	_local(p, a, Vector3(2.0, h, 1.65), Vector3(0, h / 2.0, 0), color)
	_local(p, a, Vector3(2.12, 0.12, 1.77), Vector3(0, h + 0.06, 0), "#637F80")
	for x in [-0.65, 0.0, 0.65]:
		for y in [0.40, 0.94]:
			for face in [-1.0, 1.0]:
				_local(p, a, Vector3(0.34, 0.32, 0.035), Vector3(x, y, face * 0.84), "#557F97")
	for z in [-0.48, 0.48]:
		for y in [0.40, 0.94]:
			for face in [-1.0, 1.0]:
				_local(p, a, Vector3(0.035, 0.32, 0.34), Vector3(face * 1.01, y, z), "#557F97")
	_local(p, a, Vector3(2.04, 0.08, 1.69), Vector3(0, 0.67, 0), "#D8D1BF")
	_local(p, a, Vector3(0.45, 0.45, 0.04), Vector3(0, 0.23, -0.86), "#795F48")
	_local(p, a, Vector3(1.55, 0.09, 0.48), Vector3(0, 0.63, -1.0), "#D16B53")

func _market(p: Vector3, a: float) -> void:
	_local(p, a, Vector3(3.0, 0.85, 1.65), Vector3(0, 0.425, 0), "#E8D3A2")
	_local(p, a, Vector3(3.15, 0.14, 1.80), Vector3(0, 0.91, 0), "#B75B46")
	_local(p, a, Vector3(0.88, 1.65, 0.90), Vector3(0, 0.825, -0.55), "#F3DFB5")
	_local(p, a, Vector3(1.05, 0.16, 1.05), Vector3(0, 1.73, -0.55), "#B75B46")
	_local(p, a, Vector3(0.43, 0.58, 0.04), Vector3(0, 0.30, -1.02), "#795F48")
	for x in [-1.0, 1.0]:
		_local(p, a, Vector3(0.42, 0.48, 0.04), Vector3(x, 0.42, -0.84), "#557F97")
	var sign_label := Label3D.new()
	sign_label.text = "CHỢ BẾN THÀNH"
	sign_label.font_size = 32
	sign_label.pixel_size = 0.008
	sign_label.modulate = Color("#8B392C")
	sign_label.outline_size = 0
	add_child(sign_label)
	sign_label.position = p + _rot(Vector3(0, 0.76, -1.03), a)
	sign_label.rotation.y = a + PI
	var clock := Label3D.new()
	clock.text = "◷"
	clock.font_size = 48
	clock.pixel_size = 0.009
	add_child(clock)
	clock.position = p + _rot(Vector3(0, 1.40, -1.02), a)
	clock.rotation.y = a + PI

func _park(p: Vector3, a: float) -> void:
	_local(p, a, Vector3(3.0, 0.08, 2.1), Vector3(0, 0.04, 0), "#8DBB56")
	_local(p, a, Vector3(2.8, 0.025, 0.45), Vector3(0, 0.10, 0), "#E8C993")
	for x in [-1.05, 1.05]:
		_tree(p + _rot(Vector3(x, 0.08, 0.65), a))
		_local(p, a, Vector3(0.65, 0.10, 0.24), Vector3(x, 0.26, -0.55), "#9C714B")
		_local(p, a, Vector3(0.65, 0.23, 0.06), Vector3(x, 0.40, -0.66), "#9C714B")
		for dx in [-0.22, 0.22]:
			_local(p, a, Vector3(0.07, 0.19, 0.19), Vector3(x + dx, 0.15, -0.55), "#47575A")

func _flush() -> void:
	for key in batches:
		var mesh: Mesh
		if key.begins_with("sphere"):
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 8
			sphere.rings = 4
			mesh = sphere
		elif key.begins_with("cylinder"):
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.5
			cylinder.bottom_radius = 0.5
			cylinder.height = 1.0
			cylinder.radial_segments = 8
			cylinder.rings = 1
			mesh = cylinder
		else:
			var cube := BoxMesh.new()
			cube.size = Vector3.ONE
			mesh = cube
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(key.substr(key.find("#")))
		mat.roughness = 0.9
		mesh.surface_set_material(0, mat)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = batches[key].size()
		for i in range(multi.instance_count):
			multi.set_instance_transform(i, batches[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		# Keep the Web profile lightweight; Windows uses directional shadows.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.has_feature("web") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
	batches.clear()
