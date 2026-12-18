extends RefCounted
const Rules = preload("res://scripts/core/match_rules.gd")

const League = preload("res://scripts/core/league.gd")
const Records = preload("res://scripts/core/offline_records.gd")
var id := Records.new_match_id()
var curve: Array = []
var entry: Dictionary = {}
var standings: Array = []
var result := 0
const Highlights := preload("res://scripts/core/match_highlights.gd")
var logbook := Highlights.new()
var earned: Array = []

func attach(game: Node) -> void:
	logbook.initialize(game.player_manager.get_player_count())
	if NetworkManager.match_started and not NetworkManager.is_host: return
	game.property_manager.purchased.connect(_record.bind(Highlights.BUY,game))
	game.property_manager.sold.connect(_record.bind(Highlights.SELL,game))
	game.building_manager.built_for.connect(_record.bind(Highlights.BUILD,game))
	game.property_manager.ownership_changed.connect(_owner.bind(game))

func _record(seat: int,tile: int,amount: int,kind: int,game: Node) -> void:
	logbook.record(kind,seat,tile,amount,game.turn_manager.round_number)

func _owner(tile: int,game: Node) -> void:
	logbook.update_lots(game,game.property_manager.get_owner_id(tile))

func rent(game: Node, payer: int, recipient: int, paid: int) -> void:
	var p: PlayerData = game.player_manager.get_player(payer)
	logbook.record(Highlights.RENT,payer,p.tile_position,paid,game.turn_manager.round_number,recipient)

func _save_report(room_keys: Array = []) -> void:
	var snapshot := {}
	result = League.merge([entry],snapshot)
	if result<0 or (result==0 and room_keys.is_empty()): return
	var mine := League.my_key()
	var board := League.table(snapshot.matches,int(entry.scope),[mine] if room_keys.is_empty() else room_keys)
	for r in board:
		if not room_keys.is_empty():
			standings.append({"name":str(r.name) + " · " + str(r.key).left(5),"place":r.place,"wins":r.wins,"played":r.played,"rate":r.rate})
		if result==1 and r.key==mine:
			for j in r.unlocks:
				if r.unlocks[j].id==entry.id: earned.append(League.MEDALS[j][0])

func sample(game: Node, final: bool = false) -> void:
	if NetworkManager.match_started and not NetworkManager.is_host:
		return
	var nth := maxi(0, int(game.turn_manager.round_number) - (0 if final else 1))
	if not curve.is_empty() and int(curve.back()[0]) >= nth:
		if not final:
			return
		curve.pop_back()
	var point := [nth]
	for player in game.player_manager.players:
		point.append(int(player.money))
	for tile in game.property_manager.property_owners:
		var owner: int = game.property_manager.get_owner_id(tile)
		if owner >= 0 and owner + 1 < point.size():
			point[owner+1] += game.property_manager.get_asset_value(tile)
	# Keep the start and recent rounds, decimating the older half of long matches.
	if curve.size() >= 128:
		curve = curve.slice(0,64,2) + curve.slice(64)
	curve.append(point)

func resume(game: Node, saved: Dictionary, match_key: String) -> void:
	id = match_key if match_key.length() == 32 and match_key.is_valid_hex_number(false) else match_key.sha256_text().left(32)
	logbook.resume(game,saved.get("highlights"))
	var points: Variant = saved.get("asset_curve", [])
	curve.clear()
	if League.valid_curve(points,game.player_manager.get_player_count()) and not points.is_empty() and points[-1][0] < game.turn_manager.round_number:
		curve = points.duplicate(true)
	# Legacy saves have no observed round values. Do not invent them.
	if curve.is_empty():
		var start := [0]
		for i in game.player_manager.get_player_count():
			start.append(game.player_manager.starting_money)
		curve.append(start)

func finish(game: Node, reason: String) -> void:
	if not entry.is_empty() or game.visual_preview or (NetworkManager.match_started and not NetworkManager.is_host):
		return
	var pm = game.player_manager
	var turns = game.turn_manager
	var online := NetworkManager.match_started
	if not online:
		if not game.get_tree().has_meta("offline_setup"):
			return
		id = str(game.offline_match_id)
		if id.length() != 32 or not id.is_valid_hex_number(false):
			id = id.sha256_text().left(32)
	sample(game,true)
	var scope := 0 if online else (1 if pm.offline_bot_seats.is_empty() else 2)
	var mine := League.my_key()
	var rows := []
	var keys := []
	var used := {}
	for seat in pm.get_player_count():
		var key := mine
		if seat > 0 and online:
			var peer := NetworkManager.seat_peer_id(seat)
			var digest := str(NetworkManager.player_profiles.get(peer,""))
			key = League.public_key(digest) if not digest.is_empty() else ""
		elif seat in pm.offline_bot_seats:
			key = League.public_key("bot/%s/%s" % [pm.offline_bot_difficulty,pm.players[seat].character_id])
		elif seat > 0:
			key = League.public_key(mine + "/guest/" + str(seat))
		if key.is_empty() or used.has(key):
			key = League.public_key(id + "/" + str(seat))
		used[key] = true
		keys.append(key)
	for row in game.match_results:
		var seat := int(row.id)
		var counters := {}
		for metric in League.METRICS:
			counters[metric] = int(row.stats.get(metric,0))
		var label := Records.clean_name(str(row.name))
		if seat in pm.offline_bot_seats:
			label = "Máy %s · %s" % [["dễ","vừa","khó"][pm.offline_bot_difficulty],preload("res://scripts/pho_hoi/identity.gd").NAMES[row.character_id]]
		rows.append({"key":keys[seat],"seat":seat,"name":label if not label.is_empty() else "Ghế %d" % (seat+1),
			"face":row.character_id,"bot":seat in pm.offline_bot_seats,"out":row.bankrupt,"rank":row.rank,
			"cash":row.cash,"total":row.total,"lots":row.property_count,"hotels":row.hotels,"stats":counters})
	entry = {"id":id,"scope":scope,"mode":int(turns.game_mode),"ended":int(Time.get_unix_time_from_system()),
		"seconds":int(turns.elapsed_seconds),"rounds":turns.round_number,"rows":rows,"curve":curve.duplicate(true),
		"reason":reason if Rules.REASONS.has(reason) else "other"}
	entry["highlights"] = logbook.capture(Rules.active.city)
	_save_report(keys if online else [])

func receive(report: Variant, ranking: Variant, details: Variant = null) -> void:
	if not entry.is_empty() or not League.valid(report) or report.scope != 0:
		return
	entry = report.duplicate(true)
	curve = entry.curve
	if Highlights.valid(details,entry.rows.size(),int(entry.rounds)):
		entry["highlights"]=details.duplicate(true)
	_save_report()
	if ranking is Array and ranking.size() <= 6:
		for row in ranking:
			if row is Dictionary and row.get("name") is String and League._num(row.get("place"),6) and League._num(row.get("wins")) and League._num(row.get("played")) and (row.get("rate") is float or row.get("rate") is int):
				standings.append(row)
