extends RefCounted

# Only completed matches live here. No saved games or reconnect credentials.
const Identity = preload("res://scripts/network/online_checkpoint.gd")
const FILE := "user://pho_hoi_matches_v23.json"
const BACKUP := FILE + ".bak"
const LIMIT := 32 * 1024 * 1024
const SCOPES := ["Online", "Offline", "Đấu máy"]
const METRICS := ["rent_received", "rent_paid", "dice_rolls", "doubles", "jail_entries", "built", "hotels_built", "festivals", "tax_paid", "money_earned", "money_spent", "liquidated"]
const MEDALS := [
	["Chiến thắng đầu tiên", "Thắng trọn vẹn", "wins", 1],
	["Chủ phố", "Thu tiền thuê", "rent_received", 3000],
	["Kiến trúc sư", "Xây hoặc nâng cấp", "built", 20],
	["Ông chủ khách sạn", "Xây khách sạn", "hotels_built", 3],
	["Đôi may mắn", "Tung xúc xắc đôi", "doubles", 10],
	["Đêm hội", "Tổ chức lễ hội", "festivals", 5],
	["Đại gia", "Tài sản cuối trận cao nhất", "best", 5000],
	["Bất bại", "Thắng liên tiếp", "streak", 3]
]

static func public_key(digest: String) -> String:
	return ("pho-hoi/standings/1/" + digest).sha256_text().left(32)

static func my_key() -> String:
	var profile := Identity.get_profile()
	return public_key(profile.sha256_text()) if not profile.is_empty() else ""

static func _num(n: Variant, cap: int = 1000000000000) -> bool:
	return (n is int or n is float) and is_finite(n) and n >= 0 and n <= cap and floor(n) == n

static func _key(id: Variant) -> bool:
	return id is String and id.length() == 32 and id.is_valid_hex_number(false) and id == id.to_lower()

static func valid_curve(points: Variant, count: int) -> bool:
	if not points is Array or points.size() > 128:
		return false
	var prev := -1
	for point in points:
		if not point is Array or point.size() != count + 1:
			return false
		for n in point:
			if not _num(n):
				return false
		if int(point[0]) <= prev:
			return false
		prev = int(point[0])
	return true

static func valid(entry: Variant) -> bool:
	if not entry is Dictionary or entry.size() != 9 or not _key(entry.get("id")):
		return false
	if not _num(entry.get("scope"), 2) or not _num(entry.get("mode"), 1):
		return false
	if not _num(entry.get("ended"), 253402214399) or not _num(entry.get("seconds")) or not _num(entry.get("rounds"), 1000000000):
		return false
	if not entry.get("reason") is String or entry.get("reason") not in ["survival", "station_monopoly", "time_limit", "other"]:
		return false
	var rows: Variant = entry.get("rows")
	if not rows is Array or rows.size() < 2 or rows.size() > 6 or not valid_curve(entry.get("curve"), rows.size()):
		return false
	var keys := {}
	var seats := {}
	var bots := 0
	var leaders := 0
	for row in rows:
		if not row is Dictionary or row.size() != 12 or not _key(row.get("key")) or keys.has(row.key):
			return false
		if not _num(row.get("seat"), rows.size()-1) or seats.has(int(row.seat)) or not _num(row.get("face"),7):
			return false
		keys[row.key] = true
		seats[int(row.seat)] = true
		if not row.get("bot") is bool or not row.get("out") is bool or not row.get("name") is String or row.name.is_empty() or row.name.length() > 64:
			return false
		if row.name.contains("\n") or row.name.contains("\r") or row.name.contains("\t"):
			return false
		if not _num(row.get("rank"),rows.size()) or row.rank < 1:
			return false
		if row.rank == 1 and not row.out:
			leaders += 1
		if row.bot:
			bots += 1
		for k in ["cash","total","lots","hotels"]:
			if not _num(row.get(k)):
				return false
		if row.cash > row.total or row.lots > 40 or row.hotels > row.lots:
			return false
		if not row.get("stats") is Dictionary or row.stats.size() != METRICS.size():
			return false
		for metric in METRICS:
			if not _num(row.stats.get(metric)):
				return false
		if row.stats.doubles > row.stats.dice_rolls or row.stats.hotels_built > row.stats.built:
			return false
		if entry.curve.is_empty() or entry.curve[-1][0] != entry.rounds or entry.curve[-1][int(row.seat)+1] != row.total:
			return false
	return leaders > 0 and bots < rows.size() and (bots > 0) == (entry.scope == 2)

static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > LIMIT:
		return {}
	var parser := JSON.new()
	if parser.parse(f.get_as_text()) != OK:
		return {}
	var data: Variant = parser.data
	if not data is Dictionary or data.size() != 2 or data.get("format") != "NSCT-23" or not data.get("matches") is Array:
		return {}
	var seen := {}
	for entry in data.matches:
		if not valid(entry) or seen.has(entry.id):
			return {}
		seen[entry.id] = true
	return data

static func load_book() -> Dictionary:
	var book := _read(FILE)
	if not book.is_empty():
		return book
	book = _read(BACKUP)
	if not book.is_empty():
		return book
	if FileAccess.file_exists(FILE) or FileAccess.file_exists(BACKUP):
		return {}
	return {"format":"NSCT-23","matches":[]}

static func _write(path: String, book: Dictionary) -> Error:
	var raw := JSON.stringify(book)
	if raw.to_utf8_buffer().size() > LIMIT:
		return ERR_OUT_OF_MEMORY
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(raw)
	f.flush()
	var err := f.get_error()
	f.close()
	return err

static func _commit(book: Dictionary) -> Error:
	var tmp := FILE + ".tmp"
	var err := _write(tmp, book)
	if err != OK or _read(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return err if err != OK else ERR_FILE_CORRUPT
	if FileAccess.file_exists(FILE):
		if _read(FILE).is_empty():
			err = DirAccess.remove_absolute(FILE)
		else:
			if FileAccess.file_exists(BACKUP):
				err = DirAccess.remove_absolute(BACKUP)
			if err == OK:
				err = DirAccess.rename_absolute(FILE, BACKUP)
	if err == OK:
		err = DirAccess.rename_absolute(tmp, FILE)
	if err != OK:
		DirAccess.remove_absolute(tmp)
	return err

static func merge(incoming: Array) -> int:
	var book := load_book()
	if book.is_empty():
		return -1
	var ids := {}
	for item in book.matches:
		ids[item.id] = true
	var added := 0
	for item in incoming:
		if not valid(item):
			return -1
		if not ids.has(item.id):
			book.matches.append(item)
			ids[item.id] = true
			added += 1
	if added > 0:
		book.matches.sort_custom(func(a,b): return a.ended > b.ended or (a.ended == b.ended and a.id > b.id))
		if _commit(book) != OK:
			return -1
	return added

static func import_file(path: String) -> int:
	var book := _read(path)
	return -1 if book.is_empty() else merge(book.matches)

static func export_file(path: String) -> Error:
	if not path.to_lower().ends_with(".json") or path.simplify_path().to_lower().begins_with(OS.get_user_data_dir().simplify_path().to_lower() + "/"):
		return ERR_INVALID_PARAMETER
	var book := load_book()
	if book.is_empty():
		return ERR_FILE_CORRUPT
	return _write(path,book)

static func table(entries: Array, scope: int, allowed: Array = []) -> Array:
	var by_key := {}
	# Entries are newest first. Rebuild in chronological order for streaks and renames.
	for i in range(entries.size()-1, -1, -1):
		var entry: Dictionary = entries[i]
		if int(entry.scope) != scope:
			continue
		var winners := 0
		for row in entry.rows:
			if row.rank == 1 and not row.out:
				winners += 1
		for row in entry.rows:
			if not allowed.is_empty() and not allowed.has(row.key):
				continue
			if not by_key.has(row.key):
				var stats := {"key":row.key,"bot":row.bot,"played":0,"wins":0,"losses":0,"ties":0,"best":0,"out":0,"seconds":0,"run":0,"streak":0,"capital":0,"lots":0}
				for metric in METRICS:
					stats[metric] = 0
				by_key[row.key] = stats
			var s: Dictionary = by_key[row.key]
			s.name = row.name
			s.face = int(row.face)
			s.played += 1
			s.seconds += int(entry.seconds)
			s.capital += int(row.total)
			s.lots += int(row.lots)
			s.best = maxi(s.best,int(row.total))
			s.out += int(row.out)
			for metric in METRICS:
				s[metric] += int(row.stats[metric])
			var won: bool = row.rank == 1 and not row.out and winners == 1
			s.run = s.run + 1 if won else 0
			s.streak = maxi(s.run,s.streak)
			if won:
				s.wins += 1
			elif row.rank == 1 and not row.out:
				s.ties += 1
			else:
				s.losses += 1
			s.rate = 100.0 * s.wins / s.played
	var rows := by_key.values()
	rows.sort_custom(func(a,b):
		for field in ["wins","rate","best"]:
			if a[field] != b[field]:
				return a[field] > b[field]
		return a.key < b.key)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var p: Dictionary = rows[maxi(0,i-1)]
		r.place = p.place if i > 0 and r.wins == p.wins and r.rate == p.rate and r.best == p.best else i+1
	return rows
