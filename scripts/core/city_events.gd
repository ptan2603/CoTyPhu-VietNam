extends RefCounted
const Rules = preload("res://scripts/core/match_rules.gd")
enum { TET, TOUR, SHARE, GALE, BUILD, SHOP, BUS, SUPPORT, POWER, LUCK, TAX, GIFTS, FAIR, WALK, LAKE, DRAGON, FLOAT }
const EVENTS := [
	["Tết Nguyên Đán","Thưởng Xuất phát ×2","#ffb58e"],
	["Mùa du lịch","Tiền thuê khách sạn +30%","#80ddfa"],
	["Chia sẻ thịnh vượng","Mỗi người nhận $150 một lần","#79e4bb"],
	["Siêu bão","4 ô đất ngừng thu tiền thuê","#83cbff"],
	["Kích cầu xây dựng","Xây nhà và khách sạn −25%","#ffda81"],
	["Ngày hội mua sắm","Mua đất trống −20%","#f5b6eb"],
	["Tuần lễ giao thông","Tiền thuê bến xe ×2","#91caff"],
	["Hỗ trợ tài chính","Người ít tài sản nhất nhận $250","#98ebce"],
	["Thiếu hụt năng lượng","Tiền thuê điện và nước ×2","#ffd27e"],
	["Ngày may mắn","Mỗi lần tung đôi nhận $100","#ffaba6"],
	["Thuế tài sản","Thu $15 mỗi tài sản, tối đa $150","#ff9c97"],
	["Cơn mưa quà tặng","5 hộp quà · Dừng đúng ô để nhận","#e6bbff"],
	["Hội chợ đèn lồng","3 ô thuê ×2,5 đến hết trận","#ffc77d"],
	["Đêm phố đi bộ","Mua đất được tặng $50","#ffbf97"],
	["Lễ hội Hồ Gươm","Mỗi chủ đất nhận một lá chắn","#83e2ce"],
	["Cầu Rồng phun lửa","5 đồng xu · Mỗi xu trị giá $100","#ffcf76"],
	["Chợ nổi đầu mùa","Hoàn 20% tiền xây, tối đa $150/vòng","#90e7bf"]
]
const BENEFITS := {"rent_pass":"Miễn thuê","double_go":"Xuất phát ×2","build_coupon":"Xây −50%","insurance":"Bảo hiểm",
	"gold":"Khiên vàng","cashback":"Hoàn tiền","magnet":"Nam châm","sponsor":"Tài trợ","preserve":"Bảo toàn","delay":"Gia hạn","rescue":"Cơ hội 2","traffic":"Kẹt xe"}
static var kind := -1
static var last := -1
static var seen := 0
static var perks := {}
static var rng := RandomNumberGenerator.new()
static var fairs:Array=[]
static var closed:Array=[]
static var prizes:Array=[]
static var magnets:Dictionary={}
static var rebates:Dictionary={}
static var loans:Dictionary={}
static var origin:=0

static func land() -> Array:
	var ids:=[]
	for i in 40:
		if BoardDataManager.get_tile(i).get("type")=="property": ids.append(i)
	ids.shuffle()
	return ids

# Only called by the local game or the host before the first turn.
static func begin() -> void:
	if Rules.active.events and Rules.active.city==0:
		fairs=land().slice(0,3)

static func advance(n:int,game:Node=null) -> bool:
	if n<=seen: return false
	seen=n
	rebates.clear()
	for seat in magnets.keys():
		if n>=magnets[seat]:
			spend(seat,"magnet")
			magnets.erase(seat)
	var before:=kind
	if not Rules.active.events or n%3==2:
		kind=-1
		closed.clear()
		prizes.clear()
	elif n%3==0:
		var pool:=[TOUR,SHARE,BUILD,SHOP,BUS,SUPPORT,POWER,LUCK,GIFTS]
		if Rules.active.property: pool.append(TAX)
		if Rules.active.salary>0: pool.append(TET)
		if Rules.active.disasters: pool.append(GALE)
		pool.erase(last)
		var city:int=Rules.active.city
		kind=FAIR+city if city>0 and n%9==6 else pool[rng.randi_range(0,pool.size()-1)]
		last=kind
		if game: activate(game)
	return kind!=before

static func activate(game:Node) -> void:
	closed.clear()
	prizes.clear()
	if kind==GALE: closed=land().slice(0,4)
	if kind in [GIFTS,DRAGON]: prizes=land().slice(0,5)
	var poorest:=[]
	var low:=2147483647
	for p in game.player_manager.players:
		if p.is_bankrupt: continue
		match kind:
			SHARE: p.add_money(150)
			SUPPORT:
				var total:int=p.money
				for id in p.owned_properties: total+=game.property_manager.get_asset_value(id)
				if total<low:
					low=total
					poorest.clear()
				if total==low: poorest.append(p)
			TAX:
				var amount:=mini(p.money,mini(150,15*p.owned_properties.size()))
				if p.remove_money(amount): p.record_stat("tax_paid",amount)
			LAKE:
				var options:=[]
				for id in p.owned_properties:
					if not game.property_effects.shields.has(id): options.append(id)
				if not options.is_empty(): game.property_effects.shields[options.pick_random()]=true
	for p in poorest: p.add_money(250)

static func collect(p:PlayerData,id:int) -> int:
	if not prizes.has(id): return 0
	prizes.erase(id)
	var cash:int=100 if kind==DRAGON else [50,100,150,200].pick_random()
	p.add_money(cash)
	return cash

static func remaining() -> int:
	return 0 if kind<0 else 2-seen%3

static func capture() -> Dictionary:
	return {"format":45,"kind":kind,"last":last,"perks":perks,"fairs":fairs,"closed":closed,"prizes":prizes,
		"magnets":magnets,"rebates":rebates,"loans":loans,"origin":origin}.duplicate(true)

static func restore(state:Dictionary={},n:int=0) -> void:
	kind=state.get("kind",-1)
	last=state.get("last",-1)
	if not state.has("format"):
		# In 4.4 these IDs meant three retired events. Never replay a reward on load.
		if kind in [1,2,3]: kind=-1
		if last in [1,2,3]: last=-1
	seen=n
	perks=state.get("perks",{}).duplicate(true)
	fairs=state.get("fairs",[]).duplicate()
	closed=state.get("closed",[]).duplicate()
	prizes=state.get("prizes",[]).duplicate()
	magnets=state.get("magnets",{}).duplicate()
	rebates=state.get("rebates",{}).duplicate()
	loans=state.get("loans",{}).duplicate()
	origin=state.get("origin",0)

static func valid(d:Variant,n:int,count:int,r:Dictionary) -> bool:
	if not d is Dictionary or not d.get("perks") is Dictionary: return false
	var modern:bool=d.has("format")
	for k in ["kind","last"]:
		if not d.get(k) is int or d[k]<-1 or d[k]>=(EVENTS.size() if modern else 6): return false
	if d.kind>=0:
		if not r.get("events",false) or n<3 or n%3==2 or d.last!=d.kind: return false
		if (d.kind==GALE and not r.disasters) or (d.kind==TET and r.salary==0): return false
		if d.kind>=FAIR and d.kind!=FAIR+r.city: return false
	for seat in d.perks:
		if not seat is int or seat<0 or seat>=count or not d.perks[seat] is Dictionary: return false
		for k in d.perks[seat]:
			if not BENEFITS.has(k) or not d.perks[seat][k] is bool or not d.perks[seat][k]: return false
	if not modern: return d.size()==3
	if d.format!=45 or not d.get("origin") is int or d.origin<0 or d.origin>=40: return false
	for key in ["fairs","closed","prizes"]:
		if not d.get(key) is Array or d[key].size()>5: return false
		var used:={}
		for id in d[key]:
			if not id is int or id<0 or id>=40 or used.has(id) or BoardDataManager.get_tile(id).get("type")!="property": return false
			used[id]=true
	if not d.fairs.is_empty() and (d.fairs.size()!=3 or r.city!=0 or not r.events): return false
	if d.closed.size()!=(4 if d.kind==GALE else 0): return false
	if not d.prizes.is_empty() and d.kind not in [GIFTS,DRAGON]: return false
	for key in ["magnets","rebates","loans"]:
		if not d.get(key) is Dictionary: return false
		for seat in d[key]:
			if not seat is int or seat<0 or seat>=count or not d[key][seat] is int: return false
			if d[key][seat]<0 or d[key][seat]>{"magnets":n+2,"rebates":150,"loans":300}[key]: return false
	return true

static func forget(seat:int) -> void:
	for book in [perks,loans,magnets,rebates]: book.erase(seat)

static func defer_rent(p:PlayerData,amount:int) -> int:
	if loans.has(p.player_id) or amount<=0 or not spend(p.player_id,"delay"): return 0
	var advance_cash:=mini(300,amount)
	loans[p.player_id]=advance_cash
	p.add_money(advance_cash,false)
	return advance_cash

static func repay(p:PlayerData) -> int:
	var seat:=p.player_id
	if not loans.has(seat): return 0
	var paid:=mini(p.money,loans[seat])
	p.remove_money(paid)
	loans[seat]-=paid
	if loans[seat]<=0: loans.erase(seat)
	return paid

static func grant(seat:int,key:String) -> String:
	if not perks.has(seat): perks[seat]={}
	if has(seat,key): return "Đang giữ thẻ %s · Không cộng dồn"%BENEFITS[key]
	perks[seat][key]=true
	if key=="magnet":
		magnets[seat]=seen+2
		return "Nam châm tài lộc · +$30 mỗi lần thu thuê đến hết vòng %d"%(seen+1)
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

static func rent(tile_id:int,level:int=0) -> float:
	if closed.has(tile_id): return 0.0
	var factor:=2.5 if fairs.has(tile_id) else 1.0
	if kind==TOUR and level==4: return factor*1.3
	if kind==BUS and BoardDataManager.get_tile(tile_id).type=="station": return 2.0
	if kind==POWER and BoardDataManager.get_tile(tile_id).type=="utility": return 2.0
	return factor
