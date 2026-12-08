
class_name PropertyManager
extends Node

signal ownership_changed(tile_id: int)
signal mortgage_changed(tile_id: int)

@onready var player_manager = $"../PlayerManager"
@onready var board = $"../Board"

@onready var building_manager = $"../BuildingManager"
@onready var turn_manager = $"../TurnManager"

# Key: ID o dat
# Value: ID nguoi so huu
var property_owners: Dictionary = {}

# Danh sach bat dong san dang the chap
var mortgaged_properties: Dictionary = {}

# Mo hinh hien thi trang thai the chap
var mortgage_markers: Dictionary = {}

# Nguoi choi dang xu ly no
# -1 nghia la khong co khoan no dang xu ly
var debt_player_id: int = -1

# Dau hieu chu so huu tren ban co
var ownership_markers: Dictionary = {}


func is_purchasable(tile_id: int) -> bool:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var tile_type: String = \
		str(tile.get("type", ""))

	return tile_type in [
		"property",
		"station",
		"utility"
	] and get_price(tile_id) > 0


func get_price(tile_id: int) -> int:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	return int(tile.get("price", 0))



#func get_rent(tile_id: int) -> int:
	#var tile: Dictionary = \
		#BoardDataManager.get_tile(tile_id)
#
	#var tile_type: String = \
		#str(tile.get("type", ""))
#
	#var rent_value = tile.get("rent", null)
#
	#var base_rent: int = 0
#
	#if rent_value is int or rent_value is float:
		#base_rent = maxi(0, int(rent_value))
	#else:
		#base_rent = maxi(
			#1,
			#int(get_price(tile_id) * 0.1)
		#)
#
	## Ben xe va dien nuoc van dung tien thue co dinh
	#if tile_type != "property":
		#return base_rent
#
	#if not is_instance_valid(building_manager):
		#return base_rent
#
	#var owner_id: int = get_owner_id(tile_id)
#
	#if owner_id == -1:
		#return base_rent
#
	#var level: int = \
		#building_manager.get_level(tile_id)
#
	## Dat trong nhung so huu du nhom
	#if level == 0:
		#if building_manager.owns_full_group(
			#owner_id,
			#tile_id
		#):
			#return base_rent * 2
#
		#return base_rent
#
	## Tien thue theo cap do xay dung
	#var rent_levels = tile.get(
		#"rent_levels",
		#[]
	#)
#
	#if rent_levels is Array:
		#if level < rent_levels.size():
			#return maxi(
				#0,
				#int(rent_levels[level])
			#)
#
	## Cong thuc du phong
	#var multipliers: Array[int] = [
		#1, 5, 15, 45, 80, 125
	#]
#
	#return base_rent * multipliers[
		#clampi(level, 0, 5)
	#]

func get_rent(tile_id: int) -> int:
	var level: int = 0

	if is_instance_valid(building_manager):
		level = building_manager.get_level(tile_id)

	return get_rent_at_level(tile_id, level)
	


func get_rent_at_level(
	tile_id: int,
	level: int
) -> int:

	# Dat the chap khong thu tien thue
	if is_mortgaged(tile_id):
		return 0

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var tile_type: String = \
		str(tile.get("type", ""))

	if tile_type not in [
		"property",
		"station",
		"utility"
	]:
		return 0

	var rent_value = tile.get("rent", null)

	var base_rent: int = 0

	if rent_value is int or rent_value is float:
		base_rent = maxi(0, int(rent_value))
	else:
		base_rent = maxi(
			1,
			int(get_price(tile_id) * 0.1)
		)

	# Ben xe, dien, nuoc
	if tile_type != "property":
		return base_rent

	level = clampi(level, 0, 5)

	var rent: int = base_rent

	var rent_levels = tile.get(
		"rent_levels",
		[]
	)

	if rent_levels is Array and \
		level < rent_levels.size():

		rent = maxi(
			0,
			int(rent_levels[level])
		)

	else:
		var multipliers: Array[int] = [
			1, 5, 15, 45, 80, 125
		]

		rent = base_rent * multipliers[level]

	var owner_id: int = get_owner_id(tile_id)

	if has_color_bonus(owner_id, tile_id):
		rent *= 2

	return rent


func get_owner_id(tile_id: int) -> int:
	return int(
		property_owners.get(tile_id, -1)
	)


func has_owner(tile_id: int) -> bool:
	return get_owner_id(tile_id) != -1


func can_buy(
	player_id: int,
	tile_id: int
) -> bool:

	if not is_purchasable(tile_id):
		return false

	if has_owner(tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return false

	if player.is_bankrupt:
		return false

	if player.tile_position != tile_id:
		return false

	return player.can_afford(
		get_price(tile_id)
	)


func buy_property(
	player_id: int,
	tile_id: int
) -> bool:

	if not can_buy(player_id, tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var price: int = get_price(tile_id)

	if not player.remove_money(price):
		return false

	property_owners[tile_id] = player_id

	player.add_property(tile_id)

	update_ownership_marker(tile_id)

	ownership_changed.emit(tile_id)

	print(
		"[Property] ",
		player.player_name,
		" purchased tile ",
		tile_id,
		" for $",
		price
	)

	return true


func pay_rent(
	player_id: int,
	tile_id: int
) -> Dictionary:

	var result: Dictionary = {
		"paid": 0,
		"rent": 0,
		"owner_id": -1,
		"bankrupt": false
	}

	var owner_id: int = get_owner_id(tile_id)

	if owner_id == -1:
		return result

	if owner_id == player_id:
		return result

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var owner: PlayerData = \
		player_manager.get_player(owner_id)

	if player == null or owner == null:
		return result

	if player.is_bankrupt or owner.is_bankrupt:
		return result

	if player.tile_position != tile_id:
		return result

	var rent: int = get_rent(tile_id)

	var amount: int = mini(
		maxi(player.money, 0),
		rent
	)

	if amount > 0:
		if not player.remove_money(amount):
			return result

		owner.add_money(amount)

	result["paid"] = amount
	result["rent"] = rent
	result["owner_id"] = owner_id

	# Pha san tam thoi neu khong du tien
	if amount < rent:
		player.is_bankrupt = true

		release_player_properties(player_id)

		player.data_changed.emit()

		result["bankrupt"] = true

	print(
		"[Property] ",
		player.player_name,
		" paid $",
		amount,
		" to ",
		owner.player_name
	)

	return result


func release_player_properties(
	player_id: int
) -> void:

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return

	for tile_id in property_owners.keys():

		if get_owner_id(tile_id) != player_id:
			continue

		property_owners.erase(tile_id)

		mortgaged_properties.erase(tile_id)

		player.remove_property(tile_id)

		update_ownership_marker(tile_id)

		update_mortgage_marker(tile_id)

		ownership_changed.emit(tile_id)

		mortgage_changed.emit(tile_id)


func update_ownership_marker(
	tile_id: int
) -> void:

	if ownership_markers.has(tile_id):
		var old_marker = ownership_markers[tile_id]

		if is_instance_valid(old_marker):
			old_marker.queue_free()

		ownership_markers.erase(tile_id)

	var owner_id: int = get_owner_id(tile_id)

	if owner_id == -1:
		return

	var owner: PlayerData = \
		player_manager.get_player(owner_id)

	if owner == null:
		return

	if tile_id < 0:
		return

	if tile_id >= board.tile_positions.size():
		return

	var marker := MeshInstance3D.new()

	marker.name = "OwnerMarker_%d" % tile_id

	var mesh := BoxMesh.new()

	mesh.size = Vector3(0.80, 0.08, 0.16)

	marker.mesh = mesh

	var material := StandardMaterial3D.new()

	material.albedo_color = owner.player_color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	marker.material_override = material

	board.add_child(marker)

	var tile_rotation: float = \
		board.get_tile_rotation(tile_id)

	var offset := Vector3(0, 0.05, 0.80)

	offset = offset.rotated(
		Vector3.UP,
		deg_to_rad(tile_rotation)
	)

	marker.position = \
		board.tile_positions[tile_id] + offset

	marker.rotation_degrees.y = tile_rotation

	ownership_markers[tile_id] = marker
	
func can_manage_assets(player_id: int) -> bool:
	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return false

	if player.is_bankrupt:
		return false

	if player_manager.active_player_index != player_id:
		return false

	# Cho phep quan ly tai san khi xu ly no
	if debt_player_id == player_id:
		return true

	if player_manager.is_moving:
		return false

	return (
		turn_manager.can_roll()
		or turn_manager.can_end_turn()
	)
	
func is_mortgaged(tile_id: int) -> bool:
	return bool(
		mortgaged_properties.get(tile_id, false)
	)

func get_mortgage_value(tile_id: int) -> int:
	if not is_purchasable(tile_id):
		return 0

	return floori(
		get_price(tile_id) * 0.5
	)
func get_unmortgage_cost(tile_id: int) -> int:
	var mortgage_value: int = \
		get_mortgage_value(tile_id)

	var interest: int = ceili(
		mortgage_value * 0.1
	)

	return mortgage_value + interest

func get_mortgage_error(
	player_id: int,
	tile_id: int
) -> String:

	if not can_manage_assets(player_id):
		return "Chưa thể quản lý tài sản"

	if not is_purchasable(tile_id):
		return "Không thể thế chấp ô này"

	if get_owner_id(tile_id) != player_id:
		return "Bạn không sở hữu tài sản này"

	if is_mortgaged(tile_id):
		return "Tài sản đã được thế chấp"

	if building_manager.get_level(tile_id) > 0:
		return "Cần bán hết nhà và khách sạn"

	if get_mortgage_value(tile_id) <= 0:
		return "Giá thế chấp không hợp lệ"

	return ""

func can_mortgage(
	player_id: int,
	tile_id: int
) -> bool:

	return get_mortgage_error(
		player_id,
		tile_id
	).is_empty()

func mortgage_property(
	player_id: int,
	tile_id: int
) -> bool:

	if not can_mortgage(player_id, tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var amount: int = \
		get_mortgage_value(tile_id)

	mortgaged_properties[tile_id] = true

	player.add_money(amount)

	update_mortgage_marker(tile_id)

	mortgage_changed.emit(tile_id)

	print(
		"[Mortgage] ",
		player.player_name,
		" mortgaged tile ",
		tile_id,
		" | Received: $",
		amount
	)

	return true

func get_unmortgage_error(
	player_id: int,
	tile_id: int
) -> String:

	if not can_manage_assets(player_id):
		return "Chưa thể quản lý tài sản"

	if get_owner_id(tile_id) != player_id:
		return "Bạn không sở hữu tài sản này"

	if not is_mortgaged(tile_id):
		return "Tài sản chưa được thế chấp"

	if debt_player_id != -1:
		return "Cần xử lý khoản nợ trước"

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return "Không tìm thấy người chơi"

	var cost: int = \
		get_unmortgage_cost(tile_id)

	if not player.can_afford(cost):
		return "Không đủ tiền giải chấp"

	return ""

func can_unmortgage(
	player_id: int,
	tile_id: int
) -> bool:

	return get_unmortgage_error(
		player_id,
		tile_id
	).is_empty()

func unmortgage_property(
	player_id: int,
	tile_id: int
) -> bool:

	if not can_unmortgage(player_id, tile_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var cost: int = \
		get_unmortgage_cost(tile_id)

	if not player.remove_money(cost):
		return false

	mortgaged_properties.erase(tile_id)

	update_mortgage_marker(tile_id)

	mortgage_changed.emit(tile_id)

	print(
		"[Mortgage] ",
		player.player_name,
		" unmortgaged tile ",
		tile_id,
		" | Paid: $",
		cost
	)

	return true

func update_mortgage_marker(tile_id: int) -> void:

	# Xoa marker cu
	if mortgage_markers.has(tile_id):
		var old_marker = mortgage_markers[tile_id]

		if is_instance_valid(old_marker):
			old_marker.queue_free()

		mortgage_markers.erase(tile_id)

	# Khong the chap thi khong hien marker
	if not is_mortgaged(tile_id):
		return

	if get_owner_id(tile_id) == -1:
		return

	if tile_id < 0:
		return

	if tile_id >= board.tile_positions.size():
		return

	var marker := Label3D.new()

	marker.name = "MortgageMarker_%d" % tile_id

	marker.text = "THẾ CHẤP"

	marker.font_size = 64
	marker.pixel_size = 0.003

	marker.modulate = Color("#EF5350")
	marker.outline_modulate = Color.BLACK
	marker.outline_size = 12

	marker.billboard = \
		BaseMaterial3D.BILLBOARD_ENABLED

	marker.no_depth_test = true

	board.add_child(marker)

	marker.position = \
		board.tile_positions[tile_id] \
		+ Vector3(0, 0.65, 0)

	mortgage_markers[tile_id] = marker

func has_color_bonus(
	player_id: int,
	tile_id: int
) -> bool:

	if player_id < 0:
		return false

	if not is_instance_valid(building_manager):
		return false

	if not building_manager.owns_full_group(
		player_id,
		tile_id
	):
		return false

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	var group: String = str(
		tile.get("group", "")
	)

	var group_tiles: Array[int] = \
		building_manager.get_group_tiles(group)

	for id in group_tiles:
		if is_mortgaged(id):
			return false

	return true
