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
