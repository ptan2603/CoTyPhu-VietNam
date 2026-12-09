class_name PropertyEffectManager
extends Node

@onready var properties = $"../PropertyManager"
@onready var turns = $"../TurnManager"
@onready var board = $"../Board"

var outages: Dictionary = {}
var shields: Dictionary = {}

var festival_tile: int = -1

@onready var players = $"../PlayerManager"

@onready var buildings = $"../BuildingManager"
var markers: Dictionary = {}

func _ready() -> void:
	properties.ownership_changed.connect(_ownership_changed)
	turns.turn_changed.connect(_expire)

func remaining(tile_id: int) -> int:
	return maxi(0, int(outages.get(tile_id, 0)) - turns.round_number)

func rent_multiplier(tile_id: int) -> float:
	if remaining(tile_id) > 0:
		return 0.0

	if tile_id == festival_tile:
		return 3.0

	return 1.0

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
	return result

func recipients(player_id: int) -> Array[int]:
	var ids: Array[int] = []
	for id in range(players.get_player_count()):
		var player: PlayerData = players.get_player(id)
		if id != player_id and player != null and not player.is_bankrupt:
			ids.append(id)
	return ids

func festival_destination(player_id: int) -> int:
	if festival_tile < 0:
		return -1

	var owner: int = properties.get_owner_id(festival_tile)

	if owner == -1 or owner == player_id:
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

		if old_tile >= 0 and old_tile != tile_id:
			_refresh(old_tile)

		_refresh(tile_id)

		return "%s tổ chức lễ hội - Tiền thuê x3" % title
		
	if action == "protect_property":
		shields[tile_id] = true
		_refresh(tile_id)
		return "%s đã được bảo vệ" % title
		
	if shields.has(tile_id):
		shields.erase(tile_id)
		_refresh(tile_id)
		return "Lá chắn của %s đã chặn %s" % [title, "động đất" if action == "earthquake" else "cúp điện"]
		
	if action == "earthquake":
		var level: int = buildings.get_level(tile_id)
		if level == 0:
			properties.revoke_property(tile_id)
			return "%s đã mất chủ sở hữu" % title
		buildings.building_levels[tile_id] = level - 1
		buildings.update_building_model(tile_id)
		buildings.building_changed.emit(tile_id)
		return "%s giảm còn %d nhà" % [title, level - 1]
		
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

func _ownership_changed(tile_id: int) -> void:
	if properties.get_owner_id(tile_id) == -1:
		outages.erase(tile_id)
		shields.erase(tile_id)
		if festival_tile == tile_id:
			festival_tile = -1
		_refresh(tile_id)

func _refresh(tile_id: int) -> void:
	if markers.has(tile_id):
		var old: Label3D = markers[tile_id]
		old.queue_free()
		markers.erase(tile_id)
	var lines: PackedStringArray = []
	
	if remaining(tile_id) > 0:
		lines.append("CÚP ĐIỆN %d" % remaining(tile_id))
		
	if shields.has(tile_id):
		lines.append("BẢO VỆ")
		
	if tile_id == festival_tile:
		lines.append("LỄ HỘI x3")
		
	if lines.is_empty():
		return
		
	var marker := Label3D.new()
	marker.text = "\n".join(lines)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.font_size = 36
	marker.pixel_size = 0.003
	marker.outline_size = 8
	marker.modulate = Color("#FFCA28") if remaining(tile_id) > 0 else Color("#90CAF9")
	board.add_child(marker)
	marker.position = board.tile_positions[tile_id] + Vector3(0, 0.95, 0)
	markers[tile_id] = marker
