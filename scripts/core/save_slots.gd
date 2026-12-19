extends RefCounted
# Only slot IDs reach the filesystem. Names are display text, never paths.
const ROOT := "user://saves_v38/"
const MAX_SIZE := 1536 * 1024
const LEGACY := "legacy"

static func _format(online: bool) -> Script:
	return load("res://scripts/network/online_checkpoint.gd" if online else "res://scripts/core/offline_checkpoint.gd")

static func folder(online: bool) -> String:
	return ROOT + ("online/" if online else "offline/")

static func _safe(id: String) -> bool:
	return id == LEGACY or (id.length() == 32 and id.is_valid_hex_number(false) and id == id.to_lower())

static func clean(value: String) -> String:
	return value.replace("\n"," ").replace("\r"," ").replace("\t"," ").strip_edges().left(40)

# Metadata only. Never retain a board, a screenshot or a room credential.
# A content hash, not the file date, guards against same-second replacement.
const CACHE_LIMIT := 512
static var _headers := {}

static func _summary(row: Dictionary) -> Dictionary:
	var state: Dictionary = row.data.get("snapshot",row.data)
	return {"title":row.title,"stamp":row.stamp,"auto":row.auto,"online":row.online,
		"round":state.round,"turn":state.turn,"seats":state.players.size()}

static func _read(path: String, online: bool, summary_only := false) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() < 44 or file.get_length() > MAX_SIZE:
		return {}
	var digest := file.get_buffer(32)
	var bytes := file.get_buffer(file.get_length()-32)
	if digest != _digest(bytes):
		return {}
	var token := ("net/" if online else "local/")+digest.hex_encode()
	if summary_only and _headers.has(token):
		return _headers[token].duplicate()
	var row: Variant = bytes_to_var(bytes)
	if not row is Dictionary or row.get("format") != 1 or row.get("online") != online:
		return {}
	if not row.get("title") is String or row.title != clean(row.title) or row.title.is_empty():
		return {}
	if not row.get("stamp") is int or row.stamp < 0 or not row.get("auto") is bool:
		return {}
	if not row.get("picture") is PackedByteArray or row.picture.size() > 262144:
		return {}
	if not row.get("data") is Dictionary or not _format(online)._valid(row.data):
		return {}
	if online and not summary_only:
		preload("res://scripts/pho_hoi/identity.gd").update_roster(row.data.roster, "character_id")
	if not _headers.has(token):
		if _headers.size()>=CACHE_LIMIT:
			_headers.erase(_headers.keys()[0])
		_headers[token] = _summary(row)
	return _headers[token].duplicate() if summary_only else row

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish()

static func fetch(online: bool, id: String) -> Dictionary:
	return _get_slot(online,id,false)

static func _get_slot(online: bool, id: String, summary_only: bool) -> Dictionary:
	if not _safe(id):
		return {}
	var base := folder(online)+id
	for ext in [".slot",".bak"]:
		var row := _read(base+ext,online,summary_only)
		if not row.is_empty():
			row["id"] = id
			row["backup"] = ext == ".bak"
			return row
	# Leave both originals intact for users who roll back to v2.5.
	if id == LEGACY and not FileAccess.file_exists(base+".hidden"):
		var fmt := _format(online)
		for path in [fmt.ORIGINAL,fmt.BACKUP]:
			var old: Dictionary = fmt._read(path)
			if not old.is_empty():
				var legacy := {"id":LEGACY, "title":"Trận cũ · v2.5", "stamp":FileAccess.get_modified_time(path)*1000000,
					"auto":false, "online":online, "data":old, "backup":path == fmt.BACKUP, "picture":PackedByteArray()}
				if not summary_only: return legacy
				var meta := _summary(legacy)
				meta["id"]=id
				meta["backup"]=legacy.backup
				return meta
	return {}

static func list_all(online: bool) -> Array[Dictionary]:
	return _list(online,false)

static func summaries(online: bool) -> Array[Dictionary]:
	return _list(online,true)

static func _list(online: bool, summary_only: bool) -> Array[Dictionary]:
	var ids := {LEGACY:true}
	var rows: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(folder(online)):
		for file in DirAccess.get_files_at(ProjectSettings.globalize_path(folder(online))):
			if file.get_extension() in ["slot","bak"]:
				ids[file.get_basename()] = true
	for id in ids:
		var row := _get_slot(online,id,summary_only)
		if not row.is_empty():
			rows.append(row)
	rows.sort_custom(func(a,b): return a.stamp > b.stamp or (a.stamp==b.stamp and a.id<b.id))
	return rows

static func latest(online: bool) -> Dictionary:
	for meta in summaries(online):
		var row := fetch(online,meta.id)
		if not row.is_empty(): return row
	return {}

static func newest() -> Dictionary:
	var a := latest(false)
	var b := latest(true)
	return b if b.get("stamp",-1) > a.get("stamp",-1) else a

static func put(online: bool, data: Dictionary, title: String = "", id: String = "", auto: bool = false, picture: PackedByteArray = PackedByteArray()) -> Error:
	if not _format(online)._valid(data):
		return ERR_INVALID_DATA
	var state: Dictionary = data.get("snapshot",data)
	title = clean(title)
	if auto:
		var match_key := str(state.get("journal_id",state.get("match_id","")))
		if match_key.is_empty():
			return ERR_INVALID_DATA
		id = ("auto/"+match_key).sha256_text().left(32)
		title = "Tự lưu · " + str(state.players[0].player_name)
		var previous := fetch(online,id)
		if not previous.is_empty():
			title = previous.title
	elif id.is_empty():
		id = Crypto.new().generate_random_bytes(16).hex_encode()
		if FileAccess.file_exists(folder(online)+id+".slot"):
			return ERR_ALREADY_EXISTS
	else:
		var target := fetch(online,id)
		if target.is_empty() or target.auto:
			return ERR_INVALID_PARAMETER
		if title.is_empty():
			title = target.title
	if title.is_empty():
		title = "Vòng %d · Lượt %d" % [state.round,state.turn]
	return _write(online,id,{"title":clean(title),"stamp":int(Time.get_unix_time_from_system()*1000000.0),
		"online":online,"data":data,"auto":auto,"picture":picture if picture.size() <= 262144 else PackedByteArray()})

static func rename_slot(online: bool, id: String, title: String) -> Error:
	var row := fetch(online,id)
	if row.is_empty() or clean(title).is_empty():
		return ERR_INVALID_PARAMETER
	row.title = clean(title)
	return _write(online,id,row)

static func _write(online: bool, id: String, row: Dictionary) -> Error:
	if not _safe(id):
		return ERR_INVALID_PARAMETER
	var err := DirAccess.make_dir_recursive_absolute(folder(online))
	if err != OK:
		return err
	var base := folder(online)+id
	var dest := base+".slot"
	var prev := base+".bak"
	var tmp := base+".tmp"
	row.erase("id")
	row.erase("backup")
	row["format"] = 1
	var bytes := var_to_bytes(row)
	if bytes.size()+32 > MAX_SIZE:
		return ERR_INVALID_DATA
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_buffer(_digest(bytes))
	file.store_buffer(bytes)
	file.flush()
	err = file.get_error()
	file.close()
	if err == OK and _read(tmp,online).is_empty():
		err = ERR_FILE_CORRUPT
	if err == OK and FileAccess.file_exists(dest):
		if _read(dest,online).is_empty():
			err = DirAccess.remove_absolute(dest)
		else:
			if FileAccess.file_exists(prev):
				err = DirAccess.remove_absolute(prev)
			if err == OK:
				err = DirAccess.rename_absolute(dest,prev)
	if err == OK:
		err = DirAccess.rename_absolute(tmp,dest)
	if err != OK:
		DirAccess.remove_absolute(tmp)
	return err

static func remove(online: bool, id: String) -> Error:
	if fetch(online,id).is_empty():
		return ERR_DOES_NOT_EXIST
	var base := folder(online)+id
	if id == LEGACY:
		var err := DirAccess.make_dir_recursive_absolute(folder(online))
		if err != OK:
			return err
		var marker := FileAccess.open(base+".hidden",FileAccess.WRITE)
		if not marker:
			return FileAccess.get_open_error()
		marker.close()
	for ext in [".bak",".slot"]:
		if FileAccess.file_exists(base+ext):
			var err := DirAccess.remove_absolute(base+ext)
			if err != OK:
				return err
	return OK

static func date_text(row: Dictionary) -> String:
	var dt := Time.get_datetime_dict_from_unix_time(int(row.stamp/1000000.0)+int(Time.get_time_zone_from_system().bias)*60)
	return "%02d/%02d/%04d   %02d:%02d" % [dt.day,dt.month,dt.year,dt.hour,dt.minute]
