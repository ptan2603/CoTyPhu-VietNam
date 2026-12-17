extends RefCounted

# Stable order for saved games and network seats. Append future entries at the end.
const NAMES := ["Đại Gia", "Nữ Doanh Nhân", "Anh Nông Dân", "Cô Sinh Viên", "Ông Chủ Quán", "Ninja", "Robot", "Mèo Thần Tài"]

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
