class_name PropertyEffectManager
extends Node

@onready var properties = $"../PropertyManager"
@onready var turns = $"../TurnManager"
@onready var board = $"../Board"
var outages: Dictionary = {}
var shields: Dictionary = {}
var festival_tile: int = -1
const FESTIVAL_LEVELS: Array[float] = [3.0, 3.5, 4.0, 4.3, 4.5, 5.3, 5.5, 6.0]
var festival_multiplier: float = 3.0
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
	var multiplier: float = float(festival_multiplier) if tile_id == festival_tile else 1.0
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
		elif action == "earthquake" and owner != player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and buildings.get_level(tile_id) < BuildingManager.HOTEL_LEVEL:
			result.append(tile_id)
		elif action == "gift_property" and owner == player_id and buildings.get_level(tile_id) < BuildingManager.HOTEL_LEVEL and not recipients(player_id).is_empty():
			result.append(tile_id)
		elif action == "festival" and owner == player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) != "station":
			result.append(tile_id)
		elif action == "emergency_repair" and owner == player_id and remaining(tile_id) > 0:
			result.append(tile_id)
		elif action == "building_grant" and owner == player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and buildings.get_level(tile_id) >= 1 and buildings.get_level(tile_id) < BuildingManager.MAX_HOUSES:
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
		var level: int = FESTIVAL_LEVELS.find(festival_multiplier)
		festival_multiplier = FESTIVAL_LEVELS[mini(level + 1, FESTIVAL_LEVELS.size() - 1)] if old_tile == tile_id else 3.0
		festival_tile = tile_id
		var organizer: PlayerData = players.get_player(player_id)
		organizer.record_stat("festivals")
		if old_tile >= 0 and old_tile != tile_id:
			_refresh(old_tile)
		_refresh(tile_id)
		return "%s tổ chức lễ hội - Tiền thuê x%s" % [title, str(festival_multiplier)]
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
			_flash_damage(tile_id)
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
		festival_multiplier = 3.0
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
			festival_multiplier = 3.0
		_refresh(tile_id)

# Cosmetic state only. Prices are derived from the existing rent calculation.
var visual_elapsed: float = 0.0
var visual_prices: Dictionary = {}
var visual_levels: Dictionary = {}
var visual_owners: Dictionary = {}
var original_colors: Dictionary = {}
const EFFECT_ICONS = {
	"festival": preload("res://assets/images/board/effects/festival.svg"),
	"storm": preload("res://assets/images/board/effects/storm.svg"),
	"outage": preload("res://assets/images/board/effects/outage.svg"),
	"shield": preload("res://assets/images/board/effects/shield.svg")
}

func _process(delta: float) -> void:
	visual_elapsed += delta
	if visual_elapsed < 0.15:
		return
	visual_elapsed = 0.0
	for tile_id in range(40):
		if not properties.is_purchasable(tile_id):
			continue
		_refresh(tile_id)
		var owner: int = properties.get_owner_id(tile_id)
		var level: int = buildings.get_level(tile_id)
		if owner >= 0 and owner == visual_owners.get(tile_id, -1) and level < int(visual_levels.get(tile_id, level)):
			_flash_damage(tile_id)
		visual_owners[tile_id] = owner
		visual_levels[tile_id] = level

func _refresh(tile_id: int) -> void:
	var tile := board.get_node_or_null("Tile_%02d" % tile_id) as Node3D
	if tile == null or not properties.is_purchasable(tile_id):
		return
	var price := tile.get_node_or_null("TilePrice") as Label3D
	var owner: int = properties.get_owner_id(tile_id)
	var amount: int = properties.get_price(tile_id) if owner < 0 else properties.get_rent(tile_id)
	var flags: Array[String] = []
	if tile_id == festival_tile:
		flags.append("festival")
	if storm_remaining(tile_id) > 0:
		flags.append("storm")
	if remaining(tile_id) > 0:
		flags.append("outage")
	if shields.has(tile_id):
		flags.append("shield")
	var signature: String = ",".join(flags)
	var tint := Color.WHITE
	if flags.has("outage"):
		tint = Color("#777987")
	elif flags.has("storm"):
		tint = Color("#91B5EF")
	elif flags.has("festival"):
		tint = Color("#FFE080")
	elif flags.has("shield"):
		tint = Color("#A3E7CD")
	var ceramic := tile.has_node("CeramicSlab")
	if price != null:
		var price_key: String = "%d:%d:%s" % [owner, amount, signature]
		if visual_prices.get(tile_id, "") != price_key:
			visual_prices[tile_id] = price_key
			price.text = "$%d" % amount
			if ceramic:
				price.modulate = Color("#66330B") if flags.has("festival") and not flags.has("outage") else Color("#162433")
				price.outline_size = 0
			else:
				price.modulate = Color("#FFEA83") if flags.has("festival") and not flags.has("outage") else (Color("#263238") if tile.get_node_or_null("PropertySurface") == null else Color.WHITE)
				price.outline_modulate = Color("#263238")
				price.outline_size = 8 if tile.get_node_or_null("PropertySurface") != null or not flags.is_empty() else 0
	if marker_signatures.get(tile_id, "") == signature:
		return
	marker_signatures[tile_id] = signature
	var surface := tile.get_node_or_null("PropertySurface") as MeshInstance3D
	if surface == null:
		surface = tile as MeshInstance3D
	if not board.set_ceramic_tint(tile_id, tint) and surface != null and surface.material_override is StandardMaterial3D:
		var mat := surface.material_override as StandardMaterial3D
		if not original_colors.has(tile_id):
			original_colors[tile_id] = mat.albedo_color
			mat = mat.duplicate() as StandardMaterial3D
			surface.material_override = mat
		mat.albedo_color = original_colors[tile_id] * tint
	var old := tile.get_node_or_null("EffectIcons")
	if old != null:
		tile.remove_child(old)
		old.queue_free()
	if flags.is_empty():
		return
	# Child of the tile: follows piano animation automatically.
	var root := Node3D.new()
	root.name = "EffectIcons"
	tile.add_child(root)
	for i in range(flags.size()):
		var icon := Sprite3D.new()
		icon.texture = EFFECT_ICONS[flags[i]]
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.pixel_size = 0.0038
		icon.position = Vector3((i - (flags.size() - 1) * 0.5) * 0.29, 0.48, 0)
		root.add_child(icon)
	root.scale = Vector3.ONE * 0.15
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _flash_damage(tile_id: int) -> void:
	var tile := board.get_node_or_null("Tile_%02d" % tile_id) as Node3D
	if tile == null:
		return
	var flash := Sprite3D.new()
	flash.texture = preload("res://assets/images/board/effects/damage.svg")
	flash.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flash.pixel_size = 0.006
	flash.position.y = 0.6
	tile.add_child(flash)
	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "position:y", 1.1, 0.65)
	tween.tween_property(flash, "modulate:a", 0.0, 0.65)
	tween.chain().tween_callback(flash.queue_free)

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
