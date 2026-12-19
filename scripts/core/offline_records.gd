extends RefCounted

const FILE := "user://offline_records_v3.json"
const BACKUP := "user://offline_records_v3.bak"
const HISTORY_LIMIT := 30
const MAX_FILE_BYTES := 8 * 1024 * 1024
const PROFILE_ID := "local-player"

static func new_match_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_FILE_BYTES:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {}
	var raw: Variant = parser.data
	if not raw is Dictionary or raw.get("version") != 1 or not raw.get("profile_name") is String or not raw.get("history") is Array:
		return {}
	for entry in raw["history"]:
		if not entry is Dictionary or not entry.get("id") is String or not entry.get("players") is Array:
			return {}
		for row in entry["players"]:
			if not row is Dictionary:
				return {}
	if raw.has("profile_stats") != raw.has("recorded_matches"):
		return {}
	if raw.has("profile_stats"):
		if not raw["profile_stats"] is Dictionary or not raw["recorded_matches"] is Dictionary:
			return {}
		var stats: Dictionary = raw["profile_stats"]
		for key in ["played", "wins", "ties"]:
			var n: Variant = stats.get(key)
			if not (n is float or n is int) or not is_finite(float(n)) or n < 0 or n > 1000000000 or floor(float(n)) != float(n):
				return {}
		if int(stats["wins"]) + int(stats["ties"]) > int(stats["played"]):
			return {}
	return raw

static func load_records() -> Dictionary:
	var data := _read(FILE)
	if data.is_empty():
		data = _read(BACKUP)
	if data.is_empty():
		data = {"version": 1, "profile_name": "", "history": []}
	if not data.has("profile_stats"):
		data["profile_stats"] = {"played": 0, "wins": 0, "ties": 0}
		data["recorded_matches"] = {}
	# Migrate only the matches still in the v1.5.1 history. The lifetime ledger
	# is independent of the display list and survives the 30-match trim.
	for entry in data["history"]:
		_count_match(data, entry["id"], entry["players"],entry.get("mode","")=="Đồng đội")
	return data

static func _count_match(data: Dictionary, id: String, players: Array, team:bool=false) -> void:
	var recorded: Dictionary = data["recorded_matches"]
	if id.is_empty() or recorded.has(id):
		return
	recorded[id] = true
	var my_row: Dictionary = {}
	var winners: int = 0
	for row in players:
		if int(row.get("rank", 0)) == 1 and not bool(row.get("bankrupt", false)):
			winners += 1
		if row.get("profile") == PROFILE_ID and not bool(row.get("bot", false)):
			my_row = row
	if my_row.is_empty():
		return
	var stats: Dictionary = data["profile_stats"]
	stats["played"] = int(stats["played"]) + 1
	if int(my_row.get("rank", 0)) == 1 and (team or not bool(my_row.get("bankrupt", false))):
		var key := "wins" if team or winners == 1 else "ties"
		stats[key] = int(stats[key]) + 1

static func stats_summary(data: Dictionary) -> Dictionary:
	var raw: Dictionary = data["profile_stats"]
	var played := int(raw["played"])
	var wins := int(raw["wins"])
	var ties := int(raw["ties"])
	return {"played": played, "wins": wins, "ties": ties, "losses": played - wins - ties,
		"win_rate": float(wins) * 100.0 / float(played) if played > 0 else 0.0}

static func _write(data: Dictionary) -> Error:
	var temp := FILE + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK and _read(temp).is_empty():
		error = ERR_FILE_CORRUPT
	if error == OK and FileAccess.file_exists(FILE):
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

static func clean_name(value: String) -> String:
	return value.replace("\r", " ").replace("\n", " ").replace("\t", " ").strip_edges().left(24)

static func save_profile(value: String) -> Error:
	var name_value := clean_name(value)
	if name_value.is_empty():
		return ERR_INVALID_PARAMETER
	var data := load_records()
	data["profile_name"] = name_value
	return _write(data)

static func record_match(id: String, profile_id: String, rows: Array[Dictionary], bot_seats: Array[int], mode: String, reason: String, rounds: int, elapsed: float) -> Error:
	if id.is_empty() or rows.is_empty():
		return ERR_INVALID_PARAMETER
	var data := load_records()
	var history: Array = data["history"]
	if data["recorded_matches"].has(id):
		return OK
	var results: Array[Dictionary] = []
	for row in rows:
		var seat := int(row["id"])
		results.append({"name": row["name"], "rank": row["rank"], "cash": row["cash"], "total": row["total"],
			"bankrupt": row["bankrupt"], "bot": seat in bot_seats, "profile": profile_id if seat == 0 and seat not in bot_seats else ""})
	_count_match(data, id, results,mode=="Đồng đội")
	history.push_front({"id": id, "ended_at": int(Time.get_unix_time_from_system()), "mode": mode,
		"reason": reason, "rounds": rounds, "duration": int(elapsed), "players": results})
	if history.size() > HISTORY_LIMIT:
		history.resize(HISTORY_LIMIT)
	return _write(data)
