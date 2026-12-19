extends RefCounted
# All settings are ints or bools. No callables, scene references or ConfigFile data go on the wire.
enum Mode { SURVIVAL, TIMED, FAST, WEALTH, DISTRICTS, ROUNDS, TEAMS }
const NAMES := ["Sinh tồn","Giới hạn thời gian","Siêu tốc","Đại gia","Độc quyền","Giới hạn vòng","Đồng đội"]
const REASONS := {"station_monopoly":"Độc quyền 4 bến xe","survival":"Sinh tồn","time_limit":"Hết thời gian","round_limit":"Hết số vòng","wealth":"Đạt mục tiêu tài sản","districts":"Đủ nhóm màu","team":"Đội cuối cùng trụ lại","other":"Kết thúc"}
const BASE := {"city":0,"hour":0,"salary":200,"action":10,"end":5,"jail":3,"fine":50,"sale":70,"cap":6,"bonus":20,
	"events":true,"stations":true,"triple":true,"extra":true,"income":true,"property":true,"disasters":true,"festival":true,
	"rounds":20,"wealth":10000,"districts":3}
const BOUNDS := {"salary":[0,1000],"action":[5,30],"end":[2,10],"jail":[1,5],"fine":[0,500],"sale":[50,100],
	"cap":[3,10],"bonus":[15,30],"rounds":[1,200],"wealth":[101,1000000],"districts":[1,8]}
const FAVORITE := "user://pho_hoi_rules_v3.cfg"
static var active: Dictionary = BASE.duplicate()
static var mode: int = 0

static func upgrade(r:Dictionary) -> Dictionary:
	var copy:=r.duplicate()
	if not copy.has("city") and not copy.has("hour"):
		copy.city=0
		copy.hour=0
	if not copy.has("events"): copy.events=false
	return copy

static func valid(r: Variant) -> bool:
	if r is Dictionary and (not r.has("events") or not r.has("city")): r=upgrade(r)
	if not r is Dictionary or r.size()!=BASE.size(): return false
	for k in BASE:
		if typeof(r.get(k))!=typeof(BASE[k]): return false
		if k=="city" and (r[k]<0 or r[k]>5): return false
		if k=="hour" and (r[k]<0 or r[k]>2): return false
		if BOUNDS.has(k) and (r[k]<BOUNDS[k][0] or r[k]>BOUNDS[k][1]): return false
	return true

static func resolve_map(r:Dictionary) -> Dictionary:
	var resolved:=upgrade(r)
	if resolved.city==5: resolved.city=randi_range(0,4)
	return resolved

static func error(m:int, money:int, total:int, r:Dictionary) -> String:
	if m<0 or m>=NAMES.size() or not valid(r): return "Bộ luật không hợp lệ"
	if m==Mode.TEAMS and total not in [4,6]: return "Đồng đội cần đúng 4 hoặc 6 ghế"
	if m==Mode.WEALTH and money>=r.wealth: return "Mục tiêu phải lớn hơn vốn mỗi ghế"
	return ""

static func preset(m:int,r:Dictionary) -> Dictionary:
	var out:=r.duplicate()
	if m==Mode.FAST:
		out.action=5
		out.end=2
		out.rounds=15
	return out

static func describe(m:int,r:Dictionary,minutes:int) -> String:
	match m:
		Mode.TIMED: return "%d phút"%minutes
		Mode.FAST,Mode.ROUNDS: return "%s · %d vòng"%[NAMES[m],r.rounds]
		Mode.WEALTH: return "Đại gia · $%d"%r.wealth
		Mode.DISTRICTS: return "Độc quyền · %d nhóm"%r.districts
		Mode.TEAMS: return "Đội A lẻ · B chẵn"
	return NAMES[0]

static func team(i:int) -> String:
	return "A" if i%2==0 else "B"

static func allies(a:int,b:int) -> bool:
	return mode==Mode.TEAMS and a>=0 and b>=0 and a!=b and a%2==b%2

static func card_allowed(action:String) -> bool:
	if action=="gift_property": return false
	if action in ["festival","visit_festival","cancel_festival"]: return active.festival
	if action=="double_go": return active.salary>0
	if action in ["damage","squall","crew","earthquake","storm","power_outage","freeze","insurance"]: return active.disasters
	return true

static func tax_enabled(tile:Dictionary) -> bool:
	return active.income if tile.get("tax_basis","")=="income" else active.property

static func next_festival(previous:float) -> float:
	for level in [3.5,4.0,4.3,4.5,5.3,5.5,6.0,7.0,8.0,9.0,10.0]:
		if level>previous: return minf(level,active.cap)
	return float(active.cap)

static func outcome(pm:Node,props:Node) -> Dictionary:
	# Evaluate only after a resolved action. Tie at the same instant goes to the richer player.
	var station:int=props.get_station_winner()
	if station>=0: return {"reason":"station_monopoly","seat":station}
	var living:=0
	var teams:={}
	var best:=-1
	var highest:=-1
	for p in pm.players:
		if p.is_bankrupt: continue
		living+=1
		teams[p.player_id%2]=p.player_id
		if mode not in [Mode.WEALTH,Mode.DISTRICTS]: continue
		var total:int=p.money
		var groups:={}
		for tile in p.owned_properties:
			total+=props.get_asset_value(tile)
			if mode==Mode.DISTRICTS and props.has_color_bonus(p.player_id,tile):
				groups[BoardDataManager.get_tile(tile).group]=true
		if (mode==Mode.WEALTH and total>=active.wealth) or (mode==Mode.DISTRICTS and groups.size()>=active.districts):
			if total>highest:
				best=p.player_id
				highest=total
	if mode==Mode.TEAMS and teams.size()==1: return {"reason":"team","seat":teams.values()[0]}
	if best>=0: return {"reason":"wealth" if mode==Mode.WEALTH else "districts","seat":best}
	if living<=1: return {"reason":"survival","seat":-1}
	return {}

static func round_over(n:int) -> bool:
	return mode in [Mode.FAST,Mode.ROUNDS] and n>=active.rounds
