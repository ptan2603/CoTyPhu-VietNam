class_name PropertyEffectManager
extends Node

@onready var properties = $"../PropertyManager"
@onready var turns = $"../TurnManager"
@onready var board = $"../Board"
var outages: Dictionary = {}
var shields: Dictionary = {}
var festival_tile: int = -1
var storms: Dictionary = {}
var rent_coupons: Dictionary = {}
var inflation: Dictionary = {}
@onready var players = $"../PlayerManager"
@onready var buildings = $"../BuildingManager"
var markers: Dictionary = {}
var marker_signatures: Dictionary = {}

func _ready() -> void:
	properties.ownership_changed.connect(_ownership_changed)
	turns.turn_changed.connect(_expire)

func remaining(tile_id: int) -> int:
	return maxi(0, int(outages.get(tile_id, 0)) - turns.round_number)

func rent_multiplier(tile_id: int) -> float:
	if remaining(tile_id) > 0:
		return 0.0
	var multiplier: float = 3.0 if tile_id == festival_tile else 1.0
	if storm_remaining(tile_id) > 0:
		multiplier *= 0.5
	return multiplier

func targets(player_id: int, action: String) -> Array[int]:
	var result: Array[int] = []
	for tile_id in range(40):
		var owner: int = properties.get_owner_id(tile_id)
		if owner == -1 or not properties.is_purchasable(tile_id):
			continue
		if action == "power_outage" and owner != player_id and remaining(tile_id) == 0:
			result.append(tile_id)
		elif action == "protect_property" and owner == player_id and not shields.has(tile_id):
			result.append(tile_id)
		elif action == "earthquake" and owner != player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and buildings.get_level(tile_id) < 5:
			result.append(tile_id)
		elif action == "gift_property" and owner == player_id and buildings.get_level(tile_id) < 5 and not recipients(player_id).is_empty():
			result.append(tile_id)
		elif action == "festival" and owner == player_id and tile_id != festival_tile:
			result.append(tile_id)
		elif action == "emergency_repair" and owner == player_id and remaining(tile_id) > 0:
			result.append(tile_id)
		elif action == "building_grant" and owner == player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and buildings.get_level(tile_id) >= 1 and buildings.get_level(tile_id) <= 3:
			result.append(tile_id)
		elif action == "storm" and owner != player_id and storm_remaining(tile_id) == 0:
			result.append(tile_id)
		elif action == "cancel_festival" and owner != player_id and tile_id == festival_tile:
			result.append(tile_id)
	return result

func recipients(player_id: int) -> Array[int]:
	var ids: Array[int] = []
	for id in range(players.get_player_count()):
		var player: PlayerData = players.get_player(id)
		if id != player_id and player != null and not player.is_bankrupt:
			ids.append(id)
	return ids

func festival_destination(_player_id: int) -> int:
	if festival_tile < 0:
		return -1
	var owner: int = properties.get_owner_id(festival_tile)
	if owner == -1:
		return -1
	return festival_tile

func apply_card(player_id: int, action: String, tile_id: int, recipient_id: int = -1) -> String:
	if not targets(player_id, action).has(tile_id):
		return "Mục tiêu không hợp lệ"
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	var title: String = str(tile.get("name", ""))
	if action == "gift_property":
		if not recipients(player_id).has(recipient_id) or not properties.transfer_property(player_id, recipient_id, tile_id):
			return "Không thể tặng tài sản"
		var recipient: PlayerData = players.get_player(recipient_id)
		return "Đã tặng %s cho %s" % [title, recipient.player_name]
	if action == "festival":
		var old_tile: int = festival_tile
		festival_tile = tile_id
		var organizer: PlayerData = players.get_player(player_id)
		organizer.record_stat("festivals")
		if old_tile >= 0 and old_tile != tile_id:
			_refresh(old_tile)
		_refresh(tile_id)
		return "%s tổ chức lễ hội - Tiền thuê x3" % title
	if action == "emergency_repair":
		outages.erase(tile_id)
		_refresh(tile_id)
		return "%s đã có điện trở lại" % title
	if action == "building_grant":
		buildings.building_levels[tile_id] = buildings.get_level(tile_id) + 1
		buildings.update_building_model(tile_id)
		buildings.building_changed.emit(tile_id)
		return "%s được nâng cấp miễn phí" % title
	if action == "protect_property":
		shields[tile_id] = true
		_refresh(tile_id)
		return "%s đã được bảo vệ" % title
	if shields.has(tile_id):
		shields.erase(tile_id)
		_refresh(tile_id)
		return "Lá chắn của %s đã chặn %s" % [title, {"earthquake": "động đất", "power_outage": "cúp điện", "storm": "mưa bão", "cancel_festival": "hủy lễ hội"}.get(action, action)]
	if action == "earthquake":
		var level: int = buildings.get_level(tile_id)
		if level <= 1:
			properties.revoke_property(tile_id)
			return "%s đã mất chủ sở hữu" % title
		buildings.building_levels[tile_id] = level - 1
		buildings.update_building_model(tile_id)
		buildings.building_changed.emit(tile_id)
		return "%s giảm còn %d nhà" % [title, level - 1]
	if action == "storm":
		storms[tile_id] = turns.round_number + 2
		_refresh(tile_id)
		return "%s bị mưa bão trong 2 vòng" % title
	if action == "cancel_festival":
		festival_tile = -1
		_refresh(tile_id)
		return "Lễ hội tại %s đã kết thúc" % title
	# Round boundary countdown; expires at start of round N+3.
	outages[tile_id] = turns.round_number + 3
	_refresh(tile_id)
	return "%s bị cúp điện trong 3 vòng" % title

func _expire() -> void:
	for key in outages.keys():
		var tile_id: int = int(key)
		if remaining(tile_id) == 0:
			outages.erase(tile_id)
		_refresh(tile_id)

	for key in storms.keys():
		var tile_id: int = int(key)
		if storm_remaining(tile_id) == 0:
			storms.erase(tile_id)
		_refresh(tile_id)

func storm_remaining(tile_id: int) -> int:
	return maxi(0, int(storms.get(tile_id, 0)) - turns.round_number)

func grant_coupon(player_id: int) -> String:
	if rent_coupons.has(player_id):
		return "Bạn đã có phiếu giảm giá"
	rent_coupons[player_id] = true
	return "Nhận phiếu giảm 50% tiền thuê lần tiếp theo"

func consume_coupon(player_id: int, rent: int) -> int:
	if rent > 0 and rent_coupons.has(player_id):
		rent_coupons.erase(player_id)
		return ceili(rent * 0.5)
	return rent

func tourism_grant(player_id: int) -> String:
	if festival_tile < 0 or properties.get_owner_id(festival_tile) != player_id:
		return "Bạn không sở hữu ô lễ hội"
	var player: PlayerData = players.get_player(player_id)
	if player == null or player.is_bankrupt:
		return "Không thể nhận trợ cấp"
	player.add_money(300)
	return "Nhận $300 trợ cấp du lịch"

func _ownership_changed(tile_id: int) -> void:
	if properties.get_owner_id(tile_id) == -1:
		outages.erase(tile_id)
		shields.erase(tile_id)
		storms.erase(tile_id)
		if festival_tile == tile_id:
			festival_tile = -1
		_refresh(tile_id)

func _refresh(tile_id: int) -> void:
	var lines: PackedStringArray = []
	if remaining(tile_id) > 0:
		lines.append("CÚP ĐIỆN %d" % remaining(tile_id))
	if shields.has(tile_id):
		lines.append("BẢO VỆ")
	if tile_id == festival_tile:
		lines.append("LỄ HỘI x3")
	if storm_remaining(tile_id) > 0:
		lines.append("MƯA BÃO %d" % storm_remaining(tile_id))
	var signature: String = "\n".join(lines)
	if marker_signatures.get(tile_id, "") == signature:
		return
	if markers.has(tile_id):
		var old: Label3D = markers[tile_id]
		old.hide()
		old.queue_free()
		markers.erase(tile_id)
	marker_signatures.erase(tile_id)
	if lines.is_empty():
		return
	marker_signatures[tile_id] = signature
	var marker := Label3D.new()
	marker.text = "\n".join(lines)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 36
	marker.pixel_size = 0.003
	marker.outline_size = 8
	marker.modulate = Color("#FFCA28") if remaining(tile_id) > 0 else (Color("#F5A6D0") if tile_id == festival_tile else (Color("#90CAF9") if storm_remaining(tile_id) > 0 else Color("#A5D6A7")))
	board.add_child(marker)
	marker.position = board.tile_positions[tile_id] + Vector3(0, 0.95, 0)
	markers[tile_id] = marker

func grant_inflation(player_id: int) -> String:
	if inflation.has(player_id):
		return "Bạn đã có hiệu ứng Lạm phát"
	inflation[player_id] = true
	return "Lạm phát: khoản phí tiếp theo x2"

func preview_fee(player_id: int, amount: int) -> int:
	return amount * 2 if inflation.has(player_id) else amount

func consume_inflation(player_id: int, amount: int) -> int:
	if amount > 0 and inflation.has(player_id):
		inflation.erase(player_id)
		return amount * 2
	return amount
