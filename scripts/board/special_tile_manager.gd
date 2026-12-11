
class_name SpecialTileManager
extends Node

const JAIL_POSITION: int = 10
const JAIL_FINE: int = 50
const MAX_JAIL_TURNS: int = 3

@onready var player_manager = $"../PlayerManager"
@onready var property_manager = $"../PropertyManager"
@onready var building_manager = $"../BuildingManager"
@onready var card_manager = $"../CardManager"


func get_tax(tile_id: int) -> int:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "tax":
		return 0

	return maxi(
		0,
		int(tile.get("amount", 0))
	)


func calculate_repair_cost(
	player_id: int,
	house_fee: int,
	hotel_fee: int
) -> int:

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return 0

	var total: int = 0

	for tile_id in player.owned_properties:
		if property_manager.get_owner_id(tile_id) != player_id:
			continue

		var level: int = \
			building_manager.get_level(tile_id)

		if level == 5:
			total += hotel_fee
		else:
			total += level * house_fee

	return total


func resolve_card(
	player_id: int,
	card: Dictionary
) -> Dictionary:

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return {"type": "none"}

	var action: String = \
		str(card.get("action", ""))

	match action:
		"receive_money":
			var amount: int = maxi(
				0,
				int(card.get("amount", 0))
			)

			player.add_money(amount)

			return {
				"type": "none",
				"message": "Nhận $%d" % amount
			}

		"pay_money":
			return {
				"type": "payment",
				"amount": maxi(
					0,
					int(card.get("amount", 0))
				)
			}

		"move_to":
			return {
				"type": "move_to",
				"target": int(card.get("target", 0)),
				"collect_go": bool(
					card.get("collect_go", true)
				)
			}

		"move_relative":
			return {
				"type": "move_relative",
				"steps": int(card.get("steps", 0))
			}

		"go_to_jail":
			player_manager.send_player_to_jail(
				player_id
			)

			return {
				"type": "jail",
				"force_end": true
			}

		"get_out_of_jail":
			player.add_jail_free_card()

			return {
				"type": "none",
				"message": "Nhận thẻ miễn tù"
			}

		"repair":
			var cost: int = calculate_repair_cost(
				player_id,
				int(card.get("house_fee", 0)),
				int(card.get("hotel_fee", 0))
			)

			return {
				"type": "payment",
				"amount": cost
			}

	return {"type": "none"}


func can_pay_jail_fine(player_id: int) -> bool:
	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return false

	return (
		player.is_in_jail
		and not player.is_bankrupt
		and player.can_afford(get_jail_fine(player_id))
	)


func pay_jail_fine(player_id: int) -> bool:
	if not can_pay_jail_fine(player_id):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var fine: int = get_jail_fine(player_id)
	if not player.remove_money(fine):
		return false

	player.record_stat("jail_fees", fine)
	var effects = get_node_or_null("../PropertyEffectManager")
	if effects != null:
		effects.consume_inflation(player_id, JAIL_FINE)
	player_manager.release_player_from_jail(player_id)
	return true


func use_jail_card(player_id: int) -> bool:
	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return false

	if not player.is_in_jail:
		return false

	if player.is_bankrupt:
		return false

	if not player.use_jail_free_card():
		return false

	player_manager.release_player_from_jail(
		player_id
	)

	return true


func register_jail_roll(
	player_id: int,
	dice_1: int,
	dice_2: int
) -> Dictionary:

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return {"type": "none"}

	if not player.is_in_jail:
		return {"type": "normal"}

	if dice_1 == dice_2:
		player_manager.release_player_from_jail(
			player_id
		)

		return {
			"type": "released",
			"extra_roll": false
		}

	player.jail_turns += 1
	player.data_changed.emit()

	if player.jail_turns >= MAX_JAIL_TURNS:
		player_manager.release_player_from_jail(player_id)
		return {
			"type": "released",
			"extra_roll": false
		}

	return {
		"type": "stay_in_jail",
		"force_end": true
	}

func get_jail_fine(player_id: int) -> int:
	var effects = get_node_or_null("../PropertyEffectManager")
	if effects != null:
		return effects.preview_fee(player_id, JAIL_FINE)
	return JAIL_FINE

func get_jail_visit_fee(visitor_id: int) -> int:
	var count: int = 0
	for id in range(player_manager.get_player_count()):
		var prisoner: PlayerData = player_manager.get_player(id)
		if prisoner != null and id != visitor_id and prisoner.is_in_jail and not prisoner.is_bankrupt:
			count += 1
	return count * 50
