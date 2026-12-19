
class_name BuildingManager
extends Node
const City = preload("res://scripts/core/city_events.gd")

const MAX_HOUSES: int = 3
const HOTEL_LEVEL: int = MAX_HOUSES + 1
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")

signal building_changed(tile_id: int)
signal built_for(seat: int, tile: int, price: int)
signal site_animated(point: Vector3, level: int, broken: bool)

@onready var board = $"../Board"
@onready var player_manager = $"../PlayerManager"
@onready var property_manager = $"../PropertyManager"
@onready var turn_manager = $"../TurnManager"

# Key: ID o dat
# Value: Cap do xay dung (0 - 4)
var building_levels: Dictionary = {}

# Cac mo hinh nha tren ban co
var building_models: Dictionary = {}
var model_signatures: Dictionary = {}


# Only the tile IDs are static. Ownership is always checked against live state.
var _districts: Dictionary = {}

func _ready() -> void:
	for id in BoardDataManager.get_tile_count():
		var tile: Dictionary = BoardDataManager.get_tile(id)
		var group := str(tile.get("group", ""))
		if tile.get("type") != "property" or group.is_empty():
			continue
		if not _districts.has(group):
			var ids: Array[int] = []
			_districts[group] = ids
		_districts[group].append(id)
	property_manager.ownership_changed.connect(
		_on_ownership_changed
	)


func get_level(tile_id: int) -> int:
	return int(
		building_levels.get(tile_id, 0)
	)


func get_level_text(tile_id: int) -> String:
	return Catalog.STAGES[clampi(get_level(tile_id), 0, HOTEL_LEVEL)]


func get_group_tiles(group: String) -> Array[int]:
	var result: Array[int] = []
	if _districts.has(group):
		result.assign(_districts[group])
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

	if not _districts.has(group):
		return false
	var group_tiles: Array[int] = _districts[group]
	for id in group_tiles:
		if property_manager.get_owner_id(id) != player_id:
			return false

	return true


func get_build_cost(tile_id: int, count: int = 1) -> int:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return 0

	var level: int = get_level(tile_id)

	if level >= HOTEL_LEVEL or count < 1 or count > (2 if level == 0 else 1):
		return 0

	if level == MAX_HOUSES:
		return City.construction(int(tile.get("hotel_price", 0)),property_manager.get_owner_id(tile_id))

	if level==0 and City.has(property_manager.get_owner_id(tile_id),"sponsor"): count-=1
	return count * City.construction(int(tile.get("house_price", 0)),property_manager.get_owner_id(tile_id))


func is_build_phase() -> bool:
	if player_manager.is_moving:
		return false

	return (
		turn_manager.can_roll()
		or turn_manager.can_end_turn()
	)



func get_build_error(
	player_id: int,
	tile_id: int,
	count: int = 1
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

	if level >= HOTEL_LEVEL:
		return "Đã đạt cấp tối đa"
	if count<1 or count>(2 if level==0 else 1): return "Số nhà không hợp lệ"

	var cost: int = get_build_cost(tile_id, count)

	if cost <= 0 and not (level==0 and count==1 and City.has(player_id,"sponsor")):
		return "Chưa có dữ liệu giá nâng cấp"

	if not player.can_afford(cost):
		return "Không đủ tiền nâng cấp"

	return ""



func can_build(player_id: int, tile_id: int, count: int = 1) -> bool:
	return get_build_error(player_id, tile_id, count).is_empty()


func build(player_id: int, tile_id: int, count: int = 1) -> bool:

	if not can_build(player_id, tile_id, count):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var cost: int = get_build_cost(tile_id, count)

	if cost>0 and not player.remove_money(cost):
		return false

	if get_level(tile_id)==0: City.spend(player_id,"sponsor")
	if cost>0: City.spend(player.player_id,"build_coupon")
	if City.kind==City.FLOAT:
		var used:int=City.rebates.get(player_id,0)
		var refund:=mini(150-used,floori(cost*0.2))
		player.add_money(refund,false)
		City.rebates[player_id]=used+refund
	var new_level: int = \
		get_level(tile_id) + count

	building_levels[tile_id] = new_level
	built_for.emit(player_id,tile_id,cost)
	player.record_stat("built", count)
	if new_level == HOTEL_LEVEL:
		player.record_stat("hotels_built")

	update_building_model(tile_id)
	property_manager.update_ownership_marker(tile_id)

	building_changed.emit(tile_id)

	print_verbose(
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


func update_building_model(tile_id: int, animate: bool = true) -> void:
	if tile_id < 0 or tile_id >= board.tile_positions.size():
		return
	var kind := str(BoardDataManager.get_tile(tile_id).get("type", ""))
	if kind not in ["property", "station", "utility"]:
		return
	var owner: PlayerData = player_manager.get_player(property_manager.get_owner_id(tile_id))
	var stage := Catalog.building_id(kind, tile_id, get_level(tile_id))
	var signature := "%d:%d:%d:%s" % [owner.player_id, owner.estate_id, stage, owner.player_color.to_html()] if owner != null else ""
	if signature == model_signatures.get(tile_id, "") and (owner == null or is_instance_valid(building_models.get(tile_id))):
		return
	var old := building_models.get(tile_id) as Node3D
	var previous := -1
	var damaged := false
	var retiring := board.get_node_or_null("Retiring_%d" % tile_id) as Node3D
	if is_instance_valid(retiring):
		retiring.hide()
		board.remove_child(retiring)
		retiring.queue_free()
	if is_instance_valid(old):
		var model := old.get_node_or_null("PhoHoi") as Node3D
		if model != null:
			previous = int(model.get_meta("stage", -1))
		damaged = animate and kind == "property" and previous > 0 and (owner == null or stage < previous)
		if damaged:
			old.name = "Retiring_%d" % tile_id
			site_animated.emit(model.global_position, previous, true)
			var fall := old.create_tween()
			fall.tween_property(model, "rotation:z", 0.12, 0.06)
			fall.tween_property(model, "rotation:z", -0.23, 0.14)
			fall.parallel().tween_property(old, "scale:y", 0.015, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			fall.tween_callback(old.queue_free)
		else:
			old.hide()
			old.get_parent().remove_child(old)
			old.queue_free()
	building_models.erase(tile_id)
	model_signatures.erase(tile_id)
	var tile := board.get_node_or_null("Tile_%02d" % tile_id) as Node3D
	if tile != null: tile.set_meta("roof_height",0.0)
	if tile != null and kind in ["station", "utility"]:
		var icon := tile.get_node_or_null("TileIcon") as Node3D
		if icon != null:
			icon.visible = owner == null
		# Both public services reserve a permanent rear bay for the icon or model.
	if owner == null:
		return
	var root := Node3D.new()
	root.name = "Buildings_%d" % tile_id
	board.add_child(root)
	root.position = board.tile_positions[tile_id]
	root.rotation_degrees.y = board.get_tile_rotation(tile_id)
	building_models[tile_id] = root
	model_signatures[tile_id] = signature
	var prop := Catalog.estate(owner.estate_id,stage,owner.player_color)
	root.add_child(prop)
	prop.name = "PhoHoi"
	var far := tile_id > 10 and tile_id < 30
	prop.rotation_degrees.y = 180.0 if far else 0.0
	prop.position = Vector3(0, 0.015, 0.693 if far else -0.693)
	# Width 1.018, depth 0.60. Preserve a small gap between adjacent lots.
	var height := 0.315
	if stage == 0: height = 0.365
	elif stage == HOTEL_LEVEL: height = 0.282
	# At these two bends the next price is only 55 screen pixels above
	# the foundation at 1080p. Keep the wider footprint and step down the roof.
	if tile_id in [9,31]:
		var caps := [0.270,0.278,0.237,0.210,0.19]
		height = minf(height,caps[stage])
		prop.position.z += 0.035
		prop.position.x += (-0.030 if tile_id == 9 else 0.030)
	# Give the two inner pairs a little more air at the camera-facing bends.
	if tile_id in [8,32]:
		prop.position.x += (0.030 if tile_id == 8 else -0.030)
		prop.position.z -= 0.019
	prop.scale = Vector3(0.384, height, 0.290)
	if tile != null:
		var roof: float = [2.43,2.24,2.856,3.492,4.172,1.71,1.99,2.20][stage]
		tile.set_meta("roof_height",height*roof)
	if not animate or previous == stage:
		return
	var final_scale := prop.scale
	var rise := prop.create_tween()
	if damaged:
		prop.hide()
		rise.tween_interval(0.20)
		rise.tween_callback(prop.show)
	elif stage > 0:
		site_animated.emit(prop.global_position, stage, false)
	prop.scale.y *= 0.05
	rise.tween_property(prop, "scale", final_scale, 0.22 if damaged else 0.39).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
