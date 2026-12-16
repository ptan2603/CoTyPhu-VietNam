extends RefCounted

static func mesh_part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	parent.add_child(part)
	part.position = pos
	return part

static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh_part(parent, mesh, pos, color)

static func cylinder(parent: Node3D, top: float, bottom: float, height: float, pos: Vector3, color: Color, sides: int = 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh_part(parent, mesh, pos, color)

static func station(parent: Node3D) -> void:
	box(parent, Vector3(0.48, 0.17, 0.23), Vector3(-0.20, 0.085, 0), Color("#477C83"))
	box(parent, Vector3(0.53, 0.05, 0.28), Vector3(-0.20, 0.195, 0), Color("#E8D39C"))
	box(parent, Vector3(0.35, 0.09, 0.015), Vector3(-0.20, 0.11, 0.12), Color("#BCE1E6"))
	box(parent, Vector3(0.32, 0.15, 0.18), Vector3(0.24, 0.10, 0.04), Color("#D8A94C"))
	box(parent, Vector3(0.27, 0.06, 0.015), Vector3(0.24, 0.14, 0.135), Color("#314B58"))
	for x in [0.14, 0.34]:
		var wheel := cylinder(parent, 0.045, 0.045, 0.20, Vector3(x, 0.045, 0.04), Color("#25333A"), 8)
		wheel.rotation_degrees.x = 90

static func power(parent: Node3D) -> void:
	box(parent, Vector3(0.55, 0.18, 0.30), Vector3(0, 0.09, 0), Color("#C3B18B"))
	box(parent, Vector3(0.59, 0.05, 0.34), Vector3(0, 0.205, 0), Color("#52616B"))
	for x in [-0.18, 0.18]:
		cylinder(parent, 0.055, 0.075, 0.27, Vector3(x, 0.34, 0), Color("#697B86"))
		cylinder(parent, 0.085, 0.085, 0.035, Vector3(x, 0.48, 0), Color("#E8D39C"))
	box(parent, Vector3(0.28, 0.07, 0.015), Vector3(0, 0.11, 0.16), Color("#F2C94C"))

static func water(parent: Node3D) -> void:
	for x in [-0.12, 0.12]:
		for z in [-0.10, 0.10]:
			box(parent, Vector3(0.045, 0.29, 0.045), Vector3(x, 0.145, z), Color("#687E89"))
	cylinder(parent, 0.20, 0.15, 0.12, Vector3(0, 0.32, 0), Color("#357FA8"))
	cylinder(parent, 0.20, 0.20, 0.15, Vector3(0, 0.455, 0), Color("#78C9E5"))
	cylinder(parent, 0.04, 0.21, 0.09, Vector3(0, 0.575, 0), Color("#357FA8"))


# Shared geometry for the board marker and the purchase preview.
static func land_stake(parent: Node3D, owner_color: Color) -> Node3D:
	var stake := Node3D.new()
	stake.name = "VacantLand"
	parent.add_child(stake)
	var gold := Color("#F9D591")
	box(stake, Vector3(0.46, 0.068, 0.34), Vector3(0, 0.034, 0), Color("#253D40"))
	box(stake, Vector3(0.42, 0.026, 0.30), Vector3(0, 0.081, 0), gold.darkened(0.16))
	box(stake, Vector3(0.37, 0.028, 0.25), Vector3(0, 0.108, 0), owner_color.darkened(0.22))
	var pole := Node3D.new()
	stake.add_child(pole)
	pole.rotation_degrees.y = 18.0
	cylinder(pole, 0.050, 0.061, 0.036, Vector3(-0.13, 0.140, 0), gold.darkened(0.18))
	cylinder(pole, 0.017, 0.021, 0.415, Vector3(-0.13, 0.349, 0), gold)
	var cap := SphereMesh.new()
	cap.radius = 0.026
	cap.height = 0.052
	cap.radial_segments = 10
	mesh_part(pole, cap, Vector3(-0.13, 0.56, 0), gold.lightened(0.26))
	var shape := PackedVector2Array([
		Vector2(-0.118, 0.525), Vector2(0.265, 0.496),
		Vector2(0.167, 0.413), Vector2(0.263, 0.327), Vector2(-0.118, 0.355)
	])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in Geometry2D.triangulate_polygon(shape):
		surface.add_vertex(Vector3(shape[i].x, shape[i].y, 0))
	var flag := mesh_part(pole, surface.commit(), Vector3.ZERO, owner_color.lerp(Color.WHITE, 0.18))
	flag.name = "Pennant"
	(flag.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var badge := box(pole, Vector3(0.06, 0.06, 0.018), Vector3(-0.012, 0.437, 0), gold.lightened(0.21))
	badge.rotation_degrees.z = 45.0
	return stake
