extends RefCounted

const FILE := "user://offline_match_v1.save"
const BACKUP := "user://offline_match_v1.bak"
const LIMIT := 1024 * 1024

static func capture(game: Node) -> Dictionary:
	var players = game.player_manager
	var turns = game.turn_manager
	var effects = game.property_effects
	var rows: Array[Dictionary] = []
	for player in players.players:
		rows.append(player.to_dictionary())
	return {
		"version": 1, "match_id": game.offline_match_id, "asset_curve": game.journal.curve.duplicate(true),
		"setup": {"characters": players.character_ids.duplicate(), "profile_name": players.offline_profile_name, "profile_id": players.offline_profile_id, "count": players.get_player_count(), "starting_money": players.starting_money,
			"bot_count": players.offline_bot_seats.size(), "bot_difficulty": players.offline_bot_difficulty,
			"mode": int(turns.game_mode), "minutes": turns.time_limit_minutes},
		"players": rows, "active": players.active_player_index,
		"turn": turns.turn_number, "round": turns.round_number, "first_seat": turns.first_turn_seat,
		"end_turn": turns.can_end_turn(), "elapsed": turns.elapsed_seconds,
		"time_expired": turns.time_expired, "doubles": turns.consecutive_doubles,
		"rolled_double": turns.rolled_double,
		"status": turns.status_message, "dice": game.dice_label.text,
		"owners": game.property_manager.property_owners.duplicate(),
		"buildings": game.building_manager.building_levels.duplicate(),
		"festival": effects.festival_tile, "festival_multiplier": effects.festival_multiplier,
		"outages": effects.outages.duplicate(), "storms": effects.storms.duplicate(),
		"shields": effects.shields.duplicate(), "coupons": effects.rent_coupons.duplicate(),
		"inflation": effects.inflation.duplicate(),
		"chance_ids": _card_ids(game.card_manager.chance_deck),
		"fortune_ids": _card_ids(game.card_manager.fortune_deck)
	}

static func _card_ids(cards: Array) -> Array:
	var ids: Array = []
	for card in cards:
		ids.append(int(card.get("id", -1)))
	return ids

static func _restore_deck(ids: Array, catalog: Array) -> Array[Dictionary]:
	var by_id := {}
	for card in catalog:
		by_id[int(card.get("id", -1))] = card
	var cards: Array[Dictionary] = []
	for id in ids:
		if not by_id.has(id):
			return []
		cards.append(by_id[id])
	return cards

static func apply(game: Node, d: Dictionary) -> bool:
	var pm = game.player_manager
	var turns = game.turn_manager
	var effects = game.property_effects
	var properties = game.property_manager
	var buildings = game.building_manager
	var chance := _restore_deck(d["chance_ids"], game.card_manager.chance_cards)
	var fortune := _restore_deck(d["fortune_ids"], game.card_manager.fortune_cards)
	if chance.size() != d["chance_ids"].size() or fortune.size() != d["fortune_ids"].size():
		return false
	if d["players"].size() != pm.get_player_count():
		return false
	for row in d["players"]:
		var player: PlayerData = pm.get_player(row["player_id"])
		player.player_name = row["player_name"]
		player.money = row["money"]
		player.tile_position = row["tile_position"]
		player.taxable_income = row["taxable_income"]
		player.property_purchase_count = row["property_purchase_count"]
		player.is_in_jail = row["is_in_jail"]
		player.jail_turns = row["jail_turns"]
		player.jail_free_cards = row["jail_free_cards"]
		player.is_bankrupt = row["is_bankrupt"]
		player.stats.merge(row["stats"], true)
	properties.property_owners = d["owners"].duplicate()
	buildings.building_levels = d["buildings"].duplicate()
	for tile in properties.property_owners:
		var id: int = properties.get_owner_id(tile)
		pm.get_player(id).owned_properties.append(tile)
		properties.update_ownership_marker(tile)
		buildings.update_building_model(tile, false)
	effects.festival_tile = d["festival"]
	effects.festival_multiplier = d["festival_multiplier"]
	effects.outages = d["outages"].duplicate()
	effects.storms = d["storms"].duplicate()
	effects.shields = d["shields"].duplicate()
	effects.rent_coupons = d["coupons"].duplicate()
	effects.inflation = d["inflation"].duplicate()
	game.card_manager.chance_deck.assign(chance)
	game.card_manager.fortune_deck.assign(fortune)
	turns.turn_number = d["turn"]
	turns.round_number = d["round"]
	turns.first_turn_seat = int(d.get("first_seat", 0))
	turns.elapsed_seconds = d["elapsed"]
	turns.time_expired = d["time_expired"]
	turns.consecutive_doubles = d["doubles"]
	turns.rolled_double = d["rolled_double"]
	turns.last_tick_ms = Time.get_ticks_msec()
	pm.set_active_player(d["active"])
	pm.refresh_token_positions()
	for tile in properties.property_owners:
		effects._refresh(tile)
	for player in pm.players:
		player.data_changed.emit()
	turns.set_state(TurnManager.TurnState.WAITING_END_TURN if d["end_turn"] else TurnManager.TurnState.WAITING_ROLL)
	turns.set_message(d["status"])
	game.dice_label.text = d["dice"]
	game.update_tile_info()
	game.update_turn_interface()
	return true

static func exists() -> bool:
	return FileAccess.file_exists(FILE) or FileAccess.file_exists(BACKUP)

static func load_match() -> Dictionary:
	var data := _read(FILE)
	return data if not data.is_empty() else _read(BACKUP)

static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 4 or file.get_length() > LIMIT:
		return {}
	# store_var prefixes its payload size. Reject truncated files before decoding.
	var payload_size := file.get_32()
	if payload_size < 4 or payload_size != file.get_length() - 4:
		return {}
	var payload := file.get_buffer(payload_size)
	if payload.size() != payload_size:
		return {}
	var data: Variant = bytes_to_var(payload)
	return data if data is Dictionary and _valid(data) else {}

static func save_match(data: Dictionary) -> Error:
	if not _valid(data):
		return ERR_INVALID_DATA
	var temp := FILE + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var(data, false)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or _read(temp).is_empty():
		DirAccess.remove_absolute(temp)
		return error if error != OK else ERR_FILE_CORRUPT
	if FileAccess.file_exists(FILE):
		if not _read(FILE).is_empty():
			if FileAccess.file_exists(BACKUP):
				error = DirAccess.remove_absolute(BACKUP)
			if error == OK:
				error = DirAccess.rename_absolute(FILE, BACKUP)
		else:
			error = DirAccess.remove_absolute(FILE)
	if error == OK:
		error = DirAccess.rename_absolute(temp, FILE)
	if error != OK:
		DirAccess.remove_absolute(temp)
	return error

static func _int(v: Variant, low: int, high: int) -> bool:
	return v is int and v >= low and v <= high

static func _valid(d: Dictionary) -> bool:
	if d.get("version") != 1 or not d.get("setup") is Dictionary or not d.get("players") is Array:
		return false
	var s: Dictionary = d["setup"]
	var match_id: Variant = d.get("match_id", "")
	if not match_id is String or match_id.length() > 64:
		return false
	var profile_name: Variant = s.get("profile_name", "")
	var profile_id: Variant = s.get("profile_id", "")
	if not profile_name is String or profile_name.length() > 24 or not profile_id is String or profile_id not in ["", "local-player"]:
		return false
	var count: int = d["players"].size()
	if not _int(count, 2, 6) or s.get("count") != count or not _int(s.get("bot_count"), 0, count - 1) or not _int(s.get("bot_difficulty"), 0, 2):
		return false
	if not _int(s.get("starting_money"), 100, 50000) or not _int(s.get("mode"), 0, 1) or not _int(s.get("minutes"), 1, 180):
		return false
	if not _int(d.get("first_seat", 0), 0, count - 1) or not _int(d.get("active"), 0, count - 1) or not _int(d.get("doubles"), 0, 2):
		return false
	for key in ["turn", "round"]:
		if not _int(d.get(key), 1, 1000000000):
			return false
	for key in ["end_turn", "rolled_double", "time_expired"]:
		if not d.get(key) is bool:
			return false
	for key in ["dice", "status"]:
		if not d.get(key) is String or d[key].length() > 2048:
			return false
	if not d.get("elapsed") is float or not is_finite(d["elapsed"]) or d["elapsed"] < 0.0:
		return false
	for i in range(count):
		var row: Variant = d["players"][i]
		if not row is Dictionary or row.get("player_id") != i or not row.get("player_name") is String or row["player_name"].is_empty() or row["player_name"].length() > 64:
			return false
		if not _int(row.get("tile_position"), 0, 39) or not row.get("stats") is Dictionary or row["stats"].size() > 100:
			return false
		for key in ["money", "taxable_income", "property_purchase_count", "jail_turns", "jail_free_cards"]:
			if not _int(row.get(key), 0, 10000000000):
				return false
		for key in ["is_in_jail", "is_bankrupt"]:
			if not row.get(key) is bool:
				return false
		for key in row["stats"]:
			if not key is String or not _int(row["stats"][key], 0, 10000000000):
				return false
	for key in ["owners", "buildings", "outages", "storms", "shields", "coupons", "inflation"]:
		if not d.get(key) is Dictionary or d[key].size() > 40:
			return false
		for id in d[key]:
			if not _int(id, 0, (count - 1) if key in ["coupons", "inflation"] else 39):
				return false
			var v: Variant = d[key][id]
			match key:
				"owners":
					if not _int(v, 0, count - 1) or d["players"][v]["is_bankrupt"] or str(BoardDataManager.get_tile(id).get("type", "")) not in ["property", "station", "utility"]:
						return false
				"buildings":
					if not d["owners"].has(id) or not _int(v, 0, BuildingManager.HOTEL_LEVEL) or BoardDataManager.get_tile(id).get("type") != "property":
						return false
				"outages", "storms":
					if not _int(v, 0, 1000000000):
						return false
				_:
					if not v is bool:
						return false
	if not _int(d.get("festival"), -1, 39) or not (d.get("festival_multiplier") is float or d.get("festival_multiplier") is int) or not (float(d["festival_multiplier"]) >= 3.0 and float(d["festival_multiplier"]) <= 6.0):
		return false
	for key in ["chance_ids", "fortune_ids"]:
		if not d.get(key) is Array or d[key].size() > 256:
			return false
		var seen := {}
		for id in d[key]:
			if not _int(id, 0, 1000000) or seen.has(id):
				return false
			seen[id] = true
	return true
