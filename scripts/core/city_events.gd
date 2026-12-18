extends RefCounted
const Rules = preload("res://scripts/core/match_rules.gd")
enum { TET, BOOM, CRISIS, RAIN, BUILD, SHOP }
const EVENTS := [
	["Tết Nguyên Đán", "Thưởng Xuất phát ×2", "#ffb58e"],
	["Bùng nổ bất động sản", "Tiền thuê +25%", "#79e4bb"],
	["Khủng hoảng kinh tế", "Tiền thuê −25%", "#ff9696"],
	["Mùa mưa", "Thuê đất xanh lá, xanh dương −50%", "#83cbff"],
	["Kích cầu xây dựng", "Xây nhà và khách sạn −25%", "#ffda81"],
	["Ngày hội mua sắm", "Mua đất trống −20%", "#f5b6eb"]
]
const BENEFITS := {"rent_pass":"Miễn thuê", "double_go":"Xuất phát ×2", "build_coupon":"Xây −50%", "insurance":"Bảo hiểm"}
static var kind := -1
static var last := -1
static var seen := 0
static var perks := {}
static var rng := RandomNumberGenerator.new()

# One authoritative draw per cycle. Clients and restored games adopt the snapshot.
static func advance(n:int) -> bool:
	if n<=seen: return false
	seen=n
	var before:=kind
	if not Rules.active.get("events",false) or n%3==2:
		kind=-1
	elif n%3==0:
		var pool:=[BOOM,CRISIS,BUILD,SHOP]
		if Rules.active.salary>0: pool.append(TET)
		if Rules.active.disasters: pool.append(RAIN)
		pool.erase(last)
		kind=pool[rng.randi_range(0,pool.size()-1)]
		last=kind
	return kind!=before

static func remaining() -> int:
	return 0 if kind<0 else 2-seen%3

static func capture() -> Dictionary:
	return {"kind":kind,"last":last,"perks":perks.duplicate(true)}

static func restore(state:Dictionary={},n:int=0) -> void:
	kind=state.get("kind",-1)
	last=state.get("last",-1)
	seen=n
	perks=state.get("perks",{}).duplicate(true)

static func valid(d:Variant,n:int,count:int,r:Dictionary) -> bool:
	if not d is Dictionary or not d.get("perks") is Dictionary: return false
	for k in ["kind","last"]:
		if not d.get(k) is int or d[k]<-1 or d[k]>=EVENTS.size(): return false
	if d.kind>=0:
		if not r.get("events",false) or n<3 or n%3==2 or d.last!=d.kind: return false
		if (d.kind==RAIN and not r.disasters) or (d.kind==TET and r.salary==0): return false
	for seat in d.perks:
		if not seat is int or seat<0 or seat>=count or not d.perks[seat] is Dictionary: return false
		for k in d.perks[seat]:
			if not BENEFITS.has(k) or not d.perks[seat][k] is bool or not d.perks[seat][k]: return false
	return true

static func grant(seat:int,key:String) -> String:
	if not perks.has(seat): perks[seat]={}
	if has(seat,key): return "Đang giữ thẻ %s · Không cộng dồn"%BENEFITS[key]
	perks[seat][key]=true
	return "Đã nhận thẻ %s · Tự dùng một lần"%BENEFITS[key]

static func has(seat:int,key:String) -> bool:
	return perks.has(seat) and perks[seat].has(key)

static func spend(seat:int,key:String) -> bool:
	if not has(seat,key): return false
	perks[seat].erase(key)
	if perks[seat].is_empty(): perks.erase(seat)
	return true

static func salary(base:int,seat:int) -> int:
	return base * (2 if kind==TET else 1) * (2 if has(seat,"double_go") else 1)

static func construction(unit:int,seat:int) -> int:
	return ceili(unit*(0.75 if kind==BUILD else 1.0)*(0.5 if has(seat,"build_coupon") else 1.0))

static func rent(tile_id:int) -> float:
	match kind:
		BOOM: return 1.25
		CRISIS: return 0.75
		RAIN:
			if BoardDataManager.get_tile(tile_id).get("group","") in ["blue","green"]: return 0.5
	return 1.0
