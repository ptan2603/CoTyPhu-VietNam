extends RefCounted
# Stable IDs stored in offline saves, in machine order (not character order).
enum { INVESTOR, PLANNER, BUILDER, TRADER, CAREFUL, BLOCKER }
const NAMES:=["Nhà đầu tư","Nhà chiến lược","Đại gia","Thương gia","Thận trọng","Phá đám"]
const NOTES:=[
	"Mua nhiều đất còn trống để mở rộng nguồn thu.",
	"Gom đủ nhóm màu và giữ các bộ đất khi bán.",
	"Dành vốn nâng nhà, ưu tiên ô có thể xây tiếp.",
	"Gom bến xe, điện nước và săn đất giảm giá.",
	"Giữ tiền trả thuê, hạn chế mua khi phía trước có rủi ro.",
	"Chặn ô cuối mà đối thủ cần để hoàn thành bộ."
]
const LEVELS:=["Dễ","Vừa","Khó"]
const LEVEL_NOTES:=["Mua đơn giản, xây từng nhà.","Cân nhắc giá, nhóm màu và hiệu ứng.","Ước lượng rủi ro, chọn cách bán và tính đường thắng."]

static func title(id:int) -> String:
	return NAMES[id] if id>=0 and id<NAMES.size() else "Ngẫu nhiên"

static func valid(ids:Variant,count:int) -> bool:
	if not ids is Array or ids.size()!=count: return false
	for id in ids:
		if not id is int or id<0 or id>=NAMES.size(): return false
	return true

static func assign(picks:Array,count:int,randomize_open:bool=true) -> Array[int]:
	var ids:Array[int]=[]
	var free:=range(NAMES.size())
	for i in count:
		var value:int=picks[i] if i<picks.size() and picks[i] is int else -1
		if value<0 or value>=NAMES.size(): value=-1
		ids.append(value)
		free.erase(value)
	# Separate generator. Assigning personalities must never advance the dice RNG.
	var rng:=RandomNumberGenerator.new()
	for i in count:
		if ids[i]!=-1: continue
		var at:=rng.randi_range(0,free.size()-1) if randomize_open else 0
		ids[i]=free.pop_at(at)
	return ids
