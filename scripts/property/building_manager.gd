
class_name BuildingManager
extends Node

const Visuals = preload("res://scripts/board/board_visuals.gd")

signal building_changed(tile_id: int)

@onready var board = $"../Board"
@onready var player_manager = $"../PlayerManager"
@onready var property_manager = $"../PropertyManager"
@onready var turn_manager = $"../TurnManager"

# Key: ID o dat
# Value: Cap do xay dung (0 - 5)
var building_levels: Dictionary = {}

# Cac mo hinh nha tren ban co
var building_models: Dictionary = {}
var model_signatures: Dictionary = {}


func _ready() -> void:
	property_manager.ownership_changed.connect(
		_on_ownership_changed
	)


func get_level(tile_id: int) -> int:
	return int(
		building_levels.get(tile_id, 0)
	)


func get_level_text(tile_id: int) -> String:
	var level: int = get_level(tile_id)

	if level == 0:
		return "Đất trống"

	if level == 5:
		return "1 khách sạn"

	return "%d nhà" % level


func get_group_tiles(group: String) -> Array[int]:
	var result: Array[int] = []

	if group.is_empty():
		return result

	for tile_id in range(40):
		var tile: Dictionary = \
			BoardDataManager.get_tile(tile_id)

		if str(tile.get("type", "")) != "property":
			continue

		if str(tile.get("group", "")) == group:
			result.append(tile_id)

	return result


func owns_full_group(
	player_id: int,
	tile_id: int
) -> bool:

	if player_id < 0:
		return false

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return false

	var group: String = \
		str(tile.get("group", ""))

	var group_tiles: Array[int] = \
		get_group_tiles(group)

	if group_tiles.is_empty():
		return false

	for id in group_tiles:
		if property_manager.get_owner_id(id) != player_id:
			return false

	return true


func get_build_cost(tile_id: int) -> int:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return 0

	var level: int = get_level(tile_id)

	if level >= 5:
		return 0

	if level == 4:
		return int(tile.get("hotel_price", 0))

	return int(tile.get("house_price", 0))


func is_build_phase() -> bool:
	if player_manager.is_moving:
		return false

	return (
		turn_manager.can_roll()
		or turn_manager.can_end_turn()
	)



func get_build_error(
	player_id: int,
	tile_id: int
) -> String:

	if player_manager.active_player_index != player_id:
		return "Chưa đến lượt của bạn"

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return "Không tìm thấy người chơi"

	if player.is_bankrupt:
		return "Người chơi đã phá sản"

	if player.is_in_jail:
		return "Người chơi đang ở tù"

	# Chi nang cap trong giai doan xu ly o dich
	if turn_manager.current_state != \
		TurnManager.TurnState.RESOLVING_TILE:
		return "Chưa đến thời điểm nâng cấp"

	# Phai dung dung tai o dat
	if player.tile_position != tile_id:
		return "Bạn chưa đứng tại ô đất này"

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return "Ô này không thể xây nhà"

	if property_manager.get_owner_id(tile_id) != player_id:
		return "Bạn không sở hữu ô đất này"
		
	
	var level: int = get_level(tile_id)

	if level >= 5:
		return "Đã đạt cấp tối đa"

	var cost: int = get_build_cost(tile_id)

	if cost <= 0:
		return "Chưa có dữ liệu giá nâng cấp"

	if not player.can_afford(cost):
		return "Không đủ tiền nâng cấp"

	return ""



func can_build(
	player_id: int,
	tile_id: int
) -> bool:

	return get_build_error(
		player_id,
		tile_id
	).is_empty()


func build(
	player_id: int,
	tile_id: int
) -> bool:

	if not can_build(player_id, tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var cost: int = get_build_cost(tile_id)

	if not player.remove_money(cost):
		return false

	var new_level: int = \
		get_level(tile_id) + 1

	building_levels[tile_id] = new_level

	update_building_model(tile_id)
	property_manager.update_ownership_marker(tile_id)

	building_changed.emit(tile_id)

	print(
		"[Building] ",
		player.player_name,
		" upgraded tile ",
		tile_id,
		" to level ",
		new_level,
		" for $",
		cost
	)

	return true


func clear_buildings(tile_id: int) -> void:
	building_levels.erase(tile_id)

	update_building_model(tile_id)
	property_manager.update_ownership_marker(tile_id)

	building_changed.emit(tile_id)


func _on_ownership_changed(tile_id: int) -> void:
	if property_manager.get_owner_id(tile_id) == -1:
		clear_buildings(tile_id)
	else:
		update_building_model(tile_id)


func update_building_model(tile_id: int) -> void:
	var signature := "%d:%d" % [property_manager.get_owner_id(tile_id), get_level(tile_id)]
	if model_signatures.get(tile_id, "") == signature:
		return
	model_signatures[tile_id] = signature
	# Xoa mo hinh cu
	if building_models.has(tile_id):
		var old_model = building_models[tile_id]

		if is_instance_valid(old_model):
			if property_manager.get_owner_id(tile_id) < 0 or get_level(tile_id) == 0:
				var retire: Tween = old_model.create_tween()
				retire.tween_property(old_model, "scale", Vector3(0.05, 0.05, 0.05), 0.22)
				retire.tween_callback(old_model.queue_free)
			else:
				old_model.hide()
				old_model.queue_free()

		building_models.erase(tile_id)

	var level: int = get_level(tile_id)

	var is_station: bool = str(BoardDataManager.get_tile(tile_id).get("type", "")) == "station"
	var is_utility: bool = str(BoardDataManager.get_tile(tile_id).get("type", "")) == "utility"
	if level <= 0 and not is_station and not is_utility:
		return

	var owner: PlayerData = player_manager.get_player(property_manager.get_owner_id(tile_id))
	if owner == null:
		return

	if tile_id < 0:
		return

	if tile_id >= board.tile_positions.size():
		return

	var root := Node3D.new()

	root.name = "Buildings_%d" % tile_id

	board.add_child(root)

	root.position = board.tile_positions[tile_id]

	root.rotation_degrees.y = \
		board.get_tile_rotation(tile_id)

	building_models[tile_id] = root
	root.scale = Vector3(0.85, 0.08, 0.85)
	var appear := root.create_tween()
	appear.tween_property(root, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_station:
		create_station(root, owner.player_color, tile_id > 10 and tile_id < 30)
		return

	if is_utility:
		create_utility(root, owner.player_color, tile_id > 10 and tile_id < 30, tile_id == 12)
		return

	# Cap 5: Khach san
	if level == 5:
		create_hotel(root, owner.player_color, tile_id > 10 and tile_id < 30)
		return

	# Keep houses opposite the price strip on all four edges.
	var far_side: bool = tile_id > 10 and tile_id < 30
	var direction: float = -1.0 if far_side else 1.0
	for i in range(level):
		var x: float = (float(i) - float(level - 1) / 2.0) * 0.25
		create_house(root, Vector3(x, 0.005, -0.73 * direction), owner.player_color, far_side)


func create_house(parent: Node3D, house_position: Vector3, color: Color, far_side: bool) -> void:
	var house := Node3D.new()
	parent.add_child(house)
	house.position = house_position
	# Keep four houses inside the 1.07-wide tile.
	house.scale = Vector3(1.05, 1.40, 1.35)
	if far_side:
		house.rotation_degrees.y = 180.0
	Visuals.box(house, Vector3(0.23, 0.035, 0.27), Vector3(0, 0.0175, 0), color.darkened(0.25))
	Visuals.box(house, Vector3(0.19, 0.20, 0.23), Vector3(0, 0.135, 0), Color("#FFF0D8"))
	# Two sloped roof panels, with an overhang and owner-colored trim.
	for side in [-1.0, 1.0]:
		var roof := Visuals.box(house, Vector3(0.16, 0.045, 0.28), Vector3(side * 0.057, 0.265, 0), color if side > 0 else color.darkened(0.16))
		roof.rotation_degrees.z = -side * 35.0
	Visuals.box(house, Vector3(0.19, 0.035, 0.235), Vector3(0, 0.225, 0), color)
	Visuals.box(house, Vector3(0.055, 0.105, 0.012), Vector3(0, 0.0875, 0.121), color.darkened(0.25))
	for x in [-0.058, 0.058]:
		Visuals.box(house, Vector3(0.04, 0.055, 0.012), Vector3(x, 0.155, 0.121), Color("#79B8D5"))
	for side in [-1.0, 1.0]:
		Visuals.box(house, Vector3(0.012, 0.065, 0.065), Vector3(side * 0.101, 0.15, 0), Color("#79B8D5"))


func create_hotel(parent: Node3D, color: Color, far_side: bool) -> void:
	var hotel := Node3D.new()
	parent.add_child(hotel)
	var direction: float = -1.0 if far_side else 1.0
	hotel.position = Vector3(0, 0.005, -0.73 * direction)
	hotel.scale = Vector3(1.30, 1.35, 1.30)
	if far_side:
		hotel.rotation_degrees.y = 180.0
	var cream := Color("#FFF0D8")
	var glass := Color("#79B8D5")
	var trim := color.darkened(0.22)
	# Base, three-storey body and owner-colored roof.
	Visuals.box(hotel, Vector3(0.76, 0.04, 0.34), Vector3(0, 0.02, 0), trim)
	Visuals.box(hotel, Vector3(0.66, 0.43, 0.27), Vector3(0, 0.255, 0), cream)
	Visuals.box(hotel, Vector3(0.74, 0.055, 0.33), Vector3(0, 0.4975, 0), color)
	Visuals.box(hotel, Vector3(0.48, 0.035, 0.20), Vector3(0, 0.5425, 0), trim)
	for y in [0.20, 0.34]:
		for x in [-0.22, 0.0, 0.22]:
			for side in [-1.0, 1.0]:
				Visuals.box(hotel, Vector3(0.105, 0.085, 0.012), Vector3(x, y, side * 0.141), glass)
		for side in [-1.0, 1.0]:
			Visuals.box(hotel, Vector3(0.012, 0.085, 0.11), Vector3(side * 0.336, y, 0), glass)
	# Entrance, canopy and colored corner columns.
	Visuals.box(hotel, Vector3(0.15, 0.115, 0.012), Vector3(0, 0.0975, 0.141), glass.darkened(0.25))
	Visuals.box(hotel, Vector3(0.24, 0.035, 0.075), Vector3(0, 0.17, 0.17), color)
	for x in [-0.30, 0.30]:
		Visuals.box(hotel, Vector3(0.045, 0.43, 0.015), Vector3(x, 0.255, 0.142), trim)


func create_box(
	parent: Node3D,
	box_size: Vector3,
	box_position: Vector3,
	box_color: Color
) -> void:

	var instance := MeshInstance3D.new()

	var mesh := BoxMesh.new()

	mesh.size = box_size

	instance.mesh = mesh

	var material := StandardMaterial3D.new()

	material.albedo_color = box_color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	instance.material_override = material

	parent.add_child(instance)

	instance.position = box_position


func create_station(parent: Node3D, color: Color, far_side: bool) -> void:
	var station := Node3D.new()
	parent.add_child(station)
	station.position = Vector3(0, 0.005, 0.73 if far_side else -0.73)
	station.scale = Vector3(1.12, 1.30, 1.30)
	if far_side:
		station.rotation_degrees.y = 180.0
	var cream := Color("#FFF0D8")
	var glass := Color("#79B8D5")
	var trim := color.darkened(0.25)
	Visuals.box(station, Vector3(0.88, 0.035, 0.34), Vector3(0, 0.0175, 0), trim)
	# Passenger shelter on the left, bus on the right.
	Visuals.box(station, Vector3(0.40, 0.20, 0.23), Vector3(-0.21, 0.135, -0.015), cream)
	Visuals.box(station, Vector3(0.45, 0.055, 0.29), Vector3(-0.21, 0.2625, -0.015), color)
	for x in [-0.32, -0.10]:
		Visuals.box(station, Vector3(0.12, 0.10, 0.012), Vector3(x, 0.16, 0.106), glass)
	Visuals.box(station, Vector3(0.065, 0.14, 0.014), Vector3(-0.21, 0.105, 0.108), trim)
	Visuals.box(station, Vector3(0.36, 0.15, 0.20), Vector3(0.23, 0.145, 0.025), color)
	Visuals.box(station, Vector3(0.36, 0.035, 0.20), Vector3(0.23, 0.2375, 0.025), cream)
	for x in [0.11, 0.23, 0.35]:
		for side in [-1.0, 1.0]:
			Visuals.box(station, Vector3(0.085, 0.06, 0.012), Vector3(x, 0.18, 0.025 + side * 0.106), glass.darkened(0.2))
	Visuals.box(station, Vector3(0.012, 0.075, 0.15), Vector3(0.416, 0.18, 0.025), glass)
	for x in [0.12, 0.34]:
		var wheel := Visuals.cylinder(station, 0.045, 0.045, 0.22, Vector3(x, 0.08, 0.025), Color("#25333A"), 12)
		wheel.rotation_degrees.x = 90.0


func create_utility(parent: Node3D, color: Color, far_side: bool, electricity: bool) -> void:
	var model := Node3D.new()
	parent.add_child(model)
	model.position = Vector3(0, 0.005, 0.73 if far_side else -0.73)
	model.scale = Vector3(1.12, 1.30, 1.30)
	if far_side:
		model.rotation_degrees.y = 180.0
	var cream := Color("#FFF0D8")
	var glass := Color("#79B8D5")
	var trim := color.darkened(0.25)
	Visuals.box(model, Vector3(0.88, 0.035, 0.34), Vector3(0, 0.0175, 0), trim)
	Visuals.box(model, Vector3(0.39, 0.21, 0.24), Vector3(-0.22, 0.14, 0), cream)
	Visuals.box(model, Vector3(0.43, 0.05, 0.29), Vector3(-0.22, 0.27, 0), color)
	for x in [-0.32, -0.12]:
		Visuals.box(model, Vector3(0.11, 0.09, 0.012), Vector3(x, 0.17, 0.126), glass)
	if electricity:
		# Transformer bank with two insulated terminals.
		Visuals.box(model, Vector3(0.34, 0.18, 0.24), Vector3(0.23, 0.125, 0), color)
		for x in [0.12, 0.23, 0.34]:
			Visuals.box(model, Vector3(0.025, 0.14, 0.018), Vector3(x, 0.13, 0.127), trim)
		for x in [0.13, 0.33]:
			Visuals.cylinder(model, 0.035, 0.045, 0.18, Vector3(x, 0.305, 0), Color("#AABBC3"), 12)
			for y in [0.26, 0.31, 0.36]:
				Visuals.cylinder(model, 0.055, 0.055, 0.022, Vector3(x, y, 0), cream, 12)
		# Yellow warning symbol on the front of the building.
		var bolt := Visuals.box(model, Vector3(0.035, 0.085, 0.015), Vector3(-0.22, 0.16, 0.13), Color("#FBC02D"))
		bolt.rotation_degrees.z = -25.0
	else:
		# Raised cylindrical water tank with four supports.
		for x in [0.12, 0.34]:
			for z in [-0.085, 0.085]:
				Visuals.box(model, Vector3(0.035, 0.24, 0.035), Vector3(x, 0.155, z), cream)
		Visuals.cylinder(model, 0.135, 0.135, 0.19, Vector3(0.23, 0.36, 0), color, 20)
		Visuals.cylinder(model, 0.12, 0.145, 0.045, Vector3(0.23, 0.4775, 0), trim, 20)
		Visuals.cylinder(model, 0.14, 0.14, 0.035, Vector3(0.23, 0.29, 0), glass, 20)
		Visuals.cylinder(model, 0.025, 0.025, 0.22, Vector3(0.23, 0.145, 0), glass, 12)
