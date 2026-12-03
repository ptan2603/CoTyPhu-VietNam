
extends Node3D

const BOARD_SIZE: int = 11
const TILE_SIZE: float = 1.0

var tile_positions: Array[Vector3] = []

func _ready() -> void:
	generate_board()


func generate_board() -> void:
	var half: float = (BOARD_SIZE - 1) / 2.0

	# Canh duoi: trai sang phai
	for x in range(BOARD_SIZE):
		create_tile(x - half, half)

	# Canh phai: duoi len tren
	for z in range(BOARD_SIZE - 2, -1, -1):
		create_tile(half, z - half)

	# Canh tren: phai sang trai
	for x in range(BOARD_SIZE - 2, -1, -1):
		create_tile(x - half, -half)

	# Canh trai: tren xuong duoi
	for z in range(1, BOARD_SIZE - 1):
		create_tile(-half, z - half)

	print("Total tiles: ", tile_positions.size())


func create_tile(x: float, z: float) -> void:
	var tile_id: int = tile_positions.size()

	var tile := MeshInstance3D.new()
	tile.name = "Tile_%02d" % tile_id

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.96, 0.12, 0.96)
	tile.mesh = mesh

	tile.position = Vector3(
		x * TILE_SIZE,
		0.06,
		z * TILE_SIZE
	)

	var material := StandardMaterial3D.new()

	if tile_id % 10 == 0:
		material.albedo_color = Color("#E5B86B")
	else:
		material.albedo_color = Color("#F5F0E6")

	tile.material_override = material

	add_child(tile)

	tile_positions.append(
		Vector3(tile.position.x, 0.12, tile.position.z)
	)

	var label := Label3D.new()
	label.text = str(tile_id)
	label.font_size = 64
	label.pixel_size = 0.006
	label.rotation_degrees.x = -90
	label.position.y = 0.07
	label.modulate = Color("#263746")
	label.outline_size = 0

	tile.add_child(label)
