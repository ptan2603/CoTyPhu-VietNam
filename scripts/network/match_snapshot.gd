class_name MatchSnapshot
extends RefCounted
const City = preload("res://scripts/core/city_events.gd")
const Rules = preload("res://scripts/core/match_rules.gd")

# Stable-state snapshot; never applied during movement.
static func capture(main: Node) -> Dictionary:
	var rows: Array[Dictionary] = []
	for player in main.player_manager.players:
		rows.append(player.to_dictionary())
	var turns = main.turn_manager
	var effects = main.property_effects
	return {
		"schema_version": 2,
		"building_rules": 2,
		"action_revision": NetworkManager.action_revision,
		"move_phase": NetworkManager.move_phase,
		"pending_target": NetworkManager.pending_target.duplicate(true),
		"pending_card": NetworkManager.pending_card.duplicate(true),
		"pending_debt": NetworkManager.pending_debt.duplicate(true),
		"doubles_count": NetworkManager.doubles_count,
		"dice_text": main.dice_label.text,
		"status": turns.status_message,
		"players": rows,
		"active_player_id": main.player_manager.get_active_player().player_id,
		"turn": turns.turn_number,
		"round": turns.round_number, "city":City.capture(),
		"first_seat": NetworkManager.first_turn_seat,
		"state": int(turns.current_state),
		"mode": int(turns.game_mode), "rules": Rules.active.duplicate(),
		"time_limit_minutes": turns.time_limit_minutes,
		"elapsed_seconds": turns.elapsed_seconds,
		"time_expired": turns.time_expired,
		"finish_reason": turns.finish_reason,
		"owners": main.property_manager.property_owners.duplicate(true),
		"buildings": main.building_manager.building_levels.duplicate(true),
		"festival_tile": effects.festival_tile,
		"festival_multiplier": effects.festival_multiplier,
		"outages": effects.outages.duplicate(true),
		"storms": effects.storms.duplicate(true),
		"shields": effects.shields.duplicate(true),
		"coupons": effects.rent_coupons.duplicate(true),
		"inflation": effects.inflation.duplicate(true),
		"results": main.match_results.duplicate(true)
	}


static func apply(main: Node, data: Dictionary) -> void:
	var turns = main.turn_manager
	var players = main.player_manager
	var properties = main.property_manager
	var buildings = main.building_manager
	var effects = main.property_effects
	# The assignments below replace these dictionaries, preserving old values.
	var old_owners: Dictionary = properties.property_owners
	var old_levels: Dictionary = buildings.building_levels
	for row in data["players"]:
		var player: PlayerData = players.get_player(int(row["player_id"]))
		if player == null:
			continue
		player.player_name = str(row["player_name"])
		player.money = int(row["money"])
		player.taxable_income = maxi(0, int(row.get("taxable_income", 0)))
		player.tile_position = int(row["tile_position"])
		player.property_purchase_count = int(row["property_purchase_count"])
		player.owned_properties.assign(row["owned_properties"])
		player.is_in_jail = bool(row["is_in_jail"])
		player.jail_turns = int(row["jail_turns"])
		player.jail_free_cards = int(row["jail_free_cards"])
		player.is_bankrupt = bool(row["is_bankrupt"])
		player.stats = row["stats"].duplicate(true)
	properties.property_owners = data["owners"].duplicate(true)
	buildings.building_levels = data["buildings"].duplicate(true)
	if int(data.get("building_rules", 1)) == 1:
		# Earlier saves used 4 houses at level 4 and hotels at level 5.
		for tile in buildings.building_levels.keys():
			var old_level: int = int(buildings.building_levels[tile])
			if old_level >= BuildingManager.HOTEL_LEVEL:
				buildings.building_levels[tile] = old_level - 1
	effects.festival_tile = int(data["festival_tile"])
	effects.festival_multiplier = clampf(float(data.get("festival_multiplier", 3.0)), 3.0, float(Rules.active.cap))
	effects.outages = data["outages"].duplicate(true)
	effects.storms = data["storms"].duplicate(true)
	effects.shields = data["shields"].duplicate(true)
	effects.rent_coupons = data["coupons"].duplicate(true)
	effects.inflation = data["inflation"].duplicate(true)
	turns.turn_number = int(data["turn"])
	City.restore(data.get("city",{}),data["round"])
	turns.round_number = int(data["round"])
	turns.elapsed_seconds = float(data["elapsed_seconds"])
	turns.time_expired = bool(data["time_expired"])
	turns.finish_reason = str(data["finish_reason"])
	main.match_results.assign(data["results"])
	if int(data["move_phase"]) == 6:
		turns.game_started = false
	NetworkManager.test_active_seat = int(data["active_player_id"])
	NetworkManager.test_turn = turns.turn_number
	NetworkManager.test_round = turns.round_number
	NetworkManager.first_turn_seat = clampi(int(data.get("first_seat", 0)), 0, players.get_player_count() - 1)
	turns.first_turn_seat = NetworkManager.first_turn_seat
	NetworkManager.action_revision = int(data["action_revision"])
	NetworkManager.move_phase = int(data["move_phase"])
	NetworkManager.bankrupt_seats.clear()
	for player in players.players:
		if player.is_bankrupt:
			NetworkManager.bankrupt_seats.append(player.player_id)
	NetworkManager.pending_target = data.get("pending_target", {}).duplicate(true)
	NetworkManager.pending_card = data.get("pending_card", {}).duplicate(true)
	NetworkManager.pending_debt = data.get("pending_debt", {}).duplicate(true)
	properties.debt_player_id = int(NetworkManager.pending_debt.get("debtor", -1))
	properties.debt_amount = int(NetworkManager.pending_debt.get("amount", 0))
	NetworkManager.doubles_count = int(data["doubles_count"])
	players.set_active_player(NetworkManager.test_active_seat)
	var tiles: Dictionary = {}
	if old_owners != properties.property_owners:
		tiles.merge(old_owners)
		tiles.merge(properties.property_owners)
	if old_levels != buildings.building_levels:
		tiles.merge(old_levels)
		tiles.merge(buildings.building_levels)
	for tile in tiles:
		var owner_changed: bool = old_owners.get(tile, -1) != properties.property_owners.get(tile, -1)
		var level_changed: bool = old_levels.get(tile, 0) != buildings.building_levels.get(tile, 0)
		if owner_changed or level_changed:
			properties.update_ownership_marker(tile)
			buildings.update_building_model(tile, not main.sync_color_groups_on_snapshot and not bool(data.get("restored_connection", false)))
	effects.sync_visuals()
	players.refresh_token_positions()
	for player in players.players:
		player.data_changed.emit()
	turns.set_message(str(data["status"]))
	turns.set_state(TurnManager.TurnState.GAME_OVER if NetworkManager.move_phase == 6 else (TurnManager.TurnState.RESOLVING_TILE if NetworkManager.move_phase in [3, 4, 5, 7, 8, 9] else (TurnManager.TurnState.WAITING_ROLL if NetworkManager.move_phase == 0 else TurnManager.TurnState.WAITING_END_TURN)))
	main.dice_label.text = str(data["dice_text"])
	main.update_tile_info()
	main.update_turn_interface()
