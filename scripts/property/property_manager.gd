
class_name PropertyManager
extends Node

signal ownership_changed(tile_id: int)

@onready var player_manager = $"../PlayerManager"
@onready var board = $"../Board"

@onready var building_manager = $"../BuildingManager"
@onready var turn_manager = $"../TurnManager"

# Key: ID o dat
# Value: ID nguoi so huu
var property_owners: Dictionary = {}

# Danh sach bat dong san dang the chap

# Mo hinh hien thi trang thai the chap

# Nguoi choi dang xu ly no
# -1 nghia la khong co khoan no dang xu ly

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
	


func get_rent_at_level(tile_id: int, level: int) -> int:
	var base: int = _get_rent_at_level_base(tile_id, level)
	var effects = get_node_or_null("../PropertyEffectManager")
	if effects != null:
		return floori(base * effects.rent_multiplier(tile_id))
	return base


func _get_rent_at_level_base(
	tile_id: int,
	level: int
) -> int:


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

	if tile_type in ["station", "utility"]:
		return get_transport_utility_rent(tile_id, get_owner_id(tile_id))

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


func get_max_initial_level(player_id: int, tile_id: int) -> int:
	var player: PlayerData = player_manager.get_player(player_id)
	if player == null or str(BoardDataManager.get_tile(tile_id).get("type", "")) != "property":
		return 0
	return 2 if player.property_purchase_count == 0 else 3


func get_purchase_price(tile_id: int, level: int) -> int:
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	return get_price(tile_id) + level * int(tile.get("house_price", 0))


func can_buy(player_id: int, tile_id: int, level: int = -1) -> bool:
	if not is_purchasable(tile_id) or has_owner(tile_id) or debt_player_id != -1:
		return false
	var player: PlayerData = player_manager.get_player(player_id)
	if player == null or player.is_bankrupt or player.tile_position != tile_id:
		return false
	var is_land: bool = str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property"
	if level == -1:
		level = 1 if is_land else 0
	if is_land:
		if level < 1 or level > get_max_initial_level(player_id, tile_id):
			return false
	elif level != 0:
		return false
	return player.can_afford(get_purchase_price(tile_id, level))


func buy_property(player_id: int, tile_id: int, level: int = -1) -> bool:
	if level == -1:
		level = 1 if str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" else 0
	if not can_buy(player_id, tile_id, level):
		return false
	var player: PlayerData = player_manager.get_player(player_id)
	var price: int = get_purchase_price(tile_id, level)
	if not player.remove_money(price):
		return false
	property_owners[tile_id] = player_id
	if level > 0:
		player.property_purchase_count += 1
		building_manager.building_levels[tile_id] = level
		building_manager.update_building_model(tile_id)
	player.add_property(tile_id)
	update_ownership_marker(tile_id)
	ownership_changed.emit(tile_id)
	if level > 0:
		building_manager.building_changed.emit(tile_id)
	return true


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

		player.remove_property(tile_id)

		update_ownership_marker(tile_id)

		ownership_changed.emit(tile_id)


func update_ownership_marker(
	tile_id: int
) -> void:

	if ownership_markers.has(tile_id):
		var old_marker = ownership_markers[tile_id]

		if is_instance_valid(old_marker):
			old_marker.hide()
			old_marker.queue_free()

		ownership_markers.erase(tile_id)

	# Special property visuals are refreshed here for local ownership and snapshots.
	if str(BoardDataManager.get_tile(tile_id).get("type", "")) in ["station", "utility"]:
		building_manager.update_building_model(tile_id)
		return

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

	# Residential houses now identify their owner without covering the price.
	if str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and building_manager.get_level(tile_id) in [1, 2, 3, 4, 5]:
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

	var direction: float = -1.0 if tile_id > 10 and tile_id < 30 else 1.0
	var offset := Vector3(0, 0.16, -0.90 * direction)

	offset = offset.rotated(
		Vector3.UP,
		deg_to_rad(tile_rotation)
	)

	marker.position = \
		board.tile_positions[tile_id] + offset

	marker.rotation_degrees.y = tile_rotation

	ownership_markers[tile_id] = marker
	

var debt_player_id: int = -1
var debt_amount: int = 0

func has_color_bonus(player_id: int, tile_id: int) -> bool:
	return building_manager.owns_full_group(player_id, tile_id)

func get_asset_value(tile_id: int) -> int:
	if not is_purchasable(tile_id):
		return 0
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	var level: int = clampi(building_manager.get_level(tile_id), 0, 5)
	var value: int = get_price(tile_id)
	value += mini(level, 4) * maxi(0, int(tile.get("house_price", 0)))
	if level == 5:
		value += maxi(0, int(tile.get("hotel_price", 0)))
	return value

func get_liquidation_value(tile_id: int) -> int:
	return floori(get_asset_value(tile_id) * 0.7)

func get_liquidatable_tiles(player_id: int) -> Array[int]:
	var result: Array[int] = []
	for key in property_owners.keys():
		var tile_id: int = int(key)
		if get_owner_id(tile_id) == player_id and is_purchasable(tile_id):
			result.append(tile_id)
	result.sort()
	return result

func liquidate_properties(player_id: int, tile_ids: Array[int]) -> int:
	var player: PlayerData = player_manager.get_player(player_id)
	if player == null or player.is_bankrupt or debt_player_id != player_id:
		return -1
	if player_manager.active_player_index != player_id or player.can_afford(debt_amount):
		return -1
	if tile_ids.is_empty():
		return -1
	var allowed: Array[int] = get_liquidatable_tiles(player_id)
	var seen: Array[int] = []
	var total: int = 0
	for tile_id in tile_ids:
		if tile_id in seen or not tile_id in allowed:
			return -1
		seen.append(tile_id)
		total += get_liquidation_value(tile_id)
	for tile_id in seen:
		property_owners.erase(tile_id)
		player.remove_property(tile_id)
		update_ownership_marker(tile_id)
		ownership_changed.emit(tile_id)
	player.record_stat("liquidated", seen.size())
	player.add_money(total)
	return total


func transfer_property(from_id: int, to_id: int, tile_id: int) -> bool:
	if from_id == to_id or get_owner_id(tile_id) != from_id or not is_purchasable(tile_id) or building_manager.get_level(tile_id) >= 5 or debt_player_id != -1:
		return false
	var giver: PlayerData = player_manager.get_player(from_id)
	var receiver: PlayerData = player_manager.get_player(to_id)
	if giver == null or receiver == null or giver.is_bankrupt or receiver.is_bankrupt:
		return false
	property_owners[tile_id] = to_id
	giver.remove_property(tile_id)
	receiver.add_property(tile_id)
	update_ownership_marker(tile_id)
	ownership_changed.emit(tile_id)
	return true

func revoke_property(tile_id: int) -> void:
	var owner: PlayerData = player_manager.get_player(get_owner_id(tile_id))
	if owner == null:
		return
	property_owners.erase(tile_id)
	owner.remove_property(tile_id)
	update_ownership_marker(tile_id)
	ownership_changed.emit(tile_id)


func count_owned_type(player_id: int, tile_type: String) -> int:
	if player_id < 0:
		return 0
	var count: int = 0
	for tile_id in range(40):
		if get_owner_id(tile_id) == player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == tile_type:
			count += 1
	return count

func get_transport_utility_rent(tile_id: int, owner_id: int, prospective: bool = false) -> int:
	var kind: String = str(BoardDataManager.get_tile(tile_id).get("type", ""))
	var count: int = count_owned_type(owner_id, kind)
	if prospective and get_owner_id(tile_id) == -1:
		count += 1
	if kind == "station":
		var fees: Array[int] = [25, 50, 100, 200]
		return fees[clampi(count, 1, 4) - 1]
	if kind == "utility":
		return 500 if count >= 2 else 100
	return 0

func get_station_winner() -> int:
	for player in player_manager.players:
		if not player.is_bankrupt and count_owned_type(player.player_id, "station") == 4:
			return player.player_id
	return -1
