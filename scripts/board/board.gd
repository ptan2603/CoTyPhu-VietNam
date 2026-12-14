
extends Node3D

const Visuals = preload("res://scripts/board/board_visuals.gd")

const PROPERTY_TEXTURES = {
	"blue": preload("res://assets/images/board/tiles/tile_blue.png"),
	"brown": preload("res://assets/images/board/tiles/tile_brown.png"),
	"gray": preload("res://assets/images/board/tiles/tile_gray.png"),
	"green": preload("res://assets/images/board/tiles/tile_green.png"),
	"orange": preload("res://assets/images/board/tiles/tile_orange.png"),
	"pink": preload("res://assets/images/board/tiles/tile_pink.png"),
	"red": preload("res://assets/images/board/tiles/tile_red.png"),
	"yellow": preload("res://assets/images/board/tiles/tile_yellow.png"),
}

const SPECIAL_ICONS = {
	"start": preload("res://assets/images/board/icons/start.png"),
	"jail": preload("res://assets/images/board/icons/jail.png"),
	"festival": preload("res://assets/images/board/icons/festival.png"),
	"go_to_jail": preload("res://assets/images/board/icons/go_to_jail.png"),
	"chance": preload("res://assets/images/board/icons/chance.png"),
	"fortune": preload("res://assets/images/board/icons/fortune.png"),
	"bus_station": preload("res://assets/images/board/icons/bus_station.png"),
	"electricity": preload("res://assets/images/board/icons/electricity.png"),
	"water": preload("res://assets/images/board/icons/water.png"),
	"income_tax": preload("res://assets/images/board/icons/income_tax.png"),
	"special_tax": preload("res://assets/images/board/icons/special_tax.png"),
}

const CORNER_SIZE: float = 2.0
const TILE_WIDTH: float = 1.1
const TILE_DEPTH: float = 2.0
const TILE_HEIGHT: float = 0.12

const INNER_SIZE: float = TILE_WIDTH * 9.0
const HALF_BOARD: float = INNER_SIZE / 2.0 + CORNER_SIZE
const EDGE_CENTER: float = HALF_BOARD - CORNER_SIZE / 2.0

var tile_positions: Array[Vector3] = []


func _ready() -> void:
	if BoardDataManager.get_tile_count() != 40:
		push_error("Board data is not ready")
		return

	create_board_foundation()
	generate_board()
	create_center_area()
	create_board_decoration()


func create_board_foundation() -> void:
	# Keep the existing scene base, but replace its visual material.
	var base := get_node_or_null("Base") as MeshInstance3D
	if base != null:
		base.material_override = make_material(Color("#354A46"))
	var rim := Visuals.box(self, Vector3(HALF_BOARD * 2.0 + 0.30, 0.10, HALF_BOARD * 2.0 + 0.30), Vector3(0, -0.055, 0), Color("#D4B77C"))
	rim.name = "BoardRim"


func generate_board() -> void:
	tile_positions.clear()

	for tile_id in range(40):
		var data: Dictionary = BoardDataManager.get_tile(tile_id)

		var tile_position: Vector3 = get_tile_position(tile_id)
		var tile_rotation: float = get_tile_rotation(tile_id)

		create_tile(
			tile_id,
			data,
			tile_position,
			tile_rotation
		)
		

	print("Day 03 - Total tiles: ", tile_positions.size())


func get_tile_position(tile_id: int) -> Vector3:
	var offset: float = 0.0

	match tile_id:
		0:
			return Vector3(-EDGE_CENTER, 0, EDGE_CENTER)

		10:
			return Vector3(-EDGE_CENTER, 0, -EDGE_CENTER)

		20:
			return Vector3(EDGE_CENTER, 0, -EDGE_CENTER)

		30:
			return Vector3(EDGE_CENTER, 0, EDGE_CENTER)

	if tile_id < 10:
		offset = INNER_SIZE / 2.0 - (tile_id - 0.5) * TILE_WIDTH

		return Vector3(-EDGE_CENTER, 0, offset)

	elif tile_id < 20:
		offset = -INNER_SIZE / 2.0 + (tile_id - 10.5) * TILE_WIDTH

		return Vector3(offset, 0, -EDGE_CENTER)

	elif tile_id < 30:
		offset = -INNER_SIZE / 2.0 + (tile_id - 20.5) * TILE_WIDTH

		return Vector3(EDGE_CENTER, 0, offset)

	else:
		offset = INNER_SIZE / 2.0 - (tile_id - 30.5) * TILE_WIDTH

		return Vector3(offset, 0, EDGE_CENTER)


func get_tile_rotation(tile_id: int) -> float:
	if tile_id % 10 == 0:
		return 0.0

	# Cạnh trái
	if tile_id < 10:
		return -90.0

	# Cạnh trên
	elif tile_id < 20:
		return 180.0

	# Cạnh phải
	elif tile_id < 30:
		return 90.0

	# Cạnh dưới
	return 0.0


func create_tile(
	tile_id: int,
	data: Dictionary,
	tile_position: Vector3,
	tile_rotation: float
) -> void:

	var is_corner: bool = tile_id % 10 == 0

	var tile := MeshInstance3D.new()
	tile.name = "Tile_%02d" % tile_id

	var mesh := BoxMesh.new()

	if is_corner:
		mesh.size = Vector3(
			CORNER_SIZE - 0.03,
			TILE_HEIGHT,
			CORNER_SIZE - 0.03
		)
	else:
		mesh.size = Vector3(
			TILE_WIDTH - 0.03,
			TILE_HEIGHT,
			TILE_DEPTH - 0.03
		)

	tile.mesh = mesh

	tile.position = tile_position
	tile.position.y = TILE_HEIGHT / 2.0

	tile.rotation_degrees.y = tile_rotation

	if is_corner:
		tile.material_override = make_material(
			Color("#E9D3A1")
		)
	else:
		tile.material_override = make_material(
			Color("#FAF5E8")
		)

	add_child(tile)

	tile_positions.append(
		Vector3(
			tile_position.x,
			TILE_HEIGHT,
			tile_position.z
		)
	)

	if str(data.get("type", "")) == "property" and not is_corner:
		create_property_surface(tile, data, mesh.size)
		create_property_labels(tile, data)
	else:
		create_special_tile_visuals(tile, tile_id, data, is_corner)

	# Day 04 - Tao Collision cho o dat
	create_tile_collision(tile, tile_id, mesh.size)


func make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()

	material.albedo_color = color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	return material


func create_property_surface(tile: MeshInstance3D, data: Dictionary, tile_size: Vector3) -> void:
	var surface := MeshInstance3D.new()
	surface.name = "PropertySurface"
	var plane := PlaneMesh.new()
	plane.size = Vector2(tile_size.x, tile_size.z)
	surface.mesh = plane
	surface.position.y = TILE_HEIGHT / 2.0 + 0.002
	var material := make_material(Color.WHITE)
	material.albedo_texture = PROPERTY_TEXTURES.get(str(data.get("group", ""))) as Texture2D
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.material_override = material
	tile.add_child(surface)


func create_property_labels(tile: MeshInstance3D, data: Dictionary) -> void:
	var label := Label3D.new()
	label.name = "TileLabel"
	label.text = str(data.get("name", "Unknown")).to_upper()
	label.font_size = 64
	label.pixel_size = 0.0032
	label.width = 290
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees.x = -90
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, -0.20)
	label.modulate = Color("#263238")
	label.outline_size = 0
	tile.add_child(label)

	var price := Label3D.new()
	price.name = "TilePrice"
	price.text = "$%d" % int(data.get("price", 0))
	price.font_size = 80
	price.pixel_size = 0.0032
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.rotation_degrees.x = -90
	price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, 0.76)
	price.modulate = Color("#263238")
	price.outline_size = 0
	tile.add_child(price)


func create_special_tile_visuals(tile: MeshInstance3D, tile_id: int, data: Dictionary, is_corner: bool) -> void:
	var kind: String = str(data.get("type", ""))
	var icon_key: String = kind
	match kind:
		"station":
			icon_key = "bus_station"
		"utility":
			icon_key = "electricity" if tile_id == 12 else "water"
		"tax":
			icon_key = "income_tax" if tile_id == 4 else "special_tax"
	var texture := SPECIAL_ICONS.get(icon_key) as Texture2D
	if texture != null:
		var icon := MeshInstance3D.new()
		icon.name = "TileIcon"
		var plane := PlaneMesh.new()
		var icon_size: float = 1.05 if is_corner else 0.76
		plane.size = Vector2(icon_size, icon_size)
		icon.mesh = plane
		icon.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.004, -0.36 if is_corner else 0.03)
		var material := make_material(Color.WHITE)
		material.albedo_texture = texture
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.material_override = material
		tile.add_child(icon)

	var title: String = str(data.get("name", "Unknown")).to_upper()
	if kind == "festival":
		title = "QUẢNG TRƯỜNG\nLỄ HỘI"
	elif kind == "utility":
		title = "CÔNG TY\nĐIỆN LỰC" if tile_id == 12 else "CÔNG TY\nCẤP NƯỚC"
	var label := Label3D.new()
	label.name = "TileLabel"
	label.text = title
	label.font_size = 64 if is_corner else 52
	label.pixel_size = 0.003
	label.width = 580 if is_corner else 310
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees.x = -90
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.56 if is_corner else -0.59)
	label.modulate = Color("#263238")
	label.outline_size = 0
	tile.add_child(label)

	var amount: int = int(data.get("price", data.get("amount", 0)))
	if amount > 0:
		var price := Label3D.new()
		price.name = "TilePrice"
		price.text = "$%d" % amount
		price.font_size = 76
		price.pixel_size = 0.0032
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.rotation_degrees.x = -90
		price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.76)
		price.modulate = Color("#263238")
		price.outline_size = 0
		tile.add_child(price)


func create_center_area() -> void:
	var center := MeshInstance3D.new()
	center.name = "CenterArea"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(INNER_SIZE - 0.04, INNER_SIZE - 0.04)
	center.mesh = mesh
	center.position = Vector3(0, 0.04, 0)
	var material := make_material(Color.WHITE)
	material.albedo_texture = preload("res://assets/images/board/center/board_center.png")
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	center.material_override = material
	add_child(center)


func create_board_title() -> void:
	var title := Label3D.new()

	title.name = "BoardTitle"

	title.text = "CỜ TỶ PHÚ\nVIỆT NAM"

	title.font_size = 120
	title.pixel_size = 0.009

	title.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	title.modulate = Color("#315C40")

	title.outline_size = 0

	title.rotation_degrees = Vector3(
		-90,
		25,
		0
	)

	title.position = Vector3(
		0,
		0.06,
		0
	)

	add_child(title)
	
	
	
func create_card_deck(
	deck_name: String,
	deck_text: String,
	deck_color: Color,
	deck_position: Vector3
) -> void:

	var deck := MeshInstance3D.new()
	deck.name = deck_name

	var mesh := BoxMesh.new()

	mesh.size = Vector3(
		2.5,
		0.12,
		1.5
	)

	deck.mesh = mesh
	deck.position = deck_position

	deck.rotation_degrees.y = 25

	deck.material_override = make_material(
		deck_color
	)

	add_child(deck)

	var label := Label3D.new()
	label.name = "DeckLabel"

	label.text = deck_text

	label.font_size = 72
	label.pixel_size = 0.004

	label.modulate = Color.WHITE

	label.outline_size = 0

	label.horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER

	label.rotation_degrees.x = -90

	label.position = Vector3(
		0,
		0.07,
		0
	)

	deck.add_child(label)
	
	
	
	
	
func create_board_decoration() -> void:
	create_board_title()

	create_card_deck(
		"ChanceDeck",
		"?\nCƠ HỘI",
		Color("#C24C76"),
		Vector3(2.8, 0.10, -2.8)
	)

	create_card_deck(
		"FortuneDeck",
		"$\nKHÍ VẬN",
		Color("#D4AB45"),
		Vector3(-2.8, 0.10, 2.8)
	)



func create_tile_collision(
	tile: MeshInstance3D,
	tile_id: int,
	mesh_size: Vector3
) -> void:

	var body := StaticBody3D.new()
	body.name = "TileBody"

	# Luu ID cua o dat
	body.set_meta("tile_id", tile_id)

	# Su dung Physics Layer 2 cho o dat
	body.collision_layer = 2
	body.collision_mask = 0

	var collision := CollisionShape3D.new()

	var shape := BoxShape3D.new()
	shape.size = mesh_size

	collision.shape = shape

	body.add_child(collision)
	tile.add_child(body)
	
	print("[Collision] Created tile: ", tile_id)
