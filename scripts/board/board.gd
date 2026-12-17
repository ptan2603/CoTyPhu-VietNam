
extends Node3D


const Visuals = preload("res://scripts/board/board_visuals.gd")
const CenterDecor = preload("res://scripts/board/board_center_decor.gd")

const GROUP_INLAYS := {
	"blue": Color("#518DA5"), "brown": Color("#A47458"), "gray": Color("#788392"),
	"green": Color("#6D8D58"), "orange": Color("#C27C4E"), "pink": Color("#B87F9D"),
	"red": Color("#B75E56"), "yellow": Color("#C49A3A"),
}
const IVORY := Color("#F7E6C9")
const TILE_INK := Color("#162433")

const SPECIAL_ICONS = {
	"start": preload("res://assets/images/ui/start_lotus_mark.svg"),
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

var brightness_materials: Dictionary = {}
var slab_meshes: Dictionary = {}

var tile_positions: Array[Vector3] = []


func _ready() -> void:
	if BoardDataManager.get_tile_count() != 40:
		push_error("Board data is not ready")
		return

	create_board_foundation()
	generate_board()
	CenterDecor.build(self, INNER_SIZE)
	create_center_border()
	_capture_map_materials(self)
	add_to_group("ctp_map_graphics")
	apply_map_brightness()


func create_board_foundation() -> void:
	# Keep the existing scene base, but replace its visual material.
	var base := get_node_or_null("Base") as MeshInstance3D
	if base != null:
		base.material_override = make_material(Color("#202A32"))
	var rim := Visuals.box(self, Vector3(HALF_BOARD * 2.0 + 0.30, 0.10, HALF_BOARD * 2.0 + 0.30), Vector3(0, -0.055, 0), Color("#4F5250"))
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

	var invisible := _tile_material(Color(1, 1, 1, 0))
	invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tile.material_override = invisible
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	var ceramic := Color("#F2B75A") if tile_id == 0 else (Color("#EBD0A7") if is_corner else IVORY)
	_add_tile_slab(tile, mesh.size, ceramic)

	tile_positions.append(
		Vector3(
			tile_position.x,
			TILE_HEIGHT,
			tile_position.z
		)
	)

	if str(data.get("type", "")) == "property" and not is_corner:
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

	material.albedo_color = Color(color.r * 0.82, color.g * 0.82, color.b * 0.82, color.a)

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	return material


# Each visible slab is an independent rounded, bevelled piece. The original
# BoxMesh still defines collision, board dimensions and selection boundaries.
func _rounded_ring(half_x: float, half_z: float, radius: float, y: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var corners := [Vector2(half_x-radius, -half_z+radius), Vector2(half_x-radius, half_z-radius),
		Vector2(-half_x+radius, half_z-radius), Vector2(-half_x+radius, -half_z+radius)]
	for corner in range(4):
		for step in range(4):
			var angle := -PI * 0.5 + corner * PI * 0.5 + step * PI / 6.0
			var point: Vector2 = corners[corner] + Vector2(cos(angle), sin(angle)) * radius
			ring.append(Vector3(point.x, y, point.y))
	return ring

func _slab_mesh(tile_size: Vector3) -> ArrayMesh:
	var key := Vector2(tile_size.x, tile_size.z)
	if slab_meshes.has(key):
		return slab_meshes[key]
	var lower := _rounded_ring(key.x*0.5-0.018, key.y*0.5-0.018, 0.098, -TILE_HEIGHT*0.48)
	var shoulder := _rounded_ring(key.x*0.5-0.018, key.y*0.5-0.018, 0.098, TILE_HEIGHT*0.5-0.055)
	var upper := _rounded_ring(key.x*0.5-0.062, key.y*0.5-0.062, 0.065, TILE_HEIGHT*0.5+0.001)
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(upper.size()):
		var j := (i+1) % upper.size()
		var edge := (upper[i]+upper[j])*0.5
		var bright := clampf(0.93 - (edge.x+edge.z)*0.22, 0.70, 0.99)
		for v in [Vector3(0, upper[i].y, 0), upper[i], upper[j]]:
			draw.set_color(Color.WHITE)
			draw.add_vertex(v)
		for v in [upper[i], shoulder[i], shoulder[j], upper[i], shoulder[j], upper[j]]:
			draw.set_color(Color(bright, bright, bright))
			draw.add_vertex(v)
		for v in [shoulder[i], lower[i], lower[j], shoulder[i], lower[j], shoulder[j]]:
			draw.set_color(Color(bright*0.68, bright*0.64, bright*0.58))
			draw.add_vertex(v)
	var built := draw.commit()
	slab_meshes[key] = built
	return built

func _tile_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func _add_tile_slab(tile: MeshInstance3D, tile_size: Vector3, ceramic: Color) -> void:
	var slab := MeshInstance3D.new()
	slab.name = "CeramicSlab"
	slab.mesh = _slab_mesh(tile_size)
	var mat := _tile_material(ceramic)
	mat.vertex_color_use_as_albedo = true
	mat.set_meta("minimum_map_light", 0.78)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slab.material_override = mat
	tile.add_child(slab)

func _tile_inlay(tile: MeshInstance3D, node_name: String, width: float, depth: float, offset_z: float, tone: Color) -> void:
	var mark := MeshInstance3D.new()
	mark.name = node_name
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(width, depth)
	mark.mesh = mesh
	mark.position = Vector3(0, TILE_HEIGHT/2.0+0.004, offset_z)
	mark.material_override = _tile_material(tone)
	mark.material_override.set_meta("minimum_map_light", 0.78)
	tile.add_child(mark)

func create_property_labels(tile: MeshInstance3D, data: Dictionary, tile_id: int) -> void:
	var far_side: bool = tile_id > 10 and tile_id < 30
	var direction: float = -1.0 if far_side else 1.0
	var flip: float = 180.0 if far_side else 0.0
	var label := Label3D.new()
	label.name = "TileLabel"
	label.text = str(data.get("name", "Unknown"))
	label.font_size = 66
	label.pixel_size = 0.0032
	label.width = 298
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees = Vector3(-90, flip, 0)
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, -0.10 * direction)
	label.modulate = TILE_INK
	label.outline_size = 0
	tile.add_child(label)

	var price := Label3D.new()
	price.name = "TilePrice"
	price.text = "$%d" % int(data.get("price", 0))
	price.font_size = 75
	price.pixel_size = 0.0032
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price.rotation_degrees = Vector3(-90, flip, 0)
	price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.008, 0.72 * direction)
	price.modulate = TILE_INK
	var group_color: Color = GROUP_INLAYS.get(str(data.get("group", "")), Color("#8F7761"))
	_tile_inlay(tile, "GroupInlay", 0.88, 0.18, -0.78 * direction, group_color)
	_tile_inlay(tile, "PricePlate", 0.78, 0.29, 0.72 * direction, IVORY.lerp(group_color, 0.19))
	price.outline_size = 0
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
		var icon_size: float = (0.78 if kind == "start" else 1.10) if is_corner else (0.46 if kind == "utility" else 0.74)
		plane.size = Vector2(icon_size, icon_size)
		icon.mesh = plane
		icon.rotation_degrees.y = flip
		icon.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.005, (-0.20 if kind == "start" else -0.36) if is_corner else (-0.64 * direction if kind == "utility" else 0.03))
		var material := make_material(Color.WHITE)
		material.albedo_texture = texture
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		icon.material_override = material
		tile.add_child(icon)

	var title: String = str(data.get("name", "Unknown")).to_upper()
	if kind == "start":
		title = "XUẤT PHÁT"
	elif kind == "festival":
		title = "QUẢNG TRƯỜNG\nLỄ HỘI"
	elif kind == "utility":
		title = "CÔNG TY\nĐIỆN LỰC" if tile_id == 12 else "CÔNG TY\nCẤP NƯỚC"
	var label := Label3D.new()
	label.name = "TileLabel"
	label.text = title
	label.font_size = 78 if is_corner else 65
	label.pixel_size = 0.003
	label.width = 580 if is_corner else 310
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.rotation_degrees = Vector3(-90, flip, 0)
	label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.56 if is_corner else -0.59 * direction)
	if kind == "utility":
		# The icon/owned building has its own zone. Keep two explicit fit-to-width
		# lines safely inside the tile instead of letting the second line wrap.
		label.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.017, -0.075 * direction)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		var font := ThemeDB.fallback_font
		for line in title.split("\n"):
			while label.font_size > 30 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size > 0.87:
				label.font_size -= 1
		_tile_inlay(tile, "UtilityNamePlate", 0.91, 0.52, -0.075 * direction, Color("#FFF0D8"))
	label.modulate = TILE_INK
	label.outline_size = 0
	tile.add_child(label)

	var amount: int = int(data.get("price", 0))
	var rate: int = int(data.get("tax_rate", 0))
	if amount > 0 or rate > 0:
		var price := Label3D.new()
		price.name = "TilePrice"
		price.text = "%d%%" % rate if rate > 0 else "$%d" % amount
		price.font_size = 75
		price.pixel_size = 0.0032
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.rotation_degrees = Vector3(-90, flip, 0)
		price.position = Vector3(0, TILE_HEIGHT / 2.0 + 0.009, 0.72 * direction)
		_tile_inlay(tile, "PriceZone", 0.78, 0.29, 0.72 * direction, Color("#E5C9A5"))
		price.modulate = TILE_INK
		price.outline_size = 0
		tile.add_child(price)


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
	


# Both zones use the same screen-aligned local coordinates as the corner art.
func create_jail_corner(tile: Node3D) -> void:
	create_center_image(
		tile,
		"JailSurface",
		preload("res://assets/images/board/tiles/tile_jail.png"),
		Vector2(CORNER_SIZE - 0.19, CORNER_SIZE - 0.19),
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
	# Two batches retain the alternating tint and the original brightness controls.
	for parity in 2:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#8F6A4F") if parity == 0 else Color("#967056")
		var brick := BoxMesh.new()
		brick.size = Vector3(length - 0.014, 0.18, 0.12)
		brick.material = mat
		var poses: Array[Transform3D] = []
		for i in range(parity, count, 2):
			var along := -half + (float(i) + 0.5) * length
			for side in [-1.0, 1.0]:
				var edge: float = side * (half - 0.07)
				poses.append(Transform3D(Basis.IDENTITY, Vector3(along, 0.13, edge)))
				if i > 0 and i < count - 1:
					poses.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(edge, 0.13, along)))
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = brick
		batch.instance_count = poses.size()
		for index in poses.size():
			batch.set_instance_transform(index, poses[index])
		var row := MultiMeshInstance3D.new()
		row.multimesh = batch
		border.add_child(row)


func add_tile_outline(tile_id: int, node_name: String, color: Color, height: float = 0.035) -> Node3D:
	var tile := get_node_or_null("Tile_%02d" % tile_id) as MeshInstance3D
	var root := Node3D.new()
	root.name = node_name
	tile.add_child(root)
	var dimensions: Vector3 = (tile.mesh as BoxMesh).size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var w: float = 0.045
	for side in range(4):
		var edge := MeshInstance3D.new()
		var box := BoxMesh.new()
		if side < 2:
			box.size = Vector3(dimensions.x, 0.025, w)
			edge.position.z = (dimensions.z - w) * (0.5 if side == 0 else -0.5)
		else:
			box.size = Vector3(w, 0.025, dimensions.z)
			edge.position.x = (dimensions.x - w) * (0.5 if side == 2 else -0.5)
		edge.position.y = dimensions.y * 0.5 + height
		edge.mesh = box
		edge.material_override = mat
		root.add_child(edge)
	return root

func clear_selection_visuals() -> void:
	for id in range(40):
		var tile := get_node_or_null("Tile_%02d" % id) as MeshInstance3D
		if tile == null:
			continue
		for key in ["SelectionOutline", "SelectionShade"]:
			var old := tile.get_node_or_null(key)
			if old != null:
				tile.remove_child(old)
				old.queue_free()
		if tile.has_meta("selection_y"):
			tile.position.y = float(tile.get_meta("selection_y"))
			tile.remove_meta("selection_y")

func show_selection_visuals(ids: Array[int], selected: Array[int]) -> void:
	clear_selection_visuals()
	for id in range(40):
		var tile := get_node_or_null("Tile_%02d" % id) as MeshInstance3D
		if tile == null:
			continue
		if ids.has(id):
			tile.set_meta("selection_y", tile.position.y)
			tile.position.y += 0.10
			add_tile_outline(id, "SelectionOutline", Color("70ff9a") if selected.has(id) else Color("fff1a0"), 0.065)
		else:
			var shade := MeshInstance3D.new()
			shade.name = "SelectionShade"
			var box := BoxMesh.new()
			var dimensions: Vector3 = (tile.mesh as BoxMesh).size
			box.size = Vector3(dimensions.x, 0.005, dimensions.z)
			shade.mesh = box
			shade.position.y = dimensions.y * 0.5 + 0.045
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color = Color(0, 0, 0, 0.48)
			shade.material_override = mat
			tile.add_child(shade)

# Capture only initial map geometry, not later gameplay highlights or buildings.
func _capture_map_materials(node: Node) -> void:
	var mat: Material = null
	if node is MeshInstance3D:
		mat = node.material_override
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		mat = node.multimesh.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		brightness_materials[mat] = mat.albedo_color
	for child in node.get_children():
		_capture_map_materials(child)

func set_ceramic_tint(tile_id: int, tint: Color) -> bool:
	var slab := get_node_or_null("Tile_%02d/CeramicSlab" % tile_id) as MeshInstance3D
	if slab == null:
		return false
	var mat := slab.material_override as StandardMaterial3D
	if mat == null or not brightness_materials.has(mat):
		return false
	mat.set_meta("tile_effect_tint", tint)
	_apply_map_light(mat, brightness_materials[mat], float(Engine.get_meta("ctp_map_brightness", 100)) / 100.0)
	return true

func _apply_map_light(mat: StandardMaterial3D, original: Color, factor: float) -> void:
	var tint: Color = mat.get_meta("tile_effect_tint", Color.WHITE)
	var base := original * tint
	factor = maxf(factor, float(mat.get_meta("minimum_map_light", 0.0)))
	mat.albedo_color = Color(clampf(base.r * factor, 0.0, 1.0), clampf(base.g * factor, 0.0, 1.0), clampf(base.b * factor, 0.0, 1.0), base.a)

func apply_map_brightness() -> void:
	var factor: float = float(Engine.get_meta("ctp_map_brightness", 100)) / 100.0
	for mat in brightness_materials:
		_apply_map_light(mat, brightness_materials[mat], factor)
