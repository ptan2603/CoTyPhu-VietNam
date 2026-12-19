class_name PropertyEffectManager
extends Node
const City = preload("res://scripts/core/city_events.gd")
const Rules = preload("res://scripts/core/match_rules.gd")

signal site_event(tile_id: int, action: String)
const NightFx = preload("res://scripts/pho_hoi/night_fx.gd")

@onready var properties = $"../PropertyManager"
@onready var turns = $"../TurnManager"
@onready var board = $"../Board"
var outages: Dictionary = {}
var shields: Dictionary = {}
var festival_tile: int = -1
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
	for id in BoardDataManager.get_tile_count():
		if not properties.is_purchasable(id): continue
		var tile: Dictionary = BoardDataManager.get_tile(id)
		var key := str(tile.type) + ":" + (str(tile.get("group","")) if tile.type == "property" else "")
		if not _families.has(key): _families[key] = []
		_families[key].append(id)
		_related[id] = _families[key]

func remaining(tile_id: int) -> int:
	return maxi(0, int(outages.get(tile_id, 0)) - turns.round_number)

func rent_multiplier(tile_id: int,level:int=-1) -> float:
	if remaining(tile_id) > 0:
		return 0.0
	var multiplier: float = float(festival_multiplier) if tile_id == festival_tile else 1.0
	if storm_remaining(tile_id) > 0:
		multiplier *= 0.5
	return multiplier * City.rent(tile_id,buildings.get_level(tile_id) if level<0 else level)

func targets(player_id: int, action: String) -> Array[int]:
	var result: Array[int] = []
	if not Rules.card_allowed(action): return result
	for tile_id in range(40):
		var owner: int = properties.get_owner_id(tile_id)
		if action=="teleport":
			if properties.is_purchasable(tile_id) and tile_id!=players.get_player(player_id).tile_position:
				result.append(tile_id)
			continue
		if owner == -1 or Rules.allies(owner,player_id) or not properties.is_purchasable(tile_id):
			continue
		if action in ["power_outage","freeze"] and owner != player_id and remaining(tile_id) == 0:
			result.append(tile_id)
		elif action == "protect_property" and owner == player_id and not shields.has(tile_id):
			result.append(tile_id)
		elif action == "earthquake" and owner != player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property" and buildings.get_level(tile_id) < BuildingManager.HOTEL_LEVEL:
			result.append(tile_id)
		elif action == "gift_property" and owner == player_id and buildings.get_level(tile_id) < BuildingManager.HOTEL_LEVEL and not recipients(player_id).is_empty():
			result.append(tile_id)
		elif action == "festival" and owner == player_id and str(BoardDataManager.get_tile(tile_id).get("type", "")) != "station":
			result.append(tile_id)
		elif action=="crew" and owner==player_id and (remaining(tile_id)>0 or storm_remaining(tile_id)>0):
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

func instant_card(seat:int,action:String) -> String:
	if not Rules.card_allowed(action): return "Thẻ đã tắt trong bộ luật này"
	if City.BENEFITS.has(action): return City.grant(seat,action)
	var actor:PlayerData=players.get_player(seat)
	if action=="dividend":
		var cash:=mini(300,30*actor.owned_properties.size())
		if cash>0: actor.add_money(cash)
		return "Cổ tức đầu tư · $%d"%cash
	if action=="swap":
		var choices:Array[int]=[]
		for id in recipients(seat):
			var other:PlayerData=players.get_player(id)
			if not Rules.allies(seat,id) and not other.is_in_jail and other.tile_position!=actor.tile_position:
				choices.append(id)
		if choices.is_empty() or actor.is_in_jail: return "Không có đối thủ phù hợp để đổi chỗ"
		var rival:PlayerData=players.get_player(choices.pick_random())
		var old:=actor.tile_position
		actor.set_tile_position(rival.tile_position)
		rival.set_tile_position(old)
		players.refresh_token_positions()
		return "Đã đổi chỗ với "+rival.player_name
	return ""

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
	if action=="teleport" or not targets(player_id, action).has(tile_id):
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
		festival_multiplier = Rules.next_festival(festival_multiplier) if old_tile == tile_id else 3.0
		festival_tile = tile_id
		var organizer: PlayerData = players.get_player(player_id)
		organizer.record_stat("festivals")
		if old_tile >= 0 and old_tile != tile_id:
			_refresh(old_tile)
		_refresh(tile_id)
		site_event.emit(tile_id, action)
		return "%s tổ chức lễ hội - Tiền thuê x%s" % [title, str(festival_multiplier)]
	if action=="crew":
		storms.erase(tile_id)
		outages.erase(tile_id)
		_refresh(tile_id)
		site_event.emit(tile_id,"emergency_repair")
		return "Đã sửa chữa "+title
	if action == "emergency_repair":
		outages.erase(tile_id)
		_refresh(tile_id)
		site_event.emit(tile_id, action)
		return "%s đã có điện trở lại" % title
	if action == "building_grant":
		buildings.building_levels[tile_id] = buildings.get_level(tile_id) + 1
		players.get_player(player_id).record_stat("built")
		buildings.update_building_model(tile_id)
		buildings.building_changed.emit(tile_id)
		return "%s được nâng cấp miễn phí" % title
	if action == "protect_property":
		shields[tile_id] = true
		_refresh(tile_id)
		site_event.emit(tile_id, action)
		return "%s đã được bảo vệ" % title
	if shields.has(tile_id):
		shields.erase(tile_id)
		_refresh(tile_id)
		site_event.emit(tile_id, "shield_block")
		return "Lá chắn của %s đã chặn %s" % [title, {"freeze":"đóng băng", "earthquake": "động đất", "power_outage": "cúp điện", "storm": "mưa bão", "cancel_festival": "hủy lễ hội"}.get(action, action)]
	if City.spend(properties.get_owner_id(tile_id),"gold"):
		site_event.emit(tile_id,"shield_block")
		return "Khiên vàng bảo vệ "+title
	if action=="freeze":
		outages[tile_id]=turns.round_number+2
		_refresh(tile_id)
		site_event.emit(tile_id,"power_outage")
		return "%s ngừng thu tiền thuê đến hết vòng %d"%[title,turns.round_number+1]
	if action == "earthquake":
		if City.spend(properties.get_owner_id(tile_id),"insurance"):
			site_event.emit(tile_id,"shield_block")
			return "Bảo hiểm đã chặn động đất tại "+title
		var level: int = buildings.get_level(tile_id)
		if level <= 1:
			properties.revoke_property(tile_id)
			site_event.emit(tile_id, action)
			return "%s đã mất chủ sở hữu" % title
		buildings.building_levels[tile_id] = level - 1
		buildings.update_building_model(tile_id)
		buildings.building_changed.emit(tile_id)
		site_event.emit(tile_id, action)
		return "%s hạ cấp còn %s" % [title, buildings.get_level_text(tile_id)]
	if action == "storm":
		storms[tile_id] = turns.round_number + 2
		_refresh(tile_id)
		site_event.emit(tile_id, action)
		return "%s bị mưa bão trong 2 vòng" % title
	if action == "cancel_festival":
		festival_tile = -1
		festival_multiplier = 3.0
		_refresh(tile_id)
		site_event.emit(tile_id, action)
		return "Lễ hội tại %s đã kết thúc" % title
	# Round boundary countdown; expires at start of round N+3.
	outages[tile_id] = turns.round_number + 3
	_refresh(tile_id)
	site_event.emit(tile_id, "power_outage")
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
var dim_material: StandardMaterial3D
var original_colors: Dictionary = {}
const EFFECT_ICONS = {
	"fair": preload("res://assets/images/board/effects/fair.svg"),
	"gift": preload("res://assets/images/board/effects/gift.svg"),
	"coin": preload("res://assets/images/board/effects/coin.svg"),
	"festival": preload("res://assets/images/board/effects/festival.svg"),
	"storm": preload("res://assets/images/board/effects/storm.svg"),
	"outage": preload("res://assets/images/board/effects/outage.svg"),
	"shield": preload("res://assets/images/board/effects/shield.svg")
}

# Save loads and online snapshots may replace entire dictionaries without signals.
# Compare values, including model identities so a replacement gets its overlay.
var _last_view: Array = []
var _families: Dictionary = {}
var _related: Dictionary = {}
var _recheck: Dictionary = {}
enum View { OWNERS, LEVELS, MODELS, OUTAGES, STORMS, SHIELDS, FESTIVAL, MULTIPLIER, ROUND }

func _process(delta: float) -> void:
	visual_elapsed += delta
	if visual_elapsed < 0.15: return
	visual_elapsed = 0.0
	sync_visuals()

func sync_visuals() -> void:
	var state := [properties.property_owners, buildings.building_levels, buildings.building_models,
		outages, storms, shields, festival_tile, festival_multiplier, turns.round_number,City.fairs,City.closed,City.prizes,City.kind]
	if _recheck.is_empty() and state == _last_view: return
	var dirty := _recheck
	_recheck = {}
	if _last_view.is_empty() or _last_view.slice(9)!=state.slice(9):
		for id in _related: dirty[id] = true
	else:
		# Handle dictionary replacement, deletion, and in-place edits equally.
		for part in range(View.OWNERS,View.SHIELDS+1):
			var before: Dictionary = _last_view[part]
			var after: Dictionary = state[part]
			if before == after: continue
			var changed := before.duplicate()
			changed.merge(after)
			for id in changed:
				if before.get(id) == after.get(id): continue
				dirty[id] = true
				if part == View.OWNERS:
					# Ownership also affects district, station and utility rents.
					for sibling in _related.get(id,[]): dirty[sibling] = true
		if _last_view[View.FESTIVAL] != festival_tile or _last_view[View.MULTIPLIER] != festival_multiplier:
			dirty[_last_view[View.FESTIVAL]] = true
			dirty[festival_tile] = true
		if _last_view[View.ROUND] != turns.round_number:
			for id in outages: dirty[id] = true
			for id in storms: dirty[id] = true
	_last_view = state.duplicate(true)
	for id in dirty:
		if _related.has(id): _render_tile(id)

# The material overlay belongs to the individual instance. Shared GLB surfaces
# and all other houses with the same player color keep their original lighting.
func _power(tile_id: int, dim: bool) -> void:
	var root := buildings.building_models.get(tile_id) as Node3D
	if not is_instance_valid(root) or bool(root.get_meta("outage", false)) == dim:
		return
	root.set_meta("outage", dim)
	if dim_material == null:
		dim_material = StandardMaterial3D.new()
		dim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dim_material.albedo_color = Color(0.055, 0.095, 0.16, 0.58)
		dim_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for part in root.find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = dim_material if dim else null

func play_site_event(tile_id: int, action: String) -> void:
	var tile := board.get_node_or_null("Tile_%02d" % tile_id) as Node3D
	if tile == null or not bool(Engine.get_meta("ctp_night_fx", true)):
		return
	var previous := tile.get_node_or_null("EventBurst")
	if previous != null:
		tile.remove_child(previous)
		previous.queue_free()
	NightFx.new().at_tile(tile, tile_id, [], action)

func clear_bursts() -> void:
	for part in board.find_children("EventBurst", "MeshInstance3D", true, false):
		part.get_parent().remove_child(part)
		part.queue_free()

func _refresh(tile_id: int) -> void:
	# An immediate change may be undone before the next scheduled pass.
	_recheck[tile_id] = true
	_render_tile(tile_id)

func _render_tile(tile_id: int) -> void:
	var tile := board.get_node_or_null("Tile_%02d" % tile_id) as Node3D
	if tile == null or not properties.is_purchasable(tile_id):
		return
	var price := tile.get_node_or_null("TilePrice") as Label3D
	var owner: int = properties.get_owner_id(tile_id)
	var amount: int = properties.get_price(tile_id) if owner < 0 else properties.get_rent(tile_id)
	var flags: Array[String] = []
	if City.fairs.has(tile_id): flags.append("fair")
	if City.prizes.has(tile_id): flags.append("coin" if City.kind==City.DRAGON else "gift")
	if tile_id == festival_tile:
		flags.append("festival")
	if storm_remaining(tile_id) > 0:
		flags.append("storm")
	if remaining(tile_id) > 0 or City.closed.has(tile_id):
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
			if ceramic and board.has_method("show_price"):
				var holder: PlayerData = players.get_player(owner) if owner >= 0 else null
				var accent := holder.player_color if holder != null else Color.WHITE
				board.show_price(tile,price,owner >= 0,accent,flags)
			else:
				price.modulate = Color("#FFEA83") if flags.has("festival") and not flags.has("outage") else (Color("#263238") if tile.get_node_or_null("PropertySurface") == null else Color.WHITE)
				price.outline_modulate = Color("#263238")
				price.outline_size = 8 if tile.get_node_or_null("PropertySurface") != null or not flags.is_empty() else 0
	_power(tile_id, flags.has("outage"))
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
	var weather := tile.get_node_or_null("SiteAtmosphere")
	if weather != null:
		tile.remove_child(weather)
		weather.queue_free()
	if flags.is_empty():
		return
	NightFx.new().at_tile(tile, tile_id, flags)
	# Child of the tile: follows piano animation automatically.
	var root := Node3D.new()
	root.name = "EffectIcons"
	tile.add_child(root)
	for i in range(flags.size()):
		var icon := Sprite3D.new()
		icon.texture = EFFECT_ICONS[flags[i]]
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		if flags[i] in ["fair","coin","gift"]:
			icon.pixel_size=0.0054
			icon.no_depth_test=true
			icon.render_priority=3
		else: icon.pixel_size = 0.0038
		icon.position = Vector3((i - (flags.size() - 1) * 0.5) * 0.38, 0.56, 0)
		root.add_child(icon)
	root.scale = Vector3.ONE * 0.15
	var tween := root.create_tween()
	tween.tween_property(root, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
