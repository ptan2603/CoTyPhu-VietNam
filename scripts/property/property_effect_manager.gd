class_name PropertyEffectManager
extends Node

@onready var properties = $"../PropertyManager"
@onready var turns = $"../TurnManager"
@onready var board = $"../Board"
var outages: Dictionary = {}
var shields: Dictionary = {}
var markers: Dictionary = {}

func _ready() -> void:
	properties.ownership_changed.connect(_ownership_changed)
	turns.turn_changed.connect(_expire)

func remaining(tile_id: int) -> int:
	return maxi(0, int(outages.get(tile_id, 0)) - turns.round_number)

func rent_multiplier(tile_id: int) -> float:
	return 0.0 if remaining(tile_id) > 0 else 1.0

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
	return result

func apply_card(player_id: int, action: String, tile_id: int) -> String:
	if not targets(player_id, action).has(tile_id):
		return "Mục tiêu không hợp lệ"
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	var title: String = str(tile.get("name", ""))
	if action == "protect_property":
		shields[tile_id] = true
		_refresh(tile_id)
		return "%s đã được bảo vệ" % title
	if shields.has(tile_id):
		shields.erase(tile_id)
		_refresh(tile_id)
		return "Lá chắn của %s đã chặn cúp điện" % title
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
