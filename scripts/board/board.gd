
extends Node3D


const Visuals = preload("res://scripts/board/board_visuals.gd")
const CenterDecor = preload("res://scripts/board/board_center_decor.gd")

const Faces = preload("res://scripts/board/tile_faces.gd")
const Paint = preload("res://scripts/board/inlay_mesh.gd")
const GROUP_INLAYS := Faces.GROUPS
const IVORY := Color("#F4E5CC")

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
var price_geometry: Dictionary = {}
var selection_shapes: Dictionary = {}
var shade_shapes: Dictionary = {}
var shade_material: StandardMaterial3D
var selection_state: Dictionary = {}
var selection_nodes: Dictionary = {}
var selection_paint: StandardMaterial3D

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
	preload("res://scripts/board/river_inlay.gd").new().surround(self,HALF_BOARD)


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
	var ceramic: Color = Faces.GLAZE.get(str(data.type),IVORY)
	var land := str(data.type) == "property"
	if land:
		ceramic = Faces.LAND_GLAZE.get(str(data.group),IVORY)
	_add_tile_slab(tile, mesh.size, ceramic, land)

	tile_positions.append(
		Vector3(
			tile_position.x,
			TILE_HEIGHT,
			tile_position.z
		)
	)

	Faces.decorate(tile,tile_id,data,SPECIAL_ICONS,price_geometry)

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
	var foot := _rounded_ring(key.x*0.5-0.047, key.y*0.5-0.047, 0.079, -TILE_HEIGHT*0.48)
	var lower := _rounded_ring(key.x*0.5-0.018, key.y*0.5-0.018, 0.098, -TILE_HEIGHT*0.36)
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
			var bevel := lerpf(bright,1.0,0.68) if v.y > shoulder[i].y else bright
			draw.set_color(Color(bevel, bevel, bevel))
			draw.add_vertex(v)
		for v in [shoulder[i], lower[i], lower[j], shoulder[i], lower[j], shoulder[j]]:
			var side := bright * (0.82 if v.y > lower[i].y else 0.62)
			draw.set_color(Color(side, side, side))
			draw.add_vertex(v)
		for v in [lower[i], foot[i], foot[j], lower[i], foot[j], lower[j]]:
			draw.set_color(Color(0.33,0.34,0.38))
			draw.add_vertex(v)
	var built := draw.commit()
	slab_meshes[key] = built
	return built

func _tile_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func _add_tile_slab(tile: MeshInstance3D, tile_size: Vector3, ceramic: Color, land: bool) -> void:
	var slab := MeshInstance3D.new()
	slab.name = "CeramicSlab"
	slab.mesh = _slab_mesh(tile_size)
	var mat := _tile_material(ceramic)
	mat.vertex_color_use_as_albedo = true
	mat.set_meta("minimum_map_light", 0.90 if land else 0.78)
	if land:
		mat.set_meta("land_face", true)
		mat.set_meta("maximum_map_light", 1.06)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slab.material_override = mat
	tile.add_child(slab)

func recolor(item: MeshInstance3D, color: Color) -> void:
	var mat := item.material_override as StandardMaterial3D
	brightness_materials[mat] = color
	_apply_map_light(mat,color,float(Engine.get_meta("ctp_map_brightness",100))/100.0)

func show_price(tile: Node3D, label: Label3D, owned: bool, team: Color, flags: Array[String]) -> void:
	Faces.refresh_price(self,tile,label,owned,team,flags)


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
		mat.albedo_color = Color("#976140") if parity == 0 else Color("#BD8750")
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
	_tile_frame(dimensions, height, color, node_name == "DistrictRim").mount(root,"Enamel")
	return root

func _tile_frame(dimensions:Vector3,height:float,color:Color,district:bool) -> Paint:
	var rim := Paint.new()
	var y := dimensions.y*0.5+height
	var w := 0.063 if district else 0.075
	rim.frame(dimensions.x,dimensions.z,0.119,y,w,color)
	rim.join(rim.ring(dimensions.x,dimensions.z,0.119,y),rim.ring(dimensions.x,dimensions.z,0.119,y-0.058),color.darkened(0.18))
	if district:
		rim.frame(dimensions.x-0.107,dimensions.z-0.107,0.066,y+0.002,0.017,Color("#FFD278"))
	else:
		for i in 4:
			var p := Vector3((dimensions.x*0.5-0.062)*(1 if i<2 else -1),y+0.005,(dimensions.z*0.5-0.062)*(1 if i%2==0 else -1))
			rim.ellipse(p,0.071,0.071,Color("#FFF8C3"),4)
	return rim

# At most one reusable mesh per tile. Clearing the selection restores the exact
# starting height, including when availability changes while a panel is open.
func clear_selection_visuals() -> void:
	for id in selection_state:
		var node: MeshInstance3D = selection_nodes[id]
		node.hide()
		if selection_state[id] > 0:
			var tile := node.get_parent() as MeshInstance3D
			tile.position.y = float(node.get_meta("base_y"))
	selection_state.clear()

func _selection_mesh(dim:Vector3, state:int) -> Mesh:
	if state == 0:
		if not shade_shapes.has(dim):
			var box := BoxMesh.new()
			box.size = Vector3(dim.x,0.005,dim.z)
			shade_shapes[dim] = box
		return shade_shapes[dim]
	var key := Vector4(dim.x,dim.z,dim.y,float(state))
	if not selection_shapes.has(key):
		var color := Color("70ff9a") if state == 2 else Color("fff1a0")
		selection_shapes[key] = _tile_frame(dim,0.065,color,false).build()
	return selection_shapes[key]

func _prepare_paints() -> void:
	selection_paint = StandardMaterial3D.new()
	selection_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	selection_paint.vertex_color_use_as_albedo = true
	selection_paint.vertex_color_is_srgb = true
	selection_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade_material = StandardMaterial3D.new()
	shade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade_material.albedo_color = Color(0,0,0,0.48)

func show_selection_visuals(ids: Array[int], selected: Array[int]) -> void:
	if not selection_paint: _prepare_paints()
	for id in 40:
		var state := 0 if not ids.has(id) else (2 if selected.has(id) else 1)
		var prior := int(selection_state.get(id,-1))
		if prior == state: continue
		var node: MeshInstance3D = selection_nodes.get(id)
		if not is_instance_valid(node):
			var owner_tile := get_node_or_null("Tile_%02d" % id) as MeshInstance3D
			if not owner_tile: continue
			node = MeshInstance3D.new()
			node.name = "SelectionOverlay"
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			owner_tile.add_child(node)
			selection_nodes[id] = node
		var tile := node.get_parent() as MeshInstance3D
		var dim := (tile.mesh as BoxMesh).size
		if state > 0 and prior <= 0:
			node.set_meta("base_y", tile.position.y)
			tile.position.y += 0.10
		elif state == 0 and prior > 0:
			tile.position.y = float(node.get_meta("base_y"))
		var shape := _selection_mesh(dim,state)
		if node.mesh != shape:
			node.mesh = shape
			node.position.y = dim.y*0.5+0.045 if state == 0 else 0.0
			node.material_override = shade_material if state == 0 else selection_paint
		node.show()
		selection_state[id] = state

# Capture only initial map geometry, not later gameplay highlights or buildings.
func _capture_map_materials(node: Node) -> void:
	var mat: Material = null
	if node is MeshInstance3D:
		mat = node.material_override
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		mat = node.multimesh.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		brightness_materials[mat] = Color.WHITE if mat.has_meta("tile_effect_tint") else mat.albedo_color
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
	# Status colors belong on the badge and icons. Keep district colors
	# stable even during an outage or a festival on a developed property.
	var base := original if mat.has_meta("land_face") else original * tint
	if mat.has_meta("maximum_map_light"):
		factor = minf(factor, float(mat.get_meta("maximum_map_light")))
	factor = maxf(factor, float(mat.get_meta("minimum_map_light", 0.0)))
	mat.albedo_color = Color(clampf(base.r * factor, 0.0, 1.0), clampf(base.g * factor, 0.0, 1.0), clampf(base.b * factor, 0.0, 1.0), base.a)

func apply_map_brightness() -> void:
	var factor: float = float(Engine.get_meta("ctp_map_brightness", 100)) / 100.0
	for mat in brightness_materials:
		_apply_map_light(mat, brightness_materials[mat], factor)
