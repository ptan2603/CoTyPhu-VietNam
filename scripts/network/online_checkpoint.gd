extends RefCounted

const SAVE := "user://online_match_v1.save"
const BACKUP := "user://online_match_v1.bak"
const PROFILE := "user://online_player_v1.id"
const VERSION := 1
const MAX_BYTES := 1024 * 1024


static func valid_digest(value: String) -> bool:
	return value.length() == 64 and value.is_valid_hex_number(false) and value == value.to_lower()


static func get_profile() -> String:
	if FileAccess.file_exists(PROFILE):
		var previous := FileAccess.get_file_as_string(PROFILE).strip_edges()
		if valid_digest(previous):
			return previous
	var token := Crypto.new().generate_random_bytes(32).hex_encode()
	if not valid_digest(token):
		return ""
	var f := FileAccess.open(PROFILE, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(token)
	f.flush()
	return token if f.get_error() == OK else ""


static func has_file() -> bool:
	return FileAccess.file_exists(SAVE) or FileAccess.file_exists(BACKUP)


static func load_match() -> Dictionary:
	var data := _read(SAVE)
	return data if not data.is_empty() else _read(BACKUP)


static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 4 or f.get_length() > MAX_BYTES:
		return {}
	var value: Variant = f.get_var(false)
	return value if f.get_error() == OK and value is Dictionary and _valid(value) else {}


static func save_match(data: Dictionary) -> Error:
	if not _valid(data):
		return ERR_INVALID_DATA
	var tmp := SAVE + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var(data, false)
	f.flush()
	var error := f.get_error()
	f.close()
	if error != OK or _read(tmp).is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return error if error != OK else ERR_FILE_CORRUPT
	var dest := ProjectSettings.globalize_path(SAVE)
	var backup := ProjectSettings.globalize_path(BACKUP)
	var staging := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(SAVE):
		if not _read(SAVE).is_empty():
			if FileAccess.file_exists(BACKUP):
				error = DirAccess.remove_absolute(backup)
				if error != OK:
					DirAccess.remove_absolute(staging)
					return error
			error = DirAccess.rename_absolute(dest, backup)
		else:
			error = DirAccess.remove_absolute(dest)
		if error != OK:
			DirAccess.remove_absolute(staging)
			return error
	error = DirAccess.rename_absolute(staging, dest)
	if error != OK and FileAccess.file_exists(BACKUP):
		DirAccess.rename_absolute(backup, dest)
	return error


static func _valid(data: Dictionary) -> bool:
	if data.get("version") != VERSION or not data.get("roster") is Array or not data.get("snapshot") is Dictionary:
		return false
	var roster: Array = data["roster"]
	var snap: Dictionary = data["snapshot"]
	if roster.size() < 2 or roster.size() > 6 or snap.get("schema_version") != 2 or snap.get("move_phase") not in [0, 2]:
		return false
	for key in ["owners", "buildings", "outages", "storms", "shields", "coupons", "inflation", "pending_target", "pending_card", "pending_debt"]:
		if not snap.get(key) is Dictionary:
			return false
	for key in ["pending_target", "pending_card", "pending_debt"]:
		if not snap[key].is_empty():
			return false
	for key in ["chance_deck", "fortune_deck"]:
		if not data.get(key) is Array or data[key].size() > 512:
			return false
		for card in data[key]:
			if not card is Dictionary:
				return false
	if not snap.get("players") is Array or snap["players"].size() != roster.size() or not snap.get("results") is Array:
		return false
	if snap.get("mode") not in [0, 1] or not _int_between(snap.get("time_limit_minutes"), 1, 180) or not _int_between(snap.get("active_player_id"), 0, roster.size() - 1):
		return false
	for key in ["turn", "round", "doubles_count", "festival_tile", "action_revision"]:
		if not snap.get(key) is int:
			return false
	if not _int_between(snap["festival_tile"], -1, 39) or not _int_between(snap["doubles_count"], 0, 2) or snap["round"] < 1 or snap["turn"] < 1:
		return false
	for key in ["status", "dice_text", "finish_reason"]:
		if not snap.get(key) is String:
			return false
	if not (snap.get("elapsed_seconds") is float or snap.get("elapsed_seconds") is int) or not is_finite(float(snap["elapsed_seconds"])) or float(snap["elapsed_seconds"]) < 0.0 or not snap.get("time_expired") is bool:
		return false
	if not (snap.get("festival_multiplier") is float or snap.get("festival_multiplier") is int) or not is_finite(float(snap["festival_multiplier"])):
		return false
	if not _int_between(data.get("starting_money", 1500), 100, 50000):
		return false
	var profiles: Dictionary = {}
	var colors: Dictionary = {}
	var characters: Dictionary = {}
	for seat in range(roster.size()):
		var member: Variant = roster[seat]
		var row: Variant = snap["players"][seat]
		if not member is Dictionary or not member.get("name") is String or String(member["name"]).is_empty() or String(member["name"]).length() > 24:
			return false
		var color: Variant = member.get("color_index", seat)
		if not _int_between(color, 0, 5) or colors.has(color):
			return false
		colors[color] = true
		var character: Variant = member.get("character_id", seat)
		if not _int_between(character, 0, 7) or characters.has(character):
			return false
		characters[character] = true
		if not row is Dictionary or row.get("player_id") != seat or row.get("player_name") != member["name"] or not _int_between(row.get("tile_position"), 0, 39):
			return false
		for key in ["money", "jail_turns", "jail_free_cards", "property_purchase_count"]:
			if not row.get(key) is int:
				return false
		if not row.get("taxable_income", 0) is int or int(row.get("taxable_income", 0)) < 0:
			return false
		for key in ["is_in_jail", "is_bankrupt"]:
			if not row.get(key) is bool:
				return false
		if not row.get("stats") is Dictionary or not row.get("owned_properties") is Array:
			return false
		if seat != 0:
			var profile := str(member.get("profile", ""))
			if not valid_digest(profile) or profiles.has(profile):
				return false
			profiles[profile] = true
	for tile in snap["owners"]:
		if not _int_between(tile, 0, 39) or not _int_between(snap["owners"][tile], -1, roster.size() - 1):
			return false
	var building_rules: Variant = snap.get("building_rules", 1)
	if not _int_between(building_rules, 1, 2):
		return false
	var max_level: int = 4 if building_rules == 2 else 5
	for tile in snap["buildings"]:
		if not _int_between(tile, 0, 39) or not _int_between(snap["buildings"][tile], 0, max_level):
			return false
	return true


static func _int_between(value: Variant, min_value: int, max_value: int) -> bool:
	return value is int and value >= min_value and value <= max_value
