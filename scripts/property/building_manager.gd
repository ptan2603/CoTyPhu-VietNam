
class_name BuildingManager
extends Node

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
		
	if property_manager.is_mortgaged(tile_id):
		return "Cần giải chấp trước khi nâng cấp"
	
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

	building_changed.emit(tile_id)


func _on_ownership_changed(tile_id: int) -> void:
	if property_manager.get_owner_id(tile_id) == -1:
		clear_buildings(tile_id)


func update_building_model(tile_id: int) -> void:
	# Xoa mo hinh cu
	if building_models.has(tile_id):
		var old_model = building_models[tile_id]

		if is_instance_valid(old_model):
			old_model.queue_free()

		building_models.erase(tile_id)

	var level: int = get_level(tile_id)

	if level == 0:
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

	# Cap 5: Khach san
	if level == 5:
		create_hotel(root)
		return

	# Cap 1 - 4: Nha
	for i in range(level):
		var x: float = (
			float(i) - float(level - 1) / 2.0
		) * 0.22

		create_house(
			root,
			Vector3(x, 0, -0.52)
		)


func create_house(
	parent: Node3D,
	house_position: Vector3
) -> void:

	var house := Node3D.new()

	parent.add_child(house)

	house.position = house_position

	create_box(
		house,
		Vector3(0.18, 0.20, 0.24),
		Vector3(0, 0.10, 0),
		Color("#388E3C")
	)

	create_box(
		house,
		Vector3(0.20, 0.05, 0.26),
		Vector3(0, 0.225, 0),
		Color("#1B5E20")
	)

	create_box(
		house,
		Vector3(0.06, 0.09, 0.02),
		Vector3(0, 0.045, 0.13),
		Color("#E8D39C")
	)


func create_hotel(parent: Node3D) -> void:
	var hotel := Node3D.new()

	parent.add_child(hotel)

	hotel.position = Vector3(0, 0, -0.52)

	create_box(
		hotel,
		Vector3(0.75, 0.38, 0.30),
		Vector3(0, 0.19, 0),
		Color("#D32F2F")
	)

	create_box(
		hotel,
		Vector3(0.80, 0.07, 0.34),
		Vector3(0, 0.415, 0),
		Color("#8E2424")
	)

	for i in range(3):
		var x: float = \
			(float(i) - 1.0) * 0.20

		create_box(
			hotel,
			Vector3(0.09, 0.10, 0.02),
			Vector3(x, 0.26, 0.16),
			Color("#FFF3C4")
		)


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

func get_sell_price(tile_id: int) -> int:
	var level: int = get_level(tile_id)

	if level <= 0:
		return 0

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return 0

	var original_cost: int = 0

	if level == 5:
		original_cost = int(
			tile.get("hotel_price", 0)
		)
	else:
		original_cost = int(
			tile.get("house_price", 0)
		)

	return floori(original_cost * 0.5)


func get_sell_error(
	player_id: int,
	tile_id: int
) -> String:

	if not property_manager.can_manage_assets(player_id):
		return "Chưa thể quản lý tài sản"

	if property_manager.get_owner_id(tile_id) != player_id:
		return "Bạn không sở hữu ô đất này"

	if property_manager.is_mortgaged(tile_id):
		return "Đất đang thế chấp"

	if get_level(tile_id) <= 0:
		return "Không có công trình để bán"

	if get_sell_price(tile_id) <= 0:
		return "Không có dữ liệu giá bán"

	return ""
	
func can_sell(
	player_id: int,
	tile_id: int
) -> bool:

	return get_sell_error(
		player_id,
		tile_id
	).is_empty()

func sell_building(
	player_id: int,
	tile_id: int
) -> bool:

	if not can_sell(player_id, tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return false

	var sell_price: int = \
		get_sell_price(tile_id)

	var new_level: int = \
		get_level(tile_id) - 1

	if new_level == 0:
		building_levels.erase(tile_id)
	else:
		building_levels[tile_id] = new_level

	update_building_model(tile_id)

	player.add_money(sell_price)

	building_changed.emit(tile_id)

	print(
		"[Building] ",
		player.player_name,
		" sold building on tile ",
		tile_id,
		" | New level: ",
		new_level,
		" | Received: $",
		sell_price
	)

	return true
