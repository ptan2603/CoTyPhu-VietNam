extends RefCounted

# Stable order for saved games and network seats. Append future entries at the end.
const LEGACY_COUNT := 12
const NAMES := ["Bé Dứa", "Bạn Khỉ", "Gojo", "Mèo Chớp", "Nữ Hoàng Nile", "Sao Băng", "Stitch", "Thuyền Trưởng Sọ"]

static func assign_seats(requested: Array, count: int) -> Array[int]:
	var result: Array[int] = []
	for i in count:
		var wanted: Variant = requested[i] if i < requested.size() else -1
		result.append(wanted if wanted is int and wanted >= 0 and wanted < NAMES.size() and not result.has(wanted) else -1)
	for i in count:
		if result[i] >= 0:
			continue
		for candidate in NAMES.size():
			if not result.has(candidate):
				result[i] = candidate
				break
	return result

# Each roster is validated before migration. Preserve existing seats 0..7 first.
static func update_roster(rows: Array, field: String) -> void:
	var ids: Array[int] = []
	for i in rows.size():
		ids.append(int(rows[i].get(field, i)))
	var mapped := assign_seats(ids, ids.size())
	for i in rows.size():
		if mapped[i] != ids[i]:
			rows[i][field] = mapped[i]
