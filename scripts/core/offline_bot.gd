extends RefCounted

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
	var bot_seat: int = player.player_id
	var reserve: int = _cash_reserve(player)
	match action:
		"roll": game.roll_dice()
		"end": game.turn_manager.end_turn()
		"jail":
			if player.jail_free_cards > 0:
				game._on_jail_card_pressed()
			elif difficulty != Difficulty.EASY and player.jail_turns < 2 and player.money - game.special_tile_manager.get_jail_fine(bot_seat) >= reserve and game.special_tile_manager.can_pay_jail_fine(bot_seat):
				game._on_jail_pay_pressed()
			else:
				game.roll_dice()
		"card": game.card_panel._on_confirm_pressed()


func wants_purchase(player: PlayerData) -> bool:
	var tile := player.tile_position
	var price: int = game.property_manager.get_price(tile)
	return game.property_manager.can_buy(player.player_id, tile) and player.money - price >= _purchase_reserve(player, _cash_reserve(player))


func build_count(player: PlayerData) -> int:
	var tile := player.tile_position
	var reserve := _cash_reserve(player)
	var buildings = game.building_manager
	if difficulty != Difficulty.EASY and buildings.can_build(player.player_id, tile, 2) and player.money - buildings.get_build_cost(tile, 2) >= reserve:
		return 2
	if buildings.can_build(player.player_id, tile, 1) and player.money - buildings.get_build_cost(tile, 1) >= reserve:
		return 1
	return 0


func select_target(player: PlayerData, ids: Array[int], paid_festival: bool = false) -> int:
	var best := -1
	var rent := -1
	for id in ids:
		var candidate: int = game.property_manager.get_rent(id)
		if candidate > rent:
			best = id
			rent = candidate
	if paid_festival and (player.money - game.FESTIVAL_FEE < _cash_reserve(player) or rent < 20):
		return -1
	return best


func select_liquidation(player: PlayerData, amount: int) -> Array[int]:
	var ids: Array[int] = game.property_manager.get_liquidatable_tiles(player.player_id)
	ids.sort_custom(func(a: int, b: int): return game.property_manager.get_liquidation_value(a) < game.property_manager.get_liquidation_value(b))
	var selected: Array[int] = []
	var total := player.money
	for id in ids:
		if total >= amount:
			break
		selected.append(id)
		total += game.property_manager.get_liquidation_value(id)
	return selected


func _cash_reserve(player: PlayerData) -> int:
	var starting: float = float(game.player_manager.starting_money)
	var ratio: float = 0.32 if difficulty == Difficulty.EASY else 0.20
	var normal: int = clampi(roundi(starting * ratio), 45, 500)
	if difficulty != Difficulty.HARD:
		return normal
	# Use only visible rents. Approximate expected outflow on the next ordinary roll.
	var weighted_rent: int = 0
	for pips in range(2, 13):
		var tile: int = posmod(player.tile_position + pips, 40)
		var owner: int = game.property_manager.get_owner_id(tile)
		if owner >= 0 and owner != player.player_id:
			var rent: int = game.property_manager.get_rent(tile)
			weighted_rent += rent * (6 - absi(7 - pips))
	var risk := ceili(weighted_rent / 36.0)
	return mini(maxi(normal, roundi(starting * 0.12) + 2 * risk), maxi(normal, roundi(starting * 0.75)))


func _purchase_reserve(player: PlayerData, reserve: int) -> int:
	if difficulty != Difficulty.HARD:
		return reserve
	var tile_id := player.tile_position
	var tile: Dictionary = BoardDataManager.get_tile(tile_id)
	var kind: String = str(tile.get("type", ""))
	if kind == "station":
		var owned := 0
		for id in player.owned_properties:
			if BoardDataManager.get_tile(id).get("type") == "station":
				owned += 1
		if owned == 3:
			return 0 # The existing four-station rule ends the match with a win.
		if owned > 0:
			return maxi(40, roundi(reserve * 0.82))
	if kind == "property":
		var group: Array[int] = game.building_manager.get_group_tiles(str(tile.get("group", "")))
		var completes: bool = group.size() > 1
		for id in group:
			if id != tile_id and game.property_manager.get_owner_id(id) != player.player_id:
				completes = false
				break
		if completes:
			return maxi(40, roundi(reserve * 0.72))
	return reserve
