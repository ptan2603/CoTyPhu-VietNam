extends RefCounted
const Rules = preload("res://scripts/core/match_rules.gd")

const Styles=preload("res://scripts/core/bot_styles.gd")
const City=preload("res://scripts/core/city_events.gd")
var props:PropertyManager
var builds:BuildingManager
var effects:PropertyEffectManager
var explain:=true
var last_reason:=""
# The bot chooses; existing game handlers remain responsible for legality and settlement.
const THINK_SECONDS := 0.65
const CARD_READ_SECONDS := 3.0
var game: Node
enum Difficulty { EASY, NORMAL, HARD }
var bot_seats: Array[int]
var difficulty: int
var elapsed: float = 0.0
var last_key: String = ""

func _init(source: Node, seats: Array[int], level: int) -> void:
	game = source
	props=game.property_manager
	builds=game.building_manager
	effects=game.property_effects
	bot_seats = seats.duplicate()
	difficulty = clampi(level, Difficulty.EASY, Difficulty.HARD)

func is_turn() -> bool:
	return (
		game.turn_manager.game_started and bot_seats.has(game.player_manager.active_player_index)
	)

func tick(delta: float) -> void:
	var action := ""
	if is_turn() and not game.pause_menu.visible:
		action = _next_action()
	var key := "" if action.is_empty() else "%d:%d:%s" % [game.turn_manager.turn_number, game.player_manager.active_player_index, action]
	if key != last_key:
		last_key = key
		elapsed = 0.0
	if key.is_empty():
		return
	elapsed += delta
	var delay := CARD_READ_SECONDS if action == "card" else THINK_SECONDS
	if elapsed < delay:
		return
	# Reset before dispatch: a panel signal can immediately open another prompt.
	elapsed = 0.0
	last_key = ""
	_act(action)

func _next_action() -> String:
	var kind: String = game._action_kind()
	if not kind.is_empty():
		return kind
	if not game._auto_end_turn_key().is_empty() and not game.player_hud.showing_dice:
		return "end"
	return ""

func _act(action: String) -> void:
	var player: PlayerData = game.player_manager.get_active_player()
	if player == null or not is_turn() or (player.is_bankrupt and action != "end"):
		return
	match action:
		"roll": game.roll_dice()
		"end": game.turn_manager.end_turn()
		"jail":
			match jail_choice(player):
				"card": game._on_jail_card_pressed()
				"pay": game._on_jail_pay_pressed()
				_: game.roll_dice()
		"card": game.card_panel._on_confirm_pressed()

func _style(p:PlayerData) -> int:
	return game.player_manager.bot_style(p.player_id)

func _note(p:PlayerData,why:String) -> void:
	last_reason=why
	if explain and is_instance_valid(game.gameplay_feedback):
		game.gameplay_feedback.feed.record("%s · %s · %s"%[p.player_name,Styles.title(_style(p)),why],p.player_color.lightened(0.48),0)

func _rival(seat:int,other:int) -> bool:
	return other>=0 and other!=seat and not Rules.allies(seat,other)

func _fee(p:PlayerData,id:int) -> int:
	if not _rival(p.player_id,props.get_owner_id(id)) or City.has(p.player_id,"rent_pass"): return 0
	var due:=effects.preview_fee(p.player_id,props.get_rent(id))
	return ceili(due*0.5) if effects.rent_coupons.has(p.player_id) else due

# Expected visible expenses, using the 36 equally likely pairs of ordinary dice.
# Never consult the shuffled decks or generate a roll.
func _exposure(p:PlayerData,origin:int) -> int:
	var sum:=0
	for step in range(2,13):
		var id:=(origin+step)%40
		var due:=_fee(p,id)
		if BoardDataManager.get_tile(id).type=="tax":
			var tax:Dictionary=game.special_tile_manager.describe_board_tax(id,p)
			due=effects.preview_fee(p.player_id,tax.amount)
		sum+=due*(6-absi(7-step))
	return ceili(sum/36.0)

func _reserve(p:PlayerData,origin:int) -> int:
	var start:int=game.player_manager.starting_money
	var base:=clampi(roundi(start*[0.25,0.17,0.14][difficulty]),30,425)
	var style:=_style(p)
	if style==Styles.CAREFUL: base=roundi(base*1.65)
	if style==Styles.INVESTOR: base=roundi(base*0.74)
	if difficulty==Difficulty.EASY: return base
	var risk:=_exposure(p,origin)
	var buffer:=risk*2 if difficulty==Difficulty.HARD else ceili(risk*0.6)
	if style==Styles.CAREFUL: buffer+=risk
	return base+mini(buffer,maxi(200,roundi(start*0.72)))

func jail_choice(p:PlayerData) -> String:
	var seat:=p.player_id
	if p.jail_turns>=Rules.active.jail-1:
		_note(p,"Tung lần cuối để ra tù miễn phí")
		return "roll"
	var fine:int=game.special_tile_manager.get_jail_fine(seat)
	if fine==0 and game.special_tile_manager.can_pay_jail_fine(seat): return "pay"
	if difficulty==Difficulty.HARD and _exposure(p,p.tile_position)>maxi(80,roundi(p.money*0.26)):
		_note(p,"Thử tung đôi vì phía trước có phí cao")
		return "roll"
	if p.jail_free_cards>0: return "card"
	if difficulty!=Difficulty.EASY and p.money-fine>=_reserve(p,p.tile_position) and game.special_tile_manager.can_pay_jail_fine(seat):
		_note(p,"Trả $%d để ra tù sớm"%fine)
		return "pay"
	return "roll"

func _groups(seat:int) -> int:
	var colors:={}
	for id in props.get_liquidatable_tiles(seat):
		if props.has_color_bonus(seat,id): colors[BoardDataManager.get_tile(id).group]=true
	return colors.size()

# A purchase is scored both at a real landing and for a proposed teleport.
func _offer(p:PlayerData,id:int) -> Dictionary:
	var seat:=p.player_id
	var style:=_style(p)
	var price:=props.get_price(id)
	var data:=BoardDataManager.get_tile(id)
	var kind:String=data.type
	var complete:=false
	var near:=false
	var block:=false
	var win:=false
	var stop_win:=false
	if kind=="property":
		var group:=builds.get_group_tiles(data.group)
		var other:=-1
		var mine:=0
		var same:=true
		for tile in group:
			if tile==id: continue
			var owner:=props.get_owner_id(tile)
			if owner==seat: mine+=1
			if not _rival(seat,owner) or (other>=0 and other!=owner): same=false
			other=owner
		complete=group.size()>1 and mine==group.size()-1
		near=mine>0
		block=same and other>=0
		if Rules.mode==Rules.Mode.DISTRICTS:
			win=complete and _groups(seat)+1>=Rules.active.districts
			stop_win=block and _groups(other)+1>=Rules.active.districts
	else:
		var needed:=4 if kind=="station" else 2
		var count:=props.count_owned_type(seat,kind)
		complete=count==needed-1
		near=count>0
		win=kind=="station" and Rules.active.stations and complete
		for rival in game.player_manager.players:
			if _rival(seat,rival.player_id) and props.count_owned_type(rival.player_id,kind)==needed-1:
				block=true
				stop_win=kind=="station" and Rules.active.stations
	if Rules.mode==Rules.Mode.WEALTH and price<props.get_list_price(id):
		var net:=p.money
		for asset in p.owned_properties: net+=props.get_asset_value(asset)
		win=win or net-price+props.get_list_price(id)>=Rules.active.wealth
	var transport:=kind in ["station","utility"]
	var rent:=props.get_prospective_rent(id,seat) if transport else props.get_rent(id)
	var score:=60.0+rent*0.28+(props.get_list_price(id)-price)*0.8
	var factor:=1.0
	var reason:="mở rộng tài sản"
	if style==Styles.BUILDER: factor=1.18
	if style==Styles.INVESTOR:
		factor=0.68
		score+=45
	if near:
		factor*=0.85
		score+=35
		reason="gom thêm cùng bộ"
	if transport and style==Styles.TRADER:
		factor*=0.52
		score+=240
		reason="gom bến xe và công ty"
	if price<props.get_list_price(id):
		factor*=0.65 if style==Styles.TRADER else 0.86
		score+=110 if style==Styles.TRADER else 20
		reason="mua khi giảm giá"
	if complete:
		factor*=0.45 if style==Styles.PLANNER else 0.75
		score+=390 if style==Styles.PLANNER else 160
		reason="hoàn thành bộ"
	if block and (style==Styles.BLOCKER or difficulty==Difficulty.HARD):
		factor*=0.38 if style==Styles.BLOCKER else 0.85
		score+=440 if style==Styles.BLOCKER else 85
		reason="chặn đối thủ đủ bộ"
	if stop_win and difficulty==Difficulty.HARD:
		score+=720
		factor=minf(factor,0.22)
		reason="chặn đối thủ thắng ngay"
	var keep:=0 if win else ceili(_reserve(p,id)*factor)
	if win:
		reason="đạt điều kiện thắng"
		score+=10000
	return {"ok":p.money-price>=keep,"keep":keep,"score":score,"why":reason}

func wants_purchase(p:PlayerData) -> bool:
	var id:=p.tile_position
	if not props.can_buy(p.player_id,id): return false
	var offer:=_offer(p,id)
	var title:String=BoardDataManager.get_tile(id).name
	_note(p,("Mua %s để %s"%[title,offer.why]) if offer.ok else ("Bỏ qua %s để giữ quỹ $%d"%[title,offer.keep]))
	return offer.ok

func _traffic(seat:int,id:int) -> int:
	var weight:=0
	for rival in game.player_manager.players:
		if rival.is_bankrupt or not _rival(seat,rival.player_id): continue
		var step:=posmod(id-rival.tile_position,40)
		if step>=2 and step<=12 and not City.has(rival.player_id,"rent_pass"):
			weight+=6-absi(7-step)
	return weight

func _build_reserve(p:PlayerData,id:int) -> int:
	var keep:=_reserve(p,id)
	if _style(p)==Styles.BUILDER: keep=roundi(keep*0.45)
	if _style(p)==Styles.PLANNER and props.has_color_bonus(p.player_id,id): keep=roundi(keep*0.72)
	if City.has(p.player_id,"build_coupon") or City.kind==City.BUILD: keep=roundi(keep*0.75)
	if difficulty==Difficulty.HARD and _traffic(p.player_id,id)>0: keep=roundi(keep*0.85)
	return keep

func build_count(p:PlayerData) -> int:
	var id:=p.tile_position
	var style:=_style(p)
	var keep:=_build_reserve(p,id)
	var max_units:=1 if difficulty==Difficulty.EASY or style==Styles.CAREFUL else 2
	if difficulty==Difficulty.HARD and effects.remaining(id)>0 and style!=Styles.BUILDER:
		_note(p,"Hoãn xây khi ô chưa thu được tiền thuê")
		return 0
	for units in range(max_units,0,-1):
		if not builds.can_build(p.player_id,id,units): continue
		var cost:=builds.get_build_cost(id,units)
		if p.money-cost<keep: continue
		var level:=builds.get_level(id)+units
		var gain:=props.get_rent_at_level(id,level)-props.get_rent(id)
		_note(p,"Nâng cấp $%d · Tiền thuê tăng $%d"%[cost,gain])
		return units
	_note(p,"Hoãn xây để giữ quỹ $%d"%keep)
	return 0

func _teleport(p:PlayerData,id:int) -> float:
	var owner:=props.get_owner_id(id)
	var risk:=_exposure(p,id)*0.25 if difficulty==Difficulty.HARD else 0.0
	if owner<0:
		var deal:=_offer(p,id)
		return (float(deal.score) if deal.ok else 1.0)-risk
	if owner==p.player_id:
		var cost:=builds.get_build_cost(id)
		if cost>0 and p.money-cost>=_build_reserve(p,id) and effects.remaining(id)==0:
			var extra:=props.get_rent_at_level(id,builds.get_level(id)+1)-props.get_rent(id)
			return (390.0 if _style(p)==Styles.BUILDER else 50.0)+extra*0.35-risk
		return 2.0-risk
	if Rules.allies(p.player_id,owner): return 1.0-risk
	# Never prefer a chargeable property to a safe destination.
	return -100000.0-_fee(p,id) if props.get_rent(id)>0 else -risk

func _festival_gain(p:PlayerData,id:int) -> float:
	var old:=effects.festival_tile
	var mult:=effects.festival_multiplier
	var rent:=props.get_rent(id)
	if old==id:
		return rent*(Rules.next_festival(mult)/mult-1.0)
	var lost:=0.0
	if old>=0 and props.get_owner_id(old)==p.player_id:
		lost=props.get_rent(old)*(1.0-1.0/mult)
	return 2.0*rent-lost

func _target_score(p:PlayerData,id:int,action:String) -> float:
	if action=="teleport": return _teleport(p,id)
	var rent:=props.get_rent(id)
	var level:=builds.get_level(id)
	var owner:=props.get_owner_id(id)
	var score:=float(rent)
	var attack:=action in ["earthquake","storm","freeze","power_outage","cancel_festival"]
	if attack and not _rival(p.player_id,owner): return -INF
	match action:
		"festival":
			score=_festival_gain(p,id)
		"emergency_repair","crew":
			score=props._get_rent_at_level_base(id,level)*maxi(effects.remaining(id),effects.storm_remaining(id))
		"building_grant":
			score=props.get_rent_at_level(id,level+1)-rent+builds.get_build_cost(id)*0.4
		"protect_property":
			score+=props.get_asset_value(id)*0.3
			if effects.festival_tile==id: score+=120
		"earthquake":
			if level<=1: score+=props.get_asset_value(id)
			else: score-=props.get_rent_at_level(id,level-1)
		"storm","freeze","power_outage":
			if difficulty==Difficulty.HARD: score+=props.get_asset_value(id)*0.04
	if attack and difficulty!=Difficulty.EASY:
		if effects.shields.has(id) or (action=="earthquake" and City.has(owner,"insurance")): return -50000.0+score*0.01
		if _style(p)==Styles.BLOCKER and props.has_color_bonus(owner,id): score+=120
	if difficulty==Difficulty.HARD and score>0:
		score*=1.0+0.09*_traffic(owner,id)
	return score

func select_target(p:PlayerData,ids:Array[int],paid_festival:bool=false,action:String="festival") -> int:
	var best:=-1
	var value:=-INF
	for id in ids:
		var score:=_target_score(p,id,action)
		if score>value:
			value=score
			best=id
	if best<0: return -1
	if paid_festival and (p.money-game.FESTIVAL_FEE<_reserve(p,p.tile_position) or value<20):
		_note(p,"Bỏ lễ hội vì lợi ích thấp hoặc thiếu dự phòng")
		return -1
	var title:String=BoardDataManager.get_tile(best).name
	var verb:String={"teleport":"Dịch chuyển đến","festival":"Tổ chức lễ hội tại","freeze":"Đóng băng","power_outage":"Cắt điện","protect_property":"Bảo vệ","cancel_festival":"Hủy lễ hội tại","storm":"Gây bão tại","earthquake":"Gây động đất tại","building_grant":"Nâng cấp","emergency_repair":"Sửa chữa"}.get(action,"Chọn")
	_note(p,verb+" "+title)
	return best

func _sale_loss(p:PlayerData,id:int) -> int:
	var style:=_style(p)
	var kind:String=BoardDataManager.get_tile(id).type
	var loss:=props.get_asset_value(id)-props.get_liquidation_value(id)+18
	loss+=roundi(props.get_rent(id)*0.75)
	if props.has_color_bonus(p.player_id,id): loss+=500 if style==Styles.PLANNER else 170
	if effects.festival_tile==id: loss+=250
	if kind in ["station","utility"]:
		loss+=55*props.count_owned_type(p.player_id,kind)
		if style==Styles.TRADER: loss+=220
	if style==Styles.BUILDER: loss+=builds.get_level(id)*90
	return loss

func select_liquidation(p:PlayerData,amount:int) -> Array[int]:
	var ids:=props.get_liquidatable_tiles(p.player_id)
	var selected:Array[int]=[]
	var need:=amount-p.money
	if need<=0 or ids.is_empty(): return selected
	var total:=0
	var loss:={}
	var cash:={}
	for id in ids:
		cash[id]=props.get_liquidation_value(id)
		loss[id]=_sale_loss(p,id)
		total+=cash[id]
	if total<=need: return ids
	if difficulty!=Difficulty.HARD:
		ids.sort_custom(func(a:int,b:int):
			if difficulty==Difficulty.EASY: return cash[a]<cash[b]
			return loss[a]*cash[b]<loss[b]*cash[a])
		for id in ids:
			selected.append(id)
			need-=cash[id]
			if need<=0: break
	else:
		# 0/1 knapsack. Cap the goal at the shortfall; each asset can be sold once.
		# A board has at most 28 assets. The bit mask also reconstructs the selection.
		var costs:=PackedInt64Array()
		var masks:=PackedInt64Array()
		costs.resize(need+1)
		masks.resize(need+1)
		costs.fill(1<<60)
		costs[0]=0
		var reachable:=0
		for id in ids:
			var pay:int=cash[id]
			for prior in range(reachable,-1,-1):
				if costs[prior]==(1<<60): continue
				var dest:=mini(need,prior+pay)
				var cost:int=costs[prior]+loss[id]+maxi(0,prior+pay-need)/4
				if cost<costs[dest]:
					costs[dest]=cost
					masks[dest]=masks[prior] | (1<<id)
			reachable=mini(need-1,reachable+pay)
		for id in ids:
			if masks[need] & (1<<id): selected.append(id)
	_note(p,"Bán %d tài sản để bù khoản thiếu $%d"%[selected.size(),amount-p.money])
	return selected
