extends RefCounted

# Preferences affect new games only. A save owns its own immutable choices.
const PATH := "user://architecture.cfg"
static var _prefs: ConfigFile

static func prefs() -> ConfigFile:
	if _prefs == null:
		_prefs = ConfigFile.new()
		_prefs.load(PATH)
	return _prefs

static func online() -> bool:
	return _read("online")

static func _read(key: String) -> bool:
	var current: Variant = prefs().get_value("classic",key,false)
	return current is bool and current

static func offline() -> Array[bool]:
	var values: Array[bool] = []
	for i in 6: values.append(_read(str(i)))
	return values

static func remember(key: String, classic: bool) -> void:
	prefs().set_value("classic",key,classic)
	if _prefs.save(PATH) != OK:
		push_warning("Không thể lưu lựa chọn công trình.")

static func restored(row: Dictionary, seat: int) -> bool:
	return bool(row.get("classic",int(row.get("character_id",seat)) >= 3))
