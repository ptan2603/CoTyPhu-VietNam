extends RefCounted
# Only the host runs this driver. Never send scheduled input after a seat was reclaimed.
const Brain=preload("res://scripts/core/offline_bot.gd")
var brain
var pending:=""
var due:=0

func tick(game:Node)->bool:
	var net=NetworkManager
	var seat:int=net.test_active_seat
	var phase:int=net.move_phase
	var id:=net.seat_peer_id(seat)
	if not net.is_host or not net.match_started or not net.turn_test_ready or net.returning or net.recovery_blocks_gameplay() or not net.assistants.has(seat) or net.missing_peers.get(id,-1)!=0:
		pending=""
		return false
	if net.pending_claims.values().has(id) or not phase in [0,2,3,4,5,7,9] or game.is_moving or game.player_hud.showing_dice:
		pending=""
		return true
	var revision:int=net.action_revision
	var key:="%s/%s/%s"%[id,revision,phase]
	if key!=pending:
		pending=key
		due=Time.get_ticks_msec()+(2300 if phase==7 else 1050)
		return true
	if Time.get_ticks_msec()<due: return true
	pending=""
	if not brain:
		var seats:Array[int]=[]
		brain=Brain.new(game,seats,Brain.Difficulty.NORMAL)
		brain.explain=false
	var p:PlayerData=game.player_manager.get_player(seat)
	if not p: return true
	match phase:
		0:
			var option:String=brain.jail_choice(p) if p.is_in_jail else "roll"
			if option=="roll": net._handle_move_action(id,0,revision)
			else: net._handle_special(id,1 if option=="card" else 0,revision)
		2: net._handle_move_action(id,2,revision)
		3: net._handle_purchase(id,0 if brain.wants_purchase(p) else -1,revision)
		4: net._handle_upgrade(id,brain.build_count(p),revision)
		5: net._handle_sale(id,brain.select_liquidation(p,int(net.pending_debt.get("amount",0))),revision)
		7:
			var action:String=net.pending_card.get("card",{}).get("action","")
			var index:=0
			if action=="box": index=randi_range(0,2)
			if action=="taxi":
				var least:=2147483647
				for i in 8:
					var tile:=posmod(p.tile_position+[-4,-3,-2,-1,1,2,3,4][i],40)
					var cost:int=brain._fee(p,tile)
					if BoardDataManager.get_tile(tile).type in ["tax","go_to_jail"]: cost+=250
					if cost<least:
						least=cost
						index=i
			net._handle_special(id,2+index,revision)
		9:
			var task:Dictionary=net.pending_target
			var ids:Array[int]=[]
			ids.assign(task.get("ids",[]))
			if not ids.is_empty():
				var choice:int=ids.pick_random() if task.stage==1 else brain.select_target(p,ids,task.paid,task.action)
				net._handle_target(id,choice,revision)
	return true
