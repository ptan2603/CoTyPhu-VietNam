extends RefCounted

# Bounded, anonymous by seat. The host records only settled operations.
const Atlas := preload("res://scripts/board/destinations.gd")
const TYPES := ["Tiền thuê","Mua đất","Xây dựng","Thanh lý"]
const RENT := 0
const BUY := 1
const BUILD := 2
const SELL := 3
const KEEP := 5
const STATIONS := 0
const GROUPS := 1
const FESTIVAL := 2
const DISCOUNTS := 3
var peaks: Array = []
var deals: Array = []
var partial := false

func initialize(n: int) -> void:
	peaks.clear()
	deals.clear()
	partial = false
	for i in n: peaks.append([0,0,0,0])

func capture(city: int) -> Dictionary:
	return {"city":city,"partial":partial,"peaks":peaks.duplicate(true),"deals":deals.duplicate(true)}

func resume(game: Node, data: Variant) -> void:
	initialize(game.player_manager.get_player_count())
	if valid(data,peaks.size(),game.turn_manager.round_number) and data.city==BoardDataManager.city:
		peaks = data.peaks.duplicate(true)
		deals = data.deals.duplicate(true)
	else:
		partial = true
	if data is Dictionary and data.get("partial")==true: partial = true
	for seat in peaks.size(): update_lots(game,seat)
	festival(game)

func update_lots(game: Node, seat: int) -> void:
	if seat<0 or seat>=peaks.size(): return
	var props = game.property_manager
	var complete := {}
	for tile in props.property_owners:
		if props.get_owner_id(tile)==seat and props.has_color_bonus(seat,tile):
			complete[BoardDataManager.get_tile(tile).group] = true
	var p: Array = peaks[seat]
	p[STATIONS] = maxi(p[STATIONS],props.count_owned_type(seat,"station"))
	p[GROUPS] = maxi(p[GROUPS],complete.size())

func festival(game: Node) -> void:
	var tile: int = game.property_effects.festival_tile
	if tile < 0: return
	var owner: int = game.property_manager.get_owner_id(tile)
	if owner>=0 and owner<peaks.size():
		peaks[owner][FESTIVAL] = maxi(peaks[owner][FESTIVAL],roundi(game.property_effects.festival_multiplier*10))

func record(kind: int, seat: int, tile: int, amount: int, turn_round: int, recipient := -1) -> void:
	if amount<=0 or seat<0 or seat>=peaks.size() or tile<0 or tile>=40: return
	if kind==BUY and amount<int(BoardDataManager.get_tile(tile).get("price",0)):
		peaks[seat][DISCOUNTS] += 1
	# Stable for ties. One sale per parcel even when several are sold at once.
	var next := [kind,turn_round,seat,recipient,tile,amount]
	var kept := 0
	var insert_at := deals.size()
	for i in deals.size():
		if amount>deals[i][5] and insert_at==deals.size(): insert_at=i
	deals.insert(insert_at,next)
	for i in deals.size():
		if deals[i][0]==kind:
			kept+=1
			if kept>KEEP:
				deals.remove_at(i)
				break

static func _whole(value: Variant, lo: int, hi: int) -> bool:
	return (value is int or value is float) and is_finite(value) and value>=lo and value<=hi and floor(value)==value

static func valid(data: Variant, seats: int, rounds: int) -> bool:
	if not data is Dictionary or data.size()!=4 or not _whole(data.get("city"),0,4) or not data.get("partial") is bool: return false
	if not data.get("peaks") is Array or data.peaks.size()!=seats: return false
	for p in data.peaks:
		if not p is Array or p.size()!=4: return false
		for i in 4:
			if not _whole(p[i],0,[4,8,100,1000000000][i]): return false
	if not data.get("deals") is Array or data.deals.size()>KEEP*TYPES.size(): return false
	var counts := [0,0,0,0]
	var last := 1000000000000
	for d in data.deals:
		if not d is Array or d.size()!=6 or not _whole(d[0],0,3) or not _whole(d[1],1,rounds): return false
		if not _whole(d[2],0,seats-1) or not _whole(d[4],0,39) or not _whole(d[5],1,last): return false
		if d[0]==RENT:
			if not _whole(d[3],0,seats-1) or d[3]==d[2]: return false
		elif not _whole(d[3],-1,-1): return false
		last=int(d[5])
		counts[int(d[0])]+=1
		if counts[int(d[0])]>KEEP: return false
	return true

static func place(entry: Dictionary) -> String:
	return Atlas.NAMES[int(entry.highlights.city)] if entry.has("highlights") else "Bản cũ"

static func describe(entry: Dictionary, d: Array) -> String:
	var names := {}
	for row in entry.rows: names[int(row.seat)]=row.name
	var pos := int(d[4])
	var tile := Atlas.location(int(entry.highlights.city),pos,BoardDataManager.original_names[pos])
	var parties := str(names[int(d[2])])
	if d[0]==RENT: parties += " → "+str(names[int(d[3])])
	return "%s   ·   %s   ·   Vòng %d" % [parties,tile,d[1]]

static func best(games: Array, kind := -1) -> Array:
	var top := []
	for i in games.size():
		var e: Dictionary = games[i]
		for d in e.get("highlights",{}).get("deals",[]):
			if kind!=-1 and d[0]!=kind: continue
			var j := 0
			while j<top.size() and top[j][1][5]>=d[5]: j+=1
			if j>=KEEP: break
			top.insert(j,[i,d])
			if top.size()>KEEP: top.pop_back()
	return top
