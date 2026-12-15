
extends Node3D

const City = preload("res://scripts/board/city_environment.gd")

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
const TILE_HEIGHT: float = 0.27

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
	create_center_border()
	create_board_decoration()
	var city := City.new()
	city.name = "CityEnvironment"
	add_child(city)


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
		create_property_surface(tile, data, mesh.size, tile_id)
		create_property_labels(tile, data, tile_id)
	elif tile_id == 10:
		create_jail_corner(tile)
	else:
		create_special_tile_visuals(tile, tile_id, data, is_corner)
		if is_corner:
			var pivot := Node3D.new()
			pivot.name = "CornerVisuals"
			tile.add_child(pivot)
			for child in tile.get_children():
				if child.name in ["TileIcon", "TileLabel"]:
					child.reparent(pivot, false)
			pivot.rotation_degrees.y = -45.0
			pivot.scale = Vector3(0.82, 1.0, 0.82)

	# Day 04 - Tao Collision cho o dat
	create_tile_collision(tile, tile_id, mesh.size)


func make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()

	material.albedo_color = color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	return material


func create_property_surface(tile: MeshInstance3D, data: Dictionary, tile_size: Vector3, tile_id: int) -> void:
	var surface := MeshInstance3D.new()
	surface.name = "PropertySurface"
	var plane := PlaneMesh.new()
	plane.size = Vector2(tile_size.x, tile_size.z)
	surface.mesh = plane
	# The original texture has its dark band on local -Z.
	# Rotate only the surface on the two near edges.
	if tile_id < 10 or tile_id > 30:
		surface.rotation_degrees.y = 180.0
	surface.position.y = TILE_HEIGHT / 2.0 + 0.002
	var material := make_material(Color.WHITE)
	material.albedo_texture = PROPERTY_TEXTURES.get(str(data.get("group", ""))) as Texture2D
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	surface.material_override = material
	tile.add_child(surface)


func create_tile_zone(tile: MeshInstance3D, zone_name: String, depth: float, z: float, color: Color) -> void:
	var zone := MeshInstance3D.new()
	zone.name = zone_name
	var plane := PlaneMesh.new()
	plane.size = Vector2(TILE_WIDTH - 0.07, depth)
	zone.mesh = plane
	zone.material_override = make_material(color)
	zone.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.005, z)
	tile.add_child(zone)


func create_property_labels(tile: MeshInstance3D, data: Dictionary, tile_id: int) -> void:
	var far_side: bool = tile_id > 10 and tile_id < 30
	var direction: float = -1.0 if far_side else 1.0
	var flip: float = 180.0 if far_side else 0.0
	var label := Label3D.new()
	label.name = "TileLabel"
	label.text = str(data.get("name", "Unknown")).to_upper()
	label.font_size = 66
	label.pixel_size = 0.0032
	label.width = 290
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees = Vector3(-90, flip, 0)
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, -0.10 * direction)
	label.modulate = Color("#263238")
	label.outline_size = 0
	tile.add_child(label)

	var price := Label3D.new()
	price.name = "TilePrice"
	price.text = "$%d" % int(data.get("price", 0))
	price.font_size = 88
	price.pixel_size = 0.0032
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.rotation_degrees = Vector3(-90, flip, 0)
	price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, 0.72 * direction)
	price.modulate = Color.WHITE
	price.outline_modulate = Color("#263238")
	price.outline_size = 8
	tile.add_child(price)


func create_special_tile_visuals(tile: MeshInstance3D, tile_id: int, data: Dictionary, is_corner: bool) -> void:
	var kind: String = str(data.get("type", ""))
	var flip: float = 180.0 if not is_corner and tile_id > 10 and tile_id < 30 else 0.0
	var direction: float = -1.0 if flip == 180.0 else 1.0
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
		var icon_size: float = 1.15 if is_corner else 0.84
		plane.size = Vector2(icon_size, icon_size)
		icon.mesh = plane
		icon.rotation_degrees.y = flip
		icon.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.004, -0.36 if is_corner else 0.03)
		var material := make_material(Color.WHITE)
		material.albedo_texture = texture
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
	label.font_size = 72 if is_corner else 60
	label.pixel_size = 0.003
	label.width = 580 if is_corner else 310
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees = Vector3(-90, flip, 0)
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.56 if is_corner else -0.59 * direction)
	label.modulate = Color("#263238")
	label.outline_size = 0
	tile.add_child(label)

	var amount: int = int(data.get("price", data.get("amount", 0)))
	if amount > 0:
		var price := Label3D.new()
		price.name = "TilePrice"
		price.text = "$%d" % amount
		price.font_size = 84
		price.pixel_size = 0.0032
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.rotation_degrees = Vector3(-90, flip, 0)
		price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.72 * direction)
		create_tile_zone(tile, "PriceZone", 0.42, 0.72 * direction, Color("#E8E1D2"))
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
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	center.material_override = material
	add_child(center)


# Local X is screen-right and local +Z points toward START at the default camera.
func create_board_decoration() -> void:
	var decoration := Node3D.new()
	decoration.name = "BoardDecoration"
	add_child(decoration)
	decoration.rotation_degrees.y = -45.0
	var logo := preload("res://assets/images/branding/game_logo.png")
	create_center_image(decoration, "BoardTitle", logo, Vector2(5.8, 2.9), Vector3(0, 0.065, -0.9), true)
	create_card_deck(decoration, "ChanceDeck", preload("res://assets/images/cards/chance_card.png"), Vector3(-1.45, 0.0, 1.65))
	create_card_deck(decoration, "FortuneDeck", preload("res://assets/images/cards/fortune_card.png"), Vector3(1.45, 0.0, 1.65))


func create_center_image(parent: Node3D, node_name: String, texture: Texture2D, dimensions: Vector2, location: Vector3, transparent: bool) -> void:
	var image := MeshInstance3D.new()
	image.name = node_name
	var plane := PlaneMesh.new()
	plane.size = dimensions
	image.mesh = plane
	var material := make_material(Color.WHITE)
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	image.material_override = material
	parent.add_child(image)
	image.position = location


func create_card_deck(parent: Node3D, deck_name: String, texture: Texture2D, location: Vector3) -> void:
	var deck := Node3D.new()
	deck.name = deck_name
	parent.add_child(deck)
	deck.position = location
	for i in range(4):
		Visuals.box(deck, Vector3(1.42, 0.035, 1.90), Vector3(0, 0.06 + i * 0.036, 0), Color("#E9E1D1") if i % 2 == 0 else Color("#FFF8E8"))
	create_center_image(deck, "CardFace", texture, Vector2(1.42, 1.90), Vector3(0, 0.19, 0), false)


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


# Both zones use the same screen-aligned local coordinates as the corner art.
func create_jail_corner(tile: Node3D) -> void:
	create_center_image(
		tile,
		"JailSurface",
		preload("res://assets/images/board/tiles/tile_jail.png"),
		Vector2(CORNER_SIZE - 0.03, CORNER_SIZE - 0.03),
		Vector3(0, TILE_HEIGHT / 2.0 + 0.003, 0),
		false
	)

func get_jail_token_offset(slot: int, total: int, jailed: bool) -> Vector3:
	var columns: int = mini(total, 3)
	var rows: int = ceili(float(total) / 3.0)
	var row: int = floori(float(slot) / 3.0)
	var row_count: int = mini(columns, total - row * 3)

	var x: float = 0.22 + (
		float(slot % 3) - float(row_count - 1) / 2.0
	) * 0.34

	var z: float

	if jailed:
		z = -0.25 + (
			float(row) - float(rows - 1) / 2.0
		) * 0.32
	else:
		z = 0.70 + (
			float(row) - float(rows - 1) / 2.0
		) * 0.24

	return Vector3(x, 0.025, z)


func create_center_border() -> void:
	var border := Node3D.new()
	border.name = "CenterBrickBorder"
	add_child(border)
	var half: float = INNER_SIZE / 2.0
	var count: int = 30
	var length: float = INNER_SIZE / float(count)
	for i in range(count):
		var along: float = -half + (float(i) + 0.5) * length
		var color := Color("#D5BC91") if i % 2 == 0 else Color("#E4CDA7")
		for side in [-1.0, 1.0]:
			Visuals.box(border, Vector3(length - 0.014, 0.18, 0.12), Vector3(along, 0.13, side * (half - 0.07)), color)
			if i > 0 and i < count - 1:
				Visuals.box(border, Vector3(0.12, 0.18, length - 0.014), Vector3(side * (half - 0.07), 0.13, along), color)
