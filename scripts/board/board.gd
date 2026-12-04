
extends Node3D

const BOARD_SIZE: int = 11
const TILE_SIZE: float = 1.0

var tile_positions: Array[Vector3] = []


func _ready() -> void:
	if BoardDataManager.get_tile_count() != 40:
		push_error("Board data is not ready")
		return

	generate_board()


func generate_board() -> void:
	var half: float = (BOARD_SIZE - 1) / 2.0

	# Canh trai: duoi len tren
	for z in range(BOARD_SIZE - 1, -1, -1):
		create_tile(-half, z - half)

	# Canh tren: trai sang phai
	for x in range(1, BOARD_SIZE):
		create_tile(x - half, -half)

	# Canh phai: tren xuong duoi
	for z in range(1, BOARD_SIZE):
		create_tile(half, z - half)

	# Canh duoi: phai sang trai
	for x in range(BOARD_SIZE - 2, 0, -1):
		create_tile(x - half, half)

	print("Total tiles: ", tile_positions.size())


func create_tile(x: float, z: float) -> void:
	var tile_id: int = tile_positions.size()

	var data: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var tile := MeshInstance3D.new()
	tile.name = "Tile_%02d" % tile_id

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.94, 0.12, 0.94)
	tile.mesh = mesh

	tile.position = Vector3(
		x * TILE_SIZE,
		0.06,
		z * TILE_SIZE
	)

	var material := StandardMaterial3D.new()

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	if tile_id % 10 == 0:
		material.albedo_color = Color("#E5B86B")
	else:
		material.albedo_color = Color("#F5F0E6")

	tile.material_override = material

	add_child(tile)

	tile_positions.append(
		Vector3(tile.position.x, 0.12, tile.position.z)
	)

	create_color_strip(tile, data)
	create_tile_label(tile, data)


func create_color_strip(
	tile: MeshInstance3D,
	data: Dictionary
) -> void:
	var strip := MeshInstance3D.new()
	strip.name = "ColorStrip"

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.90, 0.02, 0.20)
	strip.mesh = mesh

	strip.position = Vector3(0, 0.07, -0.34)

	var material := StandardMaterial3D.new()

	material.albedo_color = Color(
		data.get("color", "#FFFFFF")
	)

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	strip.material_override = material

	tile.add_child(strip)


func create_tile_label(
	tile: MeshInstance3D,
	data: Dictionary
) -> void:
	var label := Label3D.new()
	label.name = "TileLabel"

	var tile_name: String = str(
		data.get("name", "Unknown")
	)

	var price: int = int(data.get("price", 0))

	label.text = tile_name

	if price > 0:
		label.text += "\n$%d" % price

	label.font_size = 48
	label.pixel_size = 0.003
	label.width = 270

	label.autowrap_mode = \
		TextServer.AUTOWRAP_WORD_SMART

	label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	label.rotation_degrees.x = -90
	label.position = Vector3(0, 0.075, 0.08)

	label.modulate = Color("#263746")
	label.outline_size = 0

	tile.add_child(label)
