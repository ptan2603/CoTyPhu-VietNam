
class_name PropertyManager
extends Node

signal ownership_changed(tile_id: int)

@onready var player_manager = $"../PlayerManager"
@onready var board = $"../Board"

@onready var building_manager = $"../BuildingManager"

# Key: ID o dat
# Value: ID nguoi so huu
var property_owners: Dictionary = {}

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

	# Ben xe, dien, nuoc giu nguyen gia thue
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

	# Bonus x2 khi so huu du nhom mau
	var owner_id: int = get_owner_id(tile_id)

	if owner_id != -1 and \
		is_instance_valid(building_manager):

		if building_manager.owns_full_group(
			owner_id,
			tile_id
		):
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

		player.remove_property(tile_id)

		update_ownership_marker(tile_id)

		ownership_changed.emit(tile_id)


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
